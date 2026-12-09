import Foundation

/// The short "how long ago" label on list rows.
public enum RelativeTime {
    public static func text(since date: Date, now: Date) -> String {
        let seconds = max(0, now.timeIntervalSince(date))
        switch seconds {
        case ..<60: return "just now"
        case ..<3600: return "\(Int(seconds / 60)) min ago"
        default: return "\(Int(seconds / 3600)) hr ago"
        }
    }
}
