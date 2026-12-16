import Foundation

/// One alternative meaning returned by Google's dictionary data, e.g. noun: "das Haus".
struct Alternative: Hashable, Identifiable {
    let partOfSpeech: String
    let word: String
    let article: String?          // Google supplies "der/die/das" for German nouns
    let backTranslations: [String]
    var id: String { partOfSpeech + "|" + word }
}

struct TranslationResult {
    let text: String
    let detectedSource: String
    let alternatives: [Alternative]
}

/// Uses Google's free, key-less web endpoint (the one the Chrome extension uses).
/// Falls back to MyMemory (also free, no key) if Google refuses the request.
enum TranslationService {
    static func translate(_ text: String, from source: String, to target: String) async throws -> TranslationResult {
        do {
            return try await google(text, source, target)
        } catch {
            return try await myMemory(text, source, target)
        }
    }

    private struct GoogleResponse: Decodable {
        struct Sentence: Decodable { let trans: String? }
        struct Dict: Decodable {
            struct Entry: Decodable {
                let word: String
                let reverse_translation: [String]?
                let previous_word: String?
            }
            let pos: String
            let entry: [Entry]?
        }
        let sentences: [Sentence]?
        let dict: [Dict]?
        let src: String?
    }

    private static func google(_ text: String, _ sl: String, _ tl: String) async throws -> TranslationResult {
        let url = Net.url("https://translate.googleapis.com/translate_a/single", [
            ("client", "gtx"), ("sl", sl), ("tl", tl),
            ("dt", "t"), ("dt", "bd"), ("dj", "1"), ("q", text),
        ])
        let data = try await Net.get(url)
        let r = try JSONDecoder().decode(GoogleResponse.self, from: data)
        let translated = (r.sentences ?? []).compactMap(\.trans).joined()
        guard !translated.isEmpty else { throw URLError(.cannotParseResponse) }
        var alts: [Alternative] = []
        for d in r.dict ?? [] {
            for e in (d.entry ?? []).prefix(5) {
                alts.append(Alternative(partOfSpeech: d.pos, word: e.word,
                                        article: e.previous_word,
                                        backTranslations: Array((e.reverse_translation ?? []).prefix(4))))
            }
        }
        return TranslationResult(text: translated, detectedSource: r.src ?? sl, alternatives: alts)
    }

    private struct MyMemoryResponse: Decodable {
        struct Data: Decodable { let translatedText: String }
        let responseData: Data
    }

    private static func myMemory(_ text: String, _ sl: String, _ tl: String) async throws -> TranslationResult {
        // MyMemory has no auto-detect; assume English when "auto" (or German if translating into English).
        let src = sl == "auto" ? (tl == "en" ? "de" : "en") : sl
        let url = Net.url("https://api.mymemory.translated.net/get", [("q", text), ("langpair", "\(src)|\(tl)")])
        let r = try JSONDecoder().decode(MyMemoryResponse.self, from: try await Net.get(url))
        return TranslationResult(text: r.responseData.translatedText, detectedSource: src, alternatives: [])
    }
}
