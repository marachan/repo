import SwiftUI

/// 画面に表示する状態。アプリとキーボードで共通。
@MainActor
final class ClipModel: ObservableObject {
    @Published private(set) var history: [ClipItem] = []
    @Published private(set) var snippets: [Snippet] = []
    @Published private(set) var historyLimit = 5
    @Published var message: String?

    let store: ClipStore

    init(store: ClipStore = ClipStore(directory: SharedContainer.current.directory)) {
        self.store = store
        reload()
    }

    func reload() { perform { _ in } }

    /// 保存処理を行い、最新の内容を読み直す。失敗したら画面に出す。
    func perform(_ action: (ClipStore) throws -> Void) {
        do {
            try action(store)
            // 変化がないときは画面を再描画しない。
            let (newHistory, newSnippets) = (try store.history(), try store.snippets())
            if newHistory != history { history = newHistory }
            if newSnippets != snippets { snippets = newSnippets }
            let limit = try store.settings().historyLimit
            if limit != historyLimit { historyLimit = limit }
        } catch {
            message = "保存データを扱えませんでした: \(error.localizedDescription)"
        }
    }

    func pin(_ item: ClipItem) {
        perform { message = try $0.addSnippet(text: item.text) ? "定型文に登録しました" : "登録済みです" }
    }
}
