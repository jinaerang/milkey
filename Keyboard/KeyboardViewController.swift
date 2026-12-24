import UIKit

final class KeyboardViewController: UIInputViewController, KeyboardViewDelegate {

    private let keyboardView = KeyboardView()
    /// 배경 사진 (앱에서 고른 사진 중 무작위)
    private let backgroundView = UIImageView()
    private let dimView = UIView()
    private var palette = Palette.standard
    private var heightConstraint: NSLayoutConstraint?

    private var composer = HangulComposer()
    /// 조합 중이라 입력창에 임시로 들어가 있는 글자
    private var displayed = ""
    /// ⌫ 왼쪽 밀기로 지운 단어 (→ 밀기로 되돌리기용)
    private var lastDeleted: String?

    private var mode: KeyboardMode = .hangul
    private var letterMode: KeyboardMode = .hangul
    private var shift: ShiftState = .off
    private var lastShiftTap = Date.distantPast
    private var lastSignature = ""
    /// 키보드가 마지막으로 글자를 넣거나 지운 시각
    private var lastOwnEdit: CFTimeInterval = 0
    /// 아이폰 '텍스트 대치' 목록 (단축키 소문자 → 문구)
    private var replacements: [String: String] = [:]

    // MARK: - 수명주기

    override func viewDidLoad() {
        super.viewDidLoad()
        keyboardView.translatesAutoresizingMaskIntoConstraints = false
        keyboardView.delegate = self
        view.isMultipleTouchEnabled = true
        backgroundView.contentMode = .scaleAspectFill
        backgroundView.clipsToBounds = true
        backgroundView.isUserInteractionEnabled = false
        dimView.backgroundColor = .black
        dimView.isUserInteractionEnabled = false
        for v in [backgroundView, dimView] {
            v.translatesAutoresizingMaskIntoConstraints = false
            v.isHidden = true
            view.addSubview(v)
            NSLayoutConstraint.activate([
                v.leadingAnchor.constraint(equalTo: view.leadingAnchor),
                v.trailingAnchor.constraint(equalTo: view.trailingAnchor),
                v.topAnchor.constraint(equalTo: view.topAnchor),
                v.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            ])
        }
        view.addSubview(keyboardView)
        NSLayoutConstraint.activate([
            keyboardView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            keyboardView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            keyboardView.topAnchor.constraint(equalTo: view.topAnchor),
            keyboardView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
        let h = view.heightAnchor.constraint(equalToConstant: keyboardHeight())
        h.priority = UILayoutPriority(999)
        h.isActive = true
        heightConstraint = h
        reload(force: true)
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        Diag.stop()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        Diag.start()
        keyboardView.swipeThreshold = CGFloat(Backgrounds.swipeThreshold)
        Diag.count("opens")
        if !hasFullAccess { Diag.count("noFullAccess") }
        let mem = Diag.memoryMB()
        Diag.max("memMax", mem)
        Diag.set("memLast", mem)
        Diag.line(String(format: "키보드 열림 · 메모리 %.1fMB · 전체접근 %@", mem, hasFullAccess ? "켬" : "끔"))
        resetComposition()
        keyboardView.hapticsEnabled = hasFullAccess
        if hasFullAccess { keyboardView.resetHaptic() }
        reload(force: true)
        loadReplacements()
        loadBackground()
    }

    // MARK: - 배경 사진

    /// 키보드가 열릴 때마다 사진 하나를 무작위로. 사진 읽기는 백그라운드에서 해서 키보드 뜨는 속도에 영향 없게.
    private func loadBackground() {
        guard hasFullAccess else { applyBackground(nil); return }
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let img = Backgrounds.randomImage()
            let alpha = CGFloat(Backgrounds.keyAlpha), dim = CGFloat(Backgrounds.dim)
            DispatchQueue.main.async { self?.applyBackground(img, keyAlpha: alpha, dim: dim) }
        }
    }

    private func applyBackground(_ img: UIImage?, keyAlpha: CGFloat = 1, dim: CGFloat = 0) {
        backgroundView.image = img
        backgroundView.isHidden = img == nil
        dimView.isHidden = img == nil || dim <= 0
        dimView.alpha = dim
        var p = Palette.standard
        p.keyAlpha = img == nil ? 1 : keyAlpha
        if p.keyAlpha != palette.keyAlpha {
            palette = p
            reload(force: true)
        }
    }

    // MARK: - 텍스트 대치

    /// 설정 > 일반 > 키보드 > 텍스트 대치 목록을 불러온다 (연락처 이름처럼 그대로인 항목은 제외)
    private func loadReplacements() {
        requestSupplementaryLexicon { [weak self] lexicon in
            var map: [String: String] = [:]
            for e in lexicon.entries where e.userInput != e.documentText && !e.userInput.isEmpty {
                map[e.userInput.lowercased()] = e.documentText
            }
            DispatchQueue.main.async { self?.replacements = map }
        }
    }

    /// 커서 앞 단어가 대치 단축키와 같으면 문구로 바꾼다. 바꿨으면 true.
    private func applyReplacement() -> Bool {
        guard !replacements.isEmpty,
              let before = textDocumentProxy.documentContextBeforeInput, !before.isEmpty else { return false }
        let word = String(before.reversed().prefix { !$0.isWhitespace }.reversed())
        guard !word.isEmpty, let phrase = replacements[word.lowercased()] else { return false }
        for _ in 0..<word.count { textDocumentProxy.deleteBackward() }
        textDocumentProxy.insertText(phrase)
        return true
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        // iOS는 화면 가장자리(좌우·아래) 터치를 시스템 제스처 확인 때문에 늦게 넘겨준다.
        // 키보드 창과 상위 뷰들의 제스처 지연을 꺼서 키 반응을 즉시로 만든다.
        view.window?.gestureRecognizers?.forEach { $0.delaysTouchesBegan = false }
        var v: UIView? = view
        while let cur = v {
            cur.gestureRecognizers?.forEach { $0.delaysTouchesBegan = false }
            v = cur.superview
        }
    }

    override func viewWillLayoutSubviews() {
        heightConstraint?.constant = keyboardHeight()
        super.viewWillLayoutSubviews()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        reload(force: true)
    }

    override func textWillChange(_ textInput: UITextInput?) {
        super.textWillChange(textInput)
        externalChange()
    }

    override func selectionWillChange(_ textInput: UITextInput?) {
        super.selectionWillChange(textInput)
        externalChange()
    }

    override func textDidChange(_ textInput: UITextInput?) {
        super.textDidChange(textInput)
        externalChange()
        reload(force: false)
    }

    /// 사용자가 커서를 옮기거나 앱이 글자를 바꾸면 조합을 끊는다.
    /// 키보드 자신의 입력 직후(0.5초 이내)에 오는 알림은 무시한다.
    private func externalChange() {
        guard CACurrentMediaTime() - lastOwnEdit > 0.5 else {
            dropIfFieldEmptied()
            return
        }
        if !displayed.isEmpty {
            Diag.count("resetExternal")
            Diag.line("조합 끊김(외부 변경)")
        }
        resetComposition()
    }

    private func keyboardHeight() -> CGFloat {
        // 5줄. 세로 줄당 47pt, 가로 줄당 37pt
        let landscape = traitCollection.verticalSizeClass == .compact
        // + 아래 여백: 세로 28pt(4열 누를 때 손가락이 3열로 덜 올라가게 키를 위로 올림), 가로 14pt
        let bottom: CGFloat = landscape ? 14 : 28
        keyboardView.bottomInset = bottom
        let rows: CGFloat = (landscape ? 5 * 31.5 : 5 * 40.5)
        // 영어 자판은 키 높이 30% 높게
        return (mode == .english ? rows * 1.3 : rows) + bottom
    }

    private func reload(force: Bool) {
        let sig = "\(mode)|\(letterMode)|\(shift)"
        if !force && sig == lastSignature { return }
        lastSignature = sig
        let rows = Layouts.rows(mode: mode, letterMode: letterMode, shift: shift)
        // 영어 자판은 키가 많아 좌우 여백 없이 꽉 채움
        if mode == .english {
            keyboardView.leftInset = 0
            keyboardView.rightInset = 0
        } else {
            // 한글 자판은 왼쪽 여백을 더 (55 → 63.25 → 75.9)
            keyboardView.leftInset = mode == .hangul ? 75.9 : 55
            keyboardView.rightInset = 38.5
        }
        let landscape = traitCollection.verticalSizeClass == .compact
        keyboardView.maxContentWidth = landscape ? (mode == .english ? 640 : 480) : .greatestFiniteMagnitude
        keyboardView.configure(rows: rows, palette: palette)
        heightConstraint?.constant = keyboardHeight()
    }

    // MARK: - 한글 조합

    private func replaceDisplayed(with text: String) {
        let proxy = textDocumentProxy
        lastOwnEdit = CACurrentMediaTime()
        for _ in 0..<displayed.count { proxy.deleteBackward() }
        if !text.isEmpty { proxy.insertText(text) }
    }

    /// 커서를 옮기는 등으로 조합 중 글자가 사라졌으면 조합을 끊는다.
    /// (이전엔 매 입력마다 입력창 내용을 읽어 비교했는데, 앱에 따라 내용 갱신이 늦어
    ///  조합이 끊기며 글자가 씹히는 원인이 됐다. 이제 externalChange()로 판단한다.)
    private func ensureConsistency() {}

    /// 키를 누르기 직전, 조합 중인 글자가 입력창에서 사라졌으면 조합을 끊는다.
    /// (카톡 등에서 전송하면 앱이 입력창을 비우는데, 알림이 안 오거나 0.5초 안에
    ///  와서 무시되면 다음 글자를 칠 때 이전 글자가 다시 써지던 문제.)
    /// 방금 친 글자는 입력창 내용 갱신이 늦을 수 있어, 0.5초 안에는 입력창이 통째로 비었는지만 본다.
    private func dropStaleComposition() {
        guard !displayed.isEmpty else { return }
        let gap = CACurrentMediaTime() - lastOwnEdit
        guard gap > 0.5 else {
            dropIfFieldEmptied()
            return
        }
        let before = textDocumentProxy.documentContextBeforeInput ?? ""
        if gap > 1, before.hasSuffix(displayed) {
            // 앞 글자가 따라오는 문제가 또 나면, iOS가 옛 내용을 알려준 것인지 가리기 위한 기록 (글자 내용은 남기지 않음)
            Diag.line(String(format: "조합 유지(쉼 %.1f초 · 커서 앞 %d자)", gap, before.count))
        }
        if !before.hasSuffix(displayed) {
            Diag.count("resetStale")
            Diag.line("조합 끊김(입력창에 조합 글자 없음)")
            resetComposition()
        }
    }

    /// 마지막 글자를 치자마자 전송하고 0.5초 안에 다음 글자를 치면 위 검사에 안 걸리던 것을 잡는다.
    /// 우리가 지우고 다시 넣는 순간의 빈 상태와 헷갈리지 않게 마지막 입력 후 0.2초는 건너뛴다.
    private func dropIfFieldEmptied() {
        guard !displayed.isEmpty, CACurrentMediaTime() - lastOwnEdit > 0.2,
              !textDocumentProxy.hasText,
              (textDocumentProxy.documentContextBeforeInput ?? "").isEmpty else { return }
        Diag.count("resetStale")
        Diag.line("조합 끊김(입력창 비워짐, 0.5초 이내)")
        resetComposition()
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

    private func addStroke() {
        ensureConsistency()
        guard !displayed.isEmpty, let r = composer.addStroke() else { return }
        replaceDisplayed(with: r)
        displayed = r
    }

    // MARK: - KeyboardViewDelegate

    func keyboardView(_ view: KeyboardView, perform action: KeyAction) {
        let proxy = textDocumentProxy
        dropStaleComposition()
        lastOwnEdit = CACurrentMediaTime()
        if action != .undoDelete && action != .deleteWord && action != .none { lastDeleted = nil }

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

        case .addStroke:
            addStroke()

        case .space:
            resetComposition()
            _ = applyReplacement()
            proxy.insertText(" ")

        case .ret:
            resetComposition()
            _ = applyReplacement()
            proxy.insertText("\n")

        case .backspace:
            keyboardViewBackspace()

        case .deleteWord:
            deleteWord()

        case .undoDelete:
            if let w = lastDeleted {
                resetComposition()
                proxy.insertText(w)
                lastDeleted = nil
            }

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
            letterMode = (letterMode == .hangul) ? .english : .hangul
            mode = letterMode
            shift = .off
            reload(force: false)

        case .cycleMode:
            // 한글 → 123 → 기호 → 기호2 → 이모티콘 → 한글
            resetComposition()
            switch mode {
            case .hangul, .english: mode = .number
            case .number: mode = .symbol1
            case .symbol1: mode = .symbol2
            case .symbol2: mode = .emoticon
            case .emoticon: mode = letterMode
            }
            reload(force: false)

        case .diagReport:
            resetComposition()
            Diag.flush()
            proxy.insertText(Diag.localReport())

        case .diagClear:
            resetComposition()
            Diag.clearLocal()
            proxy.insertText("[슥슥 진단 기록을 지웠습니다]")

        case .none:
            break
        }
    }

    func keyboardViewBackspace() {
        dropStaleComposition()
        lastOwnEdit = CACurrentMediaTime()
        lastDeleted = nil
        ensureConsistency()
        if !displayed.isEmpty, let current = composer.backspace() {
            replaceDisplayed(with: current)
            displayed = current
            if current.isEmpty { composer.reset() }
        } else {
            resetComposition()
            // 이미 완성된 한글이면 자모 하나만 지운다 (간 → 가 → ㄱ)
            let proxy = textDocumentProxy
            if let last = proxy.documentContextBeforeInput?.last,
               let toks = HangulComposer.decompose(last) {
                composer.load(toks)
                let current = composer.backspace() ?? ""
                proxy.deleteBackward()
                if !current.isEmpty { proxy.insertText(current) }
                displayed = current
                if current.isEmpty { composer.reset() }
            } else {
                proxy.deleteBackward()
            }
        }
    }

    func keyboardViewBackspaceWord() {
        dropStaleComposition()
        lastOwnEdit = CACurrentMediaTime()
        lastDeleted = nil
        deleteWord()
        // 입력창 내용을 못 읽으면(앱에 따라) 한 글자라도 지운다
        if lastDeleted == nil { textDocumentProxy.deleteBackward() }
        lastDeleted = nil
    }

    func keyboardViewMoveCursor(_ offset: Int) {
        lastOwnEdit = CACurrentMediaTime()
        resetComposition()
        textDocumentProxy.adjustTextPosition(byCharacterOffset: offset)
    }

    /// 커서 앞의 공백 + 단어 하나를 지운다.
    private func deleteWord() {
        resetComposition()
        let proxy = textDocumentProxy
        var chars = Array(proxy.documentContextBeforeInput ?? "")
        var removed: [Character] = []
        while let c = chars.last, c.isWhitespace { removed.insert(c, at: 0); chars.removeLast() }
        while let c = chars.last, !c.isWhitespace { removed.insert(c, at: 0); chars.removeLast() }
        guard !removed.isEmpty else { return }
        for _ in removed { proxy.deleteBackward() }
        lastDeleted = String(removed)
    }
}
