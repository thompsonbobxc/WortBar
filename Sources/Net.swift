import Foundation

/// Small shared networking helper.
enum Net {
    static let userAgent = "WortBar/1.0 (personal macOS menu bar dictionary)"

    static func get(_ url: URL) async throws -> Data {
        var req = URLRequest(url: url, timeoutInterval: 12)
        req.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        let (data, resp) = try await URLSession.shared.data(for: req)
        if let http = resp as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw URLError(.badServerResponse)
        }
        return data
    }

    static func url(_ base: String, _ query: [(String, String)]) -> URL {
        var c = URLComponents(string: base)!
        c.queryItems = query.map { URLQueryItem(name: $0.0, value: $0.1) }
        return c.url!
    }
}

struct Language: Hashable, Identifiable {
    let code: String
    let name: String
    var id: String { code }

    static let auto = Language(code: "auto", name: "Detect language")
    static let all: [Language] = [
        Language(code: "en", name: "English"),
        Language(code: "de", name: "German"),
        Language(code: "fr", name: "French"),
        Language(code: "es", name: "Spanish"),
        Language(code: "it", name: "Italian"),
        Language(code: "pt", name: "Portuguese"),
        Language(code: "nl", name: "Dutch"),
        Language(code: "pl", name: "Polish"),
        Language(code: "sv", name: "Swedish"),
        Language(code: "da", name: "Danish"),
        Language(code: "tr", name: "Turkish"),
        Language(code: "ru", name: "Russian"),
        Language(code: "uk", name: "Ukrainian"),
        Language(code: "ja", name: "Japanese"),
        Language(code: "zh-CN", name: "Chinese"),
    ]

    static func name(for code: String) -> String {
        all.first { $0.code == code }?.name ?? code
    }
}
