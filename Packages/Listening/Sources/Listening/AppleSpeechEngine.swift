import AVFoundation
import Speech

/// On-device transcription with `SpeechTranscriber`, or `DictationTranscriber` where that isn't available.
public actor AppleSpeechEngine: TranscriptionEngine {
    public nonisolated let kind: EngineKind
    private let requestedLocale: Locale
    private let contextualStrings: [String]

    private var audioEngine: AVAudioEngine?
    private var analyzer: SpeechAnalyzer?
    private var inputContinuation: AsyncStream<AnalyzerInput>.Continuation?
    private var eventContinuation: AsyncThrowingStream<TranscriptEvent, any Error>.Continuation?
    private var resultsTask: Task<Void, Never>?
    /// Bumped by every `start()` and `stop()`. A `start()` that finds it changed was superseded and must back out.
    private var startID = 0

    /// `contextualStrings` are vocabulary hints. Only `DictationTranscriber` uses them (up to 100).
    public init(kind: EngineKind, locale: Locale = .current, contextualStrings: [String] = []) {
        precondition(kind == .appleSpeech || kind == .appleDictation, "AppleSpeechEngine runs Apple Speech or Apple Dictation")
        self.kind = kind
        self.requestedLocale = locale
        self.contextualStrings = Array(contextualStrings.prefix(100))
    }

    /// Apple Speech when the device supports it, otherwise Apple Dictation.
    public static func preferred(locale: Locale = .current, contextualStrings: [String] = []) -> AppleSpeechEngine {
        AppleSpeechEngine(kind: SpeechTranscriber.isAvailable ? .appleSpeech : .appleDictation, locale: locale, contextualStrings: contextualStrings)
    }

    public func start(onDownloadingModel: @escaping @MainActor @Sendable () -> Void) async throws -> TranscriptionSession {
        startID += 1
        let id = startID
        stopNow()
        try await AudioInput.requestMicrophone()
        try ensureCurrent(id)

        let module: any SpeechModule
        let locale: Locale
        let (events, eventContinuation) = AsyncThrowingStream.makeStream(of: TranscriptEvent.self)
        self.eventContinuation = eventContinuation
        switch kind {
        case .appleSpeech:
            let supportedLocale = await SpeechTranscriber.supportedLocale(equivalentTo: requestedLocale)
            try ensureCurrent(id)
            guard let supported = supportedLocale else { throw ListeningFailure.unsupportedLocale }
            // `fastResults` finalizes sooner without costing accuracy.
            let transcriber = SpeechTranscriber(locale: supported, transcriptionOptions: [], reportingOptions: [.volatileResults, .fastResults], attributeOptions: [])
            module = transcriber
            locale = supported
            resultsTask = Self.forward(transcriber.results, to: eventContinuation) { (String($0.text.characters), $0.isFinal) }
        default:
            let supportedLocale = await DictationTranscriber.supportedLocale(equivalentTo: requestedLocale)
            try ensureCurrent(id)
            guard let supported = supportedLocale else { throw ListeningFailure.unsupportedLocale }
            let transcriber = DictationTranscriber(
                locale: supported,
                contentHints: [.farField],
                transcriptionOptions: [.punctuation],
                reportingOptions: [.volatileResults, .frequentFinalization],
                attributeOptions: []
            )
            module = transcriber
            locale = supported
            resultsTask = Self.forward(transcriber.results, to: eventContinuation) { (String($0.text.characters), $0.isFinal) }
        }

        do {
            // `assetInstallationRequest` can return a request even when the model is installed (seen with
            // DictationTranscriber on an iPad 9th gen), so only ask for one when the status says it's needed.
            if await AssetInventory.status(forModules: [module]) != .installed,
               let request = try await AssetInventory.assetInstallationRequest(supporting: [module]) {
                await onDownloadingModel()
                try await request.downloadAndInstall()
            }
            try ensureCurrent(id)
        } catch is CancellationError {
            if id == startID { stopNow() }
            throw CancellationError()
        } catch let error as URLError {
            // Offline or a dropped connection: the controller's automatic restarts can recover from this.
            if id == startID { stopNow() }
            throw ListeningFailure.engineFailed(error.localizedDescription)
        } catch {
            if id == startID { stopNow() }
            throw ListeningFailure.modelUnavailable
        }

        do {
            try AudioInput.activateSession()
            let audioEngine = AVAudioEngine()
            self.audioEngine = audioEngine
            let inputNode = audioEngine.inputNode
            let inputFormat = inputNode.outputFormat(forBus: 0)
            guard inputFormat.sampleRate > 0,
                  let analyzerFormat = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith: [module], considering: inputFormat)
            else {
                try ensureCurrent(id)
                throw ListeningFailure.engineFailed("No usable microphone input")
            }
            try ensureCurrent(id)

            let converter = BufferConverter(from: inputFormat, to: analyzerFormat)
            let (inputSequence, inputContinuation) = AsyncStream.makeStream(of: AnalyzerInput.self)
            self.inputContinuation = inputContinuation
            inputNode.installTap(onBus: 0, bufferSize: 4096, format: inputFormat) { buffer, _ in
                if let converted = converter.convert(buffer) {
                    inputContinuation.yield(AnalyzerInput(buffer: converted))
                }
            }

            let analyzer = SpeechAnalyzer(modules: [module])
            self.analyzer = analyzer
            if kind == .appleDictation, !contextualStrings.isEmpty {
                let context = AnalysisContext()
                context.contextualStrings[.general] = contextualStrings
                try await analyzer.setContext(context)
                try ensureCurrent(id)
            }
            try await analyzer.prepareToAnalyze(in: analyzerFormat)
            try ensureCurrent(id)
            audioEngine.prepare()
            try audioEngine.start()
            try await analyzer.start(inputSequence: inputSequence)
            try ensureCurrent(id)
        } catch is CancellationError {
            if id == startID { stopNow() }
            throw CancellationError()
        } catch let failure as ListeningFailure {
            if id == startID { stopNow() }
            throw failure
        } catch {
            if id == startID { stopNow() }
            throw ListeningFailure.engineFailed(error.localizedDescription)
        }

        return TranscriptionSession(info: EngineInfo(kind: kind, locale: locale, inputName: AudioInput.currentInputName), events: events)
    }

    public func stop() async {
        startID += 1
        let analyzer = self.analyzer
        stopNow()
        await analyzer?.cancelAndFinishNow()
    }

    /// Throws when a newer `start()` or a `stop()` has superseded this start, or the task was cancelled.
    private func ensureCurrent(_ id: Int) throws {
        if id != startID || Task.isCancelled { throw CancellationError() }
    }

    private func stopNow() {
        audioEngine?.inputNode.removeTap(onBus: 0)
        audioEngine?.stop()
        audioEngine = nil
        inputContinuation?.finish()
        inputContinuation = nil
        resultsTask?.cancel()
        resultsTask = nil
        eventContinuation?.finish()
        eventContinuation = nil
        analyzer = nil
        AudioInput.deactivateSession()
    }

    private static func forward<Results: AsyncSequence & Sendable>(
        _ results: Results,
        to continuation: AsyncThrowingStream<TranscriptEvent, any Error>.Continuation,
        read: @escaping @Sendable (Results.Element) -> (text: String, isFinal: Bool)
    ) -> Task<Void, Never> {
        Task {
            do {
                for try await result in results {
                    let (raw, isFinal) = read(result)
                    let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
                    if isFinal {
                        if !text.isEmpty { continuation.yield(.finalized(text)) }
                    } else {
                        continuation.yield(.volatile(text))
                    }
                }
                continuation.finish()
            } catch {
                continuation.finish(throwing: error)
            }
        }
    }
}
