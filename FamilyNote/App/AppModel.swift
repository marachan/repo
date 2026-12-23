import Foundation
import Observation

@MainActor @Observable
final class AppModel {
    private(set) var data = AppData()
    var message: String?

    /// 読み込みに失敗したときは、元のファイルを守るため保存を止める。
    private var canSave = true
    private let file: DataFile

    var budget: Budget { Budget(settings: data.settings) }

    init(file: DataFile = DataFile(url: .applicationSupportDirectory.appending(path: "FamilyNote/data.json"))) {
        self.file = file
        do {
            let loaded = try file.load()
            data = loaded.data
            if loaded.recovered { message = "保存データが壊れていたため、別名で残して新しく始めました。" }
        } catch {
            canSave = false
            message = "保存データを開けませんでした。アプリを開き直してください。\n\(error.localizedDescription)"
        }
    }

    /// 保存できたときだけ画面に反映する。
    @discardableResult
    func update(_ change: (inout AppData) -> Void) -> Bool {
        guard canSave else {
            message = "保存データを開けていないため、変更できません。アプリを開き直してください。"
            return false
        }
        var new = data
        change(&new)
        do {
            try file.save(new)
            data = new
            return true
        } catch {
            message = "保存できませんでした。\n\(error.localizedDescription)"
            return false
        }
    }

    func save(_ receipt: Receipt) -> Bool {
        update { data in
            for item in receipt.items where !item.name.isEmpty {
                // 自動の分類と違うものだけを覚える。
                if FoodClassifier.classify(item.name, learned: data.learned) != item.category, item.category != .other {
                    data.learned[FoodClassifier.key(for: item.name)] = item.category
                }
            }
            if let index = data.receipts.firstIndex(where: { $0.id == receipt.id }) {
                data.receipts[index] = receipt
            } else {
                data.receipts.append(receipt)
            }
        }
    }

    func hasSameReceipt(as receipt: Receipt) -> Bool {
        data.receipts.contains {
            $0.id != receipt.id && $0.total == receipt.total && $0.store == receipt.store
                && Calendar.current.isDate($0.date, inSameDayAs: receipt.date)
        }
    }
}

extension Int {
    var yen: String { "¥" + formatted(.number.locale(Locale(identifier: "ja_JP"))) }
}
