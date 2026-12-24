import Foundation

extension Calendar {
    /// iPhone の暦が和暦でも年を取り違えないよう、計算には常に西暦を使う。
    static var western: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = .current
        return calendar
    }
}

struct WeekSummary {
    var start: Date
    var receipts: [Receipt]
    var byCategory: [FoodCategory: Int]
    var byStore: [String: Int]
    /// 予算の対象になる金額。
    var spent: Int
    /// 予算に含めていない日用品の金額。
    var excludedDaily: Int
}

struct Budget {
    var settings: BudgetSettings
    var calendar: Calendar = .western

    func weekStart(containing date: Date) -> Date {
        let day = calendar.startOfDay(for: date)
        let back = (calendar.component(.weekday, from: day) - settings.weekStart + 7) % 7
        return calendar.date(byAdding: .day, value: -back, to: day)!
    }

    func week(_ offset: Int, from start: Date) -> Date {
        calendar.date(byAdding: .day, value: offset * 7, to: start)!
    }

    func summary(weekStarting start: Date, receipts: [Receipt]) -> WeekSummary {
        let end = week(1, from: start)
        let inWeek = receipts.filter { $0.date >= start && $0.date < end }.sorted { $0.date > $1.date }
        var byCategory: [FoodCategory: Int] = [:]
        var byStore: [String: Int] = [:]
        var excluded = 0
        for receipt in inWeek {
            for (category, amount) in receipt.amountsByCategory {
                if category == .daily && !settings.includesDaily {
                    excluded += amount
                } else {
                    byCategory[category, default: 0] += amount
                    byStore[receipt.store.isEmpty ? "店名なし" : receipt.store, default: 0] += amount
                }
            }
        }
        return WeekSummary(start: start, receipts: inWeek, byCategory: byCategory, byStore: byStore,
                           spent: byCategory.values.reduce(0, +), excludedDaily: excluded)
    }

    /// 今日を含む、週の残り日数。過ぎた週は 0。
    func daysLeft(weekStarting start: Date, now: Date) -> Int {
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: week(1, from: start)).day ?? 0
        return min(max(days, 0), 7)
    }

    /// 直近 weeks 週で2回以上買い、買い物リストにないもの。よく買う順。
    func suggestions(receipts: [Receipt], shopping: [ShoppingItem], now: Date, weeks: Int = 8) -> [LineItem] {
        let since = calendar.date(byAdding: .day, value: -weeks * 7, to: now)!
        let listed = Set(shopping.map { FoodClassifier.key(for: $0.name) })
        var found: [String: (count: Int, latest: LineItem)] = [:]
        for receipt in receipts.filter({ $0.date >= since }).sorted(by: { $0.date < $1.date }) {
            for item in receipt.items where !item.name.contains("レジ袋") {
                let key = FoodClassifier.key(for: item.name)
                found[key] = ((found[key]?.count ?? 0) + 1, item)
            }
        }
        return found.filter { $0.value.count >= 2 && !listed.contains($0.key) }
            .sorted { ($1.value.count, $0.key) < ($0.value.count, $1.key) }
            .map(\.value.latest)
    }
}
