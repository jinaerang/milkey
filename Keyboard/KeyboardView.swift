import UIKit

// MARK: - 색상 (고정: 자음 = 산호빨강, 모음·기능 = 하늘파랑, 힌트 = 노랑)

struct Palette {
    let consonantKey: UIColor
    let vowelKey: UIColor
    let pressedOverlay: UIColor
    let shadow: UIColor
    let text: UIColor
    let hint: UIColor
    let calloutBg: UIColor
    let calloutText: UIColor
    /// 배경 사진 위에서 키 불투명도 (1 = 불투명)
    var keyAlpha: CGFloat = 1

    static let standard = Palette(
        consonantKey: UIColor(red: 0.91, green: 0.55, blue: 0.48, alpha: 1),
        vowelKey: UIColor(red: 0.66, green: 0.80, blue: 0.92, alpha: 1),
        pressedOverlay: UIColor(white: 0.0, alpha: 0.18),
        shadow: UIColor(white: 0.0, alpha: 0.30),
        text: UIColor(red: 0.20, green: 0.22, blue: 0.40, alpha: 1),
        hint: UIColor(red: 0.98, green: 0.92, blue: 0.30, alpha: 1),
        calloutBg: .white,
        calloutText: .black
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
    /// 키 사이 간격의 절반 (가로, 세로)
    /// 키 사이 여백 없음 (빈틈을 눌러 안 먹히는 일이 없게)
    static let gapX: CGFloat = 0
    static let gapY: CGFloat = 0
    static let cornerRadius: CGFloat = 12
    private let pressOverlay = UIView()

    var isPressed = false {
        didSet { if oldValue != isPressed { applyColors() } }
    }

    init(spec: KeySpec, palette: Palette) {
        self.spec = spec
        self.palette = palette
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        isHidden = spec.isSpacer || spec.style == .blank
        face.layer.cornerRadius = Self.cornerRadius
        face.layer.shadowColor = palette.shadow.cgColor
        // 키가 반투명이면 그림자가 비쳐 보여서 끈다
        face.layer.shadowOpacity = palette.keyAlpha < 1 ? 0 : 1
        face.layer.shadowRadius = 0
        face.layer.shadowOffset = CGSize(width: 0, height: 1.5)
        addSubview(face)
        pressOverlay.layer.cornerRadius = Self.cornerRadius
        pressOverlay.backgroundColor = palette.pressedOverlay
        pressOverlay.isHidden = true
        face.addSubview(pressOverlay)

        label.text = spec.label
        label.textAlignment = .center
        label.adjustsFontSizeToFitWidth = true
        label.minimumScaleFactor = 0.5
        // 전체 글자 크기 15% 축소
        label.font = .systemFont(ofSize: (spec.fontSize ?? 22) * 0.85, weight: .regular)
        face.addSubview(label)

        if let name = spec.symbol {
            icon.image = UIImage(systemName: name,
                                 withConfiguration: UIImage.SymbolConfiguration(pointSize: 17, weight: .medium))
            icon.contentMode = .center
            face.addSubview(icon)
        }

        if spec.showHints {
            for (dir, action) in spec.swipes {
                guard let t = action.displayText else { continue }
                let l = UILabel()
                l.text = t
                l.font = .systemFont(ofSize: 10, weight: .semibold)
                l.textAlignment = .center
                l.adjustsFontSizeToFitWidth = true
                l.minimumScaleFactor = 0.6
                // 밝은 파랑 위에서도 노란 힌트가 보이도록 얇은 그림자
                // (레이어 그림자는 그릴 때마다 비용이 커서 글자 그림자로 대체)
                l.shadowColor = UIColor(white: 0, alpha: 0.4)
                l.shadowOffset = CGSize(width: 0, height: 0.5)
                face.addSubview(l)
                hints[dir] = l
            }
        }
        applyColors()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layoutSubviews() {
        super.layoutSubviews()
        face.frame = bounds.insetBy(dx: Self.gapX, dy: Self.gapY)
        face.layer.shadowPath = UIBezierPath(roundedRect: face.bounds, cornerRadius: Self.cornerRadius).cgPath
        pressOverlay.frame = face.bounds
        let w = face.bounds.width, h = face.bounds.height
        let sideHintW = min(18, w * 0.26)
        let hasSideHints = hints[.left] != nil || hints[.right] != nil
        label.frame = face.bounds.insetBy(dx: hasSideHints ? sideHintW : 2, dy: 0)
        icon.frame = face.bounds
        for (dir, l) in hints {
            switch dir {
            // 키가 낮으면(가로 모드) 위·아래 힌트를 가운데 글자 오른쪽에 붙여 겹치지 않게
            case .up:    l.frame = h < 36 ? CGRect(x: w / 2 + 9, y: 1, width: 14, height: h / 2 - 1)
                                          : CGRect(x: 0, y: 2, width: w, height: 12)
            case .down:  l.frame = h < 36 ? CGRect(x: w / 2 + 9, y: h / 2, width: 14, height: h / 2 - 1)
                                          : CGRect(x: 0, y: h - 14, width: w, height: 12)
            case .left:  l.frame = CGRect(x: 1, y: h / 2 - 7, width: sideHintW, height: 14)
            case .right: l.frame = CGRect(x: w - sideHintW - 1, y: h / 2 - 7, width: sideHintW, height: 14)
            }
        }
    }

    private func applyColors() {
        let isRed: Bool
        switch spec.tint {
        case .consonant: isRed = true
        case .vowel: isRed = false
        case .none: isRed = false
        }
        face.backgroundColor = (isRed ? palette.consonantKey : palette.vowelKey).withAlphaComponent(palette.keyAlpha)
        pressOverlay.isHidden = !(isPressed || spec.highlighted)
        label.textColor = palette.text
        icon.tintColor = palette.text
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
        backgroundColor = p.calloutBg
        label.textColor = p.calloutText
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
    /// ⌫ 길게 누를 때: 단어 하나씩 지우기
    func keyboardViewBackspaceWord()
    func keyboardViewMoveCursor(_ offset: Int)
}

final class KeyboardView: UIView {
    weak var delegate: KeyboardViewDelegate?

    private var caps: [[KeyCapView]] = []
    private var palette = Palette.standard
    private let callout = CalloutView()
    private weak var calloutOwner: KeyCapView?

    private final class TouchState {
        let cap: KeyCapView
        let start: CGPoint
        var dir: Dir?
        /// 처음 밀기로 인식된 방향과 그 방향으로 가장 멀리 간 거리 (왕복 밀기 판정용)
        var firstDir: Dir?
        var peak: CGFloat = 0
        var reversed = false
        var lastX: CGFloat
        var cursorMoved = false
        /// 입력 순서 보장용 (누른 순서대로 입력)
        let beganAt: CFTimeInterval
        /// 끝 알림 없이 사라진 터치를 정리하기 위해
        weak var touch: UITouch?
        /// 진단용: 가장 멀리 움직인 거리, 손 뗀 시각
        var maxDist: CGFloat = 0
        var endedAt: CFTimeInterval = 0
        /// 손가락이 닿은 뒤 키보드가 알림을 받기까지 걸린 시간(ms), 키 안에서 누른 위치(0~100%)
        var deliverMs: Double = 0
        var relX: CGFloat = 0
        var relY: CGFloat = 0
        var done = false
        var result: KeyAction?
        var detached = false
        init(cap: KeyCapView, start: CGPoint) {
            self.cap = cap
            self.start = start
            self.lastX = start.x
            self.beganAt = CACurrentMediaTime()
        }
    }
    private var touchStates: [ObjectIdentifier: TouchState] = [:]
    /// 누른 순서대로 줄 세운 터치들. 먼저 누른 손가락이 아직 떼지지 않았으면 뒤 입력을 잠깐 기다린다.
    private var order: [TouchState] = []
    private var flushTimer: Timer?
    /// 먼저 누른 손가락을 이 시간(초)보다 오래 누르고 있으면 더 기다리지 않는다
    var rollWait: CFTimeInterval = 0.12
    private var repeatTimer: Timer?
    private var repeatFired = false

    /// 키 누를 때 햅틱 ('전체 접근 허용'이 켜져 있어야 작동)
    var hapticsEnabled = false {
        didSet { if hapticsEnabled { resetHaptic() } }
    }
    private var haptic = UIImpactFeedbackGenerator(style: .light)
    private var hapticBornAt = CACurrentMediaTime()
    private var slowHaptics = 0
    private var keysSinceFlush = 0

    /// 햅틱 엔진을 새로 만든다. 오래 쓰면 햅틱이 끊기고 그 호출이 메인 스레드를 붙잡아
    /// 키 입력까지 느려지는 경우가 있어, 키보드가 뜰 때·1분마다·느려졌을 때 새로 만든다.
    func resetHaptic() {
        haptic = UIImpactFeedbackGenerator(style: .light)
        haptic.prepare()
        hapticBornAt = CACurrentMediaTime()
        slowHaptics = 0
        Diag.count("hapticReset")
    }
    /// 햅틱 세기 (0~1)
    var hapticIntensity: CGFloat = 0.8

    /// 키보드 좌우 여백 (왼쪽 35×1.2, 오른쪽 35×1.1)
    var leftInset: CGFloat = 55
    var rightInset: CGFloat = 38.5
    /// 키 영역 최대 폭 (가로 모드에서 키가 너무 넓어지지 않게)
    var maxContentWidth: CGFloat = .greatestFiniteMagnitude
    /// 키보드 아래 여백
    var bottomInset: CGFloat = 14

    /// 키를 고를 때 터치 위치를 이만큼(pt) 위로 보정 (줄 높이 약 40pt)
    /// 5pt에서 8pt로: 진단상 5pt 보정 중에도 키 아래쪽(70~100%)을 눌러 아랫줄 키가 눌린 오타가 있었다
    var touchLift: CGFloat = 8

    /// 이 거리(pt) 이상 밀면 밀기로 인식
    var swipeThreshold: CGFloat = 17  // 앱에서 조절. ←→↑는 이보다 2pt 짧게, ↓는 downExtra만큼 길게
    /// ↓ 밀기에 더 요구하는 거리
    var downExtra: CGFloat = 6
    /// 세로 밀기로 보려면 세로 움직임이 가로의 몇 배여야 하는지
    var verticalBias: CGFloat = 1.3
    /// 키를 고를 때 오른쪽으로 보정(pt): 오른쪽 자음 줄(ㄴㅁㅇㅎ)을 키 왼쪽 끝(4~25%)으로 눌러
    /// 왼쪽 키(ㅅ·ㅈ)가 눌리는 오타(이→시, 닳→달ㅈ)
    var touchShiftX: CGFloat = 6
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
        backgroundColor = .clear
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
        let rowH = (bounds.height - bottomInset) / CGFloat(caps.count)
        for (r, row) in caps.enumerated() {
            let units = row.reduce(0) { $0 + $1.spec.width }
            // 가로 모드처럼 화면이 넓으면 키 영역 폭을 제한하고 가운데 정렬
            let avail = bounds.width - leftInset - rightInset
            let contentW = min(avail, maxContentWidth)
            let unitW = contentW / max(units, 1)
            var x: CGFloat = leftInset + (avail - contentW) / 2
            for cap in row {
                let w = unitW * cap.spec.width
                cap.frame = CGRect(x: x, y: rowH * CGFloat(r), width: w, height: rowH)
                x += w
            }
        }
    }

    // MARK: 히트 테스트

    private func cap(at p: CGPoint) -> KeyCapView? {
        // 가운데 빈 칸과 여백을 눌러도 가장 가까운 키로 입력 (빈 칸에서 씹히지 않도록)
        let all = caps.joined().filter { !$0.spec.isSpacer && $0.spec.style != .blank }
        if let c = all.first(where: { $0.frame.contains(p) }) { return c }
        return all.min { a, b in
            hypot(a.frame.midX - p.x, a.frame.midY - p.y) < hypot(b.frame.midX - p.x, b.frame.midY - p.y)
        }
    }

    // MARK: 터치

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        purgeStaleTouches(event)
        for t in touches {
            let p = t.location(in: self)
            // 엄지가 닿는 점은 노린 곳보다 조금 아래로 잡혀 한 줄 아래 키가 눌리곤 한다(ㅅ→ㅈ, ㅇ→ㅎ).
            // 어느 키인지 고를 때만 위로 보정한다 (밀기 거리는 실제 위치 기준).
            // 단, 맨 아랫줄(스페이스 줄)을 누른 건 보정하지 않는다: 스페이스 윗부분을 누른 게
            // 윗줄 ·· 키로 올라가 띄어쓰기가 빠졌다(진단: ·· 키 위치 112%).
            let raw = cap(at: p)
            let inBottomRow = raw.map { r in caps.last?.contains { $0 === r } ?? false } ?? false
            guard let cap = inBottomRow ? raw : cap(at: CGPoint(x: p.x + touchShiftX, y: p.y - touchLift)),
                  cap.spec.style != .blank else { continue }
            let st = TouchState(cap: cap, start: p)
            st.touch = t
            st.deliverMs = Swift.max(0, (CACurrentMediaTime() - t.timestamp) * 1000)
            Diag.sample("deliverMs", st.deliverMs)
            let f = cap.frame
            st.relX = f.width > 0 ? (p.x - f.minX) / f.width * 100 : 0
            st.relY = f.height > 0 ? (p.y - f.minY) / f.height * 100 : 0
            touchStates[ObjectIdentifier(t)] = st
            order.append(st)
            cap.isPressed = true
            if hapticsEnabled { tick() }
            disableTouchDelays()
            if cap.spec.tap == .backspace { startRepeat() }
            if cap.spec.showPreview, cap.spec.previewText(for: nil) != nil { showCallout(for: cap, dir: nil) }
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        for t in touches {
            guard let st = touchStates[ObjectIdentifier(t)] else { continue }
            track(st, t.location(in: self))
        }
    }

    /// 손가락 움직임 반영 (밀기 방향·거리, 스페이스 커서 이동)
    private func track(_ st: TouchState, _ p: CGPoint) {
        let dx = p.x - st.start.x
        let dy = p.y - st.start.y
        st.maxDist = Swift.max(st.maxDist, hypot(dx, dy))

        // 스페이스 좌우 밀기 = 커서 이동
        if st.cap.spec.tap == .space {
            if !st.cursorMoved && abs(dx) < 15 { return }
            let steps = Int((p.x - st.lastX) / cursorStep)
            if steps != 0 {
                delegate?.keyboardViewMoveCursor(steps)
                st.lastX += CGFloat(steps) * cursorStep
                st.cursorMoved = true
            }
            return
        }

        guard !st.cap.spec.swipes.isEmpty else { return }
        // 방향별 인식 거리: 손을 뗄 때 엄지가 아래로 끌려 탭이 ↓로 읽히는 오타(이→우, 리→루)와
        // 짧게 민 ←·↑가 탭으로 읽히는 오타(전→진, 괴→긔)가 함께 있어서 ↓만 더 길게 요구한다.
        var newDir: Dir? = nil
        let d = hypot(dx, dy)
        // 대각선은 가로로 본다: 방향 오타가 전부 가로로 민 게 세로로 읽힌 것이었다
        // (대→돼 →가↑, 나→누 →가↓, 세→쉐 ←가↓, 천→쩐 ←→가↑). 세로는 가로의 verticalBias배 넘어야 인정.
        let cand: Dir = abs(dy) > abs(dx) * verticalBias ? (dy > 0 ? .down : .up) : (dx > 0 ? .right : .left)
        let need = cand == .down ? swipeThreshold + downExtra : swipeThreshold - 2
        if d >= need { newDir = cand }
        // 왕복 밀기: 처음 방향으로 간 뒤 반대로 swipeThreshold 이상 되돌아오면 reversed
        if st.firstDir == nil, let d = newDir { st.firstDir = d }
        if let f = st.firstDir {
            let along: CGFloat
            switch f {
            case .left: along = -dx
            case .right: along = dx
            case .up: along = -dy
            case .down: along = dy
            }
            st.peak = max(st.peak, along)
            if st.peak - along >= swipeThreshold { st.reversed = true }
        }

        if newDir != st.dir {
            st.dir = newDir
            if st.cap.spec.tap == .backspace, newDir != nil, !repeatFired { stopRepeat() }
            if st.cap.spec.showPreview, st.cap.spec.previewText(for: newDir) != nil {
                showCallout(for: st.cap, dir: newDir)
            } else if calloutOwner === st.cap {
                hideCallout()
            }
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        for t in touches {
            guard let st = touchStates.removeValue(forKey: ObjectIdentifier(t)) else { continue }
            // 빠르게 튕기면 움직임 알림 없이 바로 끝나서 밀기가 탭으로 읽혔다(진단: 이동0인데 ㅓ·ㅏ 자리에 ㅣ).
            // 손 뗀 위치까지 반영한다. 스페이스는 커서가 움직이지 않게 제외.
            if st.cap.spec.tap != .space { track(st, t.location(in: self)) }
            st.cap.isPressed = false
            st.endedAt = CACurrentMediaTime()
            if calloutOwner === st.cap { hideCallout() }
            let spec = st.cap.spec
            var result: KeyAction? = spec.action(for: st.dir, firstDir: st.firstDir, reversed: st.reversed)
            if spec.tap == .backspace {
                let fired = repeatFired
                stopRepeat()
                if fired { result = nil } // 길게 눌러 이미 지웠음
            }
            if spec.tap == .space && st.cursorMoved { result = nil }
            // ·· 키의 왼쪽 아래 귀퉁이는 스페이스를 노린 손가락이 닿는 곳이다
            // (진단: 획추가 탭 3번 모두 위치 x<15%, y>80% 이고 그 자리에 띄어쓰기가 빠짐, 나→냐)
            if spec.tap == .addStroke, st.dir == nil, st.relX < 22, st.relY > 65 { result = .space }
            if result == nil {
                Diag.count("noOutput")
                Diag.line(String(format: "(입력 없음) %@ 이동%.0f%@", spec.tap == .space ? "␣" : (spec.tap == .backspace ? "⌫" : "키"),
                                 st.maxDist, st.cursorMoved ? " 커서이동" : ""))
            }
            finish(st, result: result)
        }
        flush()
        if touchStates.isEmpty { hideCallout() }
    }

    /// 입력을 내보내고 진단 기록을 남긴다
    private func emit(_ st: TouchState, _ a: KeyAction) {
        let now = CACurrentMediaTime()
        let wait = st.endedAt > 0 ? (now - st.endedAt) * 1000 : 0
        let press = (now - st.beganAt) * 1000
        let spec = st.cap.spec
        Diag.count("keys")
        keysSinceFlush += 1
        if keysSinceFlush >= 20 { keysSinceFlush = 0; Diag.flush() }
        Diag.sample("waitMs", wait)
        Diag.sample("pressMs", press)
        if !hapticsEnabled { Diag.count("hapticOff") }
        let isSwipe = st.dir != nil
        if !spec.swipes.isEmpty {
            Diag.sample(isSwipe ? "swipeDist" : "tapMove", Double(st.maxDist))
        }
        let kind: String
        switch spec.tap {
        case .backspace: kind = "⌫"
        case .space: kind = "␣"
        case .ret: kind = "⏎"
        default:
            switch spec.tint {
            case .consonant: kind = spec.style == .special ? "기능" : "자음"
            case .vowel: kind = "모음"
            case .none: kind = "키"
            }
        }
        let arrow: String
        switch st.firstDir {
        case .up?: arrow = "↑"
        case .down?: arrow = "↓"
        case .left?: arrow = "←"
        case .right?: arrow = "→"
        case nil: arrow = ""
        }
        var info = String(format: "%@%@", kind, isSwipe ? arrow : "")
        if let t = a.displayText { info += "(\(t))" }
        info += String(format: " 이동%.0f 누름%.0f", st.maxDist, press - wait)
        info += String(format: " 위치%.0f,%.0f", st.relX, st.relY)
        if wait >= 20 { info += String(format: " 대기%.0f", wait) }
        if st.deliverMs >= 20 { info += String(format: " 전달%.0f", st.deliverMs) }
        if st.reversed { info += " 왕복" }
        Diag.line(info)
        delegate?.keyboardView(self, perform: a)
    }

    /// iOS가 끝/취소 알림 없이 버린 터치가 남아 있으면 키가 눌린 채로 남고
    /// 순서 대기열이 막혀 다음 입력이 늦어진다. 새 터치가 시작될 때 정리한다.
    ///
    /// 주의: 빠르게 칠 때는 앞 손가락이 떼지는 것과 다음 손가락이 닿는 것이 한 이벤트로 온다.
    /// UIKit은 이때 touchesBegan(새 손가락)을 touchesEnded(앞 손가락)보다 먼저 부르는데,
    /// 앞 손가락의 phase는 이미 .ended다. 그런 터치는 곧 touchesEnded가 오므로 건드리지 않는다.
    /// (예전엔 여기서 입력 없이 버려서 물→무, 닳→ㄷ 빠짐처럼 자모가 씹혔다.)
    private func purgeStaleTouches(_ event: UIEvent?) {
        let live = event?.allTouches ?? []
        for (key, st) in touchStates {
            if let t = st.touch, live.contains(t) { continue }   // 이번 이벤트에서 끝 알림이 올 터치
            let phase = st.touch?.phase
            if phase == nil || phase == .ended || phase == .cancelled {
                touchStates.removeValue(forKey: key)
                Diag.count("purged")
                Diag.line("⚠️ 사라진 터치 정리")
                st.cap.isPressed = false
                var result: KeyAction? = nil
                if phase != .cancelled {
                    // 끝 알림을 못 받았어도 뗀 터치면 입력은 살린다
                    result = st.cap.spec.action(for: st.dir, firstDir: st.firstDir, reversed: st.reversed)
                    if st.cap.spec.tap == .backspace && repeatFired { result = nil }
                    if st.cap.spec.tap == .space && st.cursorMoved { result = nil }
                }
                if st.cap.spec.tap == .backspace { stopRepeat() }
                finish(st, result: result)
            }
        }
        flush()
    }

    /// 터치 하나가 끝남. 순서 대기열에서 빠진(오래 누른) 터치면 바로 입력.
    private func finish(_ st: TouchState, result: KeyAction?) {
        if st.detached {
            if let a = result { emit(st, a) }
        } else {
            st.done = true
            st.result = result
        }
    }

    /// 누른 순서대로 입력을 내보낸다. 맨 앞 손가락이 아직 눌려 있으면 잠깐 기다린다.
    private func flush() {
        flushTimer?.invalidate()
        flushTimer = nil
        let now = CACurrentMediaTime()
        while let head = order.first {
            if head.done {
                order.removeFirst()
                if let a = head.result { emit(head, a) }
                continue
            }
            if now - head.beganAt >= rollWait {
                head.detached = true // 오래 누르고 있는 손가락은 순서에서 제외
                order.removeFirst()
                continue
            }
            break
        }
        if order.contains(where: { $0.done }), let head = order.first {
            let wait = max(rollWait - (now - head.beganAt), 0.01)
            flushTimer = Timer.scheduledTimer(withTimeInterval: wait, repeats: false) { [weak self] _ in
                self?.flush()
            }
        }
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        for t in touches {
            guard let st = touchStates.removeValue(forKey: ObjectIdentifier(t)) else { continue }
            Diag.count("cancelled")
            Diag.line("⚠️ 터치 취소")
            st.cap.isPressed = false
            if st.cap.spec.tap == .backspace { stopRepeat() }
            finish(st, result: nil)
        }
        flush()
        if touchStates.isEmpty { hideCallout() }
    }

    // MARK: ⌫ 길게 누르기

    private func startRepeat() {
        stopRepeat()
        repeatTimer = Timer.scheduledTimer(withTimeInterval: 0.45, repeats: false) { [weak self] _ in
            guard let self = self else { return }
            self.repeatFired = true
            self.delegate?.keyboardViewBackspace()
            self.tick()
            // 길게 누르면 자모 하나씩 계속 지운다
            self.repeatTimer = Timer.scheduledTimer(withTimeInterval: 0.053, repeats: true) { [weak self] _ in
                self?.delegate?.keyboardViewBackspace()
                self?.tick() // 지워지는 자모마다 햅틱
            }
        }
    }

    /// 햅틱 한 번
    private func tick() {
        guard hapticsEnabled else { return }
        let t0 = CACurrentMediaTime()
        if t0 - hapticBornAt > 60 { resetHaptic() }
        haptic.impactOccurred(intensity: hapticIntensity)
        haptic.prepare()
        // 햅틱 호출이 20ms 넘게 걸리면 엔진이 막힌 것 → 두 번 연속이면 새로 만든다
        let hapticMs = (CACurrentMediaTime() - t0) * 1000
        Diag.sample("hapticMs", hapticMs)
        if hapticMs > 20 { Diag.line(String(format: "⚠️ 햅틱 %.0fms", hapticMs)) }
        if CACurrentMediaTime() - t0 > 0.02 {
            slowHaptics += 1
            if slowHaptics >= 2 { resetHaptic() }
        } else {
            slowHaptics = 0
        }
    }

    /// 시스템이 나중에 붙인 제스처가 터치를 늦게 넘기지 않도록 계속 꺼 둔다
    private func disableTouchDelays() {
        var v: UIView? = self
        while let cur = v {
            cur.gestureRecognizers?.forEach { if $0.delaysTouchesBegan { $0.delaysTouchesBegan = false } }
            v = cur.superview
        }
        window?.gestureRecognizers?.forEach { if $0.delaysTouchesBegan { $0.delaysTouchesBegan = false } }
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
