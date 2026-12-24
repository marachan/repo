import Charts
import SwiftUI

/// 分類ごとの割合の円グラフと、金額の一覧。
struct CategoryDonut: View {
    let title: String
    let amounts: [FoodCategory: Int]

    private struct Slice: Identifiable {
        var id: String
        var amount: Int
        var color: Color
    }

    var body: some View {
        let total = amounts.values.reduce(0, +)
        let rows = amounts.sorted { ($1.value, $0.key.rawValue) < ($0.value, $1.key.rawValue) }

        Chart(slices) { slice in
            SectorMark(angle: .value("金額", slice.amount), innerRadius: .ratio(0.62), angularInset: 1)
                .cornerRadius(3)
                .foregroundStyle(slice.color)
        }
        .chartBackground { _ in
            VStack(spacing: 2) {
                Text(title).font(.footnote).foregroundStyle(.secondary)
                Text(total.yen).font(.title2.bold()).monospacedDigit()
            }
        }
        .frame(height: 220)
        .padding(.vertical, 8)
        // 同じ内容が下の一覧にあるので、読み上げでは省く。
        .accessibilityHidden(true)

        ForEach(rows, id: \.key) { category, amount in
            HStack {
                Circle().fill(category.color).frame(width: 12, height: 12)
                Text(category.label)
                Spacer()
                Text("\(amount * 100 / max(total, 1))%").font(.footnote).foregroundStyle(.secondary)
                Text(amount.yen).monospacedDigit()
            }
        }
    }

    /// 週が変わっても同じ位置に並ぶよう、金額順ではなく決まった順にする。肉が真上から始まる。
    private var slices: [Slice] {
        let main = FoodCategory.donutOrder.compactMap { category in
            amounts[category].map { Slice(id: category.rawValue, amount: $0, color: category.color) }
        }
        let rest = amounts.filter { !FoodCategory.donutOrder.contains($0.key) }.values.reduce(0, +)
        return (main + [Slice(id: "rest", amount: rest, color: FoodCategory.other.color)]).filter { $0.amount > 0 }
    }
}

extension FoodCategory {
    /// 隣り合う色が、色の見え方の違いによらず区別しやすい順。
    static let donutOrder: [FoodCategory] = [.meat, .fish, .vegetable, .snack, .staple, .dairy, .deli, .drink]

    /// 見分けられる色は8色が限度なので、残りの分類は灰色にまとめる。
    var color: Color {
        switch self {
        case .meat: Self.color(light: 0xEC4647, dark: 0xEB6263)
        case .fish: Self.color(light: 0x6A4CE2, dark: 0x9887EF)
        case .vegetable: Self.color(light: 0x008A17, dark: 0x0AAC23)
        case .snack: Self.color(light: 0xEE7FAC, dark: 0xE24D8B)
        case .staple: Self.color(light: 0xF2A600, dark: 0xD28E05)
        case .dairy: Self.color(light: 0x00B894, dark: 0x00A888)
        case .deli: Self.color(light: 0xF47230, dark: 0xE76624)
        case .drink: Self.color(light: 0x257DE0, dark: 0x338CED)
        case .soy, .seasoning, .daily, .other: Color(.systemGray2)
        }
    }

    private static func color(light: UInt32, dark: UInt32) -> Color {
        Color(UIColor { traits in
            let hex = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255,
                           blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
        })
    }
}
