import Foundation

struct ClipItem: Codable, Identifiable, Equatable {
    var id = UUID()
    var text: String
}

struct Snippet: Codable, Identifiable, Equatable {
    var id = UUID()
    var title: String
    var text: String

    var displayTitle: String { title.isEmpty ? text : title }
}

struct ClipSettings: Codable, Equatable {
    var historyLimit = 5
}

/// 履歴・定型文・設定を JSON ファイルで保存する。
/// アプリとキーボードの両方が書くので、変更のたびに読み直してから書き込む。
final class ClipStore {
    static let maxTextLength = 100_000

    private let directory: URL

    init(directory: URL) {
        self.directory = directory
    }

    // MARK: 履歴

    func history() throws -> [ClipItem] { try load("history", default: []) }

    /// 先頭に追加する。同じ文章があれば先頭へ移動し、上限を超えた古いものは消す。
    func addToHistory(_ text: String) throws {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        var items = try history()
        items.removeAll { $0.text == text }
        items.insert(ClipItem(text: text), at: 0)
        try save(Array(items.prefix(try settings().historyLimit)), "history")
    }

    func removeFromHistory(_ id: UUID) throws {
        try save(try history().filter { $0.id != id }, "history")
    }

    func clearHistory() throws { try save([ClipItem](), "history") }

    // MARK: 定型文

    func snippets() throws -> [Snippet] { try load("snippets", default: []) }

    /// 同じ ID があれば上書き、なければ末尾に追加する。
    func upsert(_ snippet: Snippet) throws {
        var items = try snippets()
        if let index = items.firstIndex(where: { $0.id == snippet.id }) {
            items[index] = snippet
        } else {
            items.append(snippet)
        }
        try save(items, "snippets")
    }

    /// 履歴から定型文へ登録する。同じ文章が登録済みなら false。
    func addSnippet(text: String) throws -> Bool {
        guard try !snippets().contains(where: { $0.text == text }) else { return false }
        try upsert(Snippet(title: "", text: text))
        return true
    }

    func removeSnippet(_ id: UUID) throws {
        try save(try snippets().filter { $0.id != id }, "snippets")
    }

    func reorderSnippets(_ ids: [UUID]) throws {
        let items = try snippets()
        let listed = ids.compactMap { id in items.first { $0.id == id } }
        try save(listed + items.filter { !ids.contains($0.id) }, "snippets")
    }

    // MARK: 設定

    func settings() throws -> ClipSettings { try load("settings", default: ClipSettings()) }

    func setHistoryLimit(_ limit: Int) throws {
        try save(ClipSettings(historyLimit: limit), "settings")
        try save(Array(try history().prefix(limit)), "history")
    }

    // MARK: 取り込み済みクリップボードの番号

    func lastChangeCount() throws -> Int? { try load("changeCount", default: nil) }
    func setLastChangeCount(_ count: Int) throws { try save(count, "changeCount") }

    // MARK: ファイル

    private func url(_ name: String) -> URL { directory.appendingPathComponent(name + ".json") }

    private func load<T: Decodable>(_ name: String, default value: T) throws -> T {
        let url = url(name)
        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch CocoaError.fileReadNoSuchFile {
            return value
        }
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch is DecodingError {
            // 壊れたファイルは上書きせず退避し、アプリは使える状態に戻す。
            let backup = directory.appendingPathComponent("\(name)-broken-\(UUID().uuidString).json")
            try FileManager.default.moveItem(at: url, to: backup)
            return value
        }
    }

    private func save<T: Encodable>(_ value: T, _ name: String) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try JSONEncoder().encode(value).write(
            to: url(name), options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }
}
