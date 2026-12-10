import UIKit

// MARK: - 색상 (iOS 기본 키보드 톤)

struct Palette {
    let letterKey: UIColor
    let specialKey: UIColor
    let text: UIColor
    let hint: UIColor
    let shadow: UIColor
    let returnBlue: UIColor

    static let light = Palette(
        letterKey: .white,
        specialKey: UIColor(red: 0.67, green: 0.69, blue: 0.73, alpha: 1),
        text: .black,
        hint: UIColor(white: 0.50, alpha: 1),
        shadow: UIColor(red: 0.53, green: 0.54, blue: 0.56, alpha: 1),
        returnBlue: UIColor(red: 0.0, green: 0.48, blue: 1.0, alpha: 1)
    )

    static let dark = Palette(
        letterKey: UIColor(white: 0.42, alpha: 1),
        specialKey: UIColor(white: 0.27, alpha: 1),
        text: .white,
        hint: UIColor(white: 0.80, alpha: 1),
        shadow: UIColor(white: 0.0, alpha: 0.6),
        returnBlue: UIColor(red: 0.0, green: 0.48, blue: 1.0, alpha: 1)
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
    static let cornerRadius: CGFloat = 7
    var faceInsets = UIEdgeInsets(top: 5, left: 3, bottom: 5, right: 3)

    var isPressed = false {
        didSet { if oldValue != isPressed { applyColors() } }
    }

    var faceFrame: CGRect { frame.inset(by: faceInsets) }

    init(spec: KeySpec, palette: Palette) {
        self.spec = spec
        self.palette = palette
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        isHidden = spec.isSpacer

        face.layer.cornerRadius = Self.cornerRadius
        face.layer.shadowOffset = CGSize(width: 0, height: 1)
        face.layer.shadowRadius = 0
        face.layer.shadowOpacity = 1
        face.layer.shadowColor = palette.shadow.cgColor
        addSubview(face)

        label.text = spec.label
        label.textAlignment = .center
        label.adjustsFontSizeToFitWidth = true
        label.minimumScaleFactor = 0.5
        label.font = .systemFont(ofSize: spec.fontSize ?? 22, weight: .regular)
        face.addSubview(label)

        if let name = spec.symbol {
            icon.image = UIImage(systemName: name,
                                 withConfiguration: UIImage.SymbolConfiguration(pointSize: 19, weight: .regular))
            icon.contentMode = .center
            face.addSubview(icon)
        }

        for (dir, action) in spec.swipes {
            guard let t = action.displayText else { continue }
            let l = UILabel()
            l.text = t
            l.font = .systemFont(ofSize: 10, weight: .regular)
            l.textAlignment = .center
            face.addSubview(l)
            hints[dir] = l
        }
        applyColors()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layoutSubviews() {
        super.layoutSubviews()
        face.frame = bounds.inset(by: faceInsets)
        face.layer.shadowPath = UIBezierPath(roundedRect: face.bounds, cornerRadius: Self.cornerRadius).cgPath
        label.frame = face.bounds.insetBy(dx: 4, dy: 0)
        icon.frame = face.bounds
        let w = face.bounds.width, h = face.bounds.height
        for (dir, l) in hints {
            switch dir {
            case .up:    l.frame = CGRect(x: 0, y: 1, width: w, height: 12)
            case .down:  l.frame = CGRect(x: 0, y: h - 13, width: w, height: 12)
            case .left:  l.frame = CGRect(x: 2, y: h / 2 - 6, width: 14, height: 12)
            case .right: l.frame = CGRect(x: w - 16, y: h / 2 - 6, width: 14, height: 12)
            }
        }
    }

    private func applyColors() {
        let base: UIColor
        var fg = palette.text
        switch spec.style {
        case .letter, .space:
            base = isPressed ? palette.specialKey : palette.letterKey
        case .special:
            base = (spec.highlighted || isPressed) ? palette.letterKey : palette.specialKey
        case .returnKey:
            base = isPressed ? palette.letterKey : palette.returnBlue
            if !isPressed { fg = .white }
        }
        face.backgroundColor = base
        label.textColor = fg
        icon.tintColor = fg
        hints.values.forEach { $0.textColor = palette.hint }
    }
}

// MARK: - 키 위에 뜨는 말풍선

final class CalloutView: UIView {
    let label = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        layer.cornerRadius = 9
        layer.shadowOffset = CGSize(width: 0, height: 1)
        layer.shadowRadius = 2
        layer.shadowOpacity = 0.35
        layer.shadowColor = UIColor.black.cgColor
        label.textAlignment = .center
        label.font = .systemFont(ofSize: 34, weight: .regular)
        addSubview(label)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func apply(_ p: Palette) {
        backgroundColor = p.letterKey
        label.textColor = p.text
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        label.frame = bounds
    }
}

// MARK: - 키보드 본체 (터치·스와이프 처리)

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

    /// 이 거리(pt) 이상 밀면 스와이프로 인식
    var swipeThreshold: CGFloat = 18
    /// 스페이스바를 이만큼 밀 때마다 커서 한 칸 이동
    var cursorStep: CGFloat = 9

    let sideInset: CGFloat = 0
    let topInset: CGFloat = 4
    let bottomInset: CGFloat = 2

    override init(frame: CGRect) {
        super.init(frame: frame)
        isMultipleTouchEnabled = true
        backgroundColor = .clear
        callout.isHidden = true
        addSubview(callout)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(rows: [[KeySpec]], palette: Palette) {
        self.palette = palette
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
        let rowH = (bounds.height - topInset - bottomInset) / CGFloat(caps.count)
        for (r, row) in caps.enumerated() {
            let units = row.reduce(0) { $0 + $1.spec.width }
            let unitW = (bounds.width - sideInset * 2) / max(units, 1)
            var x = sideInset
            for cap in row {
                let w = unitW * cap.spec.width
                cap.frame = CGRect(x: x, y: topInset + rowH * CGFloat(r), width: w, height: rowH)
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
            guard let cap = cap(at: p) else { continue }
            touchStates[ObjectIdentifier(t)] = TouchState(cap: cap, start: p)
            cap.isPressed = true
            if cap.spec.tap == .backspace {
                delegate?.keyboardViewBackspace()
                startRepeat()
            }
            if cap.spec.style == .letter {
                showCallout(for: cap, dir: nil)
            }
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        for t in touches {
            guard let st = touchStates[ObjectIdentifier(t)] else { continue }
            let p = t.location(in: self)
            let dx = p.x - st.start.x
            let dy = p.y - st.start.y

            // 스페이스바 밀기 = 커서 이동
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
                if st.cap.spec.style == .letter { showCallout(for: st.cap, dir: newDir) }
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
                stopRepeat()
                continue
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

    // MARK: 백스페이스 길게 누르기

    private func startRepeat() {
        stopRepeat()
        repeatTimer = Timer.scheduledTimer(withTimeInterval: 0.45, repeats: false) { [weak self] _ in
            guard let self = self else { return }
            self.repeatTimer = Timer.scheduledTimer(withTimeInterval: 0.08, repeats: true) { [weak self] _ in
                self?.delegate?.keyboardViewBackspace()
            }
        }
    }

    private func stopRepeat() {
        repeatTimer?.invalidate()
        repeatTimer = nil
    }

    // MARK: 말풍선

    private func showCallout(for cap: KeyCapView, dir: Dir?) {
        guard let text = cap.spec.previewText(for: dir) else { hideCallout(); return }
        calloutOwner = cap
        let face = cap.faceFrame
        let w = max(face.width * 1.15, 46)
        let h = face.height * 1.3
        var rect = CGRect(x: face.midX - w / 2, y: face.minY - h - 4, width: w, height: h)
        if rect.minY < 0 {
            // 맨 윗줄은 키보드 영역 밖으로 그릴 수 없으므로 키 위에 겹쳐 표시
            rect.origin.y = face.midY - h / 2
        }
        rect.origin.x = min(max(rect.minX, 0), bounds.width - w)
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
