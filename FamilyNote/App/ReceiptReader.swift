import FoundationModels
import UIKit
import Vision

/// 写真からレシートを読み取る。すべて端末の中で処理し、通信はしない。
enum ReceiptReader {
    static func read(_ images: [UIImage], learned: [String: FoodCategory]) async throws -> Receipt {
        var rows: [String] = []
        for image in images { rows += try await recognize(image) }

        let parsed = ReceiptParser.parse(rows: rows)
        var items: [LineItem] = []
        for item in parsed.items {
            var category = FoodClassifier.classify(item.name, learned: learned)
            if category == nil { category = await FoodAI.classify(item.name) }
            items.append(LineItem(name: item.name, amount: item.amount, category: category ?? .other))
        }
        return Receipt(date: parsed.date ?? Date(), store: parsed.store,
                       total: parsed.total ?? items.reduce(0) { $0 + $1.amount }, items: items)
    }

    private static func recognize(_ image: UIImage) async throws -> [String] {
        guard let cgImage = image.cgImage else { return [] }
        let orientation = CGImagePropertyOrientation(image.imageOrientation)
        return try await Task.detached(priority: .userInitiated) {
            let request = VNRecognizeTextRequest()
            request.recognitionLevel = .accurate
            request.recognitionLanguages = ["ja-JP", "en-US"]
            try VNImageRequestHandler(cgImage: cgImage, orientation: orientation).perform([request])
            let fragments = (request.results ?? []).compactMap { observation -> TextFragment? in
                guard let text = observation.topCandidates(1).first?.string else { return nil }
                let box = observation.boundingBox
                // Vision は左下が原点なので、上からの位置に直す。
                return TextFragment(text: text, minX: box.minX, maxX: box.maxX, midY: 1 - box.midY, height: box.height)
            }
            return ReceiptParser.rows(from: fragments)
        }.value
    }
}

/// 辞書にない商品名を、iPhone 内蔵の Apple Intelligence に分類させる。使えない場合は nil。
enum FoodAI {
    @Generable
    enum Answer {
        case meat, fish, vegetableOrFruit, dairyOrEgg, riceBreadNoodle, tofuNattoFishcake
        case preparedOrFrozenMeal, seasoningOrOil, snack, drink, householdGoods, unknown

        var category: FoodCategory? {
            switch self {
            case .meat: .meat
            case .fish: .fish
            case .vegetableOrFruit: .vegetable
            case .dairyOrEgg: .dairy
            case .riceBreadNoodle: .staple
            case .tofuNattoFishcake: .soy
            case .preparedOrFrozenMeal: .deli
            case .seasoningOrOil: .seasoning
            case .snack: .snack
            case .drink: .drink
            case .householdGoods: .daily
            case .unknown: nil
            }
        }
    }

    static var isAvailable: Bool { SystemLanguageModel.default.isAvailable }

    static func classify(_ name: String) async -> FoodCategory? {
        guard isAvailable else { return nil }
        let session = LanguageModelSession(
            instructions: "日本のスーパーのレシートに印字された商品名を分類します。省略された名前もあります。判断できなければ unknown を選びます。")
        // 分類できなくても「その他」として手で直せるので、失敗は nil にする。
        return try? await session.respond(to: "商品名: \(name)", generating: Answer.self).content.category
    }
}

extension CGImagePropertyOrientation {
    init(_ orientation: UIImage.Orientation) {
        switch orientation {
        case .up: self = .up
        case .down: self = .down
        case .left: self = .left
        case .right: self = .right
        case .upMirrored: self = .upMirrored
        case .downMirrored: self = .downMirrored
        case .leftMirrored: self = .leftMirrored
        case .rightMirrored: self = .rightMirrored
        @unknown default: self = .up
        }
    }
}
