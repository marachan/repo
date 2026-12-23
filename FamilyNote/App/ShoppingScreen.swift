import SwiftUI

struct ShoppingScreen: View {
    @Environment(AppModel.self) private var model
    @State private var newName = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        let suggestions = model.budget.suggestions(
            receipts: model.data.receipts, shopping: model.data.shopping, now: Date())

        NavigationStack {
            List {
                Section {
                    HStack {
                        TextField("買うものを追加", text: $newName)
                            .focused($isFocused)
                            .onSubmit { add() }
                        Button("追加", action: add).disabled(trimmedName.isEmpty)
                    }
                    ForEach(model.data.shopping) { item in
                        Button { toggle(item) } label: {
                            Label {
                                Text(item.name)
                                    .strikethrough(item.isDone)
                                    .foregroundStyle(item.isDone ? .secondary : .primary)
                            } icon: {
                                Image(systemName: item.isDone ? "checkmark.circle.fill" : "circle")
                            }
                        }
                    }
                    .onDelete { offsets in model.update { $0.shopping.remove(atOffsets: offsets) } }
                }
                if !suggestions.isEmpty {
                    Section("よく買うもの(前回の値段)") {
                        ForEach(suggestions.prefix(15)) { item in
                            Button {
                                model.update { $0.shopping.append(ShoppingItem(name: item.name)) }
                            } label: {
                                HStack {
                                    Label(item.name, systemImage: "plus").foregroundStyle(.primary)
                                    Spacer()
                                    Text(item.amount.yen).foregroundStyle(.secondary).monospacedDigit()
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("買い物リスト")
            .toolbar {
                Button("済みを消す") { model.update { $0.shopping.removeAll(where: \.isDone) } }
                    .disabled(!model.data.shopping.contains(where: \.isDone))
            }
        }
    }

    private var trimmedName: String { newName.trimmingCharacters(in: .whitespaces) }

    private func add() {
        let name = trimmedName
        guard !name.isEmpty else { return }
        if model.update({ $0.shopping.append(ShoppingItem(name: name)) }) { newName = "" }
        // 続けて入力できるようにする。
        isFocused = true
    }

    private func toggle(_ item: ShoppingItem) {
        model.update { data in
            guard let index = data.shopping.firstIndex(where: { $0.id == item.id }) else { return }
            data.shopping[index].isDone.toggle()
        }
    }
}
