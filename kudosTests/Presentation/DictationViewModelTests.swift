import Foundation
import Testing
@testable import kudos

@MainActor
private final class FakeDictation: SpeechDictating {
    var micGranted = true
    var transcripts: [String] = []
    var startError: Error?
    /// Thrown after every transcript was delivered, like a late failure.
    var streamError: Error?
    private(set) var startedLanguages: [String] = []
    private(set) var stopCount = 0

    /// When true, the permission prompt stays up until `answerAccess` is called.
    var holdsAccess = false
    private var pendingAccess: CheckedContinuation<Bool, Never>?
    var isAskingForAccess: Bool { pendingAccess != nil }

    func requestMicrophoneAccess() async -> Bool {
        guard holdsAccess else { return micGranted }
        return await withCheckedContinuation { pendingAccess = $0 }
    }

    func answerAccess() {
        pendingAccess?.resume(returning: micGranted)
        pendingAccess = nil
    }

    func start(languageCode: String) async throws -> AsyncThrowingStream<String, Error> {
        startedLanguages.append(languageCode)
        if let startError { throw startError }
        let transcripts = transcripts
        let streamError = streamError
        return AsyncThrowingStream { continuation in
            transcripts.forEach { continuation.yield($0) }
            continuation.finish(throwing: streamError)
        }
    }

    func stop() async { stopCount += 1 }
}

@MainActor
private final class FakeRewriter: SparkRewriting {
    var isAvailable = true
    var error: Error?
    private(set) var calls: [(String, SparkLevel)] = []

    func rewrite(_ transcript: String, level: SparkLevel, languageCode: String) async throws -> String {
        calls.append((transcript, level))
        if let error { throw error }
        return "\(level)#\(calls.count): \(transcript)"
    }
}

private struct RewriteFailure: Error {}

@Suite("DictationViewModel")
@MainActor
struct DictationViewModelTests {
    private let dictation = FakeDictation()
    private let rewriter = FakeRewriter()
    /// The sticky's text, as the view would hold it.
    private let sticky = Sticky()

    @MainActor
    private final class Sticky {
        var text = ""
        var problems: [DictationViewModel.Problem] = []
    }

    private func makeSUT(language: String = "es") -> DictationViewModel {
        let sut = DictationViewModel(dictation: dictation, rewriter: rewriter, languageCode: { language })
        let sticky = sticky
        sut.onText = { sticky.text = $0 }
        sut.onProblem = { sticky.problems.append($0) }
        return sut
    }

    /// Dictates `words` into a sticky that already holds `typed`.
    private func dictated(_ words: [String], typed: String = "") async throws -> DictationViewModel {
        dictation.transcripts = words
        let sut = makeSUT()
        sticky.text = typed
        sut.micTapped(currentText: typed)
        await sut.listeningTask?.value
        try #require(sut.state == .ready)
        return sut
    }

    private func pick(_ level: SparkLevel, _ sut: DictationViewModel) async {
        sut.selectLevel(level)
        await sut.rewriteTask?.value
    }

    // MARK: - Listening

    @Test func micListensInTheAppLanguage() async {
        let sut = makeSUT(language: "en")

        sut.micTapped(currentText: "")
        #expect(sut.state == .listening)
        await sut.listeningTask?.value

        #expect(dictation.startedLanguages == ["en"])
    }

    @Test func micWhileListeningStopsTheMicrophone() async {
        let sut = makeSUT()
        sut.micTapped(currentText: "")

        sut.micTapped(currentText: "")
        await sut.listeningTask?.value
        await Task.yield()

        #expect(dictation.stopCount == 1)
    }

    @Test func dictatedWordsLandInTheSticky() async throws {
        let sut = try await dictated(["hoy", "hoy he terminado", " hoy he terminado la tesis "])

        #expect(sticky.text == "hoy he terminado la tesis")
        #expect(sut.original == "hoy he terminado la tesis")
        #expect(sut.level == .asIs)
        #expect(sut.showsSpark)
    }

    @Test func dictationIsAddedAfterWhatWasTyped() async throws {
        _ = try await dictated(["y además lo celebré"], typed: "He aprobado ")

        #expect(sticky.text == "He aprobado y además lo celebré")
    }

    @Test func longDictationIsCutToTheStickyLimit() async throws {
        _ = try await dictated([String(repeating: "a", count: Limits.maxCharacters + 30)])

        #expect(sticky.text.count == Limits.maxCharacters)
    }

    @Test func deniedMicrophoneIsReported() async {
        dictation.micGranted = false
        let sut = makeSUT()

        sut.micTapped(currentText: "")
        await sut.listeningTask?.value

        #expect(sticky.problems == [.failed(.microphoneDenied)])
        #expect(sut.state == .idle)
        #expect(dictation.startedLanguages.isEmpty)
    }

    @Test(arguments: [DictationError.unavailable, .failed])
    func startFailureIsReported(_ error: DictationError) async {
        dictation.startError = error
        let sut = makeSUT()

        sut.micTapped(currentText: "")
        await sut.listeningTask?.value

        #expect(sticky.problems == [.failed(error)])
        #expect(sut.state == .idle)
    }

    @Test func silenceKeepsWhatWasTypedAndSaysNothingWasHeard() async {
        dictation.transcripts = ["", "  "]
        let sut = makeSUT()
        sticky.text = "ya escrito"

        sut.micTapped(currentText: "ya escrito")
        await sut.listeningTask?.value

        #expect(sticky.problems == [.nothingHeard])
        #expect(sticky.text == "ya escrito")
        #expect(sut.state == .ready)
        #expect(sut.original == "ya escrito")
    }

    @Test func lateFailureKeepsTheWordsAlreadyHeard() async throws {
        dictation.streamError = DictationError.failed
        _ = try await dictated(["he corrido 10 km"])

        #expect(sticky.text == "he corrido 10 km")
        #expect(sticky.problems.isEmpty)
    }

    @Test func resetWhileListeningStopsTheMicrophone() async {
        let sut = makeSUT()
        sut.micTapped(currentText: "")

        sut.reset()
        await Task.yield()

        #expect(sut.state == .idle)
        #expect(dictation.stopCount == 1)
    }

    @Test func closingDuringThePermissionPromptNeverTurnsTheMicOn() async {
        dictation.holdsAccess = true
        let sut = makeSUT()
        sut.micTapped(currentText: "")
        let listening = sut.listeningTask
        while !dictation.isAskingForAccess { await Task.yield() }

        sut.reset()
        dictation.answerAccess()
        await listening?.value

        #expect(dictation.startedLanguages.isEmpty)
        #expect(sticky.problems.isEmpty)
    }

    // MARK: - Chispa

    @Test(arguments: [SparkLevel.touch, .spark, .allOut])
    func pickingALevelRewritesTheText(_ level: SparkLevel) async throws {
        let sut = try await dictated(["he aprobado"])

        await pick(level, sut)

        #expect(sut.level == level)
        #expect(sticky.text == "\(level)#1: he aprobado")
        #expect(!sut.isRewriting)
    }

    @Test func levelsAlwaysRewriteTheOriginalNotTheLastRewrite() async throws {
        let sut = try await dictated(["he aprobado"])

        await pick(.touch, sut)
        await pick(.allOut, sut)

        #expect(rewriter.calls.map(\.0) == ["he aprobado", "he aprobado"])
        #expect(sticky.text == "allOut#2: he aprobado")
    }

    @Test func asIsPutsTheOriginalBackWithoutTheModel() async throws {
        let sut = try await dictated(["he aprobado"])
        await pick(.spark, sut)

        await pick(.asIs, sut)

        #expect(sticky.text == "he aprobado")
        #expect(sut.level == .asIs)
        #expect(rewriter.calls.count == 1)
    }

    @Test func failedRewriteKeepsTextAndLevelAndSaysSo() async throws {
        let sut = try await dictated(["he aprobado"])
        rewriter.error = RewriteFailure()

        await pick(.touch, sut)

        #expect(sticky.problems == [.rewriteFailed])
        #expect(sticky.text == "he aprobado")
        #expect(sut.level == .asIs)
        #expect(!sut.isRewriting)
    }

    @Test func typedTextGetsChispaToo() async {
        let sut = makeSUT()

        sut.textEdited("he ido al gimnasio")
        await pick(.touch, sut)

        #expect(sut.showsSpark)
        #expect(rewriter.calls.last?.0 == "he ido al gimnasio")
    }

    @Test func editingByHandMakesTheEditWhatChispaRewrites() async throws {
        let sut = try await dictated(["he aprobado"])
        await pick(.touch, sut)

        sut.textEdited("he aprobado el examen")
        #expect(sut.level == .asIs)
        await pick(.spark, sut)

        #expect(rewriter.calls.last?.0 == "he aprobado el examen")
    }

    @Test func clearingTheStickyHidesChispa() async throws {
        let sut = try await dictated(["he aprobado"])

        sut.textEdited("")

        #expect(sut.state == .idle)
        #expect(!sut.showsSpark)
    }

    @Test func noChispaWithoutTheModel() async throws {
        rewriter.isAvailable = false
        let sut = try await dictated(["he aprobado"])

        sut.selectLevel(.touch)

        #expect(!sut.showsSpark)
        #expect(sut.rewriteTask == nil)
    }

    @Test func resetForgetsTheText() async throws {
        let sut = try await dictated(["he aprobado"])

        sut.reset()

        #expect(sut.state == .idle)
        #expect(sut.original.isEmpty)
        #expect(!sut.showsSpark)
    }
}
