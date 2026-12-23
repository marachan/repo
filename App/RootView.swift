import SwiftUI

struct RootView: View {
    @StateObject private var model = ClipModel()
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        TabView {
            SnippetsScreen(model: model).tabItem { Label("定型文", systemImage: "pin") }
            HistoryScreen(model: model).tabItem { Label("履歴", systemImage: "clock") }
            SetupScreen(model: model).tabItem { Label("設定", systemImage: "gearshape") }
        }
        .onChange(of: scenePhase) { phase in
            if phase == .active { model.reload() }
        }
        .alert("お知らせ", isPresented: Binding(
            get: { model.message != nil }, set: { if !$0 { model.message = nil } })
        ) {
            Button("OK") {}
        } message: {
            Text(model.message ?? "")
        }
    }
}

private struct SnippetsScreen: View {
    @ObservedObject var model: ClipModel
    @State private var editing: Snippet?

    var body: some View {
        NavigationStack {
            List {
                if !SharedContainer.current.isShared {
                    Text("アプリとキーボードの共有が使えない状態です。ここで登録した定型文はキーボードに出ません。キーボードの履歴にあるピンから登録してください。")
                        .font(.footnote).foregroundColor(.orange)
                }
                if model.snippets.isEmpty {
                    Text("右上の＋から、よく使う文章を登録できます。").foregroundColor(.secondary)
                }
                ForEach(model.snippets) { snippet in
                    Button { editing = snippet } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(snippet.displayTitle).lineLimit(1).foregroundColor(.primary)
                            if !snippet.title.isEmpty {
                                Text(snippet.text).lineLimit(2).font(.footnote).foregroundColor(.secondary)
                            }
                        }
                    }
                }
                .onDelete { offsets in
                    let ids = offsets.map { model.snippets[$0].id }
                    model.perform { store in try ids.forEach(store.removeSnippet) }
                }
                .onMove { source, destination in
                    var ids = model.snippets.map(\.id)
                    ids.move(fromOffsets: source, toOffset: destination)
                    model.perform { try $0.reorderSnippets(ids) }
                }
            }
            .navigationTitle("定型文")
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) { EditButton() }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button { editing = Snippet(title: "", text: "") } label: { Image(systemName: "plus") }
                        .accessibilityLabel("定型文を追加")
                }
            }
            .sheet(item: $editing) { snippet in
                SnippetEditor(snippet: snippet) { edited in model.perform { try $0.upsert(edited) } }
            }
        }
    }
}

private struct SnippetEditor: View {
    @State var snippet: Snippet
    let onSave: (Snippet) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("名前(なくても可)") { TextField("例: 住所", text: $snippet.title) }
                Section("貼り付ける文章") { TextEditor(text: $snippet.text).frame(minHeight: 200) }
            }
            .navigationTitle("定型文")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("キャンセル") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") { onSave(snippet); dismiss() }.disabled(snippet.text.isEmpty)
                }
            }
        }
    }
}

private struct HistoryScreen: View {
    @ObservedObject var model: ClipModel
    @State private var confirmsClear = false

    var body: some View {
        NavigationStack {
            List {
                if model.history.isEmpty {
                    Text("文章をコピーしてキーボードを開くと、履歴に残ります。").foregroundColor(.secondary)
                }
                ForEach(model.history) { item in
                    HStack {
                        Text(String(item.text.prefix(300))).lineLimit(3)
                        Spacer()
                        Button { model.pin(item) } label: { Image(systemName: "pin") }
                            .buttonStyle(.borderless)
                            .accessibilityLabel("定型文に登録")
                    }
                }
                .onDelete { offsets in
                    let ids = offsets.map { model.history[$0].id }
                    model.perform { store in try ids.forEach(store.removeFromHistory) }
                }
            }
            .navigationTitle("履歴")
            .toolbar {
                Button("すべて削除") { confirmsClear = true }.disabled(model.history.isEmpty)
            }
            .confirmationDialog("履歴をすべて削除しますか？", isPresented: $confirmsClear, titleVisibility: .visible) {
                Button("すべて削除", role: .destructive) { model.perform { try $0.clearHistory() } }
            }
        }
    }
}

private struct SetupScreen: View {
    @ObservedObject var model: ClipModel
    @State private var trial = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("はじめに") {
                    Text("1. 設定アプリの「一般 → キーボード → キーボード → 新しいキーボードを追加」で「コピペ」を選ぶ")
                    Text("2. 追加した「コピペ」を開き「フルアクセスを許可」をオンにする")
                    Text("3. 「ペーストを許可」と何度も聞かれる場合は、設定アプリのこのアプリの項目で「ほかのAppからペースト」を「許可」にする")
                }
                Section("試し打ち") {
                    TextField("ここをタップして地球儀キーで切り替え", text: $trial, axis: .vertical)
                }
                Section {
                    Picker("履歴の件数", selection: Binding(
                        get: { model.historyLimit },
                        set: { limit in model.perform { try $0.setHistoryLimit(limit) } })
                    ) {
                        ForEach([5, 10, 20], id: \.self) { Text("\($0)件").tag($0) }
                    }
                } footer: {
                    Text("件数を減らすと、古い履歴は消えます。")
                }
                Section("状態") {
                    LabeledContent("キーボードとの共有", value: SharedContainer.current.isShared ? "使えます" : "使えません")
                    LabeledContent("バージョン", value: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "-")
                }
                Section {
                    Text("履歴と定型文はこの iPhone の中だけに保存されます。このアプリは通信をしません。")
                        .font(.footnote).foregroundColor(.secondary)
                }
            }
            .navigationTitle("設定")
        }
    }
}
