// Swift 5 | iOS 16+ | host app settings UI
import SwiftUI
import PhotosUI

struct SettingsView: View {
    @EnvironmentObject var store: SettingsStore
    @State private var pickerItem: PhotosPickerItem?
    @State private var testText = ""
    @State private var newSnippet = ""

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    KeyboardPreview().listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
                }

                Section("Подключение") {
                    Text("1. Настройки → Основные → Клавиатура → Клавиатуры → Новые клавиатуры → KeyFlow.\n2. Откройте KeyFlow и включите «Разрешить полный доступ»: он нужен для перевода, буфера и вибрации.\n3. В любом поле зажмите 🌐 и выберите KeyFlow.")
                        .font(.footnote)
                    Button("Открыть настройки iOS") {
                        if let u = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(u) }
                    }
                    TextField("Проверка клавиатуры", text: $testText)
                }

                Section("Тема") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(KeyTheme.all, id: \.id) { t in
                                VStack(spacing: 4) {
                                    ZStack {
                                        RoundedRectangle(cornerRadius: 10).fill(Color(t.background))
                                        HStack(spacing: 3) {
                                            RoundedRectangle(cornerRadius: 3).fill(Color(t.key))
                                            RoundedRectangle(cornerRadius: 3).fill(Color(t.accent))
                                        }.padding(10)
                                    }
                                    .frame(width: 70, height: 46)
                                    .overlay(RoundedRectangle(cornerRadius: 10)
                                        .stroke(store.s.themeID == t.id ? Color.accentColor : .clear, lineWidth: 3))
                                    Text(t.name).font(.caption)
                                }
                                .onTapGesture { store.s.themeID = t.id }
                            }
                        }.padding(.vertical, 4)
                    }
                    ColorPicker("Цвет акцента", selection: accentBinding, supportsOpacity: false)
                    if store.s.customAccentHex != nil {
                        Button("Сбросить акцент") { store.s.customAccentHex = nil }
                    }
                }

                Section("Обои клавиатуры") {
                    PhotosPicker(selection: $pickerItem, matching: .images) {
                        Label("Выбрать фото", systemImage: "photo")
                    }
                    if store.hasWallpaperFile {
                        Toggle("Показывать обои", isOn: $store.s.useWallpaper)
                        slider("Затемнение", $store.s.wallpaperDim, 0...0.8)
                        Button("Удалить обои", role: .destructive) { store.removeWallpaper() }
                    }
                }

                Section("Вид клавиш") {
                    slider("Прозрачность клавиш", $store.s.keyOpacity, 0.3...1)
                    slider("Скругление", $store.s.keyCornerRadius, 0...20)
                    slider("Высота клавиш", $store.s.keyHeight, 36...56)
                    slider("Расстояние", $store.s.keySpacing, 3...10)
                    Toggle("Всплывающая буква", isOn: $store.s.showKeyPopup)
                }

                Section("Ввод") {
                    Toggle("Автокоррекция", isOn: $store.s.autocorrect)
                    Toggle("Исправлять неверную раскладку (ghbdtn → привет)", isOn: $store.s.layoutSwapFix)
                    Toggle("Подсказки слов", isOn: $store.s.showSuggestions)
                    Toggle("Заглавная после точки", isOn: $store.s.autoCapitalize)
                    Toggle("Точка по двойному пробелу", isOn: $store.s.doubleSpacePeriod)
                    Toggle("Свайп влево по ⌫ удаляет слово", isOn: $store.s.swipeToDeleteWord)
                    Toggle("Вибрация", isOn: $store.s.haptics)
                    Toggle("Звук нажатий", isOn: $store.s.clickSound)
                    Text("Свайп по пробелу двигает курсор. Backspace сразу после автоисправления возвращает ваше слово.")
                        .font(.footnote).foregroundColor(.secondary)
                }

                Section("Языки раскладки") {
                    layoutToggle("ru", "Русский")
                    layoutToggle("en", "English")
                }

                Section("Google Переводчик") {
                    Picker("Переводить на", selection: $store.s.translateTarget) {
                        ForEach(Language.all) { Text($0.name).tag($0.code) }
                    }
                    Text("Кнопка 💬 в панели клавиатуры переводит текст перед курсором или выделенный фрагмент. Нужен полный доступ и интернет.")
                        .font(.footnote).foregroundColor(.secondary)
                }

                Section("Заготовки (быстрые фразы)") {
                    ForEach(store.s.snippets.indices, id: \.self) { i in
                        Text(store.s.snippets[i])
                    }
                    .onDelete { store.s.snippets.remove(atOffsets: $0) }
                    HStack {
                        TextField("Новая фраза", text: $newSnippet)
                        Button("Добавить") {
                            let t = newSnippet.trimmingCharacters(in: .whitespacesAndNewlines)
                            guard !t.isEmpty else { return }
                            store.s.snippets.append(t)
                            newSnippet = ""
                        }
                    }
                }

                Section {
                    Button("Сбросить все настройки", role: .destructive) {
                        let wallpaper = store.hasWallpaperFile
                        store.s = KeyFlowSettings()
                        if wallpaper { store.removeWallpaper() }
                    }
                }
            }
            .navigationTitle("KeyFlow")
            .onChange(of: pickerItem) { item in
                guard let item else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self),
                       let img = UIImage(data: data) {
                        await MainActor.run { store.setWallpaper(img) }
                    }
                }
            }
        }
    }

    private var accentBinding: Binding<Color> {
        Binding(
            get: { Color(store.theme.accent) },
            set: { store.s.customAccentHex = UIColor($0).hexString }
        )
    }

    private func slider(_ title: String, _ value: Binding<Double>, _ range: ClosedRange<Double>) -> some View {
        VStack(alignment: .leading) {
            Text(title).font(.footnote).foregroundColor(.secondary)
            Slider(value: value, in: range)
        }
    }

    private func layoutToggle(_ id: String, _ title: String) -> some View {
        Toggle(title, isOn: Binding(
            get: { store.s.enabledLayouts.contains(id) },
            set: { on in
                var l = store.s.enabledLayouts
                if on { if !l.contains(id) { l.append(id) } } else if l.count > 1 { l.removeAll { $0 == id } }
                store.s.enabledLayouts = l
            }
        ))
    }
}
