import SwiftUI
import XCTest
@testable import FamilyNote

@MainActor
final class ScreenTests: XCTestCase {
    /// レシート風の画像を作り、文字認識から分類までを通しで確かめる。
    func testReadsRenderedReceipt() async throws {
        let left = ["まいばすけっと", "2026年12月20日(日) 18:05", "おいしい牛乳", "国産豚こま切", "きぬ豆腐", "小計", "外税8%", "合計"]
        let right = ["", "", "¥258", "¥498", "¥98", "¥854", "¥68", "¥922"]
        // まっすぐな紙と、少し傾いた紙。
        for degrees in [0.0, -2.0] {
            let image = UIGraphicsImageRenderer(size: CGSize(width: 900, height: 1000)).image { context in
                UIColor.white.setFill()
                context.fill(CGRect(x: 0, y: 0, width: 900, height: 1000))
                context.cgContext.translateBy(x: 450, y: 500)
                context.cgContext.rotate(by: degrees * .pi / 180)
                context.cgContext.translateBy(x: -450, y: -500)
                let font: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 44)]
                for (index, text) in left.enumerated() {
                    let y = 60 + CGFloat(index) * 110
                    (text as NSString).draw(at: CGPoint(x: 60, y: y), withAttributes: font)
                    (right[index] as NSString).draw(at: CGPoint(x: 700, y: y), withAttributes: font)
                }
            }
            let receipt = try await ReceiptReader.read([image], learned: [:])
            print("OCR結果:", receipt.store, receipt.total, receipt.items.map { "\($0.name)=\($0.amount)/\($0.category)" })
            XCTAssertEqual(receipt.total, 922)
            XCTAssertEqual(receipt.items.map(\.amount), [258, 498, 98])
            XCTAssertEqual(receipt.items.map(\.category), [.dairy, .meat, .soy])
        }
    }

    /// 見本のデータで各画面を描画する。SHOTS_DIR があれば画像を残す。
    func testRendersScreens() async throws {
        let model = AppModel(file: DataFile(url: .temporaryDirectory.appending(path: "\(UUID().uuidString)/data.json")))
        let budget = model.budget
        let monday = budget.weekStart(containing: Date())
        for week in 0..<8 {
            let date = budget.week(-week, from: monday).addingTimeInterval(3600)
            let extra = [0, 900, 3800, 200, 2600, 1200, 5200, 0][week]
            let items = [
                LineItem(name: "豚こま", amount: 3200 + extra, category: .meat), LineItem(name: "塩鮭", amount: 1400, category: .fish),
                LineItem(name: "キャベツ", amount: 1800, category: .vegetable), LineItem(name: "牛乳", amount: 1100, category: .dairy),
                LineItem(name: "米5kg", amount: 2600, category: .staple), LineItem(name: "洗剤", amount: 398, category: .daily),
            ]
            let sum = items.reduce(0) { $0 + $1.amount }
            XCTAssertTrue(model.save(Receipt(date: date, store: "肉のハナマサ", total: sum * 108 / 100, items: items)))
            XCTAssertTrue(model.save(Receipt(date: date, store: "まいばすけっと", total: 1480, items: [])))
        }
        model.update { $0.shopping = [ShoppingItem(name: "卵"), ShoppingItem(name: "食パン", isDone: true)] }

        try await snapshot(WeekScreen().environment(model), "week")
        let amounts: [FoodCategory: Int] = [.meat: 6200, .vegetable: 1900, .fish: 900, .staple: 1600, .dairy: 1200,
                                            .snack: 800, .drink: 700, .deli: 500, .soy: 300, .other: 200]
        try await snapshot(List { CategoryDonut(title: "食費", amounts: amounts) }, "donut")
        try await snapshot(List { CategoryDonut(title: "食費", amounts: amounts) }.environment(\.colorScheme, .dark), "donutdark")
        try await snapshot(TrendScreen().environment(model), "trend")
        try await snapshot(ShoppingScreen().environment(model), "shopping")
        try await snapshot(SettingsScreen().environment(model), "settings")
        try await snapshot(NavigationStack { LineScreen() }.environment(model), "line")
        try await snapshot(ReceiptEditor(receipt: model.data.receipts[0]).environment(model), "editor")
    }

    func testLineRequestAndErrors() throws {
        let request = try LineClient.broadcastRequest("1行目\n\"2行目\"", token: "abc")
        XCTAssertEqual(request.url?.absoluteString, "https://api.line.me/v2/bot/message/broadcast")
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer abc")
        let body = try JSONSerialization.jsonObject(with: XCTUnwrap(request.httpBody)) as? NSDictionary
        XCTAssertEqual(body, ["messages": [["type": "text", "text": "1行目\n\"2行目\""]]])

        XCTAssertNil(LineClient.failure(status: 200, body: Data()))
        XCTAssertEqual(LineClient.failure(status: 401, body: Data()), .invalidToken)
        XCTAssertEqual(LineClient.failure(status: 429, body: Data()), .limitReached)
        XCTAssertEqual(LineClient.failure(status: 400, body: Data(#"{"message":"bad"}"#.utf8)), .other(400, "bad"))
    }

    private func snapshot(_ view: some View, _ name: String) async throws {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let window = UIWindow(windowScene: scene)
        window.rootViewController = UIHostingController(rootView: view)
        window.makeKeyAndVisible()
        defer { window.isHidden = true }
        try await Task.sleep(for: .seconds(2))
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let image = UIGraphicsImageRenderer(bounds: window.bounds, format: format).image { _ in
            window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
        }
        if let directory = ProcessInfo.processInfo.environment["SHOTS_DIR"] {
            try image.jpegData(compressionQuality: 0.6)?.write(to: URL(filePath: directory).appending(path: "\(name).jpg"))
        }
    }
}
