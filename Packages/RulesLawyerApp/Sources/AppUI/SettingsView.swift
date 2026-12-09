import LiveSession
import SwiftUI

/// The Listening section of Settings. The other sections arrive with the settings step.
struct SettingsView: View {
    let session: SessionModel
    @AppStorage(SettingsKey.showLiveTranscript) private var showLiveTranscript = true
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("Listening") {
                    Toggle("Show live transcript", isOn: $showLiveTranscript)
                        .accessibilityIdentifier("showLiveTranscriptToggle")
                    LabeledContent("Transcription engine", value: session.engineKind.displayName)
                    LabeledContent("Language", value: session.listening.info?.localeName ?? "Shown once listening starts")
                    LabeledContent("Input", value: session.listening.info?.inputName ?? "Shown once listening starts")
                }
            }
            .navigationTitle("Settings")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
