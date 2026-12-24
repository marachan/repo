import Foundation

/// 毎朝 LINE に送る文。
enum MorningReport {
    static func text(data: AppData, now: Date, calendar: Calendar = .western) -> String {
        let budget = Budget(settings: data.settings, calendar: calendar)
        let start = budget.weekStart(containing: now)
        let daysLeft = budget.daysLeft(weekStarting: start, now: now)
        // 週の最初の朝は今週の買い物がまだないので、先週の結果を知らせる。
        if daysLeft == 7 {
            let last = budget.summary(weekStarting: budget.week(-1, from: start), receipts: data.receipts)
            let next = "今日から新しい週です。予算は \(yen(data.settings.weeklyBudget)) です。"
            return (["【先週の食費まとめ】"] + body(last, settings: data.settings) + ["", next]).joined(separator: "\n")
        }

        let week = budget.summary(weekStarting: start, receipts: data.receipts)
        var lines = ["【今週の食費】\(8 - daysLeft)日目"] + body(week, settings: data.settings)
        let left = data.settings.weeklyBudget - week.spent
        if left > 0 {
            lines += ["", "あと\(daysLeft)日、1日あたり \(yen(left / daysLeft)) 使えます。"]
        }
        return lines.joined(separator: "\n")
    }

    private static func body(_ week: WeekSummary, settings: BudgetSettings) -> [String] {
        guard !week.receipts.isEmpty else { return ["レシートの記録がありません。"] }
        let left = settings.weeklyBudget - week.spent
        var lines = ["使った額 \(yen(week.spent))", left >= 0 ? "残り \(yen(left))" : "予算を \(yen(-left)) オーバー"]
        let categories = week.byCategory.filter { $0.value > 0 }
            .sorted { ($1.value, $0.key.rawValue) < ($0.value, $1.key.rawValue) }
        if !categories.isEmpty { lines.append("") }
        lines += categories.map { "・\($0.key.label) \(yen($0.value))" }
        return lines
    }

    private static func yen(_ amount: Int) -> String {
        let digits = String(amount)
        var result = ""
        for (index, digit) in digits.enumerated() {
            if index > 0, (digits.count - index) % 3 == 0 { result.append(",") }
            result.append(digit)
        }
        return "¥" + result
    }
}
