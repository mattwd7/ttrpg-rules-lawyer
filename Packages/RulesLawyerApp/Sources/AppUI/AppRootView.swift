import Foundation
import Listening
import LiveSession
import SwiftUI

/// The app's whole window. Launch with `-demo` to replay `DemoScript` instead of using the microphone.
public struct AppRootView: View {
    @State private var launch: Result<SessionModel, any Error>?

    public init() {}

    public var body: some View {
        Group {
            switch launch {
            case .success(let session):
                MainScreen(session: session)
            case .failure(let error):
                ContentUnavailableView("Rules couldn't be loaded", systemImage: "exclamationmark.triangle", description: Text(String(describing: error)))
            case nil:
                Color.clear
            }
        }
        .task {
            // Built once here, not in the @State initializer, which SwiftUI may run on every re-creation of this view.
            if launch == nil {
                launch = AppLaunch.make(arguments: ProcessInfo.processInfo.arguments, bundle: .main)
            }
        }
        .preferredColorScheme(.dark)
    }
}

@MainActor
enum AppLaunch {
    static func make(arguments: [String], bundle: Bundle) -> Result<SessionModel, any Error> {
        Result {
            guard let url = bundle.url(forResource: "srd-5.1", withExtension: "json") else {
                throw CocoaError(.fileNoSuchFile, userInfo: [NSFilePathErrorKey: "srd-5.1.json"])
            }
            let library = try ContentLibrary.bundled(at: url)
            let engine: any TranscriptionEngine
            if arguments.contains("-demo") {
                let fast = arguments.contains("-demoFast")
                engine = ScriptedEngine(lines: DemoScript.lines, wordDelay: .milliseconds(fast ? 40 : 250), linePause: .seconds(fast ? 0.3 : 2))
            } else {
                engine = AppleSpeechEngine.preferred(contextualStrings: SpeechHints.contextualStrings)
            }
            return SessionModel(library: library, engine: engine)
        }
    }
}
