// Swift 5 | iOS 16+ | host app: settings store + entry point
import SwiftUI
import UIKit

@main
struct KeyFlowApp: App {
    @StateObject private var store = SettingsStore()
    var body: some Scene {
        WindowGroup {
            SettingsView().environmentObject(store)
        }
    }
}

final class SettingsStore: ObservableObject {
    @Published var s: KeyFlowSettings = .load() { didSet { s.save() } }
    @Published var wallpaperVersion = 0

    var theme: KeyTheme { KeyTheme.find(s.themeID).withAccent(s.customAccentHex) }

    func setWallpaper(_ img: UIImage) {
        guard let url = AppGroup.wallpaperURL else { return }
        let maxSide: CGFloat = 1400
        let k = min(1, maxSide / max(img.size.width, img.size.height))
        let size = CGSize(width: img.size.width * k, height: img.size.height * k)
        let fmt = UIGraphicsImageRendererFormat()
        fmt.scale = 1
        let out = UIGraphicsImageRenderer(size: size, format: fmt).image { _ in
            img.draw(in: CGRect(origin: .zero, size: size))
        }
        guard let data = out.jpegData(compressionQuality: 0.8) else { return }
        do { try data.write(to: url, options: .atomic) } catch { return }
        s.useWallpaper = true
        wallpaperVersion += 1
    }

    func removeWallpaper() {
        if let url = AppGroup.wallpaperURL { try? FileManager.default.removeItem(at: url) }
        s.useWallpaper = false
        wallpaperVersion += 1
    }

    var hasWallpaperFile: Bool {
        guard let url = AppGroup.wallpaperURL else { return false }
        return FileManager.default.fileExists(atPath: url.path)
    }
}
