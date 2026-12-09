import Feed
import Foundation
import Listening
import RulesContent

extension TermCategory {
    /// Sentence case, as shown in category tags: "Spell", "Weapon property".
    public var displayName: String {
        switch self {
        case .condition: "Condition"
        case .spell: "Spell"
        case .action: "Action"
        case .rule: "Rule"
        case .classFeature: "Class feature"
        case .speciesTrait: "Species trait"
        case .weapon: "Weapon"
        case .weaponProperty: "Weapon property"
        case .armor: "Armor"
        case .magicItem: "Magic item"
        case .feat: "Feat"
        case .other: "Other"
        }
    }
}

extension Entry {
    /// "Light (spell)", used wherever two terms could share a name.
    public var labelWithCategory: String {
        "\(name) (\(category.displayName.lowercased()))"
    }
}

/// A listening failure the reader explains in full, with a way out.
public enum ListeningProblem: Equatable, Sendable {
    case microphoneDenied
    case modelUnavailable

    public init?(status: ListeningStatus) {
        switch status {
        case .failed(.microphoneDenied): self = .microphoneDenied
        case .failed(.modelUnavailable): self = .modelUnavailable
        default: return nil
        }
    }

    public var title: String {
        switch self {
        case .microphoneDenied: "Microphone access is off"
        case .modelUnavailable: "The speech model isn't installed"
        }
    }

    public var message: String {
        switch self {
        case .microphoneDenied:
            "Rules Lawyer listens to your table so it can show the rules you mention. Audio stays on this iPad and is never saved. Turn on the microphone for Rules Lawyer in Settings."
        case .modelUnavailable:
            "Rules Lawyer needs to download Apple's on-device speech model once. Connect to the internet, then try again. After that, listening works offline."
        }
    }

    public var actionTitle: String {
        switch self {
        case .microphoneDenied: "Open Settings"
        case .modelUnavailable: "Try again"
        }
    }
}

/// The five-second "Muted … Undo" message after a mute.
public struct MuteToast: Equatable, Sendable {
    public static let duration: TimeInterval = 5

    public let message: String
    let terms: Set<TermKey>
    let removed: [RemovedTerm]
    let shownAt: Date
}
