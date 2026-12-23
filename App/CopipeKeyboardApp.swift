import SwiftUI

@main
struct CopipeKeyboardApp: App {
    var body: some Scene {
        WindowGroup {
            #if DEBUG
            // CI で画面を撮影するための見本。
            if let tab = UserDefaults.standard.string(forKey: "keyboardPreview") {
                KeyboardSample(tab: tab == "snippets" ? .snippets : .history)
            } else {
                RootView()
            }
            #else
            RootView()
            #endif
        }
    }
}

#if DEBUG
private struct KeyboardSample: View {
    let tab: KeyboardView.Tab
    @StateObject private var model: ClipModel = {
        let store = ClipStore(directory: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
        for text in ["六番目に古い文章(消えるはず)", "03-0000-0000", "https://example.com/articles/2026/12/keyboard",
                     "短い", "お世話になっております。\n先日ご相談した件について、資料をお送りしますのでご確認のほどよろしくお願いいたします。",
                     "明日の15時に駅前で待ち合わせ"] {
            try? store.addToHistory(text)
        }
        try? store.upsert(Snippet(title: "住所", text: "東京都千代田区○○1-2-3"))
        try? store.upsert(Snippet(title: "", text: "よろしくお願いいたします。"))
        return ClipModel(store: store)
    }()

    var body: some View {
        VStack {
            Spacer()
            KeyboardView(model: model, hasFullAccess: true,
                         actions: KeyboardActions(configureGlobe: { _ in }), tab: tab)
        }
        .background(Color(.systemGray5))
    }
}
#endif
