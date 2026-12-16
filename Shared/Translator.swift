// Swift 5 | iOS 16+ | Google Translate (unofficial public web endpoint, no API key)
// Needs "Allow Full Access" for the keyboard (RequestsOpenAccess) or the request is blocked in the extension.
import Foundation

enum TranslateError: Error { case badResponse, empty }

struct Language: Identifiable, Hashable {
    let code: String
    let name: String
    var id: String { code }

    static let all: [Language] = [
        .init(code: "en", name: "English"), .init(code: "ru", name: "Русский"),
        .init(code: "uk", name: "Українська"), .init(code: "de", name: "Deutsch"),
        .init(code: "fr", name: "Français"), .init(code: "es", name: "Español"),
        .init(code: "it", name: "Italiano"), .init(code: "pt", name: "Português"),
        .init(code: "tr", name: "Türkçe"), .init(code: "pl", name: "Polski"),
        .init(code: "zh-CN", name: "中文"), .init(code: "ja", name: "日本語"),
        .init(code: "ko", name: "한국어"), .init(code: "ar", name: "العربية")
    ]
}

enum GoogleTranslator {
    /// Pure parser, checkable without network. Response shape: [[["translated","original",...],...],...]
    static func parse(_ data: Data) throws -> String {
        guard let root = try JSONSerialization.jsonObject(with: data) as? [Any],
              let sentences = root.first as? [Any] else { throw TranslateError.badResponse }
        var result = ""
        for item in sentences {
            if let parts = item as? [Any], let piece = parts.first as? String { result += piece }
        }
        guard !result.isEmpty else { throw TranslateError.empty }
        return result
    }

    private static let base = "https://translate.googleapis.com/translate_a/single"

    private static func request(from: String, to: String, text: String, post: Bool) -> URLRequest {
        var comps = URLComponents(string: base)!
        var items: [URLQueryItem] = [
            .init(name: "client", value: "gtx"),
            .init(name: "sl", value: from),
            .init(name: "tl", value: to),
            .init(name: "dt", value: "t")
        ]
        if !post { items.append(.init(name: "q", value: text)) }
        comps.queryItems = items
        var req = URLRequest(url: comps.url!, timeoutInterval: 10)
        if post {
            req.httpMethod = "POST"
            req.setValue("application/x-www-form-urlencoded; charset=utf-8", forHTTPHeaderField: "Content-Type")
            var form = URLComponents()
            form.queryItems = [.init(name: "q", value: text)]
            req.httpBody = form.percentEncodedQuery?.data(using: .utf8)
        }
        return req
    }

    /// POST first (long text), GET with a truncated body as fallback.
    static func translate(_ text: String, from: String, to: String) async throws -> String {
        do {
            let (data, resp) = try await URLSession.shared.data(for: request(from: from, to: to, text: text, post: true))
            if (resp as? HTTPURLResponse)?.statusCode == 200 { return try parse(data) }
        } catch is CancellationError { throw CancellationError() } catch { /* fall through to GET */ }
        let short = String(text.prefix(500))
        let (data, resp) = try await URLSession.shared.data(for: request(from: from, to: to, text: short, post: false))
        guard (resp as? HTTPURLResponse)?.statusCode == 200 else { throw TranslateError.badResponse }
        return try parse(data)
    }
}
