import Foundation
import Observation

/// Drives the dictation sheet: the privacy intro (first time only), listening,
/// and the "chispa" screen where the transcript can be rewritten and edited.
@Observable
@MainActor
final class DictationViewModel: Identifiable {
    enum Step: Equatable {
        case privacy
        case listening
        case spark
        case failed(DictationError)
        /// Listening ended without any words.
        case nothingHeard
    }

    static let privacySeenKey = "dictationPrivacySeen"

    private(set) var step: Step
    /// Everything heard so far, as spoken.
    private(set) var transcript = ""
    private(set) var level: SparkLevel = .asIs
    /// The text that will be saved: the transcript or a rewrite, editable.
    var result = ""
    private(set) var isRewriting = false
    private(set) var rewriteFailed = false

    var canSpark: Bool { rewriter.isAvailable }

    private let dictation: SpeechDictating
    private let rewriter: SparkRewriting
    private let defaults: UserDefaults
    private let languageCode: () -> String
    /// Internal so tests can await them instead of sleeping.
    private(set) var listeningTask: Task<Void, Never>?
    private(set) var rewriteTask: Task<Void, Never>?

    init(
        dictation: SpeechDictating,
        rewriter: SparkRewriting,
        defaults: UserDefaults = .standard,
        languageCode: @escaping () -> String
    ) {
        self.dictation = dictation
        self.rewriter = rewriter
        self.defaults = defaults
        self.languageCode = languageCode
        step = defaults.bool(forKey: Self.privacySeenKey) ? .listening : .privacy
    }

    /// Called when the sheet appears: listens right away unless the privacy
    /// intro has to be shown first.
    func begin() {
        guard step == .listening else { return }
        startListening()
    }

    func acceptPrivacy() {
        defaults.set(true, forKey: Self.privacySeenKey)
        step = .listening
        startListening()
    }

    /// "Toca para terminar": stop the microphone; the last words are
    /// finalized and then the chispa screen opens.
    func finishListening() {
        Task { await dictation.stop() }
    }

    /// Sheet dismissed in any way: release the microphone, drop pending work.
    func cancel() {
        listeningTask?.cancel()
        rewriteTask?.cancel()
        Task { await dictation.stop() }
    }

    func selectLevel(_ newLevel: SparkLevel) {
        guard newLevel != level || rewriteFailed else { return }
        level = newLevel
        rewrite()
    }

    /// "Otra versión": a new rewrite at the same level.
    func anotherVersion() {
        guard level.rewrites else { return }
        rewrite()
    }

    var trimmedResult: String {
        String(result.trimmingCharacters(in: .whitespacesAndNewlines).prefix(Limits.maxCharacters))
    }

    // MARK: - Private

    private func startListening() {
        listeningTask?.cancel()
        listeningTask = Task { [weak self] in
            guard let self else { return }
            guard await dictation.requestMicrophoneAccess() else {
                step = .failed(.microphoneDenied)
                return
            }
            do {
                let stream = try await dictation.start(languageCode: languageCode())
                for try await text in stream {
                    transcript = text
                }
                guard !Task.isCancelled else { return }
                finishedListening()
            } catch let error as DictationError {
                guard !Task.isCancelled else { return }
                // Words already heard are kept: a late failure still lands them.
                transcript.isEmpty ? (step = .failed(error)) : finishedListening()
            } catch {
                guard !Task.isCancelled else { return }
                transcript.isEmpty ? (step = .failed(.failed)) : finishedListening()
            }
        }
    }

    private func finishedListening() {
        let heard = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !heard.isEmpty else {
            step = .nothingHeard
            return
        }
        transcript = heard
        result = String(heard.prefix(Limits.maxCharacters))
        level = .asIs
        step = .spark
    }

    private func rewrite() {
        rewriteTask?.cancel()
        rewriteFailed = false
        guard level.rewrites else {
            isRewriting = false
            result = String(transcript.prefix(Limits.maxCharacters))
            return
        }
        isRewriting = true
        let requested = level
        rewriteTask = Task { [weak self] in
            guard let self else { return }
            do {
                let text = try await rewriter.rewrite(transcript, level: requested, languageCode: languageCode())
                guard !Task.isCancelled, requested == level else { return }
                result = text.isEmpty ? String(transcript.prefix(Limits.maxCharacters)) : text
            } catch {
                guard !Task.isCancelled, requested == level else { return }
                rewriteFailed = true
            }
            isRewriting = false
        }
    }
}
