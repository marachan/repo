import Foundation
import Security

/// 家族用の LINE 公式アカウントから、友だち全員に送る。
enum LineClient {
    enum Failure: LocalizedError, Equatable {
        case noToken, invalidToken, limitReached, other(Int, String)

        var errorDescription: String? {
            switch self {
            case .noToken: "LINE の送信用の鍵が登録されていません。わが家ノートの「設定 → LINE に送る」で登録してください。"
            case .invalidToken: "LINE の送信用の鍵が正しくないか、無効になっています。"
            case .limitReached: "LINE の無料で送れる数を使い切ったか、短い時間に送りすぎています。"
            case .other(let status, let message): "LINE に送れませんでした(\(status))。\(message)"
            }
        }
    }

    /// 鍵が使えるか確かめ、アカウントの名前を返す。
    static func accountName(token: String) async throws -> String {
        struct Info: Decodable { var displayName: String }
        let data = try await perform(request("info", token: token))
        return try JSONDecoder().decode(Info.self, from: data).displayName
    }

    static func send(_ text: String) async throws {
        guard let token = try LineToken.load() else { throw Failure.noToken }
        _ = try await perform(broadcastRequest(text, token: token))
    }

    static func broadcastRequest(_ text: String, token: String) throws -> URLRequest {
        struct Body: Encodable {
            struct Message: Encodable {
                var type = "text"
                var text: String
            }
            var messages: [Message]
        }
        var request = request("message/broadcast", token: token)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(Body(messages: [.init(text: text)]))
        return request
    }

    static func failure(status: Int, body: Data) -> Failure? {
        struct Response: Decodable { var message: String }
        switch status {
        case 200..<300: return nil
        case 401: return .invalidToken
        case 429: return .limitReached
        default: return .other(status, (try? JSONDecoder().decode(Response.self, from: body).message) ?? "")
        }
    }

    private static func request(_ path: String, token: String) -> URLRequest {
        var request = URLRequest(url: URL(string: "https://api.line.me/v2/bot/" + path)!, timeoutInterval: 20)
        request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
        return request
    }

    private static func perform(_ request: URLRequest) async throws -> Data {
        // 鍵や返事を端末のキャッシュに残さない。
        let (data, response) = try await URLSession(configuration: .ephemeral).data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        if let failure = failure(status: status, body: data) { throw failure }
        return data
    }
}

/// 送信用の鍵はキーチェーンに置く。バックアップのファイルには含めない。
enum LineToken {
    private static let query: [CFString: Any] = [
        kSecClass: kSecClassGenericPassword, kSecAttrService: "line", kSecAttrAccount: "channelAccessToken",
    ]

    static func load() throws -> String? {
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query.merging([kSecReturnData: true]) { $1 } as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        try check(status)
        return (result as? Data).map { String(decoding: $0, as: UTF8.self) }
    }

    static func save(_ token: String) throws {
        try delete()
        let attributes: [CFString: Any] = [
            kSecValueData: Data(token.utf8),
            // 朝、画面がロックされたままでも送れるようにする。
            kSecAttrAccessible: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
        ]
        try check(SecItemAdd(query.merging(attributes) { $1 } as CFDictionary, nil))
    }

    static func delete() throws {
        let status = SecItemDelete(query as CFDictionary)
        if status != errSecItemNotFound { try check(status) }
    }

    private static func check(_ status: OSStatus) throws {
        if status != errSecSuccess { throw NSError(domain: NSOSStatusErrorDomain, code: Int(status)) }
    }
}
