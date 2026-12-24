import SwiftUI

struct ReceiptEditor: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State var receipt: Receipt

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    DatePicker("日付", selection: $receipt.date, displayedComponents: .date)
                    HStack {
                        TextField("店の名前", text: $receipt.store)
                        Menu("選ぶ") {
                            ForEach(stores, id: \.self) { store in Button(store) { receipt.store = store } }
                        }
                    }
                    AmountField(title: "支払った合計", amount: $receipt.total)
                } footer: {
                    if model.hasSameReceipt(as: receipt) {
                        Label("同じ日・店・金額のレシートがすでにあります。", systemImage: "exclamationmark.triangle")
                            .foregroundStyle(.orange)
                    }
                }

                Section {
                    ForEach($receipt.items) { $item in
                        VStack(alignment: .leading) {
                            HStack {
                                TextField("品名", text: $item.name)
                                AmountField(title: nil, amount: $item.amount).frame(width: 90)
                            }
                            Picker("分類", selection: $item.category) {
                                ForEach(FoodCategory.allCases) { Text($0.label).tag($0) }
                            }
                            .font(.footnote)
                        }
                    }
                    .onDelete { receipt.items.remove(atOffsets: $0) }
                    Button("品目を追加", systemImage: "plus") {
                        receipt.items.append(LineItem(name: "", amount: 0, category: .other))
                    }
                } header: {
                    Text("品目")
                } footer: {
                    Text(difference)
                }
            }
            .navigationTitle("レシート")
            .navigationBarTitleDisplayMode(.inline)
            .scrollDismissesKeyboard(.interactively)
            .interactiveDismissDisabled()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("キャンセル") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        receipt.items.removeAll { $0.name.isEmpty && $0.amount == 0 }
                        if model.save(receipt) { dismiss() }
                    }
                    .disabled(receipt.total <= 0)
                }
            }
        }
    }

    private var stores: [String] {
        let used = model.data.receipts.sorted { $0.date > $1.date }.map(\.store).filter { !$0.isEmpty }
        var seen = Set<String>()
        return Array((used + ["まいばすけっと", "肉のハナマサ", "業務スーパー"]).filter { seen.insert($0).inserted }.prefix(12))
    }

    private var difference: String {
        let sum = receipt.itemsSum
        let gap = receipt.total - sum
        let base = "品目の合計 \(sum.yen)"
        if receipt.items.isEmpty || gap == 0 { return base }
        if gap > 0, Double(receipt.total) <= Double(sum) * 1.1 + 2 {
            return base + "。差額の \(gap.yen) は消費税とみて、各分類に割り振ります。"
        }
        return base + "。支払った合計と \(abs(gap).yen) 違います。読み落としや読み違いがないか確認してください。"
    }
}

private struct AmountField: View {
    let title: String?
    @Binding var amount: Int

    var body: some View {
        HStack {
            if let title { Text(title) }
            // 0 のときは空欄にして、そのまま数字を打てるようにする。
            TextField("¥0", text: Binding(
                get: { amount == 0 ? "" : String(amount) },
                set: { amount = Int($0.filter(\.isNumber).prefix(7)) ?? 0 }))
                .keyboardType(.numberPad)
                .multilineTextAlignment(.trailing)
                .monospacedDigit()
        }
    }
}
