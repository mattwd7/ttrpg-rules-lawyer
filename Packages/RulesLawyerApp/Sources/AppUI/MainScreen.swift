import Listening
import LiveSession
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// The phrase the correction picker was opened for.
private struct CorrectionPhrase: Identifiable {
    let id = UUID()
    let text: String
}

struct MainScreen: View {
    let session: SessionModel
    let packs: PackManager
    @AppStorage(SettingsKey.showLiveTranscript) private var showLiveTranscript = true
    @AppStorage(SettingsKey.voiceCommandEnabled) private var voiceCommandEnabled = true
    @AppStorage(SettingsKey.chimeEnabled) private var chimeEnabled = true
    @AppStorage(SettingsKey.resumeAfterSeconds) private var resumeAfterSeconds = 20
    @State private var showingSettings = false
    @State private var contentFrame = CGRect.zero
    @State private var searchText = ""
    @State private var correctionPhrase: CorrectionPhrase?

    var body: some View {
        VStack(spacing: 0) {
            topBar
            Divider()
            DeviceBannersView(banners: session.device.banners)
            GeometryReader { geometry in
                HStack(spacing: 0) {
                    Group {
                        if isSearching {
                            SearchResultsView(session: session, packs: packs, query: searchText)
                        } else {
                            FeedListView(session: session)
                        }
                    }
                    .frame(width: geometry.size.width * 0.36)
                    Divider()
                    ReaderView(session: session)
                }
            }
            .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .global) }) { contentFrame = $0 }
            .overlay(alignment: .bottom) {
                if let toast = session.muteToast {
                    MuteToastView(toast: toast) { session.undoMute() }
                }
            }
            .animation(.default, value: session.muteToast)
            if showLiveTranscript {
                TranscriptStripView(session: session) { correctionPhrase = CorrectionPhrase(text: $0) }
            }
        }
        #if canImport(UIKit)
        .background {
            TouchObserver(region: contentFrame) {
                session.touch()
                if correctionPhrase == nil { session.cancelSelection() }
            }
        }
        #endif
        .sheet(isPresented: $showingSettings) { SettingsView(session: session, packs: packs) }
        .sheet(item: $correctionPhrase, onDismiss: { session.cancelSelection() }) { phrase in
            CorrectionPickerView(session: session, packs: packs, phrase: phrase.text)
        }
        .modifier(PackNoticePresenter(packs: packs, isActive: !showingSettings))
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                session.tick()
            }
        }
        .task { await AudioSessionMonitor.run(for: session.listening) }
        .task { await DeviceMonitor.run(for: session) }
        .onChange(of: searchText) { session.touch() }
        .onChange(of: settings, initial: true) { _, settings in
            session.settings = settings
        }
        .onChange(of: session.listening.isActive, initial: true) { _, active in
            #if canImport(UIKit)
            UIApplication.shared.isIdleTimerDisabled = active
            #endif
        }
    }

    private var isSearching: Bool {
        !searchText.trimmingCharacters(in: .whitespaces).isEmpty
    }

    private var settings: ListeningSettings {
        ListeningSettings(commandsEnabled: voiceCommandEnabled, chimeEnabled: chimeEnabled, resumeAfter: TimeInterval(resumeAfterSeconds))
    }

    private var topBar: some View {
        HStack(spacing: 12) {
            Text("Rules Lawyer").font(.title2.bold())
            ListeningIndicator(session: session)
            Spacer()
            SearchField(text: $searchText)
            if session.feed.isFrozen {
                Button("Resume auto-detect", systemImage: "waveform") { session.resumeAutoDetect() }
                    .buttonStyle(.bordered)
                    .accessibilityIdentifier("resumeAutoDetectButton")
            }
            if session.feed.newCount > 0 {
                Button("↑ \(session.feed.newCount) new") { session.showNew() }
                    .buttonStyle(.bordered)
                    .tint(Theme.gold)
                    .accessibilityIdentifier("newTermsButton")
            }
            Button(ListeningAction(status: session.listening.status).title) {
                Task { await session.performListeningAction() }
            }
            .buttonStyle(.borderedProminent)
            .accessibilityIdentifier("listeningButton")
            Button { showingSettings = true } label: {
                Image(systemName: "gearshape").imageScale(.large)
            }
            .accessibilityLabel("Settings")
            .accessibilityIdentifier("settingsButton")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }
}
