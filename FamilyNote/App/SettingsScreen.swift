import SwiftUI
import UniformTypeIdentifiers

struct SettingsScreen: View {
    @Environment(AppModel.self) private var model
    @State private var backup: BackupDocument?
    @State private var showsImporter = false
    @State private var restoring: AppData?

    var body: some View {
        NavigationStack {
            Form {
                Section("予算") {
                    Stepper("1週間 \(model.data.settings.weeklyBudget.yen)",
                            value: setting(\.weeklyBudget), in: 1_000...200_000, step: 500)
                    Stepper("家族 \(model.data.settings.familySize)人", value: setting(\.familySize), in: 1...12)
                    Picker("週の始まり", selection: setting(\.weekStart)) {
                        ForEach(1...7, id: \.self) { Text(Calendar.western.weekdaySymbols[$0 - 1]).tag($0) }
                    }
                    Toggle("日用品も予算に含める", isOn: setting(\.includesDaily))
                }
                Section {
                    NavigationLink("LINE に送る") { LineScreen() }
                } footer: {
                    Text("毎朝、今週の食費を家族の LINE に送れます。")
                }
                Section {
                    Button("バックアップを書き出す") { exportBackup() }
                    Button("バックアップから戻す") { showsImporter = true }
                } header: {
                    Text("データ")
                } footer: {
                    Text("記録はこの iPhone の中だけにあります。アプリを消すと記録も消えるので、ときどき書き出してください。レシートの写真は保存しません。")
                }
                Section("状態") {
                    LabeledContent("AI による分類", value: FoodAI.isAvailable ? "使えます" : "使えません(辞書だけで分類)")
                    LabeledContent("バージョン",
                                   value: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "-")
                }
            }
            .navigationTitle("設定")
            .fileExporter(isPresented: Binding(get: { backup != nil }, set: { if !$0 { backup = nil } }),
                          document: backup, contentType: .json, defaultFilename: "わが家ノート") { result in
                if case .failure(let error) = result {
                    model.message = "書き出せませんでした。\n\(error.localizedDescription)"
                }
            }
            .fileImporter(isPresented: $showsImporter, allowedContentTypes: [.json]) { result in
                readBackup(result)
            }
            .confirmationDialog(
                "今の記録を、バックアップの内容(レシート\(restoring?.receipts.count ?? 0)枚)で置き換えますか？",
                isPresented: Binding(get: { restoring != nil }, set: { if !$0 { restoring = nil } }),
                titleVisibility: .visible, presenting: restoring
            ) { data in
                Button("置き換える", role: .destructive) { model.update { $0 = data } }
            }
        }
    }

    private func setting<T>(_ keyPath: WritableKeyPath<BudgetSettings, T>) -> Binding<T> {
        Binding(get: { model.data.settings[keyPath: keyPath] },
                set: { value in model.update { $0.settings[keyPath: keyPath] = value } })
    }

    private func exportBackup() {
        do {
            backup = BackupDocument(content: try DataFile.encode(model.data))
        } catch {
            model.message = "書き出せませんでした。\n\(error.localizedDescription)"
        }
    }

    private func readBackup(_ result: Result<URL, Error>) {
        do {
            let url = try result.get()
            let isScoped = url.startAccessingSecurityScopedResource()
            defer { if isScoped { url.stopAccessingSecurityScopedResource() } }
            restoring = try DataFile.decode(Data(contentsOf: url))
        } catch {
            model.message = "このファイルは読み込めませんでした。わが家ノートで書き出したファイルを選んでください。"
        }
    }
}

struct BackupDocument: FileDocument {
    static let readableContentTypes = [UTType.json]
    var content: Data

    init(content: Data) { self.content = content }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else { throw CocoaError(.fileReadCorruptFile) }
        content = data
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: content)
    }
}
