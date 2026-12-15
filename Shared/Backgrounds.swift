import UIKit
import ImageIO

/// 키보드 배경 사진. 앱에서 고른 사진을 키보드 크기로 줄인 사본만 저장하고,
/// 키보드는 열릴 때마다 그중 하나를 무작위로 띄운다.
///
/// 저장소: 앱 그룹 폴더가 되면 그걸 쓰고, 안 되면(무료 계정 서명) 같은 서명 팀끼리
/// 공유되는 '이름 붙은 대지(UIPasteboard)'에 저장한다. 키보드는 '전체 접근 허용'이 필요.
enum Backgrounds {
    static let defaultGroup = "group.com.mykey.milkey"
    static let imagesBoard = "com.mykey.milkey.backgrounds"
    static let settingsBoard = "com.mykey.milkey.bgsettings"
    static let jpegType = "public.jpeg"
    static let settingsType = "com.mykey.milkey.settings"

    /// 실제 앱 그룹 ID (설치된 프로필에 적힌 값 우선)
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

    /// 앱 그룹 폴더. 안 되면 nil.
    static let folder: URL? = {
        guard let c = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: groupID) else { return nil }
        let d = c.appendingPathComponent("Backgrounds", isDirectory: true)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }()

    /// 앱 화면에 보여줄 저장 방식
    static var storageName: String { folder != nil ? "앱 그룹 폴더" : "공유 대지" }

    // MARK: 설정

    private static func settings() -> [String: Any] {
        if folder != nil { return UserDefaults(suiteName: groupID)?.dictionary(forKey: "bg") ?? [:] }
        guard let pb = UIPasteboard(name: UIPasteboard.Name(settingsBoard), create: false),
              let d = pb.data(forPasteboardType: settingsType),
              let dict = try? PropertyListSerialization.propertyList(from: d, format: nil) as? [String: Any]
        else { return [:] }
        return dict
    }

    private static func setSetting(_ key: String, _ value: Any) {
        var s = settings()
        s[key] = value
        if folder != nil { UserDefaults(suiteName: groupID)?.set(s, forKey: "bg"); return }
        guard let pb = UIPasteboard(name: UIPasteboard.Name(settingsBoard), create: true),
              let d = try? PropertyListSerialization.data(fromPropertyList: s, format: .binary, options: 0) else { return }
        pb.setData(d, forPasteboardType: settingsType)
    }

    /// 배경 사진 쓰기
    static var enabled: Bool {
        get { settings()["enabled"] as? Bool ?? true }
        set { setSetting("enabled", newValue) }
    }
    /// 사진 위에서 키 불투명도 (0.3~1)
    static var keyAlpha: Double {
        get { settings()["keyAlpha"] as? Double ?? 0.8 }
        set { setSetting("keyAlpha", newValue) }
    }
    /// 사진 어둡게 (0~0.6)
    static var dim: Double {
        get { settings()["dim"] as? Double ?? 0.15 }
        set { setSetting("dim", newValue) }
    }
    /// 밀기로 인식하는 최소 거리(pt). 작을수록 짧게 밀어도 인식, 클수록 탭이 밀기로 잘못 읽히는 일이 줄어듦
    static var swipeThreshold: Double {
        get { settings()["swipe"] as? Double ?? 17 }
        set { setSetting("swipe", newValue) }
    }

    // MARK: 사진

    private static func files() -> [URL] {
        guard let d = folder,
              let items = try? FileManager.default.contentsOfDirectory(at: d, includingPropertiesForKeys: nil)
        else { return [] }
        return items.filter { $0.pathExtension.lowercased() == "jpg" }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    private static var board: UIPasteboard? {
        UIPasteboard(name: UIPasteboard.Name(imagesBoard), create: true)
    }

    private static func boardImages() -> [Data] {
        guard let pb = board, pb.numberOfItems > 0 else { return [] }
        return pb.data(forPasteboardType: jpegType, inItemSet: IndexSet(0..<pb.numberOfItems)) ?? []
    }

    /// 저장된 사진 전부 (앱 화면용)
    static func all() -> [Data] {
        if folder != nil { return files().compactMap { try? Data(contentsOf: $0) } }
        return boardImages()
    }

    static var count: Int {
        folder != nil ? files().count : (board?.numberOfItems ?? 0)
    }

    /// 원본 사진 데이터를 줄여서(긴 변 maxPixel) 저장
    @discardableResult
    static func save(_ data: Data, maxPixel: Int = 1400) -> Bool {
        guard let img = downsample(data: data, maxPixel: maxPixel),
              let jpg = UIImage(cgImage: img).jpegData(compressionQuality: 0.8) else { return false }
        if let d = folder {
            let stamp = String(format: "%.0f", Date().timeIntervalSince1970 * 1000)
            let name = "\(stamp)-\(UUID().uuidString.prefix(6)).jpg"
            return (try? jpg.write(to: d.appendingPathComponent(name), options: .atomic)) != nil
        }
        guard let pb = board else { return false }
        let items: [[String: Any]] = (boardImages() + [jpg]).map { [jpegType: $0] }
        pb.setItems(items, options: [:])
        return true
    }

    static func delete(at index: Int) {
        if folder != nil {
            let f = files()
            if f.indices.contains(index) { try? FileManager.default.removeItem(at: f[index]) }
            return
        }
        guard let pb = board else { return }
        var imgs = boardImages()
        guard imgs.indices.contains(index) else { return }
        imgs.remove(at: index)
        pb.setItems(imgs.map { [jpegType: $0] as [String: Any] }, options: [:])
    }

    /// 저장된 사진 중 하나를 무작위로 (키보드용, 하나만 읽는다)
    static func randomImage(maxPixel: Int = 1400) -> UIImage? {
        guard enabled else { return nil }
        let data: Data?
        if folder != nil {
            data = files().randomElement().flatMap { try? Data(contentsOf: $0) }
        } else {
            guard let pb = UIPasteboard(name: UIPasteboard.Name(imagesBoard), create: false),
                  pb.numberOfItems > 0 else { return nil }
            let i = Int.random(in: 0..<pb.numberOfItems)
            data = pb.data(forPasteboardType: jpegType, inItemSet: IndexSet(integer: i))?.first
        }
        guard let d = data, let img = downsample(data: d, maxPixel: maxPixel) else { return nil }
        return UIImage(cgImage: img)
    }

    static func thumbnail(_ data: Data, maxPixel: Int = 300) -> UIImage? {
        downsample(data: data, maxPixel: maxPixel).map { UIImage(cgImage: $0) }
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
