import AudioToolbox
import Foundation
import LiveSession
#if canImport(UIKit)
import UIKit
#endif

/// The short sound when a voice command finds a term.
enum Chime {
    @MainActor static func play() {
        AudioServicesPlaySystemSound(1057)
    }
}

/// Feeds battery and heat changes to the session. Runs until cancelled.
@MainActor
enum DeviceMonitor {
    static func run(for session: SessionModel) async {
        #if canImport(UIKit)
        UIDevice.current.isBatteryMonitoringEnabled = true
        await session.updateDevice(current())
        async let level: Void = watch(UIDevice.batteryLevelDidChangeNotification, session)
        async let state: Void = watch(UIDevice.batteryStateDidChangeNotification, session)
        async let thermal: Void = watch(ProcessInfo.thermalStateDidChangeNotification, session)
        _ = await (level, state, thermal)
        #endif
    }

    #if canImport(UIKit)
    private static func watch(_ name: Notification.Name, _ session: SessionModel) async {
        for await _ in NotificationCenter.default.notifications(named: name).map({ _ in () }) {
            await session.updateDevice(current())
        }
    }

    private static func current() -> DeviceConditions {
        let device = UIDevice.current
        let thermal: ThermalLevel = switch ProcessInfo.processInfo.thermalState {
        case .nominal: .nominal
        case .fair: .fair
        case .serious: .serious
        case .critical: .critical
        @unknown default: .nominal
        }
        return DeviceConditions(
            batteryLevel: device.batteryLevel < 0 ? nil : Double(device.batteryLevel),
            isCharging: device.batteryState == .charging || device.batteryState == .full,
            thermal: thermal
        )
    }
    #endif
}

#if canImport(UIKit)
import SwiftUI
import UIKit.UIGestureRecognizerSubclass

/// Reports every touch that starts inside `region` (in window coordinates) without interfering with it.
/// SwiftUI gestures can't observe touches that a list or scroll view already handles, so this sits on the window.
struct TouchObserver: UIViewRepresentable {
    let region: CGRect
    let onTouch: () -> Void

    func makeUIView(context: Context) -> ObserverView {
        ObserverView()
    }

    func updateUIView(_ view: ObserverView, context: Context) {
        view.region = region
        view.onTouch = onTouch
    }

    final class ObserverView: UIView {
        var region: CGRect = .zero
        var onTouch: () -> Void = {}
        private var recognizer: TouchDownRecognizer?

        override init(frame: CGRect) {
            super.init(frame: frame)
            isUserInteractionEnabled = false
        }

        required init?(coder: NSCoder) { nil }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            if let recognizer {
                recognizer.view?.removeGestureRecognizer(recognizer)
                self.recognizer = nil
            }
            guard let window else { return }
            let recognizer = TouchDownRecognizer { [weak self] point in
                guard let self, self.region.contains(point) else { return }
                self.onTouch()
            }
            window.addGestureRecognizer(recognizer)
            self.recognizer = recognizer
        }
    }
}

final class TouchDownRecognizer: UIGestureRecognizer, UIGestureRecognizerDelegate {
    private let handler: (CGPoint) -> Void

    init(handler: @escaping (CGPoint) -> Void) {
        self.handler = handler
        super.init(target: nil, action: nil)
        cancelsTouchesInView = false
        delaysTouchesBegan = false
        delaysTouchesEnded = false
        delegate = self
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        if let touch = touches.first, let view {
            handler(touch.location(in: view))
        }
        state = .failed
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
        true
    }
}
#endif
