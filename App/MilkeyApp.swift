import SwiftUI

/// 화면에 보이는 이름 (project.yml의 CFBundleDisplayName과 같이 바꾸기)
let appName = "슥슥"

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
                Section("키보드 켜기") {
                    Text("iOS 설정 › 일반 › 키보드 › 키보드 › 새로운 키보드 추가 › \(appName)")
                    Text("입력창에서 🌐 키를 길게 눌러 \(appName) 선택")
                    Text("햅틱을 쓰려면 \(appName) › '전체 접근 허용'을 켜세요. 네트워크를 쓰지 않으며 입력 내용을 저장하거나 보내지 않습니다.")
                        .font(.footnote).foregroundStyle(.secondary)
                    Button("iOS 설정 열기") {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    }
                }

                BackgroundSection()

                DiagSection()

                Section("입력해 보기") {
                    TextField("여기를 눌러 \(appName)로 입력해 보세요", text: $text, axis: .vertical)
                        .lineLimit(3...8)
                }

                Section("자음") {
                    line("누르기", "기본 자음")
                    line("위", "된소리 (ㄲ ㄸ ㅃ ㅆ ㅉ)")
                    line("좌·우", "거센소리 (ㅋ ㅌ ㅍ ㅊ)")
                    line("아래", "예사소리(ㄷ ㅂ), 숫자, 기호")
                }

                Section("모음") {
                    line("ㅢ 키", "↑ㅚ ↓ㅟ ←ㅝ →ㅘ")
                    line("ㅣ 키", "↑ㅗ ↓ㅜ ←ㅓ →ㅏ")
                    line("ㅡ 키", "↑ㅙ ↓ㅞ ←ㅔ →ㅐ · ←→ ㅖ · →← ㅒ")
                    line("·· 키", "누르면 획 추가 (ㅏ→ㅑ) · ↑ㅛ ↓ㅠ ←ㅕ →ㅑ")
                }

                Section("그 밖에") {
                    Text("⌫ 는 자모 단위로 지우고, 길게 누르면 계속 지웁니다.")
                    Text("⌫ 를 왼쪽으로 밀면 단어 하나를 지우고, 바로 오른쪽으로 밀면 되돌립니다.")
                    Text("스페이스를 좌우로 밀면 커서가 움직입니다.")
                    Text("왼쪽 아래 버튼: 한글 → 123 → 기호 → 기호2 → 이모티콘")
                    Text("ABC 키로 영어, 한 키로 한글. ⇧ 한 번은 다음 글자만, 두 번 빠르게는 Caps Lock.")
                }
            }
            .navigationTitle(appName)
        }
    }

    private func line(_ k: String, _ v: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(k).foregroundStyle(.secondary).frame(width: 64, alignment: .leading)
            Text(v)
        }
    }
}
