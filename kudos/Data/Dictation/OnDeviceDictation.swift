import AVFoundation
import Foundation
import Speech

/// Live dictation with SpeechAnalyzer: microphone buffers go straight to the
/// on-device transcriber and are dropped. Nothing is written to disk and
/// nothing leaves the device (the language model asset is only downloaded).
@MainActor
final class OnDeviceDictation: SpeechDictating {
    private let audioEngine = AVAudioEngine()
    private var analyzer: SpeechAnalyzer?
    private var inputContinuation: AsyncStream<AnalyzerInput>.Continuation?
    private var isRunning = false
    /// True while start() is setting things up (permission, model download,
    /// analyzer): a stop() then can't tear anything down yet, so it is
    /// remembered and start() honours it once the microphone is on.
    private var isStarting = false
    private var stopRequested = false
    /// Interruptions (a call, Siri) and route changes (headphones) stop the
    /// engine underneath us: finish cleanly so the words heard so far land.
    private var audioObservers: [NSObjectProtocol] = []

    func requestMicrophoneAccess() async -> Bool {
        switch AVAudioApplication.shared.recordPermission {
        case .granted: return true
        case .denied: return false
        default: return await AVAudioApplication.requestRecordPermission()
        }
    }

    func start(languageCode: String) async throws -> AsyncThrowingStream<String, Error> {
        guard !isStarting, !isRunning else { throw DictationError.failed }
        isStarting = true
        stopRequested = false
        defer { isStarting = false }

        guard SpeechTranscriber.isAvailable,
              let locale = await SpeechTranscriber.supportedLocale(
                equivalentTo: Locale(identifier: languageCode == "es" ? "es_ES" : "en_US")
              )
        else { throw DictationError.unavailable }

        let transcriber = SpeechTranscriber(locale: locale, preset: .progressiveTranscription)
        let modules: [any SpeechModule] = [transcriber]
        do {
            if let request = try await AssetInventory.assetInstallationRequest(supporting: modules) {
                try await request.downloadAndInstall()
            }
        } catch {
            throw DictationError.unavailable
        }
        guard let analyzerFormat = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith: modules)
        else { throw DictationError.unavailable }

        let analyzer = SpeechAnalyzer(modules: modules)
        let (inputs, continuation) = AsyncStream<AnalyzerInput>.makeStream()
        self.analyzer = analyzer
        inputContinuation = continuation

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.record, mode: .measurement, options: .duckOthers)
            try session.setActive(true, options: .notifyOthersOnDeactivation)

            try await analyzer.start(inputSequence: inputs)

            let input = audioEngine.inputNode
            let micFormat = input.outputFormat(forBus: 0)
            let converter = BufferConverter(from: micFormat, to: analyzerFormat)
            input.installTap(
                onBus: 0,
                bufferSize: 4096,
                format: micFormat,
                block: Self.tapBlock(converter: converter, continuation: continuation)
            )
            audioEngine.prepare()
            try audioEngine.start()
            isRunning = true
        } catch {
            await tearDown()
            throw DictationError.failed
        }

        let transcripts = Self.transcripts(from: transcriber)
        isStarting = false
        if stopRequested {
            // Stopped while starting: release the mic now. The stream ends
            // with whatever was finalized (normally nothing).
            await stop()
        } else {
            observeAudioSession()
        }
        return transcripts
    }

    func stop() async {
        if isStarting {
            stopRequested = true
            return
        }
        guard isRunning else { return }
        isRunning = false
        audioEngine.stop()
        audioEngine.inputNode.removeTap(onBus: 0)
        inputContinuation?.finish()
        try? await analyzer?.finalizeAndFinishThroughEndOfInput()
        await tearDown()
    }

    /// The whole transcript so far, each time it changes. Nonisolated for the
    /// same reason as the tap: onTermination can be called from any thread.
    private nonisolated static func transcripts(from transcriber: SpeechTranscriber) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { output in
            let task = Task {
                var finalized = ""
                do {
                    for try await result in transcriber.results {
                        let text = String(result.text.characters)
                        if result.isFinal {
                            finalized += text
                            output.yield(finalized)
                        } else {
                            output.yield(finalized + text)
                        }
                    }
                    output.finish()
                } catch {
                    output.finish(throwing: DictationError.failed)
                }
            }
            output.onTermination = { _ in task.cancel() }
        }
    }

    /// Built outside the main actor on purpose: AVAudioEngine calls the tap on
    /// its realtime audio queue, and a closure formed inside this @MainActor
    /// class would inherit main-actor isolation and trap on that queue.
    private nonisolated static func tapBlock(
        converter: BufferConverter,
        continuation: AsyncStream<AnalyzerInput>.Continuation
    ) -> AVAudioNodeTapBlock {
        { buffer, _ in
            if let converted = converter.convert(buffer) {
                continuation.yield(AnalyzerInput(buffer: converted))
            }
        }
    }

    private func observeAudioSession() {
        let center = NotificationCenter.default
        let stopOnMain: @Sendable (Notification) -> Void = { [weak self] _ in
            Task { @MainActor in await self?.stop() }
        }
        audioObservers = [
            center.addObserver(
                forName: AVAudioSession.interruptionNotification,
                object: AVAudioSession.sharedInstance(),
                queue: .main,
                using: stopOnMain
            ),
            center.addObserver(
                forName: .AVAudioEngineConfigurationChange,
                object: audioEngine,
                queue: .main,
                using: stopOnMain
            ),
        ]
    }

    private func tearDown() async {
        audioObservers.forEach(NotificationCenter.default.removeObserver)
        audioObservers = []
        if audioEngine.isRunning { audioEngine.stop() }
        // A tap left behind by a failed start would make the next installTap crash.
        audioEngine.inputNode.removeTap(onBus: 0)
        inputContinuation?.finish()
        inputContinuation = nil
        analyzer = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}

/// Converts microphone buffers to the format the analyzer wants.
/// @unchecked Sendable: AVAudioConverter isn't Sendable, but this object is
/// only used from the input tap, which AVAudioEngine calls serially on one
/// audio thread, so the converter is never touched concurrently.
// swiftlint:disable:next unsafe_concurrency_escape - invariant documented above
private final class BufferConverter: @unchecked Sendable {
    private let converter: AVAudioConverter?
    private let outputFormat: AVAudioFormat

    init(from inputFormat: AVAudioFormat, to outputFormat: AVAudioFormat) {
        self.outputFormat = outputFormat
        converter = inputFormat == outputFormat ? nil : AVAudioConverter(from: inputFormat, to: outputFormat)
    }

    func convert(_ buffer: AVAudioPCMBuffer) -> AVAudioPCMBuffer? {
        guard let converter else { return buffer }
        let ratio = outputFormat.sampleRate / buffer.format.sampleRate
        let capacity = AVAudioFrameCount((Double(buffer.frameLength) * ratio).rounded(.up)) + 1
        guard let output = AVAudioPCMBuffer(pcmFormat: outputFormat, frameCapacity: capacity) else { return nil }
        let input = SingleBufferInput(buffer)
        var error: NSError?
        let status = converter.convert(to: output, error: &error) { _, inputStatus in
            guard let next = input.next() else {
                inputStatus.pointee = .noDataNow
                return nil
            }
            inputStatus.pointee = .haveData
            return next
        }
        guard status != .error, error == nil, output.frameLength > 0 else { return nil }
        return output
    }
}

/// Hands the converter one microphone buffer, then reports no more data.
/// AVAudioConverter's input block is @Sendable, but the converter calls it
/// synchronously inside convert(to:error:withInputFrom:), on the caller's
/// thread, before that call returns; each conversion gets its own instance.
// swiftlint:disable:next unsafe_concurrency_escape - only used synchronously within one convert call
private final class SingleBufferInput: @unchecked Sendable {
    private var buffer: AVAudioPCMBuffer?

    init(_ buffer: AVAudioPCMBuffer) {
        self.buffer = buffer
    }

    /// The buffer the first time, nil afterwards.
    func next() -> AVAudioPCMBuffer? {
        defer { buffer = nil }
        return buffer
    }
}
