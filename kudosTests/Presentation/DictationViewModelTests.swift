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
    /// A private suite per test: never UserDefaults.standard.
    private let defaults = UserDefaults(suiteName: "DictationViewModelTests-\(UUID().uuidString)")!

    private func makeSUT(privacySeen: Bool = true, language: String = "es") -> DictationViewModel {
        defaults.set(privacySeen, forKey: DictationViewModel.privacySeenKey)
        return DictationViewModel(
            dictation: dictation,
            rewriter: rewriter,
            defaults: defaults,
            languageCode: { language }
        )
    }

    /// Runs dictation to the chispa screen with the given words.
    private func listened(to words: [String]) async throws -> DictationViewModel {
        dictation.transcripts = words
        let sut = makeSUT()
        sut.begin()
        await sut.listeningTask?.value
        try #require(sut.step == .spark)
        return sut
    }

    // MARK: - Privacy intro

    @Test func firstTimeShowsPrivacyIntroAndDoesNotListen() async {
        let sut = makeSUT(privacySeen: false)

        sut.begin()
        await sut.listeningTask?.value

        #expect(sut.step == .privacy)
        #expect(dictation.startedLanguages.isEmpty)
    }

    @Test func acceptingPrivacyRemembersItAndListens() async {
        dictation.transcripts = ["hola"]
        let sut = makeSUT(privacySeen: false)

        sut.acceptPrivacy()
        await sut.listeningTask?.value

        #expect(defaults.bool(forKey: DictationViewModel.privacySeenKey))
        #expect(sut.step == .spark)
    }

    // MARK: - Listening

    @Test func listensInTheAppLanguage() async {
        let sut = makeSUT(language: "en")

        sut.begin()
        await sut.listeningTask?.value

        #expect(dictation.startedLanguages == ["en"])
    }

    @Test func lastTranscriptBecomesTheResult() async throws {
        let sut = try await listened(to: ["hoy", "hoy he terminado", " hoy he terminado la tesis "])

        #expect(sut.transcript == "hoy he terminado la tesis")
        #expect(sut.result == "hoy he terminado la tesis")
        #expect(sut.level == .asIs)
    }

    @Test func longTranscriptIsCutToTheStickyLimit() async throws {
        let sut = try await listened(to: [String(repeating: "a", count: Limits.maxCharacters + 30)])

        #expect(sut.result.count == Limits.maxCharacters)
    }

    @Test func deniedMicrophoneShowsTheError() async {
        dictation.micGranted = false
        let sut = makeSUT()

        sut.begin()
        await sut.listeningTask?.value

        #expect(sut.step == .failed(.microphoneDenied))
        #expect(dictation.startedLanguages.isEmpty)
    }

    @Test(arguments: [DictationError.unavailable, .failed])
    func startFailureShowsTheError(_ error: DictationError) async {
        dictation.startError = error
        let sut = makeSUT()

        sut.begin()
        await sut.listeningTask?.value

        #expect(sut.step == .failed(error))
    }

    @Test func silenceEndsInNothingHeard() async {
        dictation.transcripts = ["", "  "]
        let sut = makeSUT()

        sut.begin()
        await sut.listeningTask?.value

        #expect(sut.step == .nothingHeard)
    }

    @Test func lateFailureKeepsTheWordsAlreadyHeard() async {
        dictation.transcripts = ["he corrido 10 km"]
        dictation.streamError = DictationError.failed
        let sut = makeSUT()

        sut.begin()
        await sut.listeningTask?.value

        #expect(sut.step == .spark)
        #expect(sut.result == "he corrido 10 km")
    }

    @Test func cancelStopsTheMicrophone() async {
        let sut = makeSUT()

        sut.cancel()
        await sut.listeningTask?.value
        await Task.yield()

        #expect(dictation.stopCount == 1)
    }

    // MARK: - Chispa

    @Test(arguments: [SparkLevel.touch, .spark, .allOut])
    func choosingALevelRewritesTheTranscript(_ level: SparkLevel) async throws {
        let sut = try await listened(to: ["he aprobado"])

        sut.selectLevel(level)
        await sut.rewriteTask?.value

        #expect(sut.level == level)
        #expect(sut.result == "\(level)#1: he aprobado")
        #expect(!sut.isRewriting)
    }

    @Test func backToAsIsRestoresTheTranscriptWithoutTheModel() async throws {
        let sut = try await listened(to: ["he aprobado"])
        sut.selectLevel(.allOut)
        await sut.rewriteTask?.value

        sut.selectLevel(.asIs)

        #expect(sut.result == "he aprobado")
        #expect(rewriter.calls.count == 1)
    }

    @Test func anotherVersionAsksAgainAtTheSameLevel() async throws {
        let sut = try await listened(to: ["he aprobado"])
        sut.selectLevel(.spark)
        await sut.rewriteTask?.value

        sut.anotherVersion()
        await sut.rewriteTask?.value

        #expect(sut.result == "spark#2: he aprobado")
    }

    @Test func anotherVersionDoesNothingAsIs() async throws {
        let sut = try await listened(to: ["he aprobado"])

        sut.anotherVersion()

        #expect(sut.rewriteTask == nil)
        #expect(rewriter.calls.isEmpty)
    }

    @Test func failedRewriteKeepsTheTextAndSaysSo() async throws {
        let sut = try await listened(to: ["he aprobado"])
        rewriter.error = RewriteFailure()

        sut.selectLevel(.touch)
        await sut.rewriteTask?.value

        #expect(sut.rewriteFailed)
        #expect(sut.result == "he aprobado")
        #expect(!sut.isRewriting)
    }

    @Test func canSparkFollowsTheModelAvailability() {
        rewriter.isAvailable = false

        #expect(!makeSUT().canSpark)
    }

    @Test func trimmedResultDropsSurroundingSpaces() async throws {
        let sut = try await listened(to: ["he aprobado"])

        sut.result = "  editado a mano \n"

        #expect(sut.trimmedResult == "editado a mano")
    }
}
