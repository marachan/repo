import AppIntents

/// ショートカットの「オートメーション」から毎朝動かす。アプリは開かない。
struct SendReportIntent: AppIntent {
    static let title: LocalizedStringResource = "食費をLINEに送る"
    static let description = IntentDescription("今週の食費を、家族用のLINE公式アカウントから友だち全員に送ります。")

    func perform() async throws -> some IntentResult & ProvidesDialog {
        // 読めないときに「記録がありません」と送らないよう、失敗はそのまま伝える。
        let data = try DataFile.standard.read()
        try await LineClient.send(MorningReport.text(data: data, now: Date()))
        return .result(dialog: "食費をLINEに送りました。")
    }
}

struct FamilyNoteShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: SendReportIntent(), phrases: ["\(.applicationName)で食費をLINEに送る"],
                    shortTitle: "食費をLINEに送る", systemImageName: "paperplane")
    }
}
