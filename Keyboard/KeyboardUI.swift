// Swift 5 | iOS 16+ | keyboard extension | key views and row layout
import UIKit

enum KeyAction: Equatable {
    case char(String)
    case shift, backspace, space, enter
    case showLetters, showNumbers, showSymbols
    case globe, lang
}

final class KeyboardInputView: UIInputView, UIInputViewAudioFeedback {
    var enableInputClicksWhenVisible: Bool { true }
}

final class KeyButton: UIControl {
    let action: KeyAction
    var onDown: ((KeyButton) -> Void)?
    var onUp: ((KeyButton, Bool) -> Void)?     // Bool: released inside the key
    var showsPopup = false

    private let label = UILabel()
    private let icon = UIImageView()
    private let popup = UILabel()
    private var normalColor: UIColor = .darkGray
    private var pressedColor: UIColor = .gray
    private var keyAlpha: CGFloat = 1

    init(action: KeyAction, title: String? = nil, symbol: String? = nil) {
        self.action = action
        super.init(frame: .zero)
        layer.masksToBounds = false
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = 0.25
        layer.shadowRadius = 0
        layer.shadowOffset = CGSize(width: 0, height: 1)

        label.textAlignment = .center
        label.adjustsFontSizeToFitWidth = true
        label.minimumScaleFactor = 0.6
        label.isUserInteractionEnabled = false
        label.text = title
        label.font = .systemFont(ofSize: symbol == nil && (title?.count ?? 0) > 1 ? 15 : 22, weight: .regular)
        addSubview(label)

        icon.contentMode = .scaleAspectFit
        icon.isUserInteractionEnabled = false
        if let symbol { icon.image = UIImage(systemName: symbol) }
        addSubview(icon)

        popup.textAlignment = .center
        popup.font = .systemFont(ofSize: 32, weight: .regular)
        popup.layer.cornerRadius = 10
        popup.layer.masksToBounds = true
        popup.isHidden = true
        popup.isUserInteractionEnabled = false
        addSubview(popup)

        addTarget(self, action: #selector(touchDown), for: .touchDown)
        addTarget(self, action: #selector(touchUpIn), for: .touchUpInside)
        addTarget(self, action: #selector(touchUpOut), for: [.touchUpOutside, .touchCancel])
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    func style(color: UIColor, pressed: UIColor, text: UIColor, popupBG: UIColor, alpha: CGFloat, radius: CGFloat) {
        normalColor = color; pressedColor = pressed; keyAlpha = alpha
        label.textColor = text
        icon.tintColor = text
        popup.textColor = text
        popup.backgroundColor = popupBG
        layer.cornerRadius = radius
        backgroundColor = color.withAlphaComponent(alpha)
    }

    func setTitle(_ t: String) { label.text = t; popup.text = t }
    func setSymbol(_ name: String) { icon.image = UIImage(systemName: name) }
    func setTint(_ c: UIColor) { icon.tintColor = c; label.textColor = c }

    override func layoutSubviews() {
        super.layoutSubviews()
        label.frame = bounds.insetBy(dx: 2, dy: 2)
        let s = min(bounds.height * 0.5, 24)
        icon.frame = CGRect(x: (bounds.width - s) / 2, y: (bounds.height - s) / 2, width: s, height: s)
    }

    @objc private func touchDown() {
        backgroundColor = pressedColor.withAlphaComponent(min(1, keyAlpha + 0.1))
        if showsPopup, let t = label.text, !t.isEmpty {
            popup.text = t
            popup.frame = CGRect(x: -6, y: -bounds.height - 8, width: bounds.width + 12, height: bounds.height + 6)
            popup.isHidden = false
        }
        onDown?(self)
    }

    @objc private func touchUpIn() { release(true) }
    @objc private func touchUpOut() { release(false) }

    private func release(_ inside: Bool) {
        backgroundColor = normalColor.withAlphaComponent(keyAlpha)
        popup.isHidden = true
        onUp?(self, inside)
    }

    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        // enlarge hit area into the gaps between keys
        bounds.insetBy(dx: -3, dy: -3).contains(point)
    }
}

/// Lays items out by weight on a shared unit grid so all rows stay aligned.
/// Item width = weight * unitW + (weight - 1) * spacing; a nil view is a blank spacer.
final class KeyRowView: UIView {
    struct Item { let view: UIView?; let weight: CGFloat }
    private(set) var items: [Item] = []
    var unitCount: CGFloat = 10
    var spacing: CGFloat = 6

    func setItems(_ new: [Item]) {
        subviews.forEach { $0.removeFromSuperview() }
        items = new
        for i in new { if let v = i.view { addSubview(v) } }
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard unitCount > 0, bounds.width > 0 else { return }
        let unitW = (bounds.width - spacing * (unitCount - 1)) / unitCount
        var x: CGFloat = 0
        for it in items {
            let w = it.weight * unitW + (it.weight - 1) * spacing
            it.view?.frame = CGRect(x: x, y: 0, width: max(0, w), height: bounds.height)
            x += w + spacing
        }
    }
}

final class EmojiPanelView: UIView {
    var onPick: ((String) -> Void)?
    private let scroll = UIScrollView()
    private var buttons: [UIButton] = []
    private let columns = 8

    init(emojis: [String]) {
        super.init(frame: .zero)
        scroll.showsVerticalScrollIndicator = false
        addSubview(scroll)
        for e in emojis {
            let b = UIButton(type: .system)
            b.setTitle(e, for: .normal)
            b.titleLabel?.font = .systemFont(ofSize: 28)
            b.addAction(UIAction { [weak self] _ in self?.onPick?(e) }, for: .touchUpInside)
            scroll.addSubview(b)
            buttons.append(b)
        }
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override func layoutSubviews() {
        super.layoutSubviews()
        scroll.frame = bounds
        let cell = bounds.width / CGFloat(columns)
        for (i, b) in buttons.enumerated() {
            b.frame = CGRect(x: CGFloat(i % columns) * cell, y: CGFloat(i / columns) * cell, width: cell, height: cell)
        }
        let rows = (buttons.count + columns - 1) / columns
        scroll.contentSize = CGSize(width: bounds.width, height: CGFloat(rows) * cell)
    }
}
