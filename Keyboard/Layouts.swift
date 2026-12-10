import UIKit

// ─────────────────────────────────────────────────────────────
//  키 배열 정의 — 배열을 바꾸고 싶으면 이 파일의 `hangulLetters`만 고치면 된다.
//  j("ㄱ", up: "ㅋ", down: "ㄲ")  →  탭: ㄱ / 위로 밀기: ㅋ / 아래로 밀기: ㄲ
//  left: / right: 도 같은 방식.
// ─────────────────────────────────────────────────────────────

enum Dir: Hashable { case up, down, left, right }

enum KeyboardMode: Equatable { case hangul, english, number, symbol }

enum ShiftState: Equatable { case off, once, locked }

enum KeyAction: Equatable {
    case jamo(String)          // 한글 자모 (조합됨)
    case text(String)          // 그대로 입력되는 문자
    case backspace, space, ret, shift, nextKeyboard, toggleLanguage
    case mode(KeyboardMode)
    case none

    var displayText: String? {
        switch self {
        case .jamo(let s), .text(let s): return s
        default: return nil
        }
    }
}

enum KeyStyle { case letter, special, returnKey, space }

struct KeySpec {
    var label: String
    var symbol: String?
    var tap: KeyAction
    var swipes: [Dir: KeyAction]
    var width: CGFloat
    var style: KeyStyle
    var fontSize: CGFloat?
    var highlighted: Bool
    var isSpacer: Bool

    init(_ label: String = "", symbol: String? = nil, tap: KeyAction, swipes: [Dir: KeyAction] = [:],
         width: CGFloat = 1, style: KeyStyle = .letter, fontSize: CGFloat? = nil,
         highlighted: Bool = false, isSpacer: Bool = false) {
        self.label = label
        self.symbol = symbol
        self.tap = tap
        self.swipes = swipes
        self.width = width
        self.style = style
        self.fontSize = fontSize
        self.highlighted = highlighted
        self.isSpacer = isSpacer
    }

    func action(for dir: Dir?) -> KeyAction {
        if let d = dir, let a = swipes[d] { return a }
        return tap
    }

    func previewText(for dir: Dir?) -> String? { action(for: dir).displayText }
}

enum Layouts {

    // MARK: - 한글 (딩굴 방식 초안: 왼손 자음 4열, 오른손 모음 2열)

    static let hangulLetters: [[KeySpec]] = [
        [
            j("ㄱ", up: "ㅋ", down: "ㄲ"),
            j("ㄴ"),
            j("ㄷ", up: "ㅌ", down: "ㄸ"),
            j("ㄹ"),
            j("ㅣ", up: "ㅗ", down: "ㅜ", left: "ㅓ", right: "ㅏ"),
            j("ㅡ", up: "ㅛ", down: "ㅠ", left: "ㅕ", right: "ㅑ"),
        ],
        [
            j("ㅁ"),
            j("ㅂ", up: "ㅍ", down: "ㅃ"),
            j("ㅅ", down: "ㅆ"),
            j("ㅇ"),
            j("ㅐ", up: "ㅒ", down: "ㅖ", left: "ㅔ", right: "ㅙ"),
            j("ㅢ", up: "ㅚ", down: "ㅟ", left: "ㅝ", right: "ㅘ"),
        ],
        [
            j("ㅈ", up: "ㅊ", down: "ㅉ"),
            j("ㅎ"),
            p(".", up: "?", down: "!", left: ",", right: "~"),
            p(",", up: "'", down: "\"", left: "(", right: ")"),
            backspace(width: 2),
        ],
    ]

    // MARK: - 영어

    static func englishLetters(shift: ShiftState) -> [[KeySpec]] {
        func letters(_ s: String) -> [KeySpec] {
            s.map { ch in
                let t = shift == .off ? String(ch) : String(ch).uppercased()
                return KeySpec(t, tap: .text(t), fontSize: 23)
            }
        }
        let shiftSymbol: String
        switch shift {
        case .off: shiftSymbol = "shift"
        case .once: shiftSymbol = "shift.fill"
        case .locked: shiftSymbol = "capslock.fill"
        }
        return [
            letters("qwertyuiop"),
            [spacer(0.5)] + letters("asdfghjkl") + [spacer(0.5)],
            [KeySpec(symbol: shiftSymbol, tap: .shift, width: 1.5, style: .special, highlighted: shift != .off)]
                + letters("zxcvbnm") + [backspace(width: 1.5)],
        ]
    }

    // MARK: - 숫자 / 기호 (iOS 기본 배열)

    static let numberLetters: [[KeySpec]] = [
        texts("1234567890"),
        texts("-/:;()₩&@\""),
        [KeySpec("#+=", tap: .mode(.symbol), width: 1.5, style: .special, fontSize: 16)]
            + texts(".,?!'", width: 1.4) + [backspace(width: 1.5)],
    ]

    static let symbolLetters: [[KeySpec]] = [
        texts("[]{}#%^*+="),
        texts("_\\|~<>$£¥•"),
        [KeySpec("123", tap: .mode(.number), width: 1.5, style: .special, fontSize: 16)]
            + texts(".,?!'", width: 1.4) + [backspace(width: 1.5)],
    ]

    // MARK: - 전체 조립

    static func rows(mode: KeyboardMode, letterMode: KeyboardMode, shift: ShiftState,
                     returnLabel: String, returnBlue: Bool, showGlobe: Bool) -> [[KeySpec]] {
        let ret = KeySpec(returnLabel, tap: .ret, style: returnBlue ? .returnKey : .special,
                          fontSize: 16, highlighted: returnBlue)
        func bottom(total: CGFloat, leading: [KeySpec], returnWidth: CGFloat, globeWidth: CGFloat) -> [KeySpec] {
            var keys = leading
            if showGlobe {
                keys.append(KeySpec(symbol: "globe", tap: .nextKeyboard, width: globeWidth, style: .special))
            }
            var r = ret
            r.width = returnWidth
            let used = keys.reduce(0) { $0 + $1.width } + returnWidth
            keys.append(KeySpec("스페이스", tap: .space, width: max(total - used, 1), style: .space, fontSize: 16))
            keys.append(r)
            return keys
        }

        switch mode {
        case .hangul:
            return hangulLetters + [bottom(total: 6, leading: [
                KeySpec("123", tap: .mode(.number), style: .special, fontSize: 16),
                KeySpec("ABC", tap: .toggleLanguage, style: .special, fontSize: 16),
            ], returnWidth: 1.5, globeWidth: 1)]
        case .english:
            return englishLetters(shift: shift) + [bottom(total: 10, leading: [
                KeySpec("123", tap: .mode(.number), width: 1.25, style: .special, fontSize: 16),
                KeySpec("한", tap: .toggleLanguage, width: 1.25, style: .special, fontSize: 16),
            ], returnWidth: 2.5, globeWidth: 1.25)]
        case .number, .symbol:
            let back = KeySpec(letterMode == .hangul ? "가" : "ABC", tap: .mode(letterMode),
                               width: 1.25, style: .special, fontSize: 16)
            let body = mode == .number ? numberLetters : symbolLetters
            return body + [bottom(total: 10, leading: [back], returnWidth: 2.5, globeWidth: 1.25)]
        }
    }

    // MARK: - 헬퍼

    /// 한글 자모 키
    static func j(_ tap: String, up: String? = nil, down: String? = nil,
                  left: String? = nil, right: String? = nil) -> KeySpec {
        var s: [Dir: KeyAction] = [:]
        if let up = up { s[.up] = .jamo(up) }
        if let down = down { s[.down] = .jamo(down) }
        if let left = left { s[.left] = .jamo(left) }
        if let right = right { s[.right] = .jamo(right) }
        return KeySpec(tap, tap: .jamo(tap), swipes: s, fontSize: 24)
    }

    /// 문장부호 키 (밀기 가능)
    static func p(_ tap: String, up: String? = nil, down: String? = nil,
                  left: String? = nil, right: String? = nil) -> KeySpec {
        var s: [Dir: KeyAction] = [:]
        if let up = up { s[.up] = .text(up) }
        if let down = down { s[.down] = .text(down) }
        if let left = left { s[.left] = .text(left) }
        if let right = right { s[.right] = .text(right) }
        return KeySpec(tap, tap: .text(tap), swipes: s, fontSize: 24)
    }

    static func texts(_ s: String, width: CGFloat = 1) -> [KeySpec] {
        s.map { KeySpec(String($0), tap: .text(String($0)), width: width, fontSize: 22) }
    }

    static func backspace(width: CGFloat) -> KeySpec {
        KeySpec(symbol: "delete.left", tap: .backspace, width: width, style: .special)
    }

    static func spacer(_ w: CGFloat) -> KeySpec {
        KeySpec(tap: .none, width: w, isSpacer: true)
    }
}
