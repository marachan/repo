import XCTest
@testable import FamilyNote

final class CoreTests: XCTestCase {
    private var calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Tokyo")!
        return calendar
    }()

    private func day(_ year: Int, _ month: Int, _ day: Int, hour: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
    }

    private func parse(_ text: String) -> ParsedReceipt {
        ReceiptParser.parse(rows: text.components(separatedBy: "\n"), now: day(2026, 12, 23), calendar: calendar)
    }

    private func item(_ name: String, _ amount: Int, _ category: FoodCategory) -> LineItem {
        LineItem(name: name, amount: amount, category: category)
    }

    // MARK: レシート

    func testTaxIncludedReceipt() {
        let r = parse("""
            まいばすけっと
            東京都千代田区１－２－３
            TEL 03-1234-5678
            登録番号 T1234567890123
            2026年12月20日(日) 18:05 レジ0012
            おいしい牛乳 1000ml ¥258※
            ｷﾇﾄｳﾌ 3P ¥98※
            食パン6枚 ¥158※
            割引20% -32
            レジ袋 ¥5
            小計 ¥487
            合 計 ¥1,487
            (8%対象 ¥482)
            WAON支払 ¥1,487
            お釣り ¥0
            """)
        XCTAssertEqual(r.store, "まいばすけっと")
        XCTAssertEqual(r.date, day(2026, 12, 20))
        XCTAssertEqual(r.total, 1487)
        XCTAssertEqual(r.items, [.init(name: "おいしい牛乳 1000ml", amount: 258), .init(name: "キヌトウフ 3P", amount: 98),
                                 .init(name: "食パン6枚", amount: 126), .init(name: "レジ袋", amount: 5)])
    }

    func testQuantityLinesAndCodes() {
        let r = parse("""
            肉のハナマサ 〇〇店
            '26/12/ 5 10:22
            4901234567894 豚バラ 1,280 軽
            * 若鶏もも肉
            (2個 X 単698)
            たまご10個
            2コ×@248 496
            玉ねぎ 198
            2点 x 99
            小計 3,370
            外税8% 269
            合計
            ¥3,639
            現金 5,000
            """)
        XCTAssertEqual(r.store, "肉のハナマサ")
        XCTAssertEqual(r.date, day(2026, 12, 5))
        XCTAssertEqual(r.total, 3639)
        XCTAssertEqual(r.items, [.init(name: "豚バラ", amount: 1280), .init(name: "若鶏もも肉", amount: 1396),
                                 .init(name: "たまご10個", amount: 496), .init(name: "玉ねぎ", amount: 198)])
    }

    func testUnreadableReceiptIsEmpty() {
        XCTAssertEqual(parse("ありがとうございました\n1-2-3"), ParsedReceipt())
    }

    func testRowsJoinNameAndPrice() {
        let fragments = [
            TextFragment(text: "¥198", minX: 0.8, maxX: 0.95, midY: 0.101, height: 0.02),
            TextFragment(text: "¥258", minX: 0.8, maxX: 0.95, midY: 0.131, height: 0.02),
            TextFragment(text: "牛乳", minX: 0.1, maxX: 0.25, midY: 0.133, height: 0.02),
            TextFragment(text: "納豆", minX: 0.1, maxX: 0.25, midY: 0.103, height: 0.02),
        ]
        XCTAssertEqual(ReceiptParser.rows(from: fragments), ["納豆 ¥198", "牛乳 ¥258"])
    }

    /// よく使う3店の書式。品目と番号は架空。
    func testGyomuSuperFormat() {
        let r = parse("""
            登録番号 T4140001022100
            TEL０３－００００－００００
            2026年12月18日(金)12:00 #000001
            000031HG 000031HG
            1234
            ※ 0205 乾燥ひじき ¥378
            P4900000000001
            ※ 0304 絹豆腐 ¥84
            P4900000000002
            ( 2個 x @42)
            ※ 0308 ムキ玉葱 ¥1,189
            P4900000000003
            小計 ¥1,651
            消費税8% 8% ¥132
            買上点数 4点
            合言十 ¥1, 783
            (税率 8%対象額 ¥1,783)
            クレジット¥1, 783
            """)
        XCTAssertEqual(r.store, "業務スーパー")
        XCTAssertEqual(r.date, day(2026, 12, 18))
        XCTAssertEqual(r.total, 1783)
        XCTAssertEqual(r.items, [.init(name: "乾燥ひじき", amount: 378), .init(name: "絹豆腐", amount: 84),
                                 .init(name: "ムキ玉葱", amount: 1189)])
    }

    func testHanamasaFormat() {
        let r = parse("""
            登録番号 T7010401074305
            2026年12月19日(土)11:00 #000002
            3052
            外8 0010 トマト (バラ) ¥90
            外8 0070 豚小間切肉 ¥1,567
            外8 0080 国産若鶏骨付きモ ¥796
            ( 2個 x @398)
            小計 ¥2,453
            (外税8%対象額 ¥2,453)
            ★外税額 8% ¥196
            合計 ¥2, 649
            """)
        XCTAssertEqual(r.store, "肉のハナマサ")
        XCTAssertEqual(r.total, 2649)
        XCTAssertEqual(r.items, [.init(name: "トマト (バラ)", amount: 90), .init(name: "豚小間切肉", amount: 1567),
                                 .init(name: "国産若鶏骨付きモ", amount: 796)])
    }

    func testMyBasketFormat() {
        let r = parse("""
            領収証
            登録番号 T1040001064592
            レジ0102 2026/12/18(金) 18:00
            取0001 責:000000001
            ハイボール缶 438
            (2個 X 単219)
            チョコ 99※
            バイオ有料レジ袋M 4
            グミソーダ 139※ A
            小 計 ¥680
            外税 8%対象額 ¥238
            外税 8% ¥19
            外税10% ¥44
            合 計 ¥7143
            クレジット ¥743
            お釣り ¥0
            """)
        XCTAssertEqual(r.store, "まいばすけっと")
        XCTAssertEqual(r.date, day(2026, 12, 18))
        XCTAssertEqual(r.total, 743, "小計と合わない合計は、カードの支払額で補う")
        XCTAssertEqual(r.items.map(\.amount), [438, 99, 4, 139])
    }

    func testTiltedRowsStayTogether() {
        // 右へ行くほど上がる紙。金額は商品名より半行ほど高い位置にある。
        let names = ["ハイボール缶", "(2個 X 単219)", "チョコ", "ポッキー", "レジ袋", "ココア", "なす"]
        let prices = ["438", nil, "99※", "219※", "4", "99※", "399※"]
        var fragments: [TextFragment] = []
        for (index, name) in names.enumerated() {
            let y = 0.435 + Double(index) * 0.026
            fragments.append(TextFragment(text: name, minX: 0.18, maxX: 0.42, midY: y, height: 0.02))
            if let price = prices[index] {
                fragments.append(TextFragment(text: price, minX: 0.56, maxX: 0.62, midY: y - 0.013, height: 0.02))
            }
        }
        XCTAssertEqual(ReceiptParser.rows(from: fragments), zip(names, prices).map { [$0, $1].compactMap { $0 }.joined(separator: " ") })
    }

    // MARK: 分類

    func testClassifier() {
        let expected: [(String, FoodCategory?)] = [
            ("おいしい牛乳", .dairy), ("国産豚こま", .meat), ("ﾜｶﾄﾞﾘﾓﾓ 若鶏", .meat), ("塩鮭切身", .fish), ("きぬ豆腐", .soy),
            ("ﾊﾞﾀｰﾛｰﾙ", .staple), ("トマトケチャップ", .seasoning), ("ミニトマト", .vegetable), ("ポテトチップス", .snack),
            ("アイスコーヒー", .drink), ("水菜", .vegetable), ("豆乳", .soy), ("たまご10個", .dairy), ("タマゴ L", .dairy),
            ("レジ袋", .daily), ("バーモントカレー", .seasoning), ("ABC123", nil), ("つぶグミソーダ", .snack), ("味噌", .seasoning),
        ]
        for (name, category) in expected {
            XCTAssertEqual(FoodClassifier.classify(name, learned: [:]), category, name)
        }
    }

    func testLearnedCategoryWinsAcrossWidths() {
        let learned = [FoodClassifier.key(for: "ﾄｸｾﾝ ｷﾞｭｳﾆｭｳ"): FoodCategory.drink]
        XCTAssertEqual(FoodClassifier.classify("トクセンギュウニュウ", learned: learned), .drink)
    }

    // MARK: 集計

    func testTaxIsSpreadAndSumMatches() {
        let r = Receipt(date: day(2026, 12, 20), store: "", total: 1081,
                        items: [item("a", 333, .meat), item("b", 333, .fish), item("c", 335, .dairy)])
        XCTAssertEqual(r.amountsByCategory.values.reduce(0, +), 1081)
        XCTAssertEqual(r.amountsByCategory[.other], nil)
    }

    func testMissedItemsGoToOther() {
        let r = Receipt(date: day(2026, 12, 20), store: "", total: 3000, items: [item("肉", 1000, .meat)])
        XCTAssertEqual(r.amountsByCategory, [.meat: 1080, .other: 1920])
        XCTAssertEqual(Receipt(date: r.date, store: "", total: 500, items: []).amountsByCategory, [.other: 500])
    }

    func testWeekBoundariesAndDaily() {
        let budget = Budget(settings: BudgetSettings(), calendar: calendar)
        let monday = budget.weekStart(containing: day(2026, 12, 27, hour: 23))
        XCTAssertEqual(monday, day(2026, 12, 21, hour: 0))
        XCTAssertEqual(budget.weekStart(containing: monday), monday)

        let receipts = [
            Receipt(date: day(2026, 12, 21, hour: 0), store: "A", total: 1000,
                    items: [item("肉", 700, .meat), item("洗剤", 300, .daily)]),
            Receipt(date: day(2026, 12, 27, hour: 23), store: "", total: 500, items: []),
            Receipt(date: day(2026, 12, 28, hour: 0), store: "A", total: 9999, items: []),
        ]
        let week = budget.summary(weekStarting: monday, receipts: receipts)
        XCTAssertEqual(week.spent, 1200)
        XCTAssertEqual(week.excludedDaily, 300)
        XCTAssertEqual(week.byStore, ["A": 700, "店名なし": 500])

        var settings = BudgetSettings()
        settings.includesDaily = true
        XCTAssertEqual(Budget(settings: settings, calendar: calendar)
            .summary(weekStarting: monday, receipts: receipts).spent, 1500)

        XCTAssertEqual(budget.daysLeft(weekStarting: monday, now: day(2026, 12, 23)), 5)
        XCTAssertEqual(budget.daysLeft(weekStarting: monday, now: day(2026, 12, 30)), 0)
    }

    func testSuggestions() {
        let budget = Budget(settings: BudgetSettings(), calendar: calendar)
        let receipts = [
            Receipt(date: day(2026, 12, 14), store: "", total: 1, items: [item("牛乳", 200, .dairy), item("卵", 250, .dairy)]),
            Receipt(date: day(2026, 12, 21), store: "", total: 1, items: [item("牛乳", 210, .dairy), item("卵", 260, .dairy)]),
            Receipt(date: day(2026, 12, 22), store: "", total: 1, items: [item("牛乳", 220, .dairy), item("魚", 1, .fish)]),
        ]
        let now = day(2026, 12, 23)
        XCTAssertEqual(budget.suggestions(receipts: receipts, shopping: [], now: now).map(\.amount), [220, 260])
        XCTAssertEqual(budget.suggestions(receipts: receipts, shopping: [ShoppingItem(name: "卵")], now: now).map(\.name), ["牛乳"])
    }

    // MARK: LINE に送る文

    func testMorningReport() {
        var data = AppData()
        data.settings.weekStart = 6
        data.receipts = [
            Receipt(date: day(2026, 12, 18), store: "", total: 10_800, items: [item("肉", 10_000, .meat)]),
            Receipt(date: day(2026, 12, 20), store: "", total: 1_200, items: [item("キャベツ", 1_200, .vegetable)]),
        ]
        // 12/18 は金曜。月曜の朝は4日目で、残りは月〜木の4日。
        XCTAssertEqual(MorningReport.text(data: data, now: day(2026, 12, 21, hour: 7), calendar: calendar), """
            【今週の食費】4日目
            使った額 ¥12,000
            残り ¥4,000

            ・肉・ハム ¥10,800
            ・野菜・果物 ¥1,200

            あと4日、1日あたり ¥1,000 使えます。
            """)
        data.settings.weeklyBudget = 11_000
        XCTAssertEqual(MorningReport.text(data: data, now: day(2026, 12, 25, hour: 7), calendar: calendar), """
            【先週の食費まとめ】
            使った額 ¥12,000
            予算を ¥1,000 オーバー

            ・肉・ハム ¥10,800
            ・野菜・果物 ¥1,200

            今日から新しい週です。予算は ¥11,000 です。
            """)
        XCTAssertTrue(MorningReport.text(data: AppData(), now: day(2026, 12, 23), calendar: calendar)
            .contains("レシートの記録がありません。"))
    }

    // MARK: 保存

    func testSaveLoadAndRecovery() throws {
        let file = DataFile(url: FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString).appendingPathComponent("data.json"))
        defer { try? FileManager.default.removeItem(at: file.url.deletingLastPathComponent()) }
        XCTAssertEqual(try file.load().data, AppData())

        var data = AppData()
        data.receipts = [Receipt(date: day(2026, 12, 20), store: "A", total: 100, items: [item("肉", 100, .meat)])]
        data.learned = ["x": .fish]
        try file.save(data)
        XCTAssertEqual(try file.load().data, data)

        try Data("{".utf8).write(to: file.url)
        XCTAssertTrue(try file.load().recovered)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(
            atPath: file.url.deletingLastPathComponent().path).count, 1)
    }

    func testOldDataWithoutNewFieldsStillLoads() throws {
        let data = try DataFile.decode(Data(#"{"receipts":[],"settings":{"weeklyBudget":20000}}"#.utf8))
        XCTAssertEqual(data.settings.weeklyBudget, 20_000)
        XCTAssertEqual(data.settings.familySize, 4)
        XCTAssertThrowsError(try DataFile.decode(Data("{}".utf8)))
    }
}
