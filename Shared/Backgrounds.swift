import UIKit
import ImageIO
import UniformTypeIdentifiers

/// 키보드 배경 사진 (앱과 키보드가 '앱 그룹' 폴더를 같이 쓴다)
/// 앱에서 고른 사진은 키보드 크기로 줄인 사본만 저장하고, 키보드는 그중 하나를 무작위로 띄운다.
enum Backgrounds {
    static let defaultGroup = "group.com.mykey.milkey"

    /// 실제 앱 그룹 ID. 무료 계정 서명 시 Sideloadly가 ID를 바꿀 수 있어
    /// 설치된 프로필(embedded.mobileprovision)에 적힌 값을 먼저 쓴다.
    static let groupID: String = profileGroup() ?? defaultGroup

    private static func profileGroup() -> String? {
        guard let url = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"),
              let data = try? Data(contentsOf: url),
              let s = data.range(of: Data("<?xml".utf8)),
              let e = data.range(of: Data("</plist>".utf8), in: s.lowerBound..<data.endIndex)
        else { return nil }
        let plistData = data.subdata(in: s.lowerBound..<e.upperBound)
        guard let plist = try? PropertyListSerialization.propertyList(from: plistData, format: nil) as? [String: Any],
              let ent = plist["Entitlements"] as? [String: Any],
              let groups = ent["com.apple.security.application-groups"] as? [String]
        else { return nil }
        return groups.first
    }

    /// 사진 폴더. 앱 그룹이 안 되면 nil.
    static var folder: URL? {
        guard let c = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: groupID) else { return nil }
        let d = c.appendingPathComponent("Backgrounds", isDirectory: true)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }

    static var defaults: UserDefaults? { UserDefaults(suiteName: groupID) }

    /// 배경 사진 쓰기
    static var enabled: Bool {
        get { defaults?.object(forKey: "bgEnabled") as? Bool ?? true }
        set { defaults?.set(newValue, forKey: "bgEnabled") }
    }
    /// 사진 위에서 키 불투명도 (0.3~1)
    static var keyAlpha: Double {
        get { defaults?.object(forKey: "bgKeyAlpha") as? Double ?? 0.8 }
        set { defaults?.set(newValue, forKey: "bgKeyAlpha") }
    }
    /// 사진 어둡게 (0~0.6)
    static var dim: Double {
        get { defaults?.object(forKey: "bgDim") as? Double ?? 0.15 }
        set { defaults?.set(newValue, forKey: "bgDim") }
    }

    static func list() -> [URL] {
        guard let d = folder,
              let items = try? FileManager.default.contentsOfDirectory(at: d, includingPropertiesForKeys: [.creationDateKey])
        else { return [] }
        return items.filter { $0.pathExtension.lowercased() == "jpg" }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    /// 원본 사진 데이터를 줄여서(긴 변 maxPixel) 저장. 원본은 메모리에 통째로 풀지 않는다.
    @discardableResult
    static func save(_ data: Data, maxPixel: Int = 1400) -> Bool {
        guard let d = folder, let img = downsample(data: data, maxPixel: maxPixel),
              let jpg = UIImage(cgImage: img).jpegData(compressionQuality: 0.82) else { return false }
        let stamp = String(format: "%.0f", Date().timeIntervalSince1970 * 1000)
        let name = "\(stamp)-\(UUID().uuidString.prefix(6)).jpg"
        return (try? jpg.write(to: d.appendingPathComponent(name), options: .atomic)) != nil
    }

    static func delete(_ url: URL) { try? FileManager.default.removeItem(at: url) }

    /// 저장된 사진 중 하나를 무작위로 (키보드용)
    static func randomImage(maxPixel: Int = 1400) -> UIImage? {
        guard enabled, let url = list().randomElement(), let data = try? Data(contentsOf: url),
              let img = downsample(data: data, maxPixel: maxPixel) else { return nil }
        return UIImage(cgImage: img)
    }

    static func thumbnail(_ url: URL, maxPixel: Int = 300) -> UIImage? {
        guard let data = try? Data(contentsOf: url), let img = downsample(data: data, maxPixel: maxPixel) else { return nil }
        return UIImage(cgImage: img)
    }

    private static func downsample(data: Data, maxPixel: Int) -> CGImage? {
        guard let src = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary)
        else { return nil }
        let opts: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,   // 사진 회전 반영
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel,
        ]
        return CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary)
    }
}
