import SwiftUI
import UIKit

/// キーボードの操作。実際の入力処理は KeyboardViewController が渡す。
struct KeyboardActions {
    var insert: (String) -> Void = { _ in }
    var deleteBackward: () -> Void = {}
    var capture: () -> Void = {}
    /// 地球儀キーが必要な機種でだけ設定する。
    var configureGlobe: ((UIButton) -> Void)?
}

struct KeyboardView: View {
    static let height: CGFloat = 316

    enum Tab: Hashable { case history, snippets }

    @ObservedObject var model: ClipModel
    var hasFullAccess: Bool
    var actions: KeyboardActions
    @State var tab: Tab = .history
    @State private var isDeleting = false

    var body: some View {
        VStack(spacing: 6) {
            header
            list
            bottomRow
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 6)
        .frame(height: Self.height)
        .task(id: model.message) {
            guard model.message != nil else { return }
            try? await Task.sleep(nanoseconds: 2_500_000_000)
            if !Task.isCancelled { model.message = nil }
        }
    }

    private var header: some View {
        HStack(spacing: 8) {
            Picker("表示", selection: $tab) {
                Text("履歴").tag(Tab.history)
                Text("定型文").tag(Tab.snippets)
            }
            .pickerStyle(.segmented)
            .onChange(of: tab) { _ in isDeleting = false }

            Button(action: actions.capture) {
                Image(systemName: "arrow.down.doc").frame(width: 36, height: 32)
            }
            .accessibilityLabel("クリップボードを取り込む")

            Button { isDeleting.toggle() } label: {
                Image(systemName: isDeleting ? "checkmark" : "trash").frame(width: 36, height: 32)
            }
            .tint(isDeleting ? .accentColor : .secondary)
            .accessibilityLabel(isDeleting ? "削除を終える" : "削除する項目を選ぶ")
        }
        .frame(height: 32)
    }

    private var list: some View {
        ScrollView {
            LazyVStack(spacing: 3) {
                if !hasFullAccess {
                    notice("コピー履歴を使うには、設定アプリの「一般 → キーボード → キーボード → コピペ」で「フルアクセスを許可」をオンにしてください。")
                }
                switch tab {
                case .history:
                    if model.history.isEmpty && hasFullAccess {
                        notice("文章をコピーしてこのキーボードを開くと、ここに表示されます。")
                    }
                    ForEach(model.history) { item in
                        row(title: nil, text: item.text) {
                            if isDeleting {
                                deleteButton { model.perform { try $0.removeFromHistory(item.id) } }
                            } else {
                                Button { model.pin(item) } label: {
                                    Image(systemName: "pin").frame(width: 42, height: 42)
                                }
                                .accessibilityLabel("定型文に登録")
                            }
                        }
                    }
                case .snippets:
                    if model.snippets.isEmpty {
                        notice("履歴のピンを押すか、コピペキーボードのアプリで登録できます。")
                    }
                    ForEach(model.snippets) { snippet in
                        row(title: snippet.title.isEmpty ? nil : snippet.title, text: snippet.text) {
                            if isDeleting {
                                deleteButton { model.perform { try $0.removeSnippet(snippet.id) } }
                            }
                        }
                    }
                }
            }
        }
        .overlay(alignment: .bottom) {
            if let message = model.message {
                Text(message)
                    .font(.footnote)
                    .padding(.horizontal, 12).padding(.vertical, 6)
                    .background(.regularMaterial, in: Capsule())
                    .allowsHitTesting(false)
            }
        }
    }

    private func row<Trailing: View>(
        title: String?, text: String, @ViewBuilder trailing: () -> Trailing
    ) -> some View {
        HStack(spacing: 0) {
            Button { actions.insert(text) } label: {
                VStack(alignment: .leading, spacing: 1) {
                    if let title {
                        Text(title).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                    }
                    // 長文でも表示が重くならないよう、先頭だけ描画する。
                    Text(String(text.prefix(200)).trimmingCharacters(in: .whitespacesAndNewlines))
                        .font(.system(size: 13))
                        .foregroundColor(title == nil ? .primary : .secondary)
                        .lineLimit(title == nil ? 2 : 1)
                        .multilineTextAlignment(.leading)
                }
                .frame(maxWidth: .infinity, minHeight: 42, maxHeight: 42, alignment: .leading)
                .padding(.leading, 10)
                .contentShape(Rectangle())
            }
            .buttonStyle(KeyStyle())
            .disabled(isDeleting)
            trailing()
        }
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 7))
    }

    private func deleteButton(_ action: @escaping () -> Void) -> some View {
        Button(role: .destructive, action: action) {
            Image(systemName: "minus.circle.fill").foregroundColor(.red).frame(width: 42, height: 42)
        }
        .accessibilityLabel("削除")
    }

    private func notice(_ text: String) -> some View {
        Text(text)
            .font(.footnote)
            .foregroundColor(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(10)
    }

    private var bottomRow: some View {
        HStack(spacing: 6) {
            if let configureGlobe = actions.configureGlobe {
                TouchKey(symbol: "globe", label: "次のキーボード", configure: configureGlobe)
                    .frame(width: 48)
            }
            key("空白") { actions.insert(" ") }
            key("改行") { actions.insert("\n") }
            TouchKey(symbol: "delete.left", label: "1文字削除", onRepeat: actions.deleteBackward)
                .frame(width: 64)
        }
        .frame(height: 42)
    }

    private func key(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 15))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
        }
        .buttonStyle(KeyStyle())
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 7))
    }
}

private struct KeyStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundColor(.primary)
            .background(configuration.isPressed ? Color(.systemGray3) : .clear, in: RoundedRectangle(cornerRadius: 7))
    }
}

/// 押している間の繰り返しと、タッチの取り消しを確実に扱うための UIKit ボタン。
private struct TouchKey: UIViewRepresentable {
    var symbol: String
    var label: String
    var onRepeat: (() -> Void)?
    var configure: ((UIButton) -> Void)?

    func makeUIView(context: Context) -> RepeatingButton {
        let button = RepeatingButton(type: .system)
        button.setImage(UIImage(systemName: symbol), for: .normal)
        button.tintColor = .label
        button.backgroundColor = .secondarySystemGroupedBackground
        button.layer.cornerRadius = 7
        button.accessibilityLabel = label
        configure?(button)
        return button
    }

    func updateUIView(_ button: RepeatingButton, context: Context) {
        button.onRepeat = onRepeat
    }

    static func dismantleUIView(_ button: RepeatingButton, coordinator: ()) {
        button.stop()
    }
}

final class RepeatingButton: UIButton {
    var onRepeat: (() -> Void)?
    private var timer: Timer?

    override init(frame: CGRect) {
        super.init(frame: frame)
        addTarget(self, action: #selector(start), for: .touchDown)
        addTarget(self, action: #selector(stop),
                  for: [.touchUpInside, .touchUpOutside, .touchCancel, .touchDragExit])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) は使わない") }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window == nil { stop() }
    }

    @objc private func start() {
        guard onRepeat != nil else { return }
        stop()
        onRepeat?()
        let timer = Timer(fire: Date(timeIntervalSinceNow: 0.4), interval: 0.08, repeats: true) { [weak self] _ in
            self?.onRepeat?()
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    @objc func stop() {
        timer?.invalidate()
        timer = nil
    }
}
