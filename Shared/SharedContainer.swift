import Foundation

/// アプリ本体とキーボードが共有する保存場所。
/// AltStore などは再署名時に App Group ID の末尾へチーム ID を付けるため、実行時に実際の ID を探す。
struct SharedContainer {
    static let baseGroupID = "group.com.copipekeyboard.shared"

    let directory: URL
    /// false の場合、アプリとキーボードは別々の場所に保存している。
    let isShared: Bool

    static let current = SharedContainer.resolve()

    private static func resolve() -> SharedContainer {
        let altStoreGroups = Bundle.main.object(forInfoDictionaryKey: "ALTAppGroups") as? [String] ?? []
        let profileGroups = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision")
            .flatMap { try? Data(contentsOf: $0) }
            .map(groups(inProvisioningProfile:)) ?? []

        for id in candidates(from: altStoreGroups + profileGroups) {
            if let url = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: id) {
                return SharedContainer(directory: url.appendingPathComponent("CopipeKeyboard"), isShared: true)
            }
        }
        let local = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return SharedContainer(directory: local.appendingPathComponent("CopipeKeyboard"), isShared: false)
    }

    /// 署名ツールが書き込んだ ID を優先し、最後に元の ID を試す。
    static func candidates(from signedGroups: [String]) -> [String] {
        signedGroups.filter { $0.contains(baseGroupID) } + [baseGroupID]
    }

    /// プロファイルは署名付きバイナリの中に XML の plist が埋まった形式。
    static func groups(inProvisioningProfile data: Data) -> [String] {
        guard let start = data.range(of: Data("<?xml".utf8)),
              let end = data.range(of: Data("</plist>".utf8), in: start.lowerBound..<data.endIndex),
              let plist = try? PropertyListSerialization.propertyList(
                from: data.subdata(in: start.lowerBound..<end.upperBound), format: nil) as? [String: Any],
              let entitlements = plist["Entitlements"] as? [String: Any]
        else { return [] }
        return entitlements["com.apple.security.application-groups"] as? [String] ?? []
    }
}
