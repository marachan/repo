import Foundation

/// データを1つの JSON ファイルに保存する。
struct DataFile {
    let url: URL

    static let standard = DataFile(url: FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("FamilyNote/data.json"))

    /// 読むだけで、壊れていても退避しない。
    func read() throws -> AppData { try Self.decode(Data(contentsOf: url)) }

    /// 読めないファイルは上書きせずに退避する。退避したら recovered が true になる。
    func load() throws -> (data: AppData, recovered: Bool) {
        guard FileManager.default.fileExists(atPath: url.path) else { return (AppData(), false) }
        let raw = try Data(contentsOf: url)
        do {
            return (try Self.decode(raw), false)
        } catch is DecodingError {
            let backup = url.deletingPathExtension().appendingPathExtension("broken-\(UUID().uuidString).json")
            try FileManager.default.moveItem(at: url, to: backup)
            return (AppData(), true)
        }
    }

    func save(_ data: AppData) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Self.encode(data).write(to: url, options: .atomic)
    }

    static func encode(_ data: AppData) throws -> Data {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(data)
    }

    static func decode(_ raw: Data) throws -> AppData {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(AppData.self, from: raw)
    }
}
