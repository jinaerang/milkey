import UIKit

// MARK: - 색상 (평면 격자형)

struct Palette {
    let letterKey: UIColor
    let letterPressed: UIColor
    let specialKey: UIColor
    let blankKey: UIColor
    let separator: UIColor
    let text: UIColor
    let hint: UIColor
    let accent: UIColor

    static let light = Palette(
        letterKey: .white,
        letterPressed: UIColor(red: 0.86, green: 0.86, blue: 0.89, alpha: 1),
        specialKey: UIColor(red: 0.78, green: 0.79, blue: 0.83, alpha: 1),
        blankKey: UIColor(red: 0.85, green: 0.85, blue: 0.89, alpha: 1),
        separator: UIColor(red: 0.88, green: 0.88, blue: 0.91, alpha: 1),
        text: .black,
        hint: UIColor(white: 0.55, alpha: 1),
        accent: UIColor(red: 0.37, green: 0.36, blue: 0.90, alpha: 1)
    )

    static let dark = Palette(
        letterKey: UIColor(white: 0.20, alpha: 1),
        letterPressed: UIColor(white: 0.32, alpha: 1),
        specialKey: UIColor(white: 0.30, alpha: 1),
        blankKey: UIColor(white: 0.25, alpha: 1),
        separator: UIColor(white: 0.12, alpha: 1),
        text: .white,
        hint: UIColor(white: 0.62, alpha: 1),
        accent: UIColor(red: 0.37, green: 0.36, blue: 0.90, alpha: 1)
    )
}

// MARK: - 키 하나

final class KeyCapView: UIView {
    let spec: KeySpec
    private let palette: Palette
    private let face = UIView()
    private let label = UILabel()
    private let icon = UIImageView()
    private var hints: [Dir: UILabel] = [:]
    /// 격자선 두께의 절반
    static let line: CGFloat = 0.25

    var isPressed = false {
        didSet { if oldValue != isPressed { applyColors() } }
    }

    init(spec: KeySpec, palette: Palette) {
        self.spec = spec
        self.palette = palette
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        isHidden = spec.isSpacer
        addSubview(face)

        label.text = spec.label
        label.textAlignment = .center
        label.adjustsFontSizeToFitWidth = true
        label.minimumScaleFactor = 0.5
        label.font = .systemFont(ofSize: spec.fontSize ?? 22, weight: .regular)
        face.addSubview(label)

        if let name = spec.symbol {
            icon.image = UIImage(systemName: name,
                                 withConfiguration: UIImage.SymbolConfiguration(pointSize: 20, weight: .medium))
            icon.contentMode = .center
            face.addSubview(icon)
        }

        if spec.showHints {
            for (dir, action) in spec.swipes {
                guard let t = action.displayText else { continue }
                let l = UILabel()
                l.text = t
                l.font = .systemFont(ofSize: 12, weight: .regular)
                l.textAlignment = .center
                face.addSubview(l)
                hints[dir] = l
            }
        }
        applyColors()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layoutSubviews() {
        super.layoutSubviews()
        face.frame = bounds.insetBy(dx: Self.line, dy: Self.line)
        let w = face.bounds.width, h = face.bounds.height
        let sideHintW = min(22, w * 0.28)
        let hasSideHints = hints[.left] != nil || hints[.right] != nil
        label.frame = face.bounds.insetBy(dx: hasSideHints ? sideHintW : 2, dy: 0)
        icon.frame = face.bounds
        for (dir, l) in hints {
            switch dir {
            case .up:    l.frame = CGRect(x: 0, y: 1, width: w, height: 14)
            case .down:  l.frame = CGRect(x: 0, y: h - 15, width: w, height: 14)
            case .left:  l.frame = CGRect(x: 1, y: h / 2 - 7, width: sideHintW, height: 14)
            case .right: l.frame = CGRect(x: w - sideHintW - 1, y: h / 2 - 7, width: sideHintW, height: 14)
            }
        }
    }

    private func applyColors() {
        var bg: UIColor
        var fg = palette.text
        switch spec.style {
        case .letter, .space:
            bg = isPressed ? palette.letterPressed : palette.letterKey
        case .special:
            bg = (spec.highlighted || isPressed) ? palette.letterKey : palette.specialKey
        case .blank:
            bg = palette.blankKey
        case .returnKey:
            bg = isPressed ? palette.accent.withAlphaComponent(0.7) : palette.accent
            fg = .white
        }
        face.backgroundColor = bg
        label.textColor = fg
        icon.tintColor = fg
        hints.values.forEach { $0.textColor = palette.hint }
    }
}

// MARK: - 누르는 글자 크게 보기

final class CalloutView: UIView {
    let label = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        layer.cornerRadius = 10
        layer.shadowOffset = CGSize(width: 0, height: 2)
        layer.shadowRadius = 6
        layer.shadowOpacity = 0.25
        layer.shadowColor = UIColor.black.cgColor
        label.textAlignment = .center
        label.adjustsFontSizeToFitWidth = true
        label.minimumScaleFactor = 0.4
        label.font = .systemFont(ofSize: 36, weight: .regular)
        addSubview(label)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func apply(_ p: Palette) {
        backgroundColor = p.letterKey
        label.textColor = p.text
        layer.borderWidth = 0.5
        layer.borderColor = p.separator.cgColor
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        label.frame = bounds.insetBy(dx: 4, dy: 0)
    }
}

// MARK: - 키보드 본체 (터치·밀기 처리)

protocol KeyboardViewDelegate: AnyObject {
    func keyboardView(_ view: KeyboardView, perform action: KeyAction)
    func keyboardViewBackspace()
    func keyboardViewMoveCursor(_ offset: Int)
}

final class KeyboardView: UIView {
    weak var delegate: KeyboardViewDelegate?

    private var caps: [[KeyCapView]] = []
    private var palette = Palette.light
    private let callout = CalloutView()
    private weak var calloutOwner: KeyCapView?

    private final class TouchState {
        let cap: KeyCapView
        let start: CGPoint
        var dir: Dir?
        var lastX: CGFloat
        var cursorMoved = false
        init(cap: KeyCapView, start: CGPoint) {
            self.cap = cap
            self.start = start
            self.lastX = start.x
        }
    }
    private var touchStates: [ObjectIdentifier: TouchState] = [:]
    private var repeatTimer: Timer?
    private var repeatFired = false

    /// 키 누를 때 햅틱 ('전체 접근 허용'이 켜져 있어야 작동)
    var hapticsEnabled = false {
        didSet { if hapticsEnabled { haptic.prepare() } }
    }
    private let haptic = UIImpactFeedbackGenerator(style: .light)

    /// 이 거리(pt) 이상 밀면 밀기로 인식
    var swipeThreshold: CGFloat = 18
    /// 스페이스를 이만큼 밀 때마다 커서 한 칸 이동
    var cursorStep: CGFloat = 9

    override init(frame: CGRect) {
        super.init(frame: frame)
        isMultipleTouchEnabled = true
        callout.isHidden = true
        addSubview(callout)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(rows: [[KeySpec]], palette: Palette) {
        self.palette = palette
        backgroundColor = palette.separator
        caps.joined().forEach { $0.removeFromSuperview() }
        caps = rows.map { row in
            row.map { spec in
                let cap = KeyCapView(spec: spec, palette: palette)
                insertSubview(cap, belowSubview: callout)
                return cap
            }
        }
        callout.apply(palette)
        hideCallout()
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard !caps.isEmpty else { return }
        let rowH = bounds.height / CGFloat(caps.count)
        for (r, row) in caps.enumerated() {
            let units = row.reduce(0) { $0 + $1.spec.width }
            let unitW = bounds.width / max(units, 1)
            var x: CGFloat = 0
            for cap in row {
                let w = unitW * cap.spec.width
                cap.frame = CGRect(x: x, y: rowH * CGFloat(r), width: w, height: rowH)
                x += w
            }
        }
    }

    // MARK: 히트 테스트

    private func cap(at p: CGPoint) -> KeyCapView? {
        let all = caps.joined().filter { !$0.spec.isSpacer }
        if let c = all.first(where: { $0.frame.contains(p) }) { return c }
        return all.min { a, b in
            hypot(a.frame.midX - p.x, a.frame.midY - p.y) < hypot(b.frame.midX - p.x, b.frame.midY - p.y)
        }
    }

    // MARK: 터치

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        for t in touches {
            let p = t.location(in: self)
            guard let cap = cap(at: p), cap.spec.style != .blank else { continue }
            touchStates[ObjectIdentifier(t)] = TouchState(cap: cap, start: p)
            cap.isPressed = true
            if hapticsEnabled {
                haptic.impactOccurred()
                haptic.prepare()
            }
            if cap.spec.tap == .backspace { startRepeat() }
            if cap.spec.previewText(for: nil) != nil { showCallout(for: cap, dir: nil) }
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        for t in touches {
            guard let st = touchStates[ObjectIdentifier(t)] else { continue }
            let p = t.location(in: self)
            let dx = p.x - st.start.x
            let dy = p.y - st.start.y

            // 스페이스 좌우 밀기 = 커서 이동
            if st.cap.spec.tap == .space {
                if !st.cursorMoved && abs(dx) < 15 { continue }
                let steps = Int((p.x - st.lastX) / cursorStep)
                if steps != 0 {
                    delegate?.keyboardViewMoveCursor(steps)
                    st.lastX += CGFloat(steps) * cursorStep
                    st.cursorMoved = true
                }
                continue
            }

            guard !st.cap.spec.swipes.isEmpty else { continue }
            var newDir: Dir? = nil
            if hypot(dx, dy) >= swipeThreshold {
                if abs(dx) > abs(dy) {
                    newDir = dx > 0 ? .right : .left
                } else {
                    newDir = dy > 0 ? .down : .up
                }
            }
            if newDir != st.dir {
                st.dir = newDir
                if st.cap.spec.tap == .backspace, newDir != nil, !repeatFired { stopRepeat() }
                if st.cap.spec.previewText(for: newDir) != nil {
                    showCallout(for: st.cap, dir: newDir)
                } else if calloutOwner === st.cap {
                    hideCallout()
                }
            }
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        for t in touches {
            guard let st = touchStates.removeValue(forKey: ObjectIdentifier(t)) else { continue }
            st.cap.isPressed = false
            if calloutOwner === st.cap { hideCallout() }
            let spec = st.cap.spec
            if spec.tap == .backspace {
                let fired = repeatFired
                stopRepeat()
                if fired { continue } // 길게 눌러 이미 지웠음
            }
            if spec.tap == .space && st.cursorMoved { continue }
            delegate?.keyboardView(self, perform: spec.action(for: st.dir))
        }
        if touchStates.isEmpty { hideCallout() }
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        for t in touches {
            guard let st = touchStates.removeValue(forKey: ObjectIdentifier(t)) else { continue }
            st.cap.isPressed = false
            if st.cap.spec.tap == .backspace { stopRepeat() }
        }
        if touchStates.isEmpty { hideCallout() }
    }

    // MARK: ⌫ 길게 누르기

    private func startRepeat() {
        stopRepeat()
        repeatTimer = Timer.scheduledTimer(withTimeInterval: 0.45, repeats: false) { [weak self] _ in
            guard let self = self else { return }
            self.repeatFired = true
            self.delegate?.keyboardViewBackspace()
            self.repeatTimer = Timer.scheduledTimer(withTimeInterval: 0.08, repeats: true) { [weak self] _ in
                self?.delegate?.keyboardViewBackspace()
            }
        }
    }

    private func stopRepeat() {
        repeatTimer?.invalidate()
        repeatTimer = nil
        repeatFired = false
    }

    // MARK: 말풍선

    private func showCallout(for cap: KeyCapView, dir: Dir?) {
        guard let text = cap.spec.previewText(for: dir) else { hideCallout(); return }
        calloutOwner = cap
        let f = cap.frame
        let w = min(max(f.width * 0.75, 56), 90)
        let h = f.height * 1.25
        var rect = CGRect(x: f.midX - w / 2, y: f.minY - h - 2, width: w, height: h)
        if rect.minY < 0 {
            // 맨 윗줄은 키보드 밖으로 그릴 수 없으므로 키 위에 겹쳐 표시
            rect.origin.y = max(f.midY - h / 2, 0)
        }
        rect.origin.x = min(max(rect.minX, 2), bounds.width - w - 2)
        callout.frame = rect
        callout.label.text = text
        callout.isHidden = false
        bringSubviewToFront(callout)
    }

    private func hideCallout() {
        callout.isHidden = true
        calloutOwner = nil
    }
}
