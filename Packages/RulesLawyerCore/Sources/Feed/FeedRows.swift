import Foundation
import RulesContent

public enum FeedRow: Equatable, Identifiable, Sendable {
    case item(FeedItem)
    case chipGroup([FeedItem])

    public var id: FeedItemKey {
        switch self {
        case .item(let item): item.id
        case .chipGroup(let items): items[0].id
        }
    }
}

public enum FeedRows {
    public static let chipGroupWindow: TimeInterval = 60

    public static func build(_ items: [FeedItem]) -> [FeedRow] {
        var rows: [FeedRow] = []
        var group: [FeedItem] = []
        for item in items {
            let groupable = item.displaySize == .chip && item.origin == .heard
            if groupable, let first = group.first, first.lastSurfacedAt.timeIntervalSince(item.lastSurfacedAt) <= chipGroupWindow {
                group.append(item)
                continue
            }
            if !group.isEmpty {
                rows.append(.chipGroup(group))
                group = []
            }
            if groupable {
                group = [item]
            } else {
                rows.append(.item(item))
            }
        }
        if !group.isEmpty { rows.append(.chipGroup(group)) }
        return rows
    }
}
