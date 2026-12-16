// Swift 5 | iOS 16+ | shared by app and keyboard extension
import Foundation
import UIKit

enum AppGroup {
    static let id = "group.com.example.keyflow"
    static var defaults: UserDefaults { UserDefaults(suiteName: id) ?? .standard }
    static var containerURL: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: id)
    }
    static var wallpaperURL: URL? { containerURL?.appendingPathComponent("wallpaper.jpg") }
}

struct KeyFlowSettings: Codable, Equatable {
    var themeID: String = "midnight"
    var customAccentHex: String? = nil
    var useWallpaper: Bool = false
    var wallpaperDim: Double = 0.35          // 0...0.8 dark overlay over wallpaper
    var keyOpacity: Double = 0.85            // 0.3...1
    var keyCornerRadius: Double = 8          // 0...20
    var keyHeight: Double = 44               // 36...56
    var keySpacing: Double = 6               // 3...10
    var haptics: Bool = true
    var clickSound: Bool = true
    var autocorrect: Bool = true
    var layoutSwapFix: Bool = true           // "ghbdtn" -> "привет"
    var autoCapitalize: Bool = true
    var doubleSpacePeriod: Bool = true
    var showSuggestions: Bool = true
    var showKeyPopup: Bool = true
    var swipeToDeleteWord: Bool = true
    var translateTarget: String = "en"       // Google Translate language code
    var translateSource: String = "auto"
    var enabledLayouts: [String] = ["ru", "en"]
    var snippets: [String] = ["Спасибо!", "Скоро буду", "Позвоню позже"]

    private static let key = "keyflow.settings.v1"

    static func load() -> KeyFlowSettings {
        guard let data = AppGroup.defaults.data(forKey: key),
              let s = try? JSONDecoder().decode(KeyFlowSettings.self, from: data) else { return KeyFlowSettings() }
        return s
    }

    func save() {
        if let data = try? JSONEncoder().encode(self) {
            AppGroup.defaults.set(data, forKey: Self.key)
        }
    }
}

/// Clipboard history stored in the shared container (keyboard-only feature, needs Full Access to read the pasteboard).
enum ClipboardStore {
    private static let key = "keyflow.clipboard.v1"
    static let limit = 30

    static func items() -> [String] { AppGroup.defaults.stringArray(forKey: key) ?? [] }

    static func add(_ text: String) {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty, t.count <= 2000 else { return }
        var list = items().filter { $0 != t }
        list.insert(t, at: 0)
        AppGroup.defaults.set(Array(list.prefix(limit)), forKey: key)
    }

    static func remove(at index: Int) {
        var list = items()
        guard list.indices.contains(index) else { return }
        list.remove(at: index)
        AppGroup.defaults.set(list, forKey: key)
    }

    static func clear() { AppGroup.defaults.removeObject(forKey: key) }
}

extension UIColor {
    convenience init?(hex: String) {
        var s = hex.trimmingCharacters(in: .whitespaces)
        if s.hasPrefix("#") { s.removeFirst() }
        guard s.count == 6, let v = UInt32(s, radix: 16) else { return nil }
        self.init(red: CGFloat((v >> 16) & 0xFF) / 255,
                  green: CGFloat((v >> 8) & 0xFF) / 255,
                  blue: CGFloat(v & 0xFF) / 255, alpha: 1)
    }

    var hexString: String {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        getRed(&r, green: &g, blue: &b, alpha: &a)
        return String(format: "#%02X%02X%02X", Int(r * 255), Int(g * 255), Int(b * 255))
    }
}
