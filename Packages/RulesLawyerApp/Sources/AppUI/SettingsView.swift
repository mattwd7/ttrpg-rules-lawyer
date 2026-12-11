import LiveSession
import SwiftUI

/// Settings: Listening, and Content with packs and corrections. The other sections arrive with the settings step.
struct SettingsView: View {
    let session: SessionModel
    let packs: PackManager
    @AppStorage(SettingsKey.showLiveTranscript) private var showLiveTranscript = true
    @AppStorage(SettingsKey.voiceCommandEnabled) private var voiceCommandEnabled = true
    @AppStorage(SettingsKey.chimeEnabled) private var chimeEnabled = true
    @AppStorage(SettingsKey.resumeAfterSeconds) private var resumeAfterSeconds = 20
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("Listening") {
                    Toggle("Voice command (“Rules Lawyer, …”)", isOn: $voiceCommandEnabled)
                        .accessibilityIdentifier("voiceCommandToggle")
                    Toggle("Chime when a command finds a term", isOn: $chimeEnabled)
                        .disabled(!voiceCommandEnabled)
                        .accessibilityIdentifier("chimeToggle")
                    Picker("Resume the feed after", selection: $resumeAfterSeconds) {
                        ForEach([10, 20, 30, 60], id: \.self) { Text("\($0) seconds").tag($0) }
                    }
                    .accessibilityIdentifier("resumeAfterPicker")
                    Toggle("Show live transcript", isOn: $showLiveTranscript)
                        .accessibilityIdentifier("showLiveTranscriptToggle")
                    LabeledContent("Transcription engine", value: session.engineKind.displayName)
                    LabeledContent("Language", value: session.listening.info?.localeName ?? "Shown once listening starts")
                    LabeledContent("Input", value: session.listening.info?.inputName ?? "Shown once listening starts")
                }
                Section("Content") {
                    NavigationLink("Content packs") { PackListView(packs: packs) }
                        .accessibilityIdentifier("contentPacksLink")
                    NavigationLink("Corrections") { CorrectionsListView(session: session, packs: packs) }
                        .accessibilityIdentifier("correctionsLink")
                }
            }
            .navigationTitle("Settings")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .modifier(PackNoticePresenter(packs: packs, isActive: true))
    }
}
