import LiveSession
import SwiftUI

/// Battery and heat warnings under the top bar. They never block anything.
struct DeviceBannersView: View {
    let banners: [DeviceBanner]

    var body: some View {
        VStack(spacing: 0) {
            ForEach(banners) { banner in
                HStack(spacing: 10) {
                    Image(systemName: banner == .lowBattery ? "battery.25" : "thermometer.high")
                    Text(banner.text)
                    Spacer()
                }
                .font(.subheadline.weight(.medium))
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(banner.isSevere ? Color.red.opacity(0.3) : Theme.gold.opacity(0.2))
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("banner.\(banner.rawValue)")
            }
        }
    }
}

/// "Muted Help (action) for automatic detection. Undo"
struct MuteToastView: View {
    let toast: MuteToast
    let undo: () -> Void

    var body: some View {
        HStack(spacing: 16) {
            Text(toast.message)
            Button("Undo", action: undo)
                .bold()
                .foregroundStyle(Theme.gold)
                .accessibilityIdentifier("undoMuteButton")
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(.regularMaterial, in: Capsule())
        .padding(.bottom, 16)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("muteToast")
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }
}
