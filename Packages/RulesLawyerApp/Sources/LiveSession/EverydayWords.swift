import Foundation
import RulesContent

/// Common English words. A correction made only of these, like "fire" or "hold on", also comes up in ordinary
/// talk, so the app warns before saving it. The bundled list comes from `tools/everyday-words`.
public struct EverydayWords: Sendable {
    private let words: Set<String>

    public init(_ words: some Sequence<String>) {
        self.words = Set(words.map(Normalizer.normalize).filter { !$0.isEmpty })
    }

    /// One word per line. Blank lines and lines starting with `#` are skipped.
    public init(text: String) {
        self.init(text.split(whereSeparator: \.isNewline).map(String.init).filter { !$0.hasPrefix("#") })
    }

    /// The list bundled with the app. Empty if the file is missing, so a packaging mistake only costs warnings.
    public static let english: EverydayWords = {
        guard let url = Bundle.module.url(forResource: "everyday-words-en", withExtension: "txt"),
              let text = try? String(contentsOf: url, encoding: .utf8) else { return EverydayWords([]) }
        return EverydayWords(text: text)
    }()

    public var count: Int { words.count }

    /// Whether a single word is common. The word is normalized first, so "Don't" matches "dont".
    public func contains(_ word: String) -> Bool {
        words.contains(Normalizer.normalize(word))
    }
}
