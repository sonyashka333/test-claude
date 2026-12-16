// Swift 5 | iOS 16+ | themes shared by app preview and keyboard
import UIKit

struct KeyTheme {
    let id: String
    let name: String
    let background: UIColor
    let key: UIColor
    let specialKey: UIColor
    let text: UIColor
    let accent: UIColor

    static let all: [KeyTheme] = [
        KeyTheme(id: "midnight", name: "Midnight",
                 background: UIColor(hex: "#0F1117")!, key: UIColor(hex: "#222633")!,
                 specialKey: UIColor(hex: "#161922")!, text: .white, accent: UIColor(hex: "#5B8CFF")!),
        KeyTheme(id: "snow", name: "Snow",
                 background: UIColor(hex: "#E9ECF1")!, key: .white,
                 specialKey: UIColor(hex: "#C9CED8")!, text: UIColor(hex: "#14171F")!, accent: UIColor(hex: "#2F6BFF")!),
        KeyTheme(id: "sunset", name: "Sunset",
                 background: UIColor(hex: "#2B1630")!, key: UIColor(hex: "#4A2250")!,
                 specialKey: UIColor(hex: "#34183A")!, text: UIColor(hex: "#FFE9D6")!, accent: UIColor(hex: "#FF7A59")!),
        KeyTheme(id: "forest", name: "Forest",
                 background: UIColor(hex: "#0E1F17")!, key: UIColor(hex: "#1B3A2B")!,
                 specialKey: UIColor(hex: "#12291E")!, text: UIColor(hex: "#E3F6EA")!, accent: UIColor(hex: "#3DDC84")!),
        KeyTheme(id: "mono", name: "Mono",
                 background: .black, key: UIColor(hex: "#1C1C1E")!,
                 specialKey: UIColor(hex: "#101012")!, text: .white, accent: UIColor(hex: "#FFD60A")!),
        KeyTheme(id: "sakura", name: "Sakura",
                 background: UIColor(hex: "#FBE8EF")!, key: .white,
                 specialKey: UIColor(hex: "#F2C6D5")!, text: UIColor(hex: "#4A1F31")!, accent: UIColor(hex: "#E5527F")!)
    ]

    static func find(_ id: String) -> KeyTheme { all.first { $0.id == id } ?? all[0] }

    func withAccent(_ hex: String?) -> KeyTheme {
        guard let hex, let c = UIColor(hex: hex) else { return self }
        return KeyTheme(id: id, name: name, background: background, key: key,
                        specialKey: specialKey, text: text, accent: c)
    }
}
