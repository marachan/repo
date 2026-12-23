import Charts
import SwiftUI

struct TrendScreen: View {
    @Environment(AppModel.self) private var model
    @State private var category: FoodCategory?
    @State private var weekCount = 8
    @State private var selectedLabel: String?

    private struct Bar: Identifiable {
        var id: Date { start }
        var start: Date
        var label: String
        var amount: Int
    }

    var body: some View {
        let budget = model.budget
        let thisWeek = budget.weekStart(containing: Date())
        let weeks = (0..<weekCount).reversed().map {
            budget.summary(weekStarting: budget.week(-$0, from: thisWeek), receipts: model.data.receipts)
        }
        // 途中の今週と、記録のない週は平均に入れない。
        let finished = weeks.dropLast().filter { !$0.receipts.isEmpty }
        let bars = weeks.map { week in
            Bar(start: week.start, label: week.start.formatted(.dateTime.month(.defaultDigits).day()),
                amount: category.map { week.byCategory[$0] ?? 0 } ?? week.spent)
        }

        NavigationStack {
            List {
                Section {
                    Picker("期間", selection: $weekCount) {
                        Text("8週").tag(8)
                        Text("12週").tag(12)
                    }
                    .pickerStyle(.segmented)
                    Picker("分類", selection: $category) {
                        Text("すべて").tag(FoodCategory?.none)
                        ForEach(FoodCategory.allCases) { Text($0.label).tag(FoodCategory?.some($0)) }
                    }
                }
                Section {
                    chart(bars, limit: category == nil ? budget.settings.weeklyBudget : nil)
                } header: {
                    Text("週ごとの金額")
                } footer: {
                    Text("日付は週の始まりです。右端は今週の途中までの金額です。棒に触れると金額が出ます。")
                }
                if finished.isEmpty {
                    Text("1週間分の記録がたまると、平均が出ます。").foregroundStyle(.secondary)
                } else {
                    averages(Array(finished), budget: budget)
                }
            }
            .navigationTitle("推移")
        }
    }

    private func chart(_ bars: [Bar], limit: Int?) -> some View {
        let shown = bars.first { $0.label == selectedLabel } ?? bars.last
        return VStack(alignment: .leading, spacing: 8) {
            if let shown {
                Text("\(shown.label) の週").font(.footnote).foregroundStyle(.secondary)
                HStack {
                    Text(shown.amount.yen).font(.title2.bold()).monospacedDigit()
                    if let limit, shown.amount > limit {
                        Label("\((shown.amount - limit).yen) オーバー", systemImage: "exclamationmark.triangle")
                            .font(.footnote).foregroundStyle(.red)
                    }
                }
            }
            Chart {
                ForEach(bars) { bar in
                    BarMark(x: .value("週", bar.label), y: .value("金額", bar.amount), width: .ratio(0.6))
                        .clipShape(UnevenRoundedRectangle(topLeadingRadius: 4, topTrailingRadius: 4))
                        .foregroundStyle(Color.accentColor)
                        .opacity(selectedLabel == nil || selectedLabel == bar.label ? 1 : 0.4)
                }
                if let limit {
                    RuleMark(y: .value("予算", limit))
                        .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                        .foregroundStyle(Color.secondary)
                        .annotation(position: .top, alignment: .trailing) {
                            Text("予算").font(.caption2).foregroundStyle(.secondary)
                        }
                }
            }
            .chartXSelection(value: $selectedLabel)
            .frame(height: 220)
        }
    }

    @ViewBuilder
    private func averages(_ weeks: [WeekSummary], budget: Budget) -> some View {
        let average = weeks.reduce(0) { $0 + $1.spent } / weeks.count
        let within = weeks.filter { $0.spent <= budget.settings.weeklyBudget }.count

        Section("記録のある\(weeks.count)週の平均") {
            LabeledContent("1週間", value: average.yen)
            LabeledContent("1人1日あたり", value: (average / max(budget.settings.familySize, 1) / 7).yen)
            LabeledContent("予算内だった週", value: "\(within) / \(weeks.count)週")
        }
        Section("分類ごとの1週間の平均") { AmountBars(rows: averageByCategory(weeks)) }
    }

    private func averageByCategory(_ weeks: [WeekSummary]) -> [(name: String, amount: Int)] {
        FoodCategory.allCases.compactMap { category in
            let sum = weeks.reduce(0) { $0 + ($1.byCategory[category] ?? 0) }
            return sum > 0 ? (category.label, sum / weeks.count) : nil
        }
    }
}
