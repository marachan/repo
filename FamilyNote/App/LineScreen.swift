import SwiftUI

struct LineScreen: View {
    @Environment(AppModel.self) private var model
    @State private var token = ""
    @State private var isRegistered = false
    @State private var isWorking = false
    @State private var confirmsSend = false

    var body: some View {
        Form {
            Section {
                if isRegistered {
                    LabeledContent("送信用の鍵", value: "登録済み")
                    Button("鍵を消す", role: .destructive) { remove() }
                } else {
                    SecureField("チャネルアクセストークン(長期)", text: $token)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    Button("確かめて登録") { Task { await register() } }
                        .disabled(trimmedToken.isEmpty)
                }
            } header: {
                Text("LINE 公式アカウント")
            } footer: {
                Text("鍵はこの iPhone のキーチェーンにだけ保存し、バックアップのファイルには含めません。")
            }
            Section {
                Text(preview).font(.callout)
                Button("今すぐ送ってみる") { confirmsSend = true }.disabled(!isRegistered)
            } header: {
                Text("送る文")
            } footer: {
                Text("公式アカウントの友だち全員に届きます。家族以外を友だちにしないでください。")
            }
            Section("毎朝送るには") {
                Text("1. ショートカットアプリの「オートメーション → ＋ → 時刻」で、時刻と「毎日」「すぐに実行」を選ぶ")
                Text("2. 動作に、わが家ノートの「食費をLINEに送る」を選ぶ")
            }
        }
        .navigationTitle("LINE に送る")
        .navigationBarTitleDisplayMode(.inline)
        .disabled(isWorking)
        .overlay { if isWorking { ProgressView() } }
        .onAppear { isRegistered = (try? LineToken.load()) != nil }
        .confirmationDialog("公式アカウントの友だち全員に送りますか？", isPresented: $confirmsSend, titleVisibility: .visible) {
            Button("送る") { Task { await send() } }
        }
    }

    private var preview: String { MorningReport.text(data: model.data, now: Date()) }
    private var trimmedToken: String { token.filter { !$0.isWhitespace } }

    private func register() async {
        isWorking = true
        defer { isWorking = false }
        do {
            let name = try await LineClient.accountName(token: trimmedToken)
            try LineToken.save(trimmedToken)
            token = ""
            isRegistered = true
            model.message = "「\(name)」を登録しました。"
        } catch {
            model.message = "登録できませんでした。\n\(error.localizedDescription)"
        }
    }

    private func send() async {
        isWorking = true
        defer { isWorking = false }
        do {
            try await LineClient.send(preview)
            model.message = "送りました。届かない場合は、公式アカウントを友だちに追加しているか確認してください。"
        } catch {
            model.message = error.localizedDescription
        }
    }

    private func remove() {
        do {
            try LineToken.delete()
            isRegistered = false
        } catch {
            model.message = "鍵を消せませんでした。\n\(error.localizedDescription)"
        }
    }
}
