import Foundation

/// Writes text with a model. The real one runs on the iPhone only.
@MainActor
protocol RecapWriting: AnyObject {
    /// False when Apple Intelligence is off, not ready or not supported.
    var isAvailable: Bool { get }
    func write(prompt: String, instructions: String) async throws -> String
}

enum RecapError: Error, Equatable {
    /// No kudo with text in the chosen period.
    case noKudos
}
