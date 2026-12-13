import Foundation

/// 두벌식 조합 오토마타.
/// 현재 조합 중인 한 글자를 '입력한 자모 토큰' 목록으로 들고 있다가, 매 입력마다 다시 조립한다.
/// 토큰 단위라서 백스페이스가 자모 하나씩 지워지고, 겹받침 뒤 모음(닭+ㅏ → 달가)도 자연스럽게 처리된다.
struct HangulComposer {
    private(set) var tokens: [String] = []

    static let choList = ["ㄱ","ㄲ","ㄴ","ㄷ","ㄸ","ㄹ","ㅁ","ㅂ","ㅃ","ㅅ","ㅆ","ㅇ","ㅈ","ㅉ","ㅊ","ㅋ","ㅌ","ㅍ","ㅎ"]
    static let jungList = ["ㅏ","ㅐ","ㅑ","ㅒ","ㅓ","ㅔ","ㅕ","ㅖ","ㅗ","ㅘ","ㅙ","ㅚ","ㅛ","ㅜ","ㅝ","ㅞ","ㅟ","ㅠ","ㅡ","ㅢ","ㅣ"]
    static let jongList = ["","ㄱ","ㄲ","ㄳ","ㄴ","ㄵ","ㄶ","ㄷ","ㄹ","ㄺ","ㄻ","ㄼ","ㄽ","ㄾ","ㄿ","ㅀ","ㅁ","ㅂ","ㅄ","ㅅ","ㅆ","ㅇ","ㅈ","ㅊ","ㅋ","ㅌ","ㅍ","ㅎ"]

    /// 모음 + 모음 → 이중모음
    static let vowelCombo: [String: String] = [
        "ㅗㅏ": "ㅘ", "ㅗㅐ": "ㅙ", "ㅗㅣ": "ㅚ",
        "ㅜㅓ": "ㅝ", "ㅜㅔ": "ㅞ", "ㅜㅣ": "ㅟ",
        "ㅡㅣ": "ㅢ", "ㅘㅣ": "ㅙ", "ㅝㅣ": "ㅞ",
    ]

    /// 받침 + 받침 → 겹받침
    static let jongCombo: [String: String] = [
        "ㄱㅅ": "ㄳ", "ㄴㅈ": "ㄵ", "ㄴㅎ": "ㄶ", "ㄹㄱ": "ㄺ", "ㄹㅁ": "ㄻ", "ㄹㅂ": "ㄼ",
        "ㄹㅅ": "ㄽ", "ㄹㅌ": "ㄾ", "ㄹㅍ": "ㄿ", "ㄹㅎ": "ㅀ", "ㅂㅅ": "ㅄ",
    ]

    static func isVowel(_ s: String) -> Bool { jungList.contains(s) }
    static func isConsonant(_ s: String) -> Bool { choList.contains(s) }

    /// 토큰들이 한 글자(또는 낱자모 하나)로 조립되면 그 문자열, 안 되면 nil.
    static func render(_ t: [String]) -> String? {
        if t.isEmpty { return "" }
        var i = 0
        var cho: String? = nil
        if isConsonant(t[0]) { cho = t[0]; i = 1 }

        var jung: String? = nil
        while i < t.count, isVowel(t[i]) {
            if let j = jung {
                guard let c = vowelCombo[j + t[i]] else { return nil }
                jung = c
            } else {
                jung = t[i]
            }
            i += 1
        }

        var jong = ""
        var jongCount = 0
        while i < t.count, isConsonant(t[i]) {
            guard jung != nil, cho != nil else { return nil }
            if jongCount == 0 {
                guard jongList.contains(t[i]) else { return nil }
                jong = t[i]
            } else if jongCount == 1 {
                guard let c = jongCombo[jong + t[i]] else { return nil }
                jong = c
            } else {
                return nil
            }
            jongCount += 1
            i += 1
        }
        if i < t.count { return nil }

        guard let v = jung else { return cho }          // 자음 하나만
        guard let c = cho else { return jong.isEmpty ? v : nil } // 모음 하나만

        guard let ci = choList.firstIndex(of: c),
              let vi = jungList.firstIndex(of: v),
              let ji = jongList.firstIndex(of: jong),
              let scalar = UnicodeScalar(0xAC00 + (ci * 21 + vi) * 28 + ji) else { return nil }
        return String(Character(scalar))
    }

    /// 자모 하나 입력. commit = 확정되어 넘어가는 글자, current = 조합 중인 글자.
    mutating func input(_ s: String) -> (commit: String, current: String) {
        let candidate = tokens + [s]
        if let r = Self.render(candidate) {
            tokens = candidate
            return ("", r)
        }
        // 받침 뒤에 모음이 오면 마지막 자음을 다음 글자 초성으로 넘긴다 (간+ㅏ → 가나)
        if Self.isVowel(s), tokens.count >= 2, let last = tokens.last, Self.isConsonant(last),
           let prev = Self.render(Array(tokens.dropLast())),
           let next = Self.render([last, s]) {
            tokens = [last, s]
            return (prev, next)
        }
        let prev = Self.render(tokens) ?? tokens.joined()
        tokens = [s]
        return (prev, Self.render([s]) ?? s)
    }

    /// 조합 중인 글자에서 마지막 자모 하나 지움. 조합 중이 아니면 nil.
    mutating func backspace() -> String? {
        guard !tokens.isEmpty else { return nil }
        tokens.removeLast()
        return Self.render(tokens) ?? ""
    }

    /// ·· 키: 마지막 모음에 획 추가 (다시 누르면 원래대로)
    static let strokeMap: [String: String] = [
        "ㅏ": "ㅑ", "ㅑ": "ㅏ", "ㅓ": "ㅕ", "ㅕ": "ㅓ", "ㅗ": "ㅛ", "ㅛ": "ㅗ",
        "ㅜ": "ㅠ", "ㅠ": "ㅜ", "ㅐ": "ㅒ", "ㅒ": "ㅐ", "ㅔ": "ㅖ", "ㅖ": "ㅔ",
    ]

    /// 성공하면 새 조합 글자, 바꿀 모음이 없으면 nil
    mutating func addStroke() -> String? {
        guard let last = tokens.last, let m = Self.strokeMap[last] else { return nil }
        var t = tokens
        t[t.count - 1] = m
        guard let r = Self.render(t) else { return nil }
        tokens = t
        return r
    }

    mutating func reset() { tokens = [] }

    /// 이미 입력된 글자를 다시 조합 상태로 불러온다 (⌫로 자모 하나씩 지우기용)
    mutating func load(_ t: [String]) { tokens = t }

    /// 완성된 한글 한 글자를 입력 자모 토큰으로 분해. 한글 음절이 아니면 nil.
    /// 겹받침은 둘로 나눈다(닭 → ㄷ ㅏ ㄹ ㄱ). 이중모음은 한 번에 입력하는 키라 하나로 둔다.
    static func decompose(_ ch: Character) -> [String]? {
        guard let v = ch.unicodeScalars.first?.value, ch.unicodeScalars.count == 1,
              v >= 0xAC00, v <= 0xD7A3 else { return nil }
        let idx = Int(v - 0xAC00)
        let cho = choList[idx / (21 * 28)]
        let jung = jungList[(idx % (21 * 28)) / 28]
        let jong = jongList[idx % 28]
        var t = [cho, jung]
        if !jong.isEmpty {
            if let pair = jongCombo.first(where: { $0.value == jong })?.key {
                t += pair.map { String($0) }
            } else {
                t.append(jong)
            }
        }
        return t
    }
}
