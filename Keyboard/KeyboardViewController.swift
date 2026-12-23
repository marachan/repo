import SwiftUI
import UIKit

final class KeyboardViewController: UIInputViewController {
    private let model = ClipModel()
    private var host: UIHostingController<KeyboardView>?
    private var timer: Timer?

    override func viewDidLoad() {
        super.viewDidLoad()
        let host = UIHostingController(rootView: makeView())
        host.view.backgroundColor = .clear
        host.view.translatesAutoresizingMaskIntoConstraints = false
        addChild(host)
        view.addSubview(host.view)
        let height = view.heightAnchor.constraint(equalToConstant: KeyboardView.height)
        height.priority = UILayoutPriority(999)
        NSLayoutConstraint.activate([
            host.view.topAnchor.constraint(equalTo: view.topAnchor),
            host.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            host.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            host.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            height,
        ])
        host.didMove(toParent: self)
        self.host = host
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        // フルアクセスや地球儀キーの要否は、表示されるまで確定しない。
        host?.rootView = makeView()
        model.reload()
        captureIfChanged()
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 0.8, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.captureIfChanged() }
        }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        timer?.invalidate()
        timer = nil
    }

    private func makeView() -> KeyboardView {
        var actions = KeyboardActions()
        actions.insert = { [weak self] in self?.textDocumentProxy.insertText($0) }
        actions.deleteBackward = { [weak self] in self?.textDocumentProxy.deleteBackward() }
        actions.capture = { [weak self] in self?.captureManually() }
        if needsInputModeSwitchKey {
            actions.configureGlobe = { [weak self] button in
                guard let self else { return }
                button.addTarget(self, action: #selector(self.handleInputModeList(from:with:)), for: .allTouchEvents)
            }
        }
        return KeyboardView(model: model, hasFullAccess: hasFullAccess, actions: actions)
    }

    /// changeCount の確認だけなら「ペーストを許可」は出ない。変わったときだけ中身を読む。
    private func captureIfChanged() {
        guard hasFullAccess else { return }
        let count = UIPasteboard.general.changeCount
        guard let last = try? model.store.lastChangeCount() else {
            capture(count)
            return
        }
        if last != count { capture(count) }
    }

    private func captureManually() {
        guard hasFullAccess else {
            model.message = "フルアクセスを許可してください"
            return
        }
        guard UIPasteboard.general.hasStrings else {
            model.message = "コピーされた文章がありません"
            return
        }
        capture(UIPasteboard.general.changeCount)
    }

    private func capture(_ count: Int) {
        let pasteboard = UIPasteboard.general
        model.perform { store in
            // 先に記録し、拒否された場合に何度も許可を求めないようにする。
            try store.setLastChangeCount(count)
            // パスワード管理アプリが秘密の印を付けたものは残さない。
            guard pasteboard.hasStrings,
                  !pasteboard.contains(pasteboardTypes: ["org.nspasteboard.ConcealedType"]),
                  let text = pasteboard.string else { return }
            guard text.utf16.count <= ClipStore.maxTextLength else {
                model.message = "長すぎるため履歴に残しませんでした"
                return
            }
            try store.addToHistory(text)
        }
    }
}
