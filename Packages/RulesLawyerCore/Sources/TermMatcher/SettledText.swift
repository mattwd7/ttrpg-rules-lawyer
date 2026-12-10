import Foundation
import RulesContent

/// Tracks how much of the in-progress (volatile) text has stopped changing.
/// A token is settled once it, and every token before it, has kept the same normalized text for `delay` seconds.
public struct SettledText: Sendable {
    public let delay: TimeInterval
    private var tokens: [String] = []
    /// When each token took its current value.
    private var since: [Date] = []

    public init(delay: TimeInterval = 1) {
        self.delay = delay
    }

    /// Records the latest in-progress text. Tokens that match the previous text's keep their age.
    public mutating func update(_ text: String, at now: Date) {
        let newTokens = Normalizer.tokens(text)
        let kept = zip(tokens, newTokens).prefix { $0.0 == $0.1 }.count
        since = Array(since.prefix(kept)) + Array(repeating: now, count: newTokens.count - kept)
        tokens = newTokens
    }

    /// Forgets the in-progress text, for example once it's finalized.
    public mutating func clear() {
        tokens = []
        since = []
    }

    /// How many leading tokens have been unchanged for at least `delay` seconds.
    public func settledCount(at now: Date) -> Int {
        since.prefix { now.timeIntervalSince($0) >= delay }.count
    }
}
