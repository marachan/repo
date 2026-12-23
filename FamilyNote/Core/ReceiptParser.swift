import Foundation

/// 文字認識の結果。座標は左上が原点で、画像の幅・高さを 1 とする。
struct TextFragment {
    var text: String
    var x: Double
    var midY: Double
    var height: Double
}

struct ParsedReceipt: Equatable {
    struct Item: Equatable {
        var name: String
        var amount: Int
    }

    var store = ""
    var date: Date?
    var total: Int?
    var items: [Item] = []
}

enum ReceiptParser {
    /// 商品名と金額は離れて認識されるので、同じ高さの文字を1行にまとめる。
    static func rows(from fragments: [TextFragment]) -> [String] {
        var rows: [[TextFragment]] = []
        for fragment in fragments.sorted(by: { $0.midY < $1.midY }) {
            if let last = rows.last {
                let midY = last.map(\.midY).reduce(0, +) / Double(last.count)
                let height = min(fragment.height, last.map(\.height).min() ?? fragment.height)
                if abs(fragment.midY - midY) < height * 0.6 {
                    rows[rows.count - 1].append(fragment)
                    continue
                }
            }
            rows.append([fragment])
        }
        return rows.map { $0.sorted { $0.x < $1.x }.map(\.text).joined(separator: " ") }
    }

    static func parse(rows rawRows: [String], now: Date = Date(), calendar: Calendar = .western) -> ParsedReceipt {
        let rows = rawRows.map(normalize)
        var receipt = ParsedReceipt()
        receipt.store = store(in: rows)
        receipt.date = rows.lazy.compactMap { date(in: $0, now: now, calendar: calendar) }.first
        receipt.total = total(in: rows)
        receipt.items = items(in: rows)
        if let total = receipt.total {
            // 支払額より高い「商品」は、番号などの読み違い。
            receipt.items.removeAll { $0.amount > total }
        }
        return receipt
    }

    // MARK: 行の読み取り

    static func normalize(_ row: String) -> String {
        var text = row.precomposedStringWithCompatibilityMapping
        for (from, to) in [("\\", "¥"), ("▲", "-"), ("△", "-"), ("−", "-"), ("–", "-"), ("—", "-"), ("×", "x"), ("✕", "x")] {
            text = text.replacingOccurrences(of: from, with: to)
        }
        return text.trimmingCharacters(in: .whitespaces)
    }

    /// 行末の金額と、その前の文字。数量の「10個」や番地の「1-2-3」を拾わないよう、
    /// 空白か円記号の直後にある数字だけを金額とみなす。
    static func trailingAmount(_ row: String) -> (name: String, amount: Int)? {
        let pattern = #"^(.*?)(?:^|\s|(?=-?¥))(-)?\s*[¥Y]?\s*(-)?(\d{1,3}(?:[,.]\s?\d{3})+|\d{1,6})(-)?\s*円?[\s※*#軽外内込抜非税TX)]{0,4}$"#
        guard let groups = match(pattern, row), let digits = groups[4] else { return nil }
        guard let value = Int(digits.filter(\.isNumber)) else { return nil }
        let isNegative = groups[2] != nil || groups[3] != nil || groups[5] != nil
        return (groups[1] ?? "", isNegative ? -value : value)
    }

    private static func items(in rows: [String]) -> [ParsedReceipt.Item] {
        var items: [ParsedReceipt.Item] = []
        var pendingName: String?

        for row in rows {
            let compact = row.filter { !$0.isWhitespace }
            if !items.isEmpty, compact.contains("小計") || isTotalRow(compact) { break }

            if let amount = quantityAmount(row) {
                // 商品名の次の行に「2コ x 単198」と出る店。前の行に金額があれば重複なので捨てる。
                if let name = pendingName { items.append(.init(name: name, amount: amount)) }
                pendingName = nil
                continue
            }

            let parsed = trailingAmount(row)
            if compact.range(of: "値引|割引|%引|クーポン", options: .regularExpression) != nil || (parsed?.amount ?? 0) < 0 {
                if let amount = parsed?.amount, let last = items.indices.last {
                    items[last].amount = max(0, items[last].amount - abs(amount))
                }
                pendingName = nil
                continue
            }
            if isNoise(compact) {
                pendingName = nil
                continue
            }

            guard let parsed else {
                pendingName = cleanName(row)
                continue
            }
            if let name = cleanName(parsed.name) ?? pendingName, parsed.amount > 0 {
                items.append(.init(name: name, amount: parsed.amount))
            }
            pendingName = nil
        }
        return items
    }

    private static func quantityAmount(_ row: String) -> Int? {
        let patterns = [
            #"^\(?\s*(\d{1,3})\s*(?:コ|個|点|ケ|本|袋|パック)?\s*[xX*]\s*(?:単価?|@)?\s*¥?\s*(\d{1,3}(?:,\d{3})+|\d{1,6})(.*)$"#,
            #"^\(?\s*(?:単価?|@)\s*¥?\s*(\d{1,3}(?:,\d{3})+|\d{1,6})\s*[xX*]\s*(\d{1,3})(.*)$"#,
        ]
        for pattern in patterns {
            guard let groups = match(pattern, row),
                  let a = groups[1].flatMap({ Int($0.filter(\.isNumber)) }),
                  let b = groups[2].flatMap({ Int($0.filter(\.isNumber)) }) else { continue }
            return trailingAmount(groups[3] ?? "")?.amount ?? a * b
        }
        return nil
    }

    private static func isNoise(_ compact: String) -> Bool {
        if compact.contains("レジ袋") { return false }
        let words = "小計|合計|消費税|外税|内税|税率|税額|対象|お?預り|お釣|おつり|釣銭|現計|現金|クレジット|カード|ポイント|残高|支払|電子マネー"
            + "|PayPay|Suica|PASMO|WAON|nanaco|TEL|電話|登録番号|レジ|担当|責任者|領収|取引|伝票|買上点数|点数|会員|No\\.|営業時間|\\d{2,4}-\\d{2,4}-\\d{3,4}"
            + "|20\\d\\d[年/.-]\\d"
        return compact.range(of: words, options: [.regularExpression, .caseInsensitive]) != nil
    }

    private static func cleanName(_ text: String) -> String? {
        let name = text
            .replacingOccurrences(of: #"^[\s※*#・.]+"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: #"^\d{4,13}\s*(?=\D)"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: #"^(?:軽|内|外)\s+"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: #"[\s※*#¥]+$"#, with: "", options: .regularExpression)
        return name.contains(where: \.isLetter) ? name : nil
    }

    // MARK: 合計・日付・店

    private static func isTotalRow(_ compact: String) -> Bool {
        guard compact.range(of: "合計|お買上げ?計|現計", options: .regularExpression) != nil else { return false }
        return compact.range(of: "小計|点数|税額?合計|消費税|[値割]引|ポイント|対象", options: .regularExpression) == nil
    }

    private static func total(in rows: [String]) -> Int? {
        for (index, row) in rows.enumerated() where isTotalRow(row.filter { !$0.isWhitespace }) {
            if let amount = trailingAmount(row)?.amount, amount > 0 { return amount }
            // 大きな文字の合計は、金額が次の行として読まれることがある。
            if index + 1 < rows.count, let next = trailingAmount(rows[index + 1]),
               next.name.isEmpty, next.amount > 0 { return next.amount }
        }
        return nil
    }

    private static func date(in row: String, now: Date, calendar: Calendar) -> Date? {
        guard let groups = match(#"(20\d\d|'?\d\d)\s*[年/.\-]\s*(\d{1,2})\s*[月/.\-]\s*(\d{1,2})(?!\d)"#, row),
              let rawYear = groups[1].flatMap({ Int($0.filter(\.isNumber)) }),
              let month = groups[2].flatMap({ Int($0) }), let day = groups[3].flatMap({ Int($0) }) else { return nil }
        let year = rawYear < 100 ? 2000 + rawYear : rawYear
        let components = DateComponents(year: year, month: month, day: day, hour: 12)
        guard (1...12).contains(month), let date = calendar.date(from: components),
              calendar.component(.day, from: date) == day,
              // 電話番号などを日付と読み違えないよう、未来と2年以上前は採用しない。
              date < now.addingTimeInterval(86_400), date > now.addingTimeInterval(-730 * 86_400)
        else { return nil }
        return date
    }

    private static func store(in rows: [String]) -> String {
        let regulars = [("ハナマサ|花正", "肉のハナマサ"), ("まいばすけっと|マイバスケット|mybasket", "まいばすけっと")]
        let others = ["西友", "ライフ", "オーケー", "業務スーパー", "マルエツ", "サミット", "イトーヨーカドー", "イオン", "東急ストア",
                      "成城石井", "コープ", "ドン・キホーテ", "ロピア", "オオゼキ", "ヤオコー", "ベルク", "いなげや", "セブン-イレブン",
                      "ファミリーマート", "ローソン", "コストコ", "マツモトキヨシ", "ウエルシア", "スギ薬局"]
        let compact = rows.map { $0.filter { !$0.isWhitespace } }
        for (pattern, name) in regulars
        where compact.contains(where: { $0.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil }) {
            return name
        }
        // 「ライフ」などは商品名にもあり得るので、レシートの上の方だけを見る。
        return others.first { name in compact.prefix(8).contains { $0.contains(name) } } ?? ""
    }

    private static func match(_ pattern: String, _ text: String) -> [String?]? {
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let result = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) else { return nil }
        return (0..<result.numberOfRanges).map { index in
            Range(result.range(at: index), in: text).map { String(text[$0]) }
        }
    }
}
