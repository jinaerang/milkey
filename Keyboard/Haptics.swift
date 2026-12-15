import UIKit
import CoreHaptics

/// 키 햅틱. Core Haptics 엔진을 쓰고, iOS가 엔진을 멈추면(멈춘 이유를 진단 기록에 남김)
/// 다음 키 입력 때 다시 켠다. Core Haptics가 안 되면 UIImpactFeedbackGenerator로 대신 낸다.
final class Haptics {
    private var engine: CHHapticEngine?
    private var player: CHHapticPatternPlayer?
    private var needsStart = true
    private var fallback = UIImpactFeedbackGenerator(style: .light)
    private var failures = 0
    var intensity: Float = 0.8 { didSet { player = nil } }

    init() { build() }

    private func build() {
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else {
            Diag.line("햅틱: 기기가 Core Haptics 미지원 → 기본 햅틱 사용")
            return
        }
        do {
            let e = try CHHapticEngine()
            e.playsHapticsOnly = true
            e.isAutoShutdownEnabled = false
            e.stoppedHandler = { [weak self] reason in
                DispatchQueue.main.async {
                    self?.needsStart = true
                    self?.player = nil
                    Diag.count("hapticStopped")
                    Diag.line("⚠️ 햅틱 엔진 멈춤: \(Haptics.describe(reason))")
                }
            }
            e.resetHandler = { [weak self] in
                DispatchQueue.main.async {
                    self?.needsStart = true
                    self?.player = nil
                    Diag.count("hapticEngineReset")
                    Diag.line("⚠️ 햅틱 엔진 리셋(시스템)")
                }
            }
            engine = e
            needsStart = true
            player = nil
        } catch {
            engine = nil
            Diag.line("햅틱 엔진 생성 실패: \(error.localizedDescription)")
        }
    }

    /// 키보드가 뜰 때 호출: 엔진을 미리 켜 둔다
    func prepare() {
        if engine == nil { build() }
        start()
        fallback.prepare()
    }

    private func start() {
        guard let e = engine, needsStart else { return }
        do {
            try e.start()
            needsStart = false
        } catch {
            Diag.count("hapticStartFail")
            Diag.line("⚠️ 햅틱 엔진 시작 실패: \(error.localizedDescription)")
        }
    }

    private func makePlayer() throws -> CHHapticPatternPlayer? {
        guard let e = engine else { return nil }
        let ev = CHHapticEvent(eventType: .hapticTransient, parameters: [
            CHHapticEventParameter(parameterID: .hapticIntensity, value: intensity),
            CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.5),
        ], relativeTime: 0)
        return try e.makePlayer(with: CHHapticPattern(events: [ev], parameters: []))
    }

    /// 한 번 '톡'
    func tick() {
        if engine == nil, failures < 3 { build() }
        start()
        if let _ = engine, !needsStart {
            do {
                if player == nil { player = try makePlayer() }
                try player?.start(atTime: CHHapticTimeImmediate)
                failures = 0
                return
            } catch {
                failures += 1
                Diag.count("hapticPlayFail")
                Diag.line("⚠️ 햅틱 재생 실패(\(failures)): \(error.localizedDescription)")
                needsStart = true
                player = nil
                if failures >= 3 { engine = nil }  // 엔진을 버리고 다음에 새로 만든다
            }
        }
        fallback.impactOccurred(intensity: CGFloat(intensity))
        fallback.prepare()
    }

    static func describe(_ r: CHHapticEngine.StoppedReason) -> String {
        switch r {
        case .audioSessionInterrupt: return "오디오 세션 중단(통화·녹음·소리 재생)"
        case .applicationSuspended: return "앱 백그라운드"
        case .idleTimeout: return "유휴 시간 초과"
        case .notifyWhenFinished: return "재생 끝"
        case .engineDestroyed: return "엔진 해제"
        case .gameControllerDisconnect: return "게임 컨트롤러 끊김"
        case .systemError: return "시스템 오류"
        @unknown default: return "알 수 없음(\(r.rawValue))"
        }
    }
}
