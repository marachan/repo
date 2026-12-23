import SwiftUI

@main
struct FamilyNoteApp: App {
    @State private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            // 機能を増やすときは、ここに画面を足す。
            TabView {
                Tab("今週", systemImage: "yensign.circle") { WeekScreen() }
                Tab("推移", systemImage: "chart.bar") { TrendScreen() }
                Tab("買い物", systemImage: "cart") { ShoppingScreen() }
                Tab("設定", systemImage: "gearshape") { SettingsScreen() }
            }
            .environment(model)
            .alert("お知らせ", isPresented: Binding(
                get: { model.message != nil }, set: { if !$0 { model.message = nil } })
            ) {
                Button("OK") {}
            } message: {
                Text(model.message ?? "")
            }
        }
    }
}
