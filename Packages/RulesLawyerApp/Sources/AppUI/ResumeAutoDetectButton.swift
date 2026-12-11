import LiveSession
import SwiftUI

/// Ends a feed hold early. A tint of the accent color drains from right to left across the button
/// as the hold runs out, and the feed resumes (removing the button) when it is empty.
/// It keeps the size of a standard bordered button.
struct ResumeAutoDetectButton: View {
    let session: SessionModel

    private let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)

    var body: some View {
        TimelineView(.animation) { context in
            let fraction = session.holdRemainingFraction(at: context.date) ?? 0
            Button("Resume auto-detect", systemImage: "waveform") { session.resumeAutoDetect() }
                .buttonStyle(.bordered)
                .buttonBorderShape(.roundedRectangle(radius: 8))
                .overlay(alignment: .leading) {
                    GeometryReader { geometry in
                        Color.accentColor.opacity(0.3)
                            .frame(width: geometry.size.width * fraction)
                    }
                    .allowsHitTesting(false)
                }
                .clipShape(shape)
                .accessibilityIdentifier("resumeAutoDetectButton")
        }
    }
}
