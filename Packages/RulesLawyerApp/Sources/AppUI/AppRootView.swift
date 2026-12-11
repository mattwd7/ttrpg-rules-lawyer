import Foundation
import Listening
import LiveSession
import PackStore
import SwiftUI

/// The app's whole window. Launch with `-demo` to replay `DemoScript` instead of using the microphone.
public struct AppRootView: View {
    @State private var launch: Result<LaunchedApp, any Error>?
    /// A file opened before the app finished launching. It's imported as soon as the app is ready.
    @State private var pendingURL: URL?
    @State private var handledLaunchPack = false

    public init() {}

    public var body: some View {
        Group {
            switch launch {
            case .success(let app):
                MainScreen(session: app.session, packs: app.packs)
            case .failure(let error):
                ContentUnavailableView("Rules couldn't be loaded", systemImage: "exclamationmark.triangle", description: Text(String(describing: error)))
            case nil:
                Color.clear
            }
        }
        // Registered from the first render, so a file that opened the app is never dropped.
        .onOpenURL { url in
            if case .success(let app)? = launch {
                app.packs.importFile(at: url)
            } else {
                pendingURL = url
            }
        }
        .task {
            // Built once here, not in the @State initializer, which SwiftUI may run on every re-creation of this view.
            if launch == nil {
                launch = AppLaunch.make(arguments: ProcessInfo.processInfo.arguments, bundle: .main)
            }
            handleOpenedFiles()
        }
        .preferredColorScheme(.dark)
    }

    /// Imports the file that was opened during launch and the `-openPack` file, each once.
    private func handleOpenedFiles() {
        guard case .success(let app)? = launch else { return }
        if let url = pendingURL {
            pendingURL = nil
            app.packs.importFile(at: url)
        }
        if !handledLaunchPack {
            handledLaunchPack = true
            if let url = AppLaunch.packToOpen(arguments: ProcessInfo.processInfo.arguments) {
                app.packs.importFile(at: url)
            }
        }
    }
}

@MainActor
struct LaunchedApp {
    let session: SessionModel
    let packs: PackManager
}

@MainActor
enum AppLaunch {
    static func make(arguments: [String], bundle: Bundle) -> Result<LaunchedApp, any Error> {
        Result {
            guard let url = bundle.url(forResource: "srd-5.1", withExtension: "json") else {
                throw CocoaError(.fileNoSuchFile, userInfo: [NSFilePathErrorKey: "srd-5.1.json"])
            }
            let isDemo = arguments.contains("-demo")
            let folder = dataFolder(isDemo: isDemo, reset: arguments.contains("-resetDemoData"))
            let database = try LibraryStorage.openDatabase(at: folder.appending(path: "library.sqlite"))
            try database.installBuiltIn(Data(contentsOf: url))
            let preferences = DatabasePreferencesStore(database: database)
            if !isDemo {
                try? preferences.importFile(.standard())
            }

            let engine: any TranscriptionEngine
            if isDemo {
                let fast = arguments.contains("-demoFast")
                engine = ScriptedEngine(lines: DemoScript.lines, wordDelay: .milliseconds(fast ? 40 : 250), linePause: .seconds(fast ? 0.3 : 2))
            } else {
                engine = AppleSpeechEngine.preferred(contextualStrings: SpeechHints.contextualStrings)
            }
            let library = ContentLibrary(packs: try database.enabledPacks(), corrections: try database.corrections())
            let session = SessionModel(library: library, engine: engine, preferences: preferences, chime: Chime.play)
            return LaunchedApp(session: session, packs: PackManager(database: database, session: session))
        }
    }

    /// `Application Support/RulesLawyer`. Demo runs use a separate temporary folder so they never touch real packs,
    /// pins, or mutes, and `-resetDemoData` empties it first.
    static func dataFolder(isDemo: Bool, reset: Bool) -> URL {
        guard isDemo else {
            return FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appending(path: "RulesLawyer")
        }
        let folder = FileManager.default.temporaryDirectory.appending(path: "RulesLawyerDemo")
        if reset {
            try? FileManager.default.removeItem(at: folder)
        }
        return folder
    }

    /// In demo runs, `-openPack <path>` imports a pack file at launch, the same way opening it from Files does.
    static func packToOpen(arguments: [String]) -> URL? {
        guard arguments.contains("-demo"), let index = arguments.firstIndex(of: "-openPack"), index + 1 < arguments.count else { return nil }
        return URL(fileURLWithPath: arguments[index + 1])
    }
}
