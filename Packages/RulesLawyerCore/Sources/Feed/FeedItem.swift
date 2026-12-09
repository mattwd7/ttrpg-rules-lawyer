import Foundation
import RulesContent

public enum FeedItemKey: Hashable, Sendable {
    case terms(Set<TermKey>)
    case notFound(String)
}

public struct FeedItem: Equatable, Identifiable, Sendable {
    public enum Origin: Equatable, Sendable {
        case heard, asked, notFound
    }

    public internal(set) var id: FeedItemKey
    public internal(set) var displaySize: DisplaySize
    public internal(set) var origin: Origin
    public internal(set) var lastSurfacedAt: Date
    public internal(set) var heardCount: Int
}
