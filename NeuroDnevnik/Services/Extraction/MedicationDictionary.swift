import Foundation

/// Offline medication dictionary (`data/medications_me.json`): INN + spoken aliases.
nonisolated struct MedicationDictionary: Sendable {
    struct Entry: Decodable, Sendable, Hashable {
        let inn: String
        let `class`: String
        let role: String
        let aliases: [String]
        let default_dose: String?

        var isTriptan: Bool { self.class == "triptan" }
    }

    let entries: [Entry]

    static let shared: MedicationDictionary = {
        guard let url = Bundle.main.url(forResource: "medications_me", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let file = try? JSONDecoder().decode(File.self, from: data) else {
            return MedicationDictionary(entries: [])
        }
        return MedicationDictionary(entries: file.medications)
    }()

    private struct File: Decodable { let medications: [Entry] }

    /// Matches one normalized token (lowercase, no diacritics) to an entry.
    /// Inflected forms match by prefix when the alias has at least 6 letters ("sumatriptanom").
    func match(token: String) -> Entry? {
        for e in entries {
            for alias in e.aliases {
                let a = TextNormalizer.normalize(alias)
                if token == a || (a.count >= 6 && token.hasPrefix(a)) { return e }
            }
        }
        return nil
    }

    /// A cut-off name ("suma") → the only entry with an alias starting with it (at least 4 letters).
    func completion(of prefix: String) -> Entry? {
        guard prefix.count >= 4 else { return nil }
        let hits = entries.filter { e in e.aliases.contains { TextNormalizer.normalize($0).hasPrefix(prefix) } }
        return hits.count == 1 ? hits[0] : nil
    }

    /// Maps a free medication name (e.g. from the language model) to the dictionary INN.
    func canonicalName(_ name: String) -> String {
        let tokens = TextNormalizer.tokens(TextNormalizer.normalize(name))
        for t in tokens { if let e = match(token: t) { return e.inn } }
        return name.lowercased()
    }

    func entry(inn: String) -> Entry? { entries.first { $0.inn == inn } }
}

nonisolated enum TextNormalizer {
    /// Lowercase, strip diacritics (č ć → c, š → s, ž → z, đ → dj) for matching.
    static func normalize(_ s: String) -> String {
        s.lowercased()
            .replacingOccurrences(of: "đ", with: "dj")
            .folding(options: .diacriticInsensitive, locale: nil)
    }

    static func tokens(_ normalized: String) -> [String] {
        normalized.split { !($0.isLetter || $0.isNumber) }.map(String.init)
    }
}
