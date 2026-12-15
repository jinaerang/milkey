import UIKit

/// 진단 기록. 키보드가 키 입력 지연·밀기 거리·햅틱 시간·메인 스레드 멈춤·조합 끊김을 모아
/// 키보드 자신의 저장소에 보관한다. 오타 분석을 위해 최근 400개 입력의 자모도 남긴다
/// (이 아이폰 안에만, ㅋㅋㅋ 키 왕복 밀기로 지울 수 있음).
enum Diag {
    static let boardName = "com.mykey.milkey.diag"
    static let type = "com.mykey.milkey.diag.plist"
    static let maxSamples = 2000
    static let maxLines = 400

    private static var loaded = false
    private static var counters: [String: Double] = [:]
    private static var samples: [String: [Double]] = [:]
    private static var lines: [String] = []
    private static var since: Double = Date().timeIntervalSince1970
    private static var dirty = false

    private static let timeFmt: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "MM-dd HH:mm:ss.SSS"
        return f
    }()

    // MARK: 기록 (키보드, 메인 스레드)

    private static func ensureLoaded() {
        guard !loaded else { return }
        loaded = true
        if let d = readLocal() ?? read() {
            counters = d["counters"] as? [String: Double] ?? [:]
            samples = d["samples"] as? [String: [Double]] ?? [:]
            lines = d["lines"] as? [String] ?? []
            since = d["since"] as? Double ?? since
        }
    }

    static func count(_ key: String, _ by: Double = 1) {
        ensureLoaded()
        counters[key, default: 0] += by
        dirty = true
    }

    static func set(_ key: String, _ v: Double) {
        ensureLoaded()
        counters[key] = v
        dirty = true
    }

    static func max(_ key: String, _ v: Double) {
        ensureLoaded()
        counters[key] = Swift.max(counters[key] ?? 0, v)
        dirty = true
    }

    static func sample(_ key: String, _ v: Double) {
        ensureLoaded()
        var a = samples[key] ?? []
        a.append((v * 10).rounded() / 10)
        if a.count > maxSamples { a.removeFirst(a.count - maxSamples) }
        samples[key] = a
        dirty = true
    }

    static func line(_ s: String) {
        ensureLoaded()
        lines.append(timeFmt.string(from: Date()) + " " + s)
        if lines.count > maxLines { lines.removeFirst(lines.count - maxLines) }
        dirty = true
    }

    /// 앱 메모리 사용량(MB)
    static func memoryMB() -> Double {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
        let r = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
            }
        }
        return r == KERN_SUCCESS ? Double(info.phys_footprint) / 1_048_576 : 0
    }

    private static func snapshot() -> [String: Any] {
        ["counters": counters, "samples": samples, "lines": lines, "since": since]
    }

    /// 키보드 자신의 저장소(키보드 → 앱 대지 쓰기가 막혀 있어 여기에 보관)
    private static func readLocal() -> [String: Any]? {
        guard let d = UserDefaults.standard.data(forKey: "diag"), !d.isEmpty else { return nil }
        return try? PropertyListSerialization.propertyList(from: d, format: nil) as? [String: Any]
    }

    /// 키보드에서: 지금까지의 진단 보고서
    static func localReport() -> String {
        ensureLoaded()
        return report(snapshot())
    }

    /// 키보드에서: 기록 지우기
    static func clearLocal() {
        counters = [:]; samples = [:]; lines = []
        since = Date().timeIntervalSince1970
        loaded = true
        UserDefaults.standard.removeObject(forKey: "diag")
    }

    /// 바뀐 게 있으면 저장 (UIPasteboard는 메인 스레드에서)
    static func flush() {
        guard dirty else { return }
        dirty = false
        guard let data = try? PropertyListSerialization.data(fromPropertyList: snapshot(), format: .binary, options: 0)
        else { return }
        UserDefaults.standard.set(data, forKey: "diag")
        let pb = UIPasteboard(name: UIPasteboard.Name(boardName), create: true)
        pb?.setData(data, forPasteboardType: type)
        lastFlushOK = pb != nil
    }

    /// 마지막 저장 성공 여부 (키보드 쪽 확인용)
    private(set) static var lastFlushOK = false

    /// 앱이 켜질 때 대지를 미리 만들어 둔다 (키보드는 쓰기만)
    static func prepareBoard() {
        _ = UIPasteboard(name: UIPasteboard.Name(boardName), create: true)
    }

    /// 앱 화면용 상태 한 줄
    static func boardStatus() -> String {
        guard let pb = UIPasteboard(name: UIPasteboard.Name(boardName), create: false) else { return "대지 없음" }
        let size = pb.data(forPasteboardType: type)?.count ?? 0
        return "대지 있음 · 항목 \(pb.numberOfItems) · \(size)바이트 · 변경 \(pb.changeCount)"
    }

    // MARK: 메인 스레드 멈춤 감시

    private static var watchdog: DispatchSourceTimer?
    private static var stallUntil: CFTimeInterval = 0
    private static var flushTimer: Timer?

    static func start() {
        ensureLoaded()
        guard watchdog == nil else { return }
        let t = DispatchSource.makeTimerSource(queue: .global(qos: .utility))
        t.schedule(deadline: .now() + 0.25, repeating: 0.25)
        t.setEventHandler {
            let sent = CACurrentMediaTime()
            DispatchQueue.main.async {
                let now = CACurrentMediaTime()
                let d = now - sent
                guard d > 0.1, sent >= stallUntil else { return }
                stallUntil = now
                count("stall")
                sample("stallMs", d * 1000)
                line(String(format: "⚠️ 멈춤 %.0fms", d * 1000))
            }
        }
        t.resume()
        watchdog = t
        flushTimer = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { _ in flush() }
    }

    static func stop() {
        watchdog?.cancel()
        watchdog = nil
        flushTimer?.invalidate()
        flushTimer = nil
        flush()
    }

    // MARK: 읽기·요약 (앱)

    static func read() -> [String: Any]? {
        guard let pb = UIPasteboard(name: UIPasteboard.Name(boardName), create: false),
              let d = pb.data(forPasteboardType: type),
              let dict = try? PropertyListSerialization.propertyList(from: d, format: nil) as? [String: Any]
        else { return nil }
        return dict
    }

    static func clear() {
        counters = [:]; samples = [:]; lines = []
        since = Date().timeIntervalSince1970
        UIPasteboard(name: UIPasteboard.Name(boardName), create: true)?
            .setData(Data(), forPasteboardType: type)
    }

    static func report() -> String {
        guard let d = read() else {
            return "키보드 → 앱 전달이 막혀 있어 여기선 못 봅니다.\n메모 앱에서 슥슥 키보드의 ㅋㅋㅋ 키를 위로 밀었다가 되돌리면 보고서가 입력됩니다.\n(아래로 밀었다 되돌리면 기록 초기화)\n" + boardStatus()
        }
        return report(d)
    }

    static func report(_ d: [String: Any]) -> String {
        let c = d["counters"] as? [String: Double] ?? [:]
        let s = d["samples"] as? [String: [Double]] ?? [:]
        let ls = d["lines"] as? [String] ?? []
        let sinceDate = Date(timeIntervalSince1970: d["since"] as? Double ?? 0)
        func n(_ k: String) -> Int { Int(c[k] ?? 0) }
        func stat(_ k: String) -> String {
            guard let a = s[k], !a.isEmpty else { return "-" }
            let sorted = a.sorted()
            let avg = a.reduce(0, +) / Double(a.count)
            let p95 = sorted[Swift.min(sorted.count - 1, Int(Double(sorted.count) * 0.95))]
            return String(format: "평균 %.0f / 95%% %.0f / 최대 %.0f (n=%d)", avg, p95, sorted.last!, a.count)
        }
        func over(_ k: String, _ t: Double) -> Int { s[k]?.filter { $0 > t }.count ?? 0 }
        func hist(_ k: String, _ edges: [Double]) -> String {
            guard let a = s[k], !a.isEmpty else { return "-" }
            var parts: [String] = []
            var lo = 0.0
            for e in edges {
                parts.append("\(Int(lo))-\(Int(e)):\(a.filter { $0 >= lo && $0 < e }.count)")
                lo = e
            }
            parts.append("\(Int(lo))+:\(a.filter { $0 >= lo }.count)")
            return parts.joined(separator: " ")
        }
        let f = DateFormatter(); f.dateFormat = "MM-dd HH:mm"
        var out = """
        [슥슥 진단] \(f.string(from: sinceDate)) 부터
        키보드 열림 \(n("opens"))회 · 키 입력 \(n("keys"))회 · 전체접근 꺼짐 \(n("noFullAccess"))회
        손 뗌→입력 대기(ms): \(stat("waitMs")) · 50ms 넘음 \(over("waitMs", 50))회
        누름→입력(ms): \(stat("pressMs"))
        터치 전달 지연(ms): \(stat("deliverMs")) · 30ms 넘음 \(over("deliverMs", 30))회
        입력 없이 끝난 터치: \(n("noOutput"))회
        메인 멈춤(100ms+): \(n("stall"))회 · \(stat("stallMs"))
        햅틱 호출(ms): \(stat("hapticMs")) · 20ms 넘음 \(over("hapticMs", 20))회 · 엔진 준비 \(n("hapticReset"))회 · 엔진 멈춤 \(n("hapticStopped"))회 · 시스템 리셋 \(n("hapticEngineReset"))회 · 시작 실패 \(n("hapticStartFail"))회 · 재생 실패 \(n("hapticPlayFail"))회 · 햅틱 꺼진 채 입력 \(n("hapticOff"))회
        탭 손가락 이동(pt): \(hist("tapMove", [6, 12, 18]))
        밀기 거리(pt): \(hist("swipeDist", [24, 30, 40]))
        조합 끊김: 외부변경 \(n("resetExternal"))회 · 전송감지 \(n("resetStale"))회
        터치 정리: 사라진 터치 \(n("purged"))회 · 취소 \(n("cancelled"))회
        메모리(MB): 최근 \(String(format: "%.1f", c["memLast"] ?? 0)) / 최대 \(String(format: "%.1f", c["memMax"] ?? 0))
        """
        out += "\n\n[최근 기록]\n" + ls.suffix(150).joined(separator: "\n")
        return out
    }
}
