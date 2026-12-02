import Foundation
import Observation

/// Dictation inside the sticky editor: the mic writes straight into the
/// sticky, then the "Chispa" chip cycles rewrite levels and undo goes back
/// to what was said. The sticky's text lives in the caller; every change
/// this model makes goes out through `onText`.
@Observable
@MainActor
final class DictationViewModel {
    enum State: Equatable {
        case idle
        case listening
        /// Something was dictated: chispa and undo apply to it.
        case dictated
    }

    /// Reported once through `onProblem`; the caller shows it.
    enum Problem: Equatable {
        case failed(DictationError)
        /// Listening ended without any words.
        case nothingHeard
        case rewriteFailed
    }

    private(set) var state: State = .idle
    private(set) var level: SparkLevel = .asIs
    private(set) var isRewriting = false

    var canSpark: Bool { rewriter.isAvailable }
    /// Whether the chispa chip shows.
    var showsSpark: Bool { state == .dictated && canSpark }
    /// Whether undo shows: only when the text is a rewrite.
    var canUndo: Bool { showsSpark && level.rewrites }

    /// Sets the sticky's text.
    var onText: (String) -> Void = { _ in }
    var onProblem: (Problem) -> Void = { _ in }

    /// The text as said (after anything typed before): what chispa rewrites
    /// and undo returns to. Edited by hand, the edit becomes the original.
    private(set) var original = ""
    /// Text that was in the sticky when listening began; dictation appends to it.
    private var typedBefore = ""
    /// Last text sent out, to tell our own changes from the user's edits.
    private var lastSent = ""

    private let dictation: SpeechDictating
    private let rewriter: SparkRewriting
    private let languageCode: () -> String
    /// Internal so tests can await them instead of sleeping.
    private(set) var listeningTask: Task<Void, Never>?
    private(set) var rewriteTask: Task<Void, Never>?

    init(
        dictation: SpeechDictating,
        rewriter: SparkRewriting,
        languageCode: @escaping () -> String
    ) {
        self.dictation = dictation
        self.rewriter = rewriter
        self.languageCode = languageCode
    }

    /// The mic button: starts listening, or finishes when already listening.
    func micTapped(currentText: String) {
        if state == .listening {
            finishListening()
        } else {
            startListening(after: currentText)
        }
    }

    /// Stops the microphone; the last words are finalized, then chispa shows.
    func finishListening() {
        Task { await dictation.stop() }
    }

    /// The chip: each tap one level more, after "A tope" back to "Un toque".
    func sparkTapped() {
        guard showsSpark, !isRewriting else { return }
        let next = level == .allOut ? SparkLevel.touch : SparkLevel(rawValue: level.rawValue + 1) ?? .touch
        rewrite(to: next)
    }

    /// Back to the text as said.
    func undo() {
        rewriteTask?.cancel()
        isRewriting = false
        level = .asIs
        send(original)
    }

    /// The user typed in the sticky.
    func textEdited(_ text: String) {
        guard text != lastSent, state == .dictated else { return }
        rewriteTask?.cancel()
        isRewriting = false
        level = .asIs
        original = text
        lastSent = text
        if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            state = .idle
        }
    }

    /// Saved, cancelled or left: release the microphone, drop pending work.
    func reset() {
        let wasListening = state == .listening
        listeningTask?.cancel()
        rewriteTask?.cancel()
        listeningTask = nil
        rewriteTask = nil
        state = .idle
        level = .asIs
        isRewriting = false
        original = ""
        typedBefore = ""
        lastSent = ""
        if wasListening {
            Task { await dictation.stop() }
        }
    }

    // MARK: - Private

    private func startListening(after currentText: String) {
        rewriteTask?.cancel()
        isRewriting = false
        level = .asIs
        typedBefore = currentText.trimmingCharacters(in: .whitespacesAndNewlines)
        state = .listening
        listeningTask?.cancel()
        listeningTask = Task { [weak self] in
            guard let self else { return }
            var heard = ""
            guard await dictation.requestMicrophoneAccess() else {
                guard !Task.isCancelled else { return }
                failed(.microphoneDenied)
                return
            }
            do {
                let stream = try await dictation.start(languageCode: languageCode())
                for try await text in stream {
                    guard !Task.isCancelled else { return }
                    heard = text
                    send(joined(text))
                }
                guard !Task.isCancelled else { return }
                finished(heard)
            } catch {
                guard !Task.isCancelled else { return }
                // Words already heard are kept: a late failure still lands them.
                if heard.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    failed(error as? DictationError ?? .failed)
                } else {
                    finished(heard)
                }
            }
        }
    }

    private func finished(_ heard: String) {
        let words = heard.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !words.isEmpty else {
            send(typedBefore)
            state = .idle
            onProblem(.nothingHeard)
            return
        }
        original = String(joined(words).prefix(Limits.maxCharacters))
        level = .asIs
        state = .dictated
        send(original)
    }

    private func failed(_ error: DictationError) {
        state = .idle
        onProblem(.failed(error))
    }

    private func joined(_ heard: String) -> String {
        let words = heard.trimmingCharacters(in: .whitespacesAndNewlines)
        if typedBefore.isEmpty { return words }
        if words.isEmpty { return typedBefore }
        return typedBefore + " " + words
    }

    private func send(_ text: String) {
        let text = String(text.prefix(Limits.maxCharacters))
        lastSent = text
        onText(text)
    }

    private func rewrite(to requested: SparkLevel) {
        rewriteTask?.cancel()
        isRewriting = true
        let source = original
        rewriteTask = Task { [weak self] in
            guard let self else { return }
            do {
                let text = try await rewriter.rewrite(source, level: requested, languageCode: languageCode())
                guard !Task.isCancelled else { return }
                level = requested
                send(text.isEmpty ? source : text)
            } catch {
                guard !Task.isCancelled else { return }
                onProblem(.rewriteFailed)
            }
            isRewriting = false
        }
    }
}
