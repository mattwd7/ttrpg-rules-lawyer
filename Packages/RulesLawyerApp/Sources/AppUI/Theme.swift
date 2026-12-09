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
    static let voiceCommandEnabled = "voiceCommandEnabled"
    static let chimeEnabled = "chimeEnabled"
    static let resumeAfterSeconds = "resumeAfterSeconds"
}

/// The small uppercase category label on rows and in the reader.
struct CategoryTag: View {
    let category: TermCategory

    var body: some View {
        Text(category.displayName.uppercased())
            .font(.caption.weight(.semibold))
            .foregroundStyle(Theme.color(for: category))
    }
}
