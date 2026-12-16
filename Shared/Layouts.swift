// Swift 5 | iOS 16+ | key layouts
import Foundation

struct KeyboardLayout {
    let id: String
    let title: String          // label on the globe/lang key
    let rows: [[String]]       // letter rows (row 3 gets shift/backspace added by the controller)
    let locale: String         // UITextChecker language

    static let en = KeyboardLayout(
        id: "en", title: "EN",
        rows: [["q","w","e","r","t","y","u","i","o","p"],
               ["a","s","d","f","g","h","j","k","l"],
               ["z","x","c","v","b","n","m"]],
        locale: "en_US")

    static let ru = KeyboardLayout(
        id: "ru", title: "RU",
        rows: [["й","ц","у","к","е","н","г","ш","щ","з","х"],
               ["ф","ы","в","а","п","р","о","л","д","ж","э"],
               ["я","ч","с","м","и","т","ь","б","ю"]],
        locale: "ru_RU")

    static let all: [KeyboardLayout] = [.ru, .en]
    static func find(_ id: String) -> KeyboardLayout { all.first { $0.id == id } ?? .en }
}

enum SymbolPages {
    static let numbers: [[String]] = [
        ["1","2","3","4","5","6","7","8","9","0"],
        ["-","/",":",";","(",")","₽","&","@","\""],
        [".",",","?","!","'"]
    ]
    static let symbols: [[String]] = [
        ["[","]","{","}","#","%","^","*","+","="],
        ["_","\\","|","~","<",">","€","$","£","•"],
        [".",",","?","!","'"]
    ]
    static let emoji: [String] = [
        "😀","😂","🤣","😊","😍","😘","😎","🤔","😅","😭",
        "😡","🥳","😴","🤯","🙄","😉","🙂","😇","🤗","😬",
        "👍","👎","👌","✌️","🙏","👏","💪","🤝","🔥","💯",
        "❤️","💔","✨","🎉","⭐","☀️","🌙","⚡","💡","✅",
        "❌","⚠️","🚀","🎮","🍕","☕","🍺","🎧","📌","💬"
    ]
}

/// Layout-swap fix: text typed on the wrong layout -> intended layout (ghbdtn <-> привет).
enum LayoutSwap {
    private static let enRow = Array("qwertyuiop[]asdfghjkl;'zxcvbnm,.`")
    private static let ruRow = Array("йцукенгшщзхъфывапролджэячсмитьбюё")

    private static let enToRu: [Character: Character] = Dictionary(uniqueKeysWithValues: zip(enRow, ruRow))
    private static let ruToEn: [Character: Character] = Dictionary(uniqueKeysWithValues: zip(ruRow, enRow))

    static func toRussian(_ s: String) -> String { map(s, enToRu) }
    static func toEnglish(_ s: String) -> String { map(s, ruToEn) }

    private static func map(_ s: String, _ table: [Character: Character]) -> String {
        String(s.map { ch -> Character in
            let lower = Character(ch.lowercased())
            guard let m = table[lower] else { return ch }
            return ch.isUppercase ? Character(m.uppercased()) : m
        })
    }
}
