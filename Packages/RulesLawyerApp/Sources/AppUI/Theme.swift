import LiveSession
import RulesContent
import SwiftUI

enum Theme {
    static let gold = Color(red: 0.95, green: 0.75, blue: 0.25)

    static func color(for category: TermCategory) -> Color {
        switch category {
        case .condition: .orange
        case .spell: .purple
        case .action: .blue
        case .rule: .teal
        case .classFeature: .red
        case .speciesTrait: .green
        case .weapon: .cyan
        case .weaponProperty: .mint
        case .armor: .brown
        case .magicItem: .pink
        case .feat: .indigo
        case .other: .gray
        }
    }

    static func label(for category: TermCategory) -> String {
        switch category {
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

    static func color(for indicator: IndicatorState) -> Color {
        switch indicator {
        case .off: .gray
        case .working: .green.opacity(0.45)
        case .listening: .green
        case .held: gold
        case .problem: .red
        }
    }
}

enum SettingsKey {
    static let showLiveTranscript = "showLiveTranscript"
    static let transcriptCollapsed = "transcriptStripCollapsed"
}
