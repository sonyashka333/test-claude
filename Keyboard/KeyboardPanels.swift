// Swift 5 | iOS 16+ | keyboard extension panels: emoji, clipboard/snippets, Google Translate
import UIKit

extension KeyboardViewController {

    // MARK: panel host
    func showPanel(_ content: UIView) {
        panelHost.subviews.forEach { $0.removeFromSuperview() }
        content.translatesAutoresizingMaskIntoConstraints = false
        panelHost.addSubview(content)
        NSLayoutConstraint.activate([
            content.topAnchor.constraint(equalTo: panelHost.topAnchor),
            content.bottomAnchor.constraint(equalTo: panelHost.bottomAnchor),
            content.leadingAnchor.constraint(equalTo: panelHost.leadingAnchor),
            content.trailingAnchor.constraint(equalTo: panelHost.trailingAnchor)
        ])
        keysStack.isHidden = true
        panelHost.isHidden = false
    }

    func hidePanel() {
        translateToken += 1                       // drop any in-flight translation
        panelHost.subviews.forEach { $0.removeFromSuperview() }
        panelHost.isHidden = true
        keysStack.isHidden = false
    }

    private func panelButton(title: String? = nil, symbol: String? = nil, filled: Bool = false,
                             action: @escaping () -> Void) -> UIButton {
        var c = UIButton.Configuration.filled()
        c.title = title
        if let symbol { c.image = UIImage(systemName: symbol) }
        c.baseBackgroundColor = filled ? theme.accent : theme.specialKey.withAlphaComponent(CGFloat(settings.keyOpacity))
        c.baseForegroundColor = filled ? (theme.accent.isLight ? .black : .white) : theme.text
        c.cornerStyle = .fixed
        c.background.cornerRadius = CGFloat(settings.keyCornerRadius)
        c.contentInsets = NSDirectionalEdgeInsets(top: 6, leading: 10, bottom: 6, trailing: 10)
        let b = UIButton(configuration: c)
        b.addAction(UIAction { _ in action() }, for: .touchUpInside)
        return b
    }

    private func backButton() -> UIButton {
        panelButton(title: layout.id == "ru" ? "АБВ" : "ABC") { [weak self] in self?.feedback(); self?.hidePanel() }
    }

    // MARK: emoji
    @objc func openEmoji() {
        feedback()
        let container = UIView()
        let grid = EmojiPanelView(emojis: SymbolPages.emoji)
        grid.onPick = { [weak self] e in
            self?.feedback()
            self?.lastCorrection = nil
            self?.textDocumentProxy.insertText(e)
            self?.afterEdit()
        }

        let del = panelButton(symbol: "delete.left") { }
        del.addAction(UIAction { [weak self] _ in
            self?.feedback(); self?.deleteBackward(); self?.startDeleteRepeat()
        }, for: .touchDown)
        del.addAction(UIAction { [weak self] _ in self?.stopDeleteRepeat() },
                      for: [.touchUpInside, .touchUpOutside, .touchCancel])

        let bottom = UIStackView(arrangedSubviews: [backButton(), UIView(), del])
        bottom.axis = .horizontal
        bottom.spacing = 8

        for v in [grid, bottom] as [UIView] { v.translatesAutoresizingMaskIntoConstraints = false; container.addSubview(v) }
        NSLayoutConstraint.activate([
            grid.topAnchor.constraint(equalTo: container.topAnchor),
            grid.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            grid.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            grid.bottomAnchor.constraint(equalTo: bottom.topAnchor, constant: -4),
            bottom.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            bottom.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            bottom.bottomAnchor.constraint(equalTo: container.bottomAnchor),
            bottom.heightAnchor.constraint(equalToConstant: 38)
        ])
        showPanel(container)
    }

    // MARK: clipboard + snippets
    @objc func openClipboard() {
        feedback()
        // hasStrings does not read the content; reading .string needs Full Access
        if hasFullAccess, UIPasteboard.general.hasStrings, let s = UIPasteboard.general.string {
            ClipboardStore.add(s)
        }

        let seg = UISegmentedControl(items: ["Буфер", "Заготовки"])
        seg.selectedSegmentIndex = clipboardTab
        seg.selectedSegmentTintColor = theme.accent
        seg.setTitleTextAttributes([.foregroundColor: theme.text], for: .normal)
        seg.setTitleTextAttributes([.foregroundColor: theme.accent.isLight ? UIColor.black : UIColor.white], for: .selected)
        seg.addAction(UIAction { [weak self, weak seg] _ in
            self?.clipboardTab = seg?.selectedSegmentIndex ?? 0
            self?.reloadClipboardList()
        }, for: .valueChanged)

        let clear = panelButton(symbol: "trash") { [weak self] in
            guard let self, self.clipboardTab == 0 else { return }
            ClipboardStore.clear()
            self.reloadClipboardList()
        }

        let top = UIStackView(arrangedSubviews: [backButton(), seg, clear])
        top.axis = .horizontal
        top.spacing = 8

        let scroll = UIScrollView()
        let list = UIStackView()
        list.axis = .vertical
        list.spacing = 6
        list.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(list)
        NSLayoutConstraint.activate([
            list.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor),
            list.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor),
            list.leadingAnchor.constraint(equalTo: scroll.frameLayoutGuide.leadingAnchor),
            list.trailingAnchor.constraint(equalTo: scroll.frameLayoutGuide.trailingAnchor)
        ])
        clipboardList = list

        let container = UIStackView(arrangedSubviews: [top, scroll])
        container.axis = .vertical
        container.spacing = 6
        top.heightAnchor.constraint(equalToConstant: 36).isActive = true
        showPanel(container)
        reloadClipboardList()
    }

    private func reloadClipboardList() {
        guard let list = clipboardList else { return }
        list.arrangedSubviews.forEach { $0.removeFromSuperview() }

        let isBuffer = clipboardTab == 0
        let items = isBuffer ? ClipboardStore.items() : settings.snippets

        func hint(_ text: String) {
            let l = UILabel()
            l.text = text
            l.numberOfLines = 0
            l.textAlignment = .center
            l.font = .systemFont(ofSize: 14)
            l.textColor = theme.text.withAlphaComponent(0.7)
            list.addArrangedSubview(l)
        }

        if isBuffer && !hasFullAccess { hint("История буфера работает с «Разрешить полный доступ» (Настройки → Основные → Клавиатура → KeyFlow).") }
        if items.isEmpty { hint(isBuffer ? "Буфер пуст. Скопируйте текст и откройте эту вкладку." : "Заготовки добавляются в приложении KeyFlow.") }

        for (i, text) in items.enumerated() {
            let shown = String(text.replacingOccurrences(of: "\n", with: " ⏎ ").prefix(140))
            var c = UIButton.Configuration.filled()
            c.title = shown
            c.baseBackgroundColor = theme.key.withAlphaComponent(CGFloat(settings.keyOpacity))
            c.baseForegroundColor = theme.text
            c.cornerStyle = .fixed
            c.background.cornerRadius = CGFloat(settings.keyCornerRadius)
            c.titleLineBreakMode = .byTruncatingTail
            c.contentInsets = NSDirectionalEdgeInsets(top: 8, leading: 10, bottom: 8, trailing: 10)
            let b = UIButton(configuration: c)
            b.contentHorizontalAlignment = .leading
            b.addAction(UIAction { [weak self] _ in
                self?.feedback()
                self?.lastCorrection = nil
                self?.textDocumentProxy.insertText(text)
                self?.hidePanel()
                self?.afterEdit()
            }, for: .touchUpInside)

            if isBuffer {
                let x = panelButton(symbol: "xmark") { [weak self] in
                    ClipboardStore.remove(at: i)
                    self?.reloadClipboardList()
                }
                let row = UIStackView(arrangedSubviews: [b, x])
                row.spacing = 6
                x.widthAnchor.constraint(equalToConstant: 44).isActive = true
                list.addArrangedSubview(row)
            } else {
                list.addArrangedSubview(b)
            }
        }
    }

    // MARK: translate
    @objc func openTranslate() {
        feedback()
        let p = textDocumentProxy
        if let sel = p.selectedText, !sel.isEmpty {
            translateSourceText = String(sel.prefix(1500))
            translateReplacesSelection = true
        } else {
            translateSourceText = String((p.documentContextBeforeInput ?? "").suffix(1000))
            translateReplacesSelection = false
        }
        translateResult = ""

        let langButton = panelButton(title: langTitle()) { }
        langButton.showsMenuAsPrimaryAction = true
        langButton.menu = languageMenu()
        translateLangButton = langButton

        let top = UIStackView(arrangedSubviews: [backButton(), langButton, UIView()])
        top.axis = .horizontal
        top.spacing = 8

        let source = UILabel()
        source.numberOfLines = 2
        source.font = .systemFont(ofSize: 13)
        source.textColor = theme.text.withAlphaComponent(0.65)
        source.text = translateSourceText.isEmpty ? "Нет текста. Напишите фразу в поле или выделите её." : translateSourceText
        translateSourceLabel = source

        let result = UITextView()
        result.isEditable = false
        result.font = .systemFont(ofSize: 18)
        result.textColor = theme.text
        result.backgroundColor = theme.key.withAlphaComponent(CGFloat(settings.keyOpacity))
        result.layer.cornerRadius = CGFloat(settings.keyCornerRadius)
        result.textContainerInset = UIEdgeInsets(top: 8, left: 8, bottom: 8, right: 8)
        translateResultView = result

        let replace = panelButton(title: "Заменить", filled: true) { [weak self] in self?.applyTranslation(replace: true) }
        let insert = panelButton(title: "Добавить") { [weak self] in self?.applyTranslation(replace: false) }
        let copy = panelButton(symbol: "doc.on.doc") { [weak self] in
            guard let self, self.hasFullAccess, !self.translateResult.isEmpty else { return }
            UIPasteboard.general.string = self.translateResult
        }
        let actions = UIStackView(arrangedSubviews: [replace, insert, copy])
        actions.axis = .horizontal
        actions.spacing = 8
        actions.distribution = .fillProportionally

        let stack = UIStackView(arrangedSubviews: [top, source, result, actions])
        stack.axis = .vertical
        stack.spacing = 6
        top.heightAnchor.constraint(equalToConstant: 36).isActive = true
        actions.heightAnchor.constraint(equalToConstant: 38).isActive = true
        showPanel(stack)
        runTranslate()
    }

    private func langTitle() -> String {
        let name = Language.all.first { $0.code == settings.translateTarget }?.name ?? settings.translateTarget
        return "→ " + name
    }

    private func languageMenu() -> UIMenu {
        UIMenu(children: Language.all.map { lang in
            UIAction(title: lang.name, state: lang.code == settings.translateTarget ? .on : .off) { [weak self] _ in
                guard let self else { return }
                self.settings.translateTarget = lang.code
                self.settings.save()
                var c = self.translateLangButton?.configuration
                c?.title = self.langTitle()
                self.translateLangButton?.configuration = c
                self.translateLangButton?.menu = self.languageMenu()
                self.runTranslate()
            }
        })
    }

    private func runTranslate() {
        translateToken += 1
        let token = translateToken
        translateResult = ""
        guard let rv = translateResultView else { return }
        let src = translateSourceText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !src.isEmpty else { rv.text = ""; return }
        guard hasFullAccess else {
            rv.text = "Для перевода нужен «Разрешить полный доступ»: Настройки → Основные → Клавиатура → Клавиатуры → KeyFlow."
            return
        }
        rv.text = "Перевод…"
        let from = settings.translateSource, to = settings.translateTarget
        Task { @MainActor [weak self] in
            do {
                let r = try await GoogleTranslator.translate(src, from: from, to: to)
                guard let self, token == self.translateToken else { return }
                self.translateResult = r
                self.translateResultView?.text = r
            } catch {
                guard let self, token == self.translateToken else { return }
                self.translateResultView?.text = "Не удалось перевести. Проверьте интернет."
            }
        }
    }

    private func applyTranslation(replace: Bool) {
        guard !translateResult.isEmpty else { return }
        feedback()
        lastCorrection = nil
        let p = textDocumentProxy
        if replace {
            if !translateReplacesSelection {
                for _ in 0..<translateSourceText.count { p.deleteBackward() }
            }
            p.insertText(translateResult)                  // with a selection this replaces it
        } else if translateReplacesSelection {
            p.insertText(translateSourceText + " " + translateResult)
        } else {
            let ctx = p.documentContextBeforeInput ?? ""
            let needSpace = !(ctx.isEmpty || (ctx.last?.isWhitespace ?? true))
            p.insertText((needSpace ? " " : "") + translateResult)
        }
        hidePanel()
        afterEdit()
    }
}
