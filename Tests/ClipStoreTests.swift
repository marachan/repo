import XCTest
@testable import CopipeKeyboard

final class ClipStoreTests: XCTestCase {
    private var directory: URL!
    private var store: ClipStore!

    override func setUp() {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        store = ClipStore(directory: directory)
    }

    override func tearDown() { try? FileManager.default.removeItem(at: directory) }

    func testKeepsNewestFive() throws {
        for i in 1...7 { try store.addToHistory("\(i)") }
        XCTAssertEqual(try store.history().map(\.text), ["7", "6", "5", "4", "3"])
    }

    func testDuplicateMovesToFront() throws {
        for text in ["a", "b", "a"] { try store.addToHistory(text) }
        XCTAssertEqual(try store.history().map(\.text), ["a", "b"])
    }

    func testIgnoresBlankButKeepsWhitespaceInText() throws {
        try store.addToHistory(" \n")
        try store.addToHistory("  字下げ\n")
        XCTAssertEqual(try store.history().map(\.text), ["  字下げ\n"])
    }

    func testLoweringLimitTrimsHistory() throws {
        try store.setHistoryLimit(10)
        for i in 1...8 { try store.addToHistory("\(i)") }
        XCTAssertEqual(try store.history().count, 8)
        try store.setHistoryLimit(5)
        XCTAssertEqual(try store.history().map(\.text), ["8", "7", "6", "5", "4"])
    }

    func testSnippetsPersistEditAndReorder() throws {
        XCTAssertTrue(try store.addSnippet(text: "一"))
        XCTAssertFalse(try store.addSnippet(text: "一"))
        XCTAssertTrue(try store.addSnippet(text: "二"))
        var items = try ClipStore(directory: directory).snippets()
        items[0].title = "名前"
        try store.upsert(items[0])
        try store.reorderSnippets([items[1].id, items[0].id])
        XCTAssertEqual(try store.snippets(), [items[1], items[0]])
        try store.removeSnippet(items[1].id)
        XCTAssertEqual(try store.snippets(), [items[0]])
    }

    func testChangeCountRoundTrip() throws {
        XCTAssertNil(try store.lastChangeCount())
        try store.setLastChangeCount(42)
        XCTAssertEqual(try store.lastChangeCount(), 42)
    }

    func testBrokenFileIsBackedUp() throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try Data("{".utf8).write(to: directory.appendingPathComponent("snippets.json"))
        XCTAssertEqual(try store.snippets(), [])
        let names = try FileManager.default.contentsOfDirectory(atPath: directory.path)
        XCTAssertTrue(names.contains { $0.hasPrefix("snippets-broken-") })
    }

    func testFindsRewrittenGroupInProfile() {
        let id = SharedContainer.baseGroupID + ".TEAM123456"
        let xml = """
        <?xml version="1.0" encoding="UTF-8"?><plist version="1.0"><dict><key>Entitlements</key><dict>\
        <key>com.apple.security.application-groups</key><array><string>\(id)</string></array></dict></dict></plist>
        """
        let data = Data([0x30, 0x82, 0xFF]) + Data(xml.utf8) + Data([0x00, 0xFE])
        let groups = SharedContainer.groups(inProvisioningProfile: data)
        XCTAssertEqual(groups, [id])
        XCTAssertEqual(SharedContainer.candidates(from: ["group.other"] + groups), [id, SharedContainer.baseGroupID])
        XCTAssertEqual(SharedContainer.groups(inProvisioningProfile: Data([1, 2])), [])
    }
}
