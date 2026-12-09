import Listening
import LiveSession
import SwiftUI

/// The dot in the top bar. Tapping it shows which engine, language, and microphone are in use.
struct ListeningIndicator: View {
    let session: SessionModel
    @State private var showingDetails = false

    var body: some View {
        Button { showingDetails = true } label: {
            Circle()
                .fill(Theme.color(for: session.indicator))
                .frame(width: 12, height: 12)
                .padding(10)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Listening details")
        .accessibilityValue(Self.spokenState(session.indicator))
        .accessibilityIdentifier("listeningIndicator")
        .popover(isPresented: $showingDetails) {
            EngineDetails(session: session)
                .padding()
                .frame(minWidth: 280)
        }
    }
}

extension ListeningIndicator {
    static func spokenState(_ state: IndicatorState) -> String {
        switch state {
        case .off: "Not listening"
        case .working: "Starting"
        case .listening: "Listening"
        case .held: "Listening, feed held"
        case .problem: "Problem"
        }
    }
}

struct EngineDetails: View {
    let session: SessionModel

    var body: some View {
        Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 8) {
            row("Transcription", session.engineKind.displayName)
            row("Language", session.listening.info?.localeName ?? "Shown once listening starts")
            row("Input", session.listening.info?.inputName ?? "Shown once listening starts")
            if let message = session.statusMessage {
                row("Status", message)
            }
        }
        .accessibilityIdentifier("engineDetails")
    }

    private func row(_ label: String, _ value: String) -> some View {
        GridRow {
            Text(label).foregroundStyle(.secondary)
            Text(value)
        }
    }
}
