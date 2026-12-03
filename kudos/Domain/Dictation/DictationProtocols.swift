import Foundation

enum DictationError: Error, Equatable {
    /// The user said no to the microphone, now or earlier.
    case microphoneDenied
    /// This device or language has no on-device transcription.
    case unavailable
    /// Audio could not be captured or transcribed.
    case failed
}

/// Turns the user's voice into text on the device. No audio is stored.
@MainActor
protocol SpeechDictating: AnyObject {
    /// Asks for the microphone if needed; true when it can be used.
    func requestMicrophoneAccess() async -> Bool
    /// Starts listening. Each element is the whole transcript so far.
    func start(languageCode: String) async throws -> AsyncThrowingStream<String, Error>
    /// Stops listening; the stream finishes once the last words are final.
    func stop() async
}

/// Rewrites a dictated kudo with the on-device language model.
@MainActor
protocol SparkRewriting: AnyObject {
    /// False when Apple Intelligence is off, not ready or not supported.
    var isAvailable: Bool { get }
    func rewrite(_ transcript: String, level: SparkLevel, languageCode: String) async throws -> String
}
