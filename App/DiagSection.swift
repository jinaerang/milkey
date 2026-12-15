import SwiftUI

/// 키보드 진단 기록 보기 (요약 + 복사)
struct DiagSection: View {
    @State private var report = ""
    @State private var copied = false
    @State private var swipe = Backgrounds.swipeThreshold

    var body: some View {
        Section {
            VStack(alignment: .leading) {
                Text("밀기 인식 거리 \(Int(swipe))pt")
                Slider(value: $swipe, in: 12...26, step: 1)
                    .onChange(of: swipe) { Backgrounds.swipeThreshold = $0 }
                Text("짧게 민 게 탭으로 들어가면 줄이고(예: 우→이), 탭이 밀기로 들어가면 늘리세요(예: 이→우). 키보드를 다시 열면 적용됩니다.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Text(summary)
                .font(.system(size: 11, design: .monospaced))
                .textSelection(.enabled)
            HStack {
                Button("새로고침") { load() }
                Spacer()
                Button(copied ? "복사됨" : "전체 복사") {
                    UIPasteboard.general.string = report
                    copied = true
                }
                Spacer()
                Button("초기화", role: .destructive) {
                    Diag.clear()
                    load()
                }
            }
            .buttonStyle(.borderless)
        } header: {
            Text("진단 기록")
        } footer: {
            Text("오타 분석을 위해 최근 입력 자모가 키보드 안에 기록됩니다(이 아이폰에만 보관). 보고서는 메모 앱에서 ㅋㅋㅋ 키를 위로 밀었다 되돌리면 입력되고, 아래로 밀었다 되돌리면 지워집니다.")
        }
        .onAppear(perform: load)
    }

    /// 화면에는 요약 부분만
    private var summary: String {
        report.components(separatedBy: "\n\n[최근 기록]").first ?? report
    }

    private func load() {
        Diag.prepareBoard()
        report = Diag.report()
        copied = false
    }
}
