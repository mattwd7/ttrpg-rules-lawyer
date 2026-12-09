import Listening
import LiveSession
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

struct MainScreen: View {
    let session: SessionModel
    @AppStorage(SettingsKey.showLiveTranscript) private var showLiveTranscript = true
    @State private var showingSettings = false

    var body: some View {
        VStack(spacing: 0) {
            topBar
            Divider()
            InterimFeedView(session: session)
            if showLiveTranscript {
                TranscriptStripView(session: session)
            }
        }
        .sheet(isPresented: $showingSettings) { SettingsView(session: session) }
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                session.tick()
            }
        }
        .task { await AudioSessionMonitor.run(for: session.listening) }
        .onChange(of: session.listening.isActive, initial: true) { _, active in
            #if canImport(UIKit)
            UIApplication.shared.isIdleTimerDisabled = active
            #endif
        }
        .onDisappear {
            #if canImport(UIKit)
            UIApplication.shared.isIdleTimerDisabled = false
            #endif
        }
    }

    private var topBar: some View {
        HStack(spacing: 12) {
            Text("Rules Lawyer").font(.title2.bold())
            ListeningIndicator(session: session)
            Spacer()
            if session.feed.newCount > 0 {
                Button("↑ \(session.feed.newCount) new") { session.showNew() }
                    .buttonStyle(.bordered)
                    .tint(Theme.gold)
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
