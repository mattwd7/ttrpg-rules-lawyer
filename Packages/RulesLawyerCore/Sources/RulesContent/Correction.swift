import Foundation

/// A phrase the transcriber produces, mapped to the term that was meant: "gravel" to Grappled (condition).
/// It's kept on the device apart from packs and keyed by term, so it survives pack updates and reordering.
public struct Correction: Hashable, Codable, Sendable {
    /// Normalized, like a term's name.
    public let phrase: String
    public let term: TermKey
    public let createdAt: Date

    public init(phrase: String, term: TermKey, createdAt: Date) {
        self.phrase = Normalizer.normalize(phrase)
        self.term = term
        self.createdAt = createdAt
    }
}
