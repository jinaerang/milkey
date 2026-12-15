import UIKit

// ─────────────────────────────────────────────────────────────
//  키 배열 정의 — 배열을 바꾸고 싶으면 이 파일의 `hangulRows`만 고치면 된다.
//  c("ㄱ", up: "ㄲ", down: "#", left: "ㅋ", right: "ㅋ")
//     → 탭: ㄱ / 위로 밀기: ㄲ / 아래: # / 왼쪽·오른쪽: ㅋ
//  자모(ㄱ~ㅎ, ㅏ~ㅣ)는 한글로 조합되고, 그 밖의 글자는 그대로 입력된다.
// ─────────────────────────────────────────────────────────────

enum Dir: Hashable { case up, down, left, right }

enum KeyboardMode: Equatable { case hangul, english, number, symbol1, symbol2, emoticon }

enum ShiftState: Equatable { case off, once, locked }

enum KeyAction: Equatable {
    case jamo(String)          // 한글 자모 (조합됨)
    case text(String)          // 그대로 입력되는 문자
    case backspace, deleteWord, undoDelete
    /// 진단 보고서 입력 / 기록 지우기 (ㅋㅋㅋ 키 왕복 밀기)
    case diagReport, diagClear
    case space, ret, shift, nextKeyboard, toggleLanguage, cycleMode, addStroke
    case none

    var displayText: String? {
        switch self {
        case .jamo(let s), .text(let s): return s
        default: return nil
        }
    }
}

enum KeyStyle { case letter, special, blank, returnKey, space }

/// 글자 키 색 구분 (자음 = 빨강 계열, 모음 = 파랑 계열)
enum KeyTint { case none, consonant, vowel }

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
    var showHints: Bool
    /// 누를 때 글자 크게 보기
    var showPreview: Bool
    /// 왕복 밀기: 그 방향으로 밀었다가 되돌아오면 입력되는 값
    var returnSwipes: [Dir: KeyAction] = [:]
    var tint: KeyTint

    init(_ label: String = "", symbol: String? = nil, tap: KeyAction, swipes: [Dir: KeyAction] = [:],
         width: CGFloat = 1, style: KeyStyle = .letter, fontSize: CGFloat? = nil,
         highlighted: Bool = false, isSpacer: Bool = false, showHints: Bool = true,
         showPreview: Bool = false, tint: KeyTint = .none) {
        self.showPreview = showPreview
        self.tint = tint
        self.label = label
        self.symbol = symbol
        self.tap = tap
        self.swipes = swipes
        self.width = width
        self.style = style
        self.fontSize = fontSize
        self.highlighted = highlighted
        self.isSpacer = isSpacer
        self.showHints = showHints
    }

    /// 처음 민 방향 firstDir, 되돌아왔으면 reversed = true
    func action(for dir: Dir?, firstDir: Dir? = nil, reversed: Bool = false) -> KeyAction {
        if reversed, let f = firstDir, let a = returnSwipes[f] { return a }
        return action(for: dir)
    }

    func action(for dir: Dir?) -> KeyAction {
        if let d = dir, let a = swipes[d] { return a }
        return tap
    }

    func previewText(for dir: Dir?) -> String? { action(for: dir).displayText }
}

enum Layouts {

    /// 스페이스 오른쪽 문구 버튼
    static let phrase = "ㅋㅋㅋ"

    // 열 너비: 자음1 | 자음2 | 빈칸 | 모음 | 오른쪽 기능열
    static let consonantW: CGFloat = 2.0
    static let gapW: CGFloat = 0.79  // 왼쪽 여백을 늘린 만큼(약 9pt) 줄임
    static let vowelW: CGFloat = 2.0
    static let sideW: CGFloat = 1.82
    static var totalW: CGFloat { consonantW * 2 + gapW + vowelW + sideW }

    // MARK: - 한글

    static let hangulRows: [[KeySpec]] = [
        [
            c("ㄱ", up: "ㄲ", down: "#", left: "ㅋ", right: "ㅋ"),
            c("ㄴ", up: "ㄸ", down: "ㄷ", left: "ㅌ", right: "ㅌ"),
            blank(),
            v("ㅢ", up: "ㅚ", down: "ㅟ", left: "ㅝ", right: "ㅘ"),
            backspace(width: sideW),
        ],
        [
            c("ㄹ", up: "^", down: "_", left: "=", right: "-"),
            c("ㅁ", up: "ㅃ", down: "ㅂ", left: "ㅍ", right: "ㅍ"),
            blank(),
            v("ㅣ", up: "ㅗ", down: "ㅜ", left: "ㅓ", right: "ㅏ"),
            side("?", up: "!", down: "*", left: "+"),
        ],
        [
            c("ㅅ", up: "ㅆ", down: "2", left: "1", right: "3"),
            c("ㅇ", up: "❤️", down: "5", left: "4", right: "6"),
            blank(),
            // ㅡ : ←ㅔ →ㅐ, 왼쪽 갔다 오른쪽으로 복귀 = ㅖ, 오른쪽 갔다 왼쪽으로 복귀 = ㅒ
            v("ㅡ", up: "ㅙ", down: "ㅞ", left: "ㅔ", right: "ㅐ", leftReturn: "ㅖ", rightReturn: "ㅒ"),
            side(".", up: "\"", down: ",", left: "'"),
        ],
        [
            c("ㅈ", up: "ㅉ", down: "~", left: "ㅊ", right: "ㅊ"),
            c("ㅎ", up: "0", down: "8", left: "7", right: "9"),
            blank(),
            // ·· : 누르면 앞 모음에 획 추가 (ㅏ→ㅑ, ㅓ→ㅕ, ㅗ→ㅛ, ㅜ→ㅠ, ㅐ→ㅒ, ㅔ→ㅖ)
            KeySpec("··", tap: .addStroke,
                    swipes: [.up: .jamo("ㅛ"), .down: .jamo("ㅠ"), .left: .jamo("ㅕ"), .right: .jamo("ㅑ")],
                    width: vowelW, fontSize: 20, showHints: false, showPreview: false, tint: .vowel),
            side("/", up: ":", down: ";", left: "@"),
        ],
    ]

    /// 오른쪽 기능열 (숫자·기호 자판에서도 그대로 사용)
    static var sideColumn: [KeySpec] { hangulRows.map { $0[$0.count - 1] } }

    // MARK: - 숫자 / 기호 / 이모티콘 (4칸 + 오른쪽 기능열)

    static let numberCells = [["1", "2", "3", "+"], ["4", "5", "6", "-"], ["7", "8", "9", "*"], [",", "0", ".", "="]]
    static let symbol1Cells = [["!", "@", "#", "$"], ["%", "^", "&", "*"], ["(", ")", "-", "_"], ["=", "+", ";", ":"]]
    static let symbol2Cells = [["[", "]", "{", "}"], ["<", ">", "\\", "|"], ["~", "`", "₩", "€"], ["•", "…", "°", "※"]]
    static let emoticonCells = [["^^", "ㅠㅠ", "ㅎㅎ", "ㅋㅋ"], ["❤️", "👍", "😂", "🙏"], ["😊", "😭", "🥰", "🔥"], ["^_^", "-_-;", "ㅇㅇ", "ㄱㄱ"]]

    static func page(_ cells: [[String]], fontSize: CGFloat = 19) -> [[KeySpec]] {
        let w = (totalW - sideW) / 4
        let side = sideColumn
        return cells.enumerated().map { i, row in
            row.map { KeySpec($0, tap: .text($0), width: w, fontSize: fontSize, tint: .consonant) } + [side[i]]
        }
    }

    // MARK: - 영어 (숫자줄 + QWERTY)

    static func englishRows(shift: ShiftState) -> [[KeySpec]] {
        func letters(_ s: String) -> [KeySpec] {
            s.map { ch in
                let t = shift == .off ? String(ch) : String(ch).uppercased()
                return KeySpec(t, tap: .text(t), fontSize: 19, tint: .consonant)
            }
        }
        let shiftSymbol: String
        switch shift {
        case .off: shiftSymbol = "shift"
        case .once: shiftSymbol = "shift.fill"
        case .locked: shiftSymbol = "capslock.fill"
        }
        return [
            "1234567890".map { KeySpec(String($0), tap: .text(String($0)), fontSize: 17) },
            letters("qwertyuiop"),
            [spacer(0.5)] + letters("asdfghjkl") + [spacer(0.5)],
            [KeySpec(symbol: shiftSymbol, tap: .shift, width: 1.5, style: .special, highlighted: shift != .off)]
                + letters("zxcvbnm") + [backspace(width: 1.5)],
        ]
    }

    // MARK: - 전체 조립

    static func cycleLabel(mode: KeyboardMode, letterMode: KeyboardMode) -> String {
        switch mode {
        case .hangul, .english: return "123"
        case .number: return "기호"
        case .symbol1: return "기호2"
        case .symbol2: return "^^"
        case .emoticon: return letterMode == .hangul ? "한글" : "ABC"
        }
    }

    static func rows(mode: KeyboardMode, letterMode: KeyboardMode, shift: ShiftState) -> [[KeySpec]] {
        let isEnglish = (mode == .english) || (mode != .hangul && letterMode == .english)
        let total: CGFloat = mode == .english ? 10 : totalW
        let unit: CGFloat = mode == .english ? 1.0 : 0.815

        // 지구본 키는 아이폰 화면 왼쪽 아래에 기본으로 있어서 뺐다
        var bottom: [KeySpec] = [
            KeySpec(cycleLabel(mode: mode, letterMode: letterMode), tap: .cycleMode,
                    width: unit * 1.25, style: .special, fontSize: 15),
            KeySpec(isEnglish ? "한" : "ABC", tap: .toggleLanguage, width: unit * 1.25, style: .special, fontSize: 15, tint: .consonant),
        ]
        // 영어 자판에서는 ㅋㅋㅋ 대신 .com
        let phraseText = isEnglish ? ".com" : phrase
        var phraseKey = KeySpec(phraseText, tap: .text(phraseText),
                                swipes: [.up: .text(phraseText), .down: .text(phraseText)],
                                width: unit * 1.35, style: .special,
                                fontSize: 14, showHints: false, tint: .consonant)
        // 위로 밀었다 되돌리면 진단 보고서 입력, 아래로 밀었다 되돌리면 기록 지우기
        phraseKey.returnSwipes = [.up: .diagReport, .down: .diagClear]
        let returnKey = KeySpec(symbol: "arrow.turn.down.left", tap: .ret, width: unit * 1.75,
                                style: .returnKey)
        let used = bottom.reduce(0) { $0 + $1.width } + phraseKey.width + returnKey.width
        bottom.append(KeySpec(symbol: "space", tap: .space, width: max(total - used, 1), style: .space))
        bottom.append(phraseKey)
        bottom.append(returnKey)

        let body: [[KeySpec]]
        switch mode {
        case .hangul: body = hangulRows
        case .english: body = englishRows(shift: shift)
        case .number: body = page(numberCells)
        case .symbol1: body = page(symbol1Cells)
        case .symbol2: body = page(symbol2Cells)
        case .emoticon: body = page(emoticonCells, fontSize: 17)
        }
        return body + [bottom]
    }

    // MARK: - 헬퍼

    /// 자모면 조합 입력, 아니면 문자 그대로
    static func act(_ s: String) -> KeyAction {
        HangulComposer.isConsonant(s) || HangulComposer.isVowel(s) ? .jamo(s) : .text(s)
    }

    static func swipes(up: String?, down: String?, left: String?, right: String?) -> [Dir: KeyAction] {
        var s: [Dir: KeyAction] = [:]
        if let up = up { s[.up] = act(up) }
        if let down = down { s[.down] = act(down) }
        if let left = left { s[.left] = act(left) }
        if let right = right { s[.right] = act(right) }
        return s
    }

    /// 자음 키 (밀기 힌트 표시)
    static func c(_ tap: String, up: String? = nil, down: String? = nil,
                  left: String? = nil, right: String? = nil) -> KeySpec {
        KeySpec(tap, tap: act(tap), swipes: swipes(up: up, down: down, left: left, right: right),
                width: consonantW, fontSize: 20, showHints: false, showPreview: false, tint: .consonant)
    }

    /// 모음 키 (힌트 숨김)
    static func v(_ tap: String, up: String? = nil, down: String? = nil,
                  left: String? = nil, right: String? = nil,
                  upReturn: String? = nil, downReturn: String? = nil,
                  leftReturn: String? = nil, rightReturn: String? = nil) -> KeySpec {
        var k = KeySpec(tap, tap: act(tap), swipes: swipes(up: up, down: down, left: left, right: right),
                        width: vowelW, fontSize: 20, showHints: false, showPreview: false, tint: .vowel)
        k.returnSwipes = swipes(up: upReturn, down: downReturn, left: leftReturn, right: rightReturn)
        return k
    }

    /// 오른쪽 기능열 문장부호 키
    static func side(_ tap: String, up: String? = nil, down: String? = nil,
                     left: String? = nil, right: String? = nil) -> KeySpec {
        KeySpec(tap, tap: .text(tap), swipes: swipes(up: up, down: down, left: left, right: right),
                width: sideW, style: .special, fontSize: 19, tint: .consonant)
    }

    static func blank() -> KeySpec {
        KeySpec(tap: .none, width: gapW, style: .blank)
    }

    /// ⌫ : 탭 = 자모 하나 지우기, 길게 = 연속, ← 밀기 = 단어 지우기, → 밀기 = 되돌리기
    static func backspace(width: CGFloat) -> KeySpec {
        KeySpec(symbol: "delete.left.fill", tap: .backspace,
                swipes: [.left: .deleteWord, .right: .undoDelete],
                width: width, style: .special, showHints: false, tint: .consonant)
    }

    static func spacer(_ w: CGFloat) -> KeySpec {
        KeySpec(tap: .none, width: w, isSpacer: true)
    }
}
