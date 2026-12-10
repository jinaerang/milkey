import UIKit

final class KeyboardViewController: UIInputViewController, KeyboardViewDelegate {

    private let keyboardView = KeyboardView()
    private var heightConstraint: NSLayoutConstraint?

    private var composer = HangulComposer()
    /// 조합 중이라 화면(입력창)에 임시로 들어가 있는 글자
    private var displayed = ""

    private var mode: KeyboardMode = .hangul
    private var letterMode: KeyboardMode = .hangul
    private var shift: ShiftState = .off
    private var lastShiftTap = Date.distantPast
    private var lastSpaceTime = Date.distantPast
    private var lastSignature = ""

    // MARK: - 수명주기

    override func viewDidLoad() {
        super.viewDidLoad()
        keyboardView.translatesAutoresizingMaskIntoConstraints = false
        keyboardView.delegate = self
        view.addSubview(keyboardView)
        NSLayoutConstraint.activate([
            keyboardView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 3),
            keyboardView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -3),
            keyboardView.topAnchor.constraint(equalTo: view.topAnchor),
            keyboardView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
        let h = view.heightAnchor.constraint(equalToConstant: keyboardHeight())
        h.priority = UILayoutPriority(999)
        h.isActive = true
        heightConstraint = h
        reload(force: true)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        resetComposition()
        reload(force: true)
    }

    override func viewWillLayoutSubviews() {
        heightConstraint?.constant = keyboardHeight()
        super.viewWillLayoutSubviews()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        reload(force: true)
    }

    override func textDidChange(_ textInput: UITextInput?) {
        super.textDidChange(textInput)
        reload(force: false)
    }

    private func keyboardHeight() -> CGFloat {
        // 세로: 줄당 54pt (iOS 기본과 비슷), 가로: 줄당 40pt
        let landscape = traitCollection.verticalSizeClass == .compact
        return landscape ? 4 * 40 + 6 : 4 * 54 + 6
    }

    private func reload(force: Bool) {
        let proxy = textDocumentProxy
        let dark = proxy.keyboardAppearance == .dark || traitCollection.userInterfaceStyle == .dark
        let ret = Self.returnKey(proxy.returnKeyType ?? .default)
        let globe = needsInputModeSwitchKey
        let sig = "\(mode)|\(letterMode)|\(shift)|\(dark)|\(ret.label)|\(ret.blue)|\(globe)"
        if !force && sig == lastSignature { return }
        lastSignature = sig
        let rows = Layouts.rows(mode: mode, letterMode: letterMode, shift: shift,
                                returnLabel: ret.label, returnBlue: ret.blue, showGlobe: globe)
        keyboardView.configure(rows: rows, palette: dark ? .dark : .light)
    }

    private static func returnKey(_ type: UIReturnKeyType) -> (label: String, blue: Bool) {
        switch type {
        case .go: return ("이동", true)
        case .google, .yahoo, .search: return ("검색", true)
        case .join: return ("가입", true)
        case .route: return ("경로", true)
        case .send: return ("보내기", true)
        case .done: return ("완료", true)
        case .emergencyCall: return ("긴급통화", true)
        case .next: return ("다음", false)
        case .continue: return ("계속", false)
        default: return ("줄바꿈", false)
        }
    }

    // MARK: - 한글 조합

    private func replaceDisplayed(with text: String) {
        let proxy = textDocumentProxy
        for _ in 0..<displayed.count { proxy.deleteBackward() }
        if !text.isEmpty { proxy.insertText(text) }
    }

    /// 사용자가 커서를 옮기는 등으로 조합 중 글자가 사라졌으면 조합을 끊는다.
    private func ensureConsistency() {
        guard !displayed.isEmpty else { return }
        if let before = textDocumentProxy.documentContextBeforeInput, !before.hasSuffix(displayed) {
            resetComposition()
        }
    }

    private func resetComposition() {
        composer.reset()
        displayed = ""
    }

    private func inputJamo(_ j: String) {
        ensureConsistency()
        let r = composer.input(j)
        replaceDisplayed(with: r.commit + r.current)
        displayed = r.current
    }

    // MARK: - KeyboardViewDelegate

    func keyboardView(_ view: KeyboardView, perform action: KeyAction) {
        let proxy = textDocumentProxy
        switch action {
        case .jamo(let j):
            inputJamo(j)

        case .text(let s):
            resetComposition()
            proxy.insertText(s)
            if mode == .english && shift == .once {
                shift = .off
                reload(force: false)
            }

        case .space:
            resetComposition()
            insertSpace()

        case .ret:
            resetComposition()
            proxy.insertText("\n")

        case .backspace:
            break // KeyboardView가 누르는 순간 keyboardViewBackspace()를 부름

        case .shift:
            let now = Date()
            if now.timeIntervalSince(lastShiftTap) < 0.3 {
                shift = .locked
            } else {
                shift = (shift == .off) ? .once : .off
            }
            lastShiftTap = now
            reload(force: false)

        case .nextKeyboard:
            advanceToNextInputMode()

        case .toggleLanguage:
            resetComposition()
            mode = (mode == .hangul) ? .english : .hangul
            letterMode = mode
            shift = .off
            reload(force: false)

        case .mode(let m):
            resetComposition()
            mode = m
            if m == .hangul || m == .english { letterMode = m }
            reload(force: false)

        case .none:
            break
        }
    }

    func keyboardViewBackspace() {
        ensureConsistency()
        if !displayed.isEmpty, let current = composer.backspace() {
            replaceDisplayed(with: current)
            displayed = current
            if current.isEmpty { composer.reset() }
        } else {
            resetComposition()
            textDocumentProxy.deleteBackward()
        }
    }

    func keyboardViewMoveCursor(_ offset: Int) {
        resetComposition()
        textDocumentProxy.adjustTextPosition(byCharacterOffset: offset)
    }

    /// 스페이스 두 번 빠르게 → ". "
    private func insertSpace() {
        let proxy = textDocumentProxy
        let now = Date()
        if now.timeIntervalSince(lastSpaceTime) < 0.45,
           let before = proxy.documentContextBeforeInput,
           before.hasSuffix(" "),
           let prev = before.dropLast().last,
           prev.isLetter || prev.isNumber {
            proxy.deleteBackward()
            proxy.insertText(". ")
            lastSpaceTime = .distantPast
        } else {
            proxy.insertText(" ")
            lastSpaceTime = now
        }
    }
}
