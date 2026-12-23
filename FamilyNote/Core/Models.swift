import Foundation

enum FoodCategory: String, Codable, CaseIterable, Identifiable {
    case meat, fish, vegetable, dairy, staple, soy, deli, seasoning, snack, drink, daily, other

    var id: String { rawValue }

    var label: String {
        switch self {
        case .meat: "肉・ハム"
        case .fish: "魚・海藻"
        case .vegetable: "野菜・果物"
        case .dairy: "牛乳・卵・乳製品"
        case .staple: "米・パン・麺"
        case .soy: "豆腐・納豆・練り物"
        case .deli: "惣菜・冷凍・レトルト"
        case .seasoning: "調味料・油"
        case .snack: "お菓子・アイス"
        case .drink: "飲み物"
        case .daily: "日用品"
        case .other: "その他"
        }
    }
}

struct LineItem: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var amount: Int
    var category: FoodCategory
}

struct Receipt: Codable, Identifiable, Equatable {
    var id = UUID()
    var date: Date
    var store: String
    /// 実際に支払った金額(税込)。
    var total: Int
    var items: [LineItem]

    var itemsSum: Int { items.reduce(0) { $0 + $1.amount } }

    /// 分類ごとの金額。合計は必ず total と一致する。
    /// 税抜き表示の店では差額(税)を金額に応じて割り振り、税では説明できない読み落としは「その他」に入れる。
    var amountsByCategory: [FoodCategory: Int] {
        let sum = itemsSum
        guard sum > 0, total > 0 else { return total > 0 ? [.other: total] : [:] }
        let looksComplete = Double(total) <= Double(sum) * 1.1 + 2
        let covered = looksComplete ? total : Int(Double(sum) * 1.08)

        var raw: [FoodCategory: Int] = [:]
        for item in items { raw[item.category, default: 0] += item.amount }
        var result = raw.mapValues { covered * $0 / sum }
        // 端数は最も大きい分類に足す。
        let rest = covered - result.values.reduce(0, +)
        if let largest = raw.max(by: { ($0.value, $0.key.rawValue) < ($1.value, $1.key.rawValue) })?.key {
            result[largest, default: 0] += rest
        }
        if total > covered { result[.other, default: 0] += total - covered }
        return result.filter { $0.value != 0 }
    }
}

struct ShoppingItem: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var isDone = false
}

struct BudgetSettings: Codable, Equatable {
    var weeklyBudget = 16_000
    var familySize = 4
    /// Calendar の曜日番号。1 = 日曜、2 = 月曜。
    var weekStart = 2
    var includesDaily = false

    init() {}

    // 項目を増やしても古い保存データを読めるよう、ない項目は初期値にする。
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        weeklyBudget = try c.decodeIfPresent(Int.self, forKey: .weeklyBudget) ?? 16_000
        familySize = try c.decodeIfPresent(Int.self, forKey: .familySize) ?? 4
        weekStart = try c.decodeIfPresent(Int.self, forKey: .weekStart) ?? 2
        includesDaily = try c.decodeIfPresent(Bool.self, forKey: .includesDaily) ?? false
    }
}

/// 保存するデータのすべて。バックアップも同じ形式。
struct AppData: Codable, Equatable {
    var settings = BudgetSettings()
    var receipts: [Receipt] = []
    var shopping: [ShoppingItem] = []
    /// 手で直した分類。次に同じ商品を読んだときに使う。
    var learned: [String: FoodCategory] = [:]

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        // 家計簿と無関係な JSON を空のデータとして読み込まないよう、receipts だけは必須にする。
        receipts = try c.decode([Receipt].self, forKey: .receipts)
        settings = try c.decodeIfPresent(BudgetSettings.self, forKey: .settings) ?? BudgetSettings()
        shopping = try c.decodeIfPresent([ShoppingItem].self, forKey: .shopping) ?? []
        learned = try c.decodeIfPresent([String: FoodCategory].self, forKey: .learned) ?? [:]
    }
}
