// Swift 5 | iOS 16+ | SwiftUI mock of the keyboard, reflects theme/wallpaper/sizes live
import SwiftUI

struct KeyboardPreview: View {
    @EnvironmentObject var store: SettingsStore

    private let rows = ["йцукенгшщзх", "фывапролдж", "ячсмитьбю"]

    var body: some View {
        let t = store.theme
        let s = store.s
        ZStack {
            Color(t.background)
            if s.useWallpaper, let url = AppGroup.wallpaperURL,
               let img = UIImage(contentsOfFile: url.path) {
                Image(uiImage: img).resizable().scaledToFill().id(store.wallpaperVersion)
                Color.black.opacity(s.wallpaperDim)
            }
            VStack(spacing: CGFloat(s.keySpacing)) {
                ForEach(rows, id: \.self) { row in
                    HStack(spacing: CGFloat(s.keySpacing)) {
                        ForEach(Array(row), id: \.self) { ch in
                            Text(String(ch))
                                .font(.system(size: 17))
                                .foregroundColor(Color(t.text))
                                .frame(maxWidth: .infinity)
                                .frame(height: CGFloat(s.keyHeight) * 0.8)
                                .background(Color(t.key).opacity(s.keyOpacity))
                                .clipShape(RoundedRectangle(cornerRadius: CGFloat(s.keyCornerRadius) * 0.8))
                        }
                    }
                }
                HStack(spacing: CGFloat(s.keySpacing)) {
                    RoundedRectangle(cornerRadius: CGFloat(s.keyCornerRadius) * 0.8)
                        .fill(Color(t.specialKey).opacity(s.keyOpacity)).frame(width: 46)
                    RoundedRectangle(cornerRadius: CGFloat(s.keyCornerRadius) * 0.8)
                        .fill(Color(t.key).opacity(s.keyOpacity))
                    RoundedRectangle(cornerRadius: CGFloat(s.keyCornerRadius) * 0.8)
                        .fill(Color(t.accent)).frame(width: 60)
                }
                .frame(height: CGFloat(s.keyHeight) * 0.8)
            }
            .padding(8)
        }
        .frame(height: 4 * CGFloat(s.keyHeight) * 0.8 + 3 * CGFloat(s.keySpacing) + 16)
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }
}
