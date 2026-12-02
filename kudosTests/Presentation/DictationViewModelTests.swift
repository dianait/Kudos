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

    func requestMicrophoneAccess() async -> Bool { micGranted }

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
        try #require(sut.state == .dictated)
        return sut
    }

    private func tapSpark(_ sut: DictationViewModel) async {
        sut.sparkTapped()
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
        #expect(!sut.canUndo)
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
        #expect(sut.state == .idle)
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

    // MARK: - Chispa

    @Test func eachTapRaisesTheLevelThenWrapsToATouch() async throws {
        let sut = try await dictated(["he aprobado"])

        var levels: [SparkLevel] = []
        for _ in 0..<4 {
            await tapSpark(sut)
            levels.append(sut.level)
        }

        #expect(levels == [.touch, .spark, .allOut, .touch])
    }

    @Test func everyLevelRewritesWhatWasSaid() async throws {
        let sut = try await dictated(["he aprobado"])

        await tapSpark(sut)
        await tapSpark(sut)

        #expect(rewriter.calls.map(\.0) == ["he aprobado", "he aprobado"])
        #expect(sticky.text == "spark#2: he aprobado")
        #expect(sut.canUndo)
        #expect(!sut.isRewriting)
    }

    @Test func undoGoesBackToWhatWasSaidWithoutTheModel() async throws {
        let sut = try await dictated(["he aprobado"])
        await tapSpark(sut)

        sut.undo()

        #expect(sticky.text == "he aprobado")
        #expect(sut.level == .asIs)
        #expect(!sut.canUndo)
        #expect(rewriter.calls.count == 1)
    }

    @Test func failedRewriteKeepsTextAndLevelAndSaysSo() async throws {
        let sut = try await dictated(["he aprobado"])
        rewriter.error = RewriteFailure()

        await tapSpark(sut)

        #expect(sticky.problems == [.rewriteFailed])
        #expect(sticky.text == "he aprobado")
        #expect(sut.level == .asIs)
        #expect(!sut.isRewriting)
    }

    @Test func editingByHandMakesTheEditWhatChispaRewrites() async throws {
        let sut = try await dictated(["he aprobado"])
        await tapSpark(sut)

        sut.textEdited("he aprobado el examen")
        await tapSpark(sut)

        #expect(rewriter.calls.last?.0 == "he aprobado el examen")
        #expect(sut.level == .touch)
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

        sut.sparkTapped()

        #expect(!sut.showsSpark)
        #expect(sut.rewriteTask == nil)
    }

    @Test func resetForgetsTheDictation() async throws {
        let sut = try await dictated(["he aprobado"])

        sut.reset()

        #expect(sut.state == .idle)
        #expect(sut.original.isEmpty)
        #expect(!sut.showsSpark)
    }
}
