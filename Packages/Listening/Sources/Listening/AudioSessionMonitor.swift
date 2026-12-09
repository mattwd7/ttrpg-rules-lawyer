import AVFoundation

/// Forwards audio interruptions (calls, Siri) and microphone connects and disconnects to the controller.
/// Does nothing on macOS, which has no audio session.
@MainActor
public enum AudioSessionMonitor {
    /// Runs until the calling task is cancelled.
    public static func run(for controller: ListeningController) async {
        #if os(iOS)
        async let interruptions: Void = watchInterruptions(controller)
        async let routes: Void = watchRouteChanges(controller)
        _ = await (interruptions, routes)
        #endif
    }

    #if os(iOS)
    private static func watchInterruptions(_ controller: ListeningController) async {
        let types = NotificationCenter.default.notifications(named: AVAudioSession.interruptionNotification)
            .map { $0.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt }
        for await raw in types {
            switch raw.flatMap(AVAudioSession.InterruptionType.init) {
            case .began: await controller.interruptionBegan()
            case .ended: controller.interruptionEnded()
            default: break
            }
        }
    }

    private static func watchRouteChanges(_ controller: ListeningController) async {
        let reasons = NotificationCenter.default.notifications(named: AVAudioSession.routeChangeNotification)
            .map { $0.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt }
        for await raw in reasons {
            switch raw.flatMap(AVAudioSession.RouteChangeReason.init) {
            case .newDeviceAvailable, .oldDeviceUnavailable: await controller.routeChanged()
            default: break
            }
        }
    }
    #endif
}
