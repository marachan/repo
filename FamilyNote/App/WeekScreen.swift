import PhotosUI
import SwiftUI
import VisionKit

struct WeekScreen: View {
    @Environment(AppModel.self) private var model
    @State private var offset = 0
    @State private var draft: Receipt?
    @State private var showsScanner = false
    @State private var showsPhotos = false
    @State private var scanned: [UIImage] = []
    @State private var photo: PhotosPickerItem?
    @State private var isReading = false

    var body: some View {
        let budget = model.budget
        let start = budget.week(offset, from: budget.weekStart(containing: Date()))
        let week = budget.summary(weekStarting: start, receipts: model.data.receipts)

        NavigationStack {
            List {
                Section { weekPicker(start: start, budget: budget) }
                Section { overview(week: week, budget: budget) }
                if !week.byCategory.isEmpty {
                    Section("何に使ったか") { AmountBars(rows: week.byCategory.map { ($0.key.label, $0.value) }) }
                    Section("どこで使ったか") { AmountBars(rows: week.byStore.map { ($0.key, $0.value) }) }
                }
                Section("レシート") {
                    if week.receipts.isEmpty {
                        Text("この週の記録はまだありません。").foregroundStyle(.secondary)
                    }
                    ForEach(week.receipts) { receipt in
                        Button { draft = receipt } label: { ReceiptRow(receipt: receipt) }
                    }
                    .onDelete { offsets in
                        let ids = offsets.map { week.receipts[$0].id }
                        model.update { $0.receipts.removeAll { ids.contains($0.id) } }
                    }
                }
            }
            .navigationTitle("食費")
            .safeAreaInset(edge: .bottom) { addBar }
            .overlay { if isReading { readingOverlay } }
            .sheet(item: $draft) { ReceiptEditor(receipt: $0) }
            // カメラが閉じきってから読み取りを始める。
            .fullScreenCover(isPresented: $showsScanner, onDismiss: { read(scanned) }) {
                ReceiptScanner { images in
                    scanned = images
                    showsScanner = false
                } onError: { error in
                    scanned = []
                    showsScanner = false
                    model.message = "撮影できませんでした。\n\(error.localizedDescription)"
                }
                .ignoresSafeArea()
            }
            .photosPicker(isPresented: $showsPhotos, selection: $photo, matching: .images)
            .onChange(of: photo) { _, item in
                guard let item else { return }
                photo = nil
                Task { await load(item) }
            }
        }
    }

    private func weekPicker(start: Date, budget: Budget) -> some View {
        let last = budget.week(1, from: start).addingTimeInterval(-1)
        return HStack {
            Button { offset -= 1 } label: { Image(systemName: "chevron.left") }
                .accessibilityLabel("前の週")
            Spacer()
            VStack {
                Text(offset == 0 ? "今週" : "\(-offset)週前").font(.headline)
                Text("\(start.formatted(.dateTime.month().day())) 〜 \(last.formatted(.dateTime.month().day()))")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            Spacer()
            Button { offset += 1 } label: { Image(systemName: "chevron.right") }
                .accessibilityLabel("次の週")
                .disabled(offset >= 0)
        }
        .buttonStyle(.borderless)
    }

    @ViewBuilder
    private func overview(week: WeekSummary, budget: Budget) -> some View {
        let limit = budget.settings.weeklyBudget
        let left = limit - week.spent
        let days = budget.daysLeft(weekStarting: week.start, now: Date())

        VStack(alignment: .leading, spacing: 8) {
            Text(left >= 0 ? "残り" : "予算オーバー").font(.subheadline).foregroundStyle(.secondary)
            HStack(spacing: 6) {
                if left < 0 { Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.red) }
                Text(abs(left).yen).font(.system(size: 40, weight: .bold)).monospacedDigit()
            }
            ProgressView(value: Double(min(week.spent, limit)), total: Double(max(limit, 1)))
                .tint(left >= 0 ? .accentColor : .red)
            Text("使った額 \(week.spent.yen) / 予算 \(limit.yen)").font(.footnote).foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)

        if days > 0, left > 0 {
            LabeledContent("1日あたり使える額(あと\(days)日)", value: (left / days).yen)
        }
        if days == 0, week.spent > 0 {
            LabeledContent("1人1日あたり", value: (week.spent / max(budget.settings.familySize, 1) / 7).yen)
        }
        if week.excludedDaily > 0 {
            LabeledContent("予算外の日用品", value: week.excludedDaily.yen)
        }
    }

    private var addBar: some View {
        HStack {
            Button {
                if VNDocumentCameraViewController.isSupported {
                    scanned = []
                    showsScanner = true
                } else {
                    model.message = "この端末ではカメラを使えません。写真から選んでください。"
                }
            } label: {
                Label("レシートを撮る", systemImage: "camera").frame(maxWidth: .infinity).padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)

            Menu {
                Button("写真から選ぶ", systemImage: "photo") { showsPhotos = true }
                Button("手で入力する", systemImage: "square.and.pencil") {
                    draft = Receipt(date: Date(), store: "", total: 0, items: [])
                }
            } label: {
                Image(systemName: "ellipsis").padding(.vertical, 6).padding(.horizontal, 4)
            }
            .buttonStyle(.bordered)
            .accessibilityLabel("ほかの方法で追加")
        }
        .disabled(isReading)
        .padding()
        .background(.bar)
    }

    private var readingOverlay: some View {
        ProgressView("レシートを読み取っています")
            .padding(24)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
    }

    private func load(_ item: PhotosPickerItem) async {
        do {
            guard let data = try await item.loadTransferable(type: Data.self), let image = UIImage(data: data) else {
                model.message = "写真を開けませんでした。"
                return
            }
            read([image])
        } catch {
            model.message = "写真を開けませんでした。\n\(error.localizedDescription)"
        }
    }

    private func read(_ images: [UIImage]) {
        scanned = []
        guard !images.isEmpty, !isReading else { return }
        isReading = true
        Task {
            defer { isReading = false }
            do {
                let receipt = try await ReceiptReader.read(images, learned: model.data.learned)
                draft = receipt
                if receipt.items.isEmpty && receipt.total == 0 {
                    draft = nil
                    model.message = "金額を読み取れませんでした。明るい場所で、レシートを平らにして撮り直してください。"
                }
            } catch {
                model.message = "読み取れませんでした。\n\(error.localizedDescription)"
            }
        }
    }
}

private struct ReceiptRow: View {
    let receipt: Receipt

    var body: some View {
        HStack {
            VStack(alignment: .leading) {
                Text(receipt.store.isEmpty ? "店名なし" : receipt.store).foregroundStyle(.primary)
                Text("\(receipt.date.formatted(.dateTime.month().day().weekday())) ・ \(receipt.items.count)品")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            Spacer()
            Text(receipt.total.yen).monospacedDigit().foregroundStyle(.primary)
        }
        .contentShape(Rectangle())
        .tint(.primary)
    }
}

/// 金額の多い順の横棒。金額を必ず文字でも出す。
struct AmountBars: View {
    let rows: [(name: String, amount: Int)]

    var body: some View {
        let sorted = rows.sorted { ($1.amount, $0.name) < ($0.amount, $1.name) }
        let largest = max(sorted.first?.amount ?? 1, 1)
        let sum = max(sorted.reduce(0) { $0 + $1.amount }, 1)
        ForEach(sorted, id: \.name) { row in
            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Text(row.name)
                    Spacer()
                    Text("\(row.amount * 100 / sum)%").font(.footnote).foregroundStyle(.secondary)
                    Text(row.amount.yen).monospacedDigit()
                }
                GeometryReader { proxy in
                    UnevenRoundedRectangle(bottomTrailingRadius: 4, topTrailingRadius: 4)
                        .fill(Color.accentColor)
                        .frame(width: max(2, proxy.size.width * CGFloat(max(row.amount, 0)) / CGFloat(largest)))
                }
                .frame(height: 8)
                .accessibilityHidden(true)
            }
        }
    }
}
