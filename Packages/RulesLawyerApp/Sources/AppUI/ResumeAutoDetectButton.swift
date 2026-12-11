import LiveSession
import SwiftUI

/// Ends a feed hold early. Its fill drains from right to left as the hold runs out,
/// and the feed resumes (removing the button) when it is empty.
struct ResumeAutoDetectButton: View {
    let session: SessionModel

    var body: some View {
        TimelineView(.animation) { context in
            let fraction = session.holdRemainingFraction(at: context.date) ?? 0
            Button { session.resumeAutoDetect() } label: {
                Label("Resume auto-detect", systemImage: "waveform")
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(alignment: .leading) {
                        GeometryReader { geometry in
                            Rectangle()
                                .fill(Theme.gold.opacity(0.35))
                                .frame(width: geometry.size.width * fraction)
                        }
                    }
                    .clipShape(Capsule())
            }
            .buttonStyle(.bordered)
            .accessibilityIdentifier("resumeAutoDetectButton")
        }
    }
}
