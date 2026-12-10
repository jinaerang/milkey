import SwiftUI

@main
struct MilkeyApp: App {
    var body: some Scene {
        WindowGroup { ContentView() }
    }
}

struct ContentView: View {
    @State private var text = ""

    var body: some View {
        NavigationStack {
            List {
                Section("1. 키보드 켜기") {
                    Text("설정 › 일반 › 키보드 › 키보드 › 새로운 키보드 추가… › 밀키")
                    Button("설정 열기") {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    }
                    Text("추가한 뒤 입력창에서 🌐 키를 길게 눌러 ‘밀키’를 고르세요.")
                        .font(.footnote).foregroundStyle(.secondary)
                }

                Section("2. 입력 방법") {
                    guide("자음 (왼손)", [
                        "ㄱ  ↑ㅋ  ↓ㄲ",
                        "ㄷ  ↑ㅌ  ↓ㄸ",
                        "ㅂ  ↑ㅍ  ↓ㅃ",
                        "ㅅ  ↓ㅆ",
                        "ㅈ  ↑ㅊ  ↓ㅉ",
                    ])
                    guide("모음 (오른손)", [
                        "ㅣ  →ㅏ  ←ㅓ  ↑ㅗ  ↓ㅜ",
                        "ㅡ  →ㅑ  ←ㅕ  ↑ㅛ  ↓ㅠ",
                        "ㅐ  ←ㅔ  ↑ㅒ  ↓ㅖ  →ㅙ",
                        "ㅢ  →ㅘ  ←ㅝ  ↑ㅚ  ↓ㅟ",
                        "ㅞ = ㅝ 다음 ㅣ",
                    ])
                    guide("기타", [
                        ".  ↑?  ↓!  ←,  →~",
                        ",  ↑'  ↓\"  ←(  →)",
                        "스페이스 좌우로 밀기 = 커서 이동",
                        "스페이스 두 번 = 마침표",
                    ])
                }

                Section("3. 여기서 시험해 보기") {
                    TextField("입력해 보세요", text: $text, axis: .vertical)
                        .lineLimit(3...8)
                }
            }
            .navigationTitle("밀키")
        }
    }

    private func guide(_ title: String, _ lines: [String]) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.headline)
            ForEach(lines, id: \.self) { Text($0).font(.system(.body, design: .monospaced)) }
        }
        .padding(.vertical, 2)
    }
}
