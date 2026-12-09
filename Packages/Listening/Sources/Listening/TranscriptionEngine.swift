import Foundation

public enum TranscriptEvent: Equatable, Sendable {
    /// In-progress text. Each one replaces the previous volatile text. Display only.
    case volatile(String)
    /// Text the transcriber won't change again. Only this is matched.
    case finalized(String)
}

public enum EngineKind: String, Equatable, Sendable {
    case appleSpeech, appleDictation, whisper, demo

    public var displayName: String {
        switch self {
        case .appleSpeech: "Apple Speech"
        case .appleDictation: "Apple Dictation"
        case .whisper: "Whisper"
        case .demo: "Demo transcript"
        }
    }
}

public struct EngineInfo: Equatable, Sendable {
    public let kind: EngineKind
    public let locale: Locale
    public let inputName: String

    public init(kind: EngineKind, locale: Locale, inputName: String) {
        self.kind = kind
        self.locale = locale
        self.inputName = inputName
    }

    public var localeName: String {
        Locale.current.localizedString(forIdentifier: locale.identifier) ?? locale.identifier
    }
}

public enum ListeningFailure: Error, Equatable, Sendable {
    case microphoneDenied
    case modelUnavailable
    case unsupportedLocale
    case engineFailed(String)

    /// Permanent failures need the user to act; retrying on a timer won't fix them.
    public var isPermanent: Bool {
        switch self {
        case .microphoneDenied, .modelUnavailable, .unsupportedLocale: true
        case .engineFailed: false
        }
    }
}

public struct TranscriptionSession: Sendable {
    public let info: EngineInfo
    public let events: AsyncThrowingStream<TranscriptEvent, any Error>

    public init(info: EngineInfo, events: AsyncThrowingStream<TranscriptEvent, any Error>) {
        self.info = info
        self.events = events
    }
}

/// One way of turning microphone audio into text. The listening controller owns restarts.
public protocol TranscriptionEngine: AnyObject, Sendable {
    var kind: EngineKind { get }

    /// Gets permission, prepares the speech model, and starts capturing.
    /// Calls `onDownloadingModel` before a model download begins.
    /// Throws `ListeningFailure` when it can't start.
    func start(onDownloadingModel: @escaping @MainActor @Sendable () -> Void) async throws -> TranscriptionSession

    /// Stops capturing and finishes the current session's events. Safe to call when not started.
    func stop() async
}
