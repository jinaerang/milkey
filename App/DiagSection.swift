import SwiftUI

/// 키보드 진단 기록 보기 (요약 + 복사)
struct DiagSection: View {
    @State private var report = ""
    @State private var copied = false

    var body: some View {
        Section {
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
            Text("키보드를 평소처럼 쓰다가 느리거나 오타·햅틱 끊김이 있으면 여기서 '전체 복사'해서 보내 주세요. 입력한 글자는 기록하지 않고 키 종류(자음/모음/기능키)와 시간만 남깁니다.")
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
