// Swift 5 | iOS 16+ | keyboard extension principal class: layout, typing, autocorrect, gestures
import UIKit

final class KeyboardViewController: UIInputViewController {
    enum Mode { case letters, numbers, symbols }
    enum Shift { case off, once, caps }

    // MARK: state
    var settings = KeyFlowSettings.load()
    var theme = KeyTheme.all[0]
    var layout = KeyboardLayout.ru
    var mode: Mode = .letters
    var shift: Shift = .once
    let engine = AutocorrectEngine()

    // MARK: views
    let wallpaperView = UIImageView()
    let dimView = UIView()
    let toolbar = UIView()
    let translateButton = UIButton(type: .system)
    let clipboardButton = UIButton(type: .system)
    let emojiButton = UIButton(type: .system)
    let suggestionStack = UIStackView()
    var suggestionButtons: [UIButton] = []
    let keysStack = UIStackView()
    let panelHost = UIView()
    var heightConstraint: NSLayoutConstraint?

    var letterKeys: [KeyButton] = []
    var shiftKey: KeyButton?

    // MARK: input state
    var deleteTimer: Timer?
    var lastCorrection: (original: String, corrected: String, trailing: String)?
    var lastSpaceTap = Date.distantPast
    var lastShiftTap = Date.distantPast
    var spaceDragged = false
    var spaceDragAccum: CGFloat = 0
    var backspaceDragAccum: CGFloat = 0
    let impact = UIImpactFeedbackGenerator(style: .light)

    // MARK: panel state (used by KeyboardPanels.swift)
    var clipboardTab = 0
    var translateToken = 0
    var translateSourceText = ""
    var translateReplacesSelection = false
    var translateResult = ""
    weak var translateResultView: UITextView?
    weak var translateSourceLabel: UILabel?
    weak var translateLangButton: UIButton?
    weak var clipboardList: UIStackView?

    private static let lastLayoutKey = "keyflow.lastLayout"

    // MARK: lifecycle
    override func loadView() {
        let v = KeyboardInputView(frame: .zero, inputViewStyle: .keyboard)
        v.allowsSelfSizing = true
        inputView = v
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        setupViews()
        impact.prepare()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        settings = KeyFlowSettings.load()
        pickInitialLayout()
        hidePanel()
        applyAppearance()
        rebuildKeys()
        updateAutoShift()
        updateSuggestions()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        stopDeleteRepeat()
    }

    override func textDidChange(_ textInput: UITextInput?) {
        super.textDidChange(textInput)
        updateAutoShift()
        updateSuggestions()
    }

    // MARK: setup
    private func setupViews() {
        view.clipsToBounds = false
        view.translatesAutoresizingMaskIntoConstraints = false

        wallpaperView.contentMode = .scaleAspectFill
        wallpaperView.clipsToBounds = true
        wallpaperView.isHidden = true
        dimView.isHidden = true
        for v in [wallpaperView, dimView, toolbar, keysStack, panelHost] as [UIView] {
            v.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(v)
        }

        // toolbar: tool buttons + suggestions
        let tools: [(UIButton, String, Selector)] = [
            (translateButton, "character.bubble", #selector(openTranslate)),
            (clipboardButton, "doc.on.clipboard", #selector(openClipboard)),
            (emojiButton, "face.smiling", #selector(openEmoji))
        ]
        let toolStack = UIStackView()
        toolStack.axis = .horizontal
        toolStack.distribution = .fillEqually
        for (b, sym, sel) in tools {
            b.setImage(UIImage(systemName: sym), for: .normal)
            b.addTarget(self, action: sel, for: .touchUpInside)
            toolStack.addArrangedSubview(b)
        }

        suggestionStack.axis = .horizontal
        suggestionStack.distribution = .fillEqually
        suggestionStack.spacing = 2
        for _ in 0..<3 {
            let b = UIButton(type: .system)
            b.titleLabel?.font = .systemFont(ofSize: 16)
            b.titleLabel?.adjustsFontSizeToFitWidth = true
            b.titleLabel?.minimumScaleFactor = 0.6
            b.addTarget(self, action: #selector(suggestionTapped(_:)), for: .touchUpInside)
            suggestionButtons.append(b)
            suggestionStack.addArrangedSubview(b)
        }

        let bar = UIStackView(arrangedSubviews: [toolStack, suggestionStack])
        bar.axis = .horizontal
        bar.spacing = 6
        bar.translatesAutoresizingMaskIntoConstraints = false
        toolbar.addSubview(bar)

        keysStack.axis = .vertical
        keysStack.distribution = .fillEqually
        keysStack.clipsToBounds = false

        let h = view.heightAnchor.constraint(equalToConstant: 260)
        h.priority = UILayoutPriority(999)
        heightConstraint = h

        NSLayoutConstraint.activate([
            h,
            wallpaperView.topAnchor.constraint(equalTo: view.topAnchor),
            wallpaperView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            wallpaperView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            wallpaperView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            dimView.topAnchor.constraint(equalTo: view.topAnchor),
            dimView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            dimView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            dimView.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            toolbar.topAnchor.constraint(equalTo: view.topAnchor),
            toolbar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            toolbar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            toolbar.heightAnchor.constraint(equalToConstant: 40),
            bar.topAnchor.constraint(equalTo: toolbar.topAnchor),
            bar.bottomAnchor.constraint(equalTo: toolbar.bottomAnchor),
            bar.leadingAnchor.constraint(equalTo: toolbar.leadingAnchor, constant: 6),
            bar.trailingAnchor.constraint(equalTo: toolbar.trailingAnchor, constant: -6),
            toolStack.widthAnchor.constraint(equalToConstant: 132),

            keysStack.topAnchor.constraint(equalTo: toolbar.bottomAnchor),
            keysStack.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -6),
            keysStack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 3),
            keysStack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -3),

            panelHost.topAnchor.constraint(equalTo: toolbar.bottomAnchor),
            panelHost.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -4),
            panelHost.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 4),
            panelHost.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -4)
        ])
    }

    func applyAppearance() {
        theme = KeyTheme.find(settings.themeID).withAccent(settings.customAccentHex)
        view.backgroundColor = theme.background

        if settings.useWallpaper, let url = AppGroup.wallpaperURL,
           let img = UIImage(contentsOfFile: url.path) {
            wallpaperView.image = img
            wallpaperView.isHidden = false
            dimView.backgroundColor = UIColor.black.withAlphaComponent(CGFloat(settings.wallpaperDim))
            dimView.isHidden = false
        } else {
            wallpaperView.image = nil
            wallpaperView.isHidden = true
            dimView.isHidden = true
        }

        for b in [translateButton, clipboardButton, emojiButton] { b.tintColor = theme.text }
        for b in suggestionButtons { b.setTitleColor(theme.text, for: .normal) }

        let keyH = CGFloat(settings.keyHeight)
        let sp = CGFloat(settings.keySpacing)
        heightConstraint?.constant = 40 + 4 * keyH + 3 * sp + 10
        keysStack.spacing = sp
    }

    private func pickInitialLayout() {
        let enabled = settings.enabledLayouts.isEmpty ? ["en"] : settings.enabledLayouts
        let last = AppGroup.defaults.string(forKey: Self.lastLayoutKey)
        let id = (last != nil && enabled.contains(last!)) ? last! : enabled[0]
        layout = KeyboardLayout.find(id)
    }

    // MARK: key building
    func styleKey(_ k: KeyButton, special: Bool, accent: Bool = false) {
        let color = accent ? theme.accent : (special ? theme.specialKey : theme.key)
        let pressed = special ? theme.key : theme.specialKey
        let text: UIColor = accent ? (theme.accent.isLight ? .black : .white) : theme.text
        k.style(color: color, pressed: accent ? theme.accent.withAlphaComponent(0.75) : pressed,
                text: text, popupBG: theme.key, alpha: CGFloat(settings.keyOpacity),
                radius: CGFloat(settings.keyCornerRadius))
    }

    private func wire(_ k: KeyButton) {
        k.onDown = { [weak self] key in self?.keyDown(key) }
        k.onUp = { [weak self] key, inside in self?.keyUp(key, inside: inside) }
    }

    private func makeChar(_ base: String, letter: Bool) -> KeyButton {
        let display = (letter && shift != .off) ? base.uppercased() : base
        let k = KeyButton(action: .char(base), title: display)
        k.showsPopup = settings.showKeyPopup
        styleKey(k, special: false)
        wire(k)
        if letter { letterKeys.append(k) }
        return k
    }

    private func makeSpecial(_ action: KeyAction, title: String? = nil, symbol: String? = nil, accent: Bool = false) -> KeyButton {
        let k = KeyButton(action: action, title: title, symbol: symbol)
        styleKey(k, special: true, accent: accent)
        wire(k)
        return k
    }

    func rebuildKeys() {
        keysStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        letterKeys = []
        shiftKey = nil

        let data: [[String]]
        let unit: CGFloat
        switch mode {
        case .letters: data = layout.rows; unit = CGFloat(layout.rows[0].count)
        case .numbers: data = SymbolPages.numbers; unit = 10
        case .symbols: data = SymbolPages.symbols; unit = 10
        }
        for r in 0..<3 { keysStack.addArrangedSubview(makeRow(r, data[r], unit)) }
        keysStack.addArrangedSubview(makeBottomRow(unit))
        refreshShift()
    }

    private func newRow(_ unit: CGFloat) -> KeyRowView {
        let row = KeyRowView()
        row.unitCount = unit
        row.spacing = CGFloat(settings.keySpacing)
        return row
    }

    private func makeRow(_ r: Int, _ keys: [String], _ unit: CGFloat) -> KeyRowView {
        let row = newRow(unit)
        let letters = mode == .letters
        let views = keys.map { makeChar($0, letter: letters) }
        var items: [KeyRowView.Item] = []

        if r < 2 {
            let pad = (unit - CGFloat(keys.count)) / 2
            if pad > 0 { items.append(.init(view: nil, weight: pad)) }
            items += views.map { .init(view: $0, weight: 1) }
            if pad > 0 { items.append(.init(view: nil, weight: pad)) }
        } else if letters {
            let sw = max(1, min(1.6, (unit - CGFloat(keys.count)) / 2))
            let sk = makeSpecial(.shift, symbol: "shift")
            shiftKey = sk
            items.append(.init(view: sk, weight: sw))
            items += views.map { .init(view: $0, weight: 1) }
            items.append(.init(view: makeBackspace(), weight: sw))
        } else {
            let kw: CGFloat = 1.4
            let sw = (unit - CGFloat(keys.count) * kw) / 2
            let toggle = mode == .numbers
                ? makeSpecial(.showSymbols, title: "#+=")
                : makeSpecial(.showNumbers, title: "123")
            items.append(.init(view: toggle, weight: sw))
            items += views.map { .init(view: $0, weight: kw) }
            items.append(.init(view: makeBackspace(), weight: sw))
        }
        row.setItems(items)
        return row
    }

    private func makeBackspace() -> KeyButton {
        let k = makeSpecial(.backspace, symbol: "delete.left")
        let pan = UIPanGestureRecognizer(target: self, action: #selector(backspacePan(_:)))
        pan.cancelsTouchesInView = false
        k.addGestureRecognizer(pan)
        return k
    }

    private func makeBottomRow(_ unit: CGFloat) -> KeyRowView {
        let row = newRow(unit)
        let letters = mode == .letters
        var items: [KeyRowView.Item] = []
        var used: CGFloat = 0

        func add(_ v: UIView, _ w: CGFloat) { items.append(.init(view: v, weight: w)); used += w }

        let modeKey = letters ? makeSpecial(.showNumbers, title: "123")
                              : makeSpecial(.showLetters, title: layout.id == "ru" ? "АБВ" : "ABC")
        add(modeKey, 1.4)

        if needsInputModeSwitchKey {
            let g = makeSpecial(.globe, symbol: "globe")
            g.addTarget(self, action: #selector(handleInputModeList(from:with:)), for: .allTouchEvents)
            add(g, 1.0)
        }
        if settings.enabledLayouts.count > 1 { add(makeSpecial(.lang, title: layout.title), 1.0) }
        if letters { add(makeChar(",", letter: false), 1.0) }

        let spaceW: CGFloat = unit - used - (letters ? 1.0 : 0) - 1.7
        let sp = KeyButton(action: .space, title: letters ? (layout.id == "ru" ? "Русский" : "English") : "")
        styleKey(sp, special: false)
        wire(sp)
        let pan = UIPanGestureRecognizer(target: self, action: #selector(spacePan(_:)))
        pan.cancelsTouchesInView = false
        sp.addGestureRecognizer(pan)
        add(sp, max(2, spaceW))

        if letters { add(makeChar(".", letter: false), 1.0) }
        add(makeSpecial(.enter, symbol: "return", accent: true), 1.7)

        row.setItems(items)
        return row
    }

    func refreshShift() {
        let name: String
        switch shift {
        case .off: name = "shift"
        case .once: name = "shift.fill"
        case .caps: name = "capslock.fill"
        }
        shiftKey?.setSymbol(name)
        shiftKey?.setTint(shift == .off ? theme.text : theme.accent)
        for k in letterKeys {
            if case .char(let base) = k.action { k.setTitle(shift == .off ? base : base.uppercased()) }
        }
    }

    // MARK: key events
    private func keyDown(_ k: KeyButton) {
        feedback()
        switch k.action {
        case .char(let base):
            let isLetter = mode == .letters && letterKeys.contains(k)
            typeText(isLetter && shift != .off ? base.uppercased() : base, isLetter: isLetter)
        case .shift:
            toggleShift()
        case .backspace:
            deleteBackward()
            startDeleteRepeat()
        case .space:
            spaceDragged = false
            spaceDragAccum = 0
        case .enter:
            commitCorrection(trailing: "\n")
            textDocumentProxy.insertText("\n")
            lastCorrection = nil
            afterEdit()
        case .showLetters: DispatchQueue.main.async { self.mode = .letters; self.rebuildKeys(); self.updateAutoShift() }
        case .showNumbers: DispatchQueue.main.async { self.mode = .numbers; self.rebuildKeys() }
        case .showSymbols: DispatchQueue.main.async { self.mode = .symbols; self.rebuildKeys() }
        case .lang: DispatchQueue.main.async { self.cycleLayout() }
        case .globe: break    // handled by handleInputModeList
        }
    }

    private func keyUp(_ k: KeyButton, inside: Bool) {
        switch k.action {
        case .backspace: stopDeleteRepeat()
        case .space: if inside && !spaceDragged { handleSpace() }
        default: break
        }
    }

    func feedback() {
        if settings.haptics { impact.impactOccurred() }
        if settings.clickSound { UIDevice.current.playInputClick() }
    }

    private func toggleShift() {
        let now = Date()
        switch shift {
        case .off: shift = .once
        case .once: shift = now.timeIntervalSince(lastShiftTap) < 0.35 ? .caps : .off
        case .caps: shift = .off
        }
        lastShiftTap = now
        refreshShift()
    }

    private func cycleLayout() {
        let enabled = settings.enabledLayouts.isEmpty ? ["en"] : settings.enabledLayouts
        let idx = enabled.firstIndex(of: layout.id) ?? 0
        layout = KeyboardLayout.find(enabled[(idx + 1) % enabled.count])
        AppGroup.defaults.set(layout.id, forKey: Self.lastLayoutKey)
        rebuildKeys()
        updateSuggestions()
    }

    // MARK: typing
    private func isBoundary(_ s: String) -> Bool { s.count == 1 && " .,!?;:)\n".contains(s) }

    func typeText(_ s: String, isLetter: Bool) {
        if isBoundary(s) { commitCorrection(trailing: s) } else { lastCorrection = nil }
        textDocumentProxy.insertText(s)
        if isLetter, shift == .once { shift = .off; refreshShift() }
        afterEdit()
    }

    private func handleSpace() {
        let now = Date()
        let ctx = textDocumentProxy.documentContextBeforeInput ?? ""
        if settings.doubleSpacePeriod, now.timeIntervalSince(lastSpaceTap) < 0.4,
           ctx.hasSuffix(" "), ctx.count >= 2, let prev = ctx.dropLast().last,
           prev.isLetter || prev.isNumber {
            textDocumentProxy.deleteBackward()
            textDocumentProxy.insertText(". ")
            lastSpaceTap = .distantPast
            lastCorrection = nil
            afterEdit()
            return
        }
        lastSpaceTap = now
        typeText(" ", isLetter: false)
    }

    var autocorrectAllowed: Bool {
        guard settings.autocorrect else { return false }
        let p = textDocumentProxy
        if p.isSecureTextEntry == true { return false }
        if p.autocorrectionType == .no { return false }
        switch p.keyboardType ?? .default {
        case .emailAddress, .URL, .numberPad, .phonePad, .decimalPad, .namePhonePad, .asciiCapableNumberPad: return false
        default: return true
        }
    }

    func currentWord() -> String {
        let ctx = textDocumentProxy.documentContextBeforeInput ?? ""
        var out: [Character] = []
        for ch in ctx.reversed() {
            if ch.isLetter || ch == "'" || ch == "’" { out.append(ch) } else { break }
        }
        return String(out.reversed())
    }

    func language(for word: String) -> String {
        let cyr = word.unicodeScalars.contains { (0x0400...0x04FF).contains($0.value) }
        return cyr ? "ru_RU" : (word.unicodeScalars.allSatisfy { $0.isASCII } ? "en_US" : layout.locale)
    }

    private func commitCorrection(trailing: String) {
        lastCorrection = nil
        guard autocorrectAllowed else { return }
        let word = currentWord()
        guard !word.isEmpty,
              let fixed = engine.correction(for: word, language: language(for: word),
                                            layoutSwapFix: settings.layoutSwapFix),
              fixed != word else { return }
        for _ in 0..<word.count { textDocumentProxy.deleteBackward() }
        textDocumentProxy.insertText(fixed)
        lastCorrection = (word, fixed, trailing)
    }

    func deleteBackward() {
        if let lc = lastCorrection {
            let ctx = textDocumentProxy.documentContextBeforeInput ?? ""
            if ctx.hasSuffix(lc.corrected + lc.trailing) {
                for _ in 0..<(lc.corrected.count + lc.trailing.count) { textDocumentProxy.deleteBackward() }
                textDocumentProxy.insertText(lc.original + lc.trailing)
                engine.learn(lc.original)
                lastCorrection = nil
                afterEdit()
                return
            }
        }
        lastCorrection = nil
        textDocumentProxy.deleteBackward()
        afterEdit()
    }

    private func deleteWord() {
        lastCorrection = nil
        var chars = Array(textDocumentProxy.documentContextBeforeInput ?? "")
        var n = 0
        while let l = chars.last, l.isWhitespace { chars.removeLast(); n += 1 }
        while let l = chars.last, !l.isWhitespace { chars.removeLast(); n += 1 }
        for _ in 0..<n { textDocumentProxy.deleteBackward() }
        afterEdit()
    }

    func startDeleteRepeat() {
        stopDeleteRepeat()
        deleteTimer = Timer.scheduledTimer(withTimeInterval: 0.4, repeats: false) { [weak self] _ in
            self?.deleteTimer = Timer.scheduledTimer(withTimeInterval: 0.06, repeats: true) { [weak self] _ in
                self?.deleteBackward()
            }
        }
    }

    func stopDeleteRepeat() { deleteTimer?.invalidate(); deleteTimer = nil }

    func afterEdit() {
        updateAutoShift()
        updateSuggestions()
    }

    func updateAutoShift() {
        guard settings.autoCapitalize, mode == .letters, shift != .caps,
              textDocumentProxy.autocapitalizationType != UITextAutocapitalizationType.none else { return }
        let ctx = textDocumentProxy.documentContextBeforeInput ?? ""
        let should = ctx.isEmpty || ctx.hasSuffix("\n") || [". ", "! ", "? "].contains { ctx.hasSuffix($0) }
        let new: Shift = should ? .once : .off
        if new != shift { shift = new; refreshShift() }
    }

    // MARK: suggestions
    func updateSuggestions() {
        let word = currentWord()
        var list: [String] = []
        if settings.showSuggestions, !word.isEmpty, textDocumentProxy.isSecureTextEntry != true {
            list = engine.suggestions(for: word, language: language(for: word))
        }
        for (i, b) in suggestionButtons.enumerated() {
            let t = i < list.count ? list[i] : ""
            b.setTitle(t, for: .normal)
            b.isHidden = t.isEmpty
        }
    }

    @objc private func suggestionTapped(_ b: UIButton) {
        guard let t = b.title(for: .normal), !t.isEmpty else { return }
        feedback()
        let w = currentWord()
        lastCorrection = nil
        for _ in 0..<w.count { textDocumentProxy.deleteBackward() }
        textDocumentProxy.insertText(t + " ")
        afterEdit()
    }

    // MARK: gestures
    @objc private func spacePan(_ g: UIPanGestureRecognizer) {
        switch g.state {
        case .changed:
            let dx = g.translation(in: g.view).x
            if abs(dx) > 8 { spaceDragged = true }
            guard spaceDragged else { return }
            spaceDragAccum += dx
            g.setTranslation(.zero, in: g.view)
            let step: CGFloat = 9
            while abs(spaceDragAccum) >= step {
                let dir = spaceDragAccum > 0 ? 1 : -1
                textDocumentProxy.adjustTextPosition(byCharacterOffset: dir)
                spaceDragAccum -= CGFloat(dir) * step
            }
        case .ended, .cancelled, .failed:
            spaceDragAccum = 0
        default: break
        }
    }

    @objc private func backspacePan(_ g: UIPanGestureRecognizer) {
        guard settings.swipeToDeleteWord else { return }
        switch g.state {
        case .changed:
            let dx = g.translation(in: g.view).x
            g.setTranslation(.zero, in: g.view)
            backspaceDragAccum += dx
            if backspaceDragAccum < -36 {
                stopDeleteRepeat()
                deleteWord()
                feedback()
                backspaceDragAccum = 0
            }
        case .ended, .cancelled, .failed:
            backspaceDragAccum = 0
        default: break
        }
    }
}

extension UIColor {
    var isLight: Bool {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        getRed(&r, green: &g, blue: &b, alpha: &a)
        return 0.299 * r + 0.587 * g + 0.114 * b > 0.6
    }
}
