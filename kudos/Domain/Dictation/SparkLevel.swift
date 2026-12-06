import Foundation

/// How much the on-device model livens up a dictated kudo, from the words as
/// spoken to a festive rewrite. Only `.asIs` works without Apple Intelligence.
enum SparkLevel: Int, CaseIterable, Comparable, Sendable {
    case asIs
    case touch
    case spark
    case allOut

    static func < (lhs: SparkLevel, rhs: SparkLevel) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    /// Whether this level rewrites the transcript or keeps it untouched.
    var rewrites: Bool { self != .asIs }

    /// What the model is asked to do at this level. Nil for `.asIs`.
    var styleInstruction: String? {
        switch self {
        case .asIs:
            return nil
        case .touch:
            return "Fix punctuation and capitalization, remove filler words and repetitions. Keep the same words and tone otherwise. No emojis."
        case .spark:
            return "Make it upbeat and playful, short and natural. Add one or two fitting emojis. Do not start with or add cheesy phrases like \"I did it\" or \"¡Lo logré!\"."
        case .allOut:
            return "Make it fun and festive with lots of fitting emojis (three to five), spread through the text, not only at the end. Do not start with or add cheesy phrases like \"I did it\" or \"¡Lo logré!\"."
        }
    }

    /// Instructions for the session: the rules every level shares.
    static func instructions(maxCharacters: Int, language: String) -> String {
        """
        You rewrite a short personal achievement that the user dictated by voice.
        Write in the first person, in \(languageName(language)), as the user.
        Keep every fact the user said and do not invent new ones.
        Answer with the rewritten text only: no quotes, no title, no explanation, no markdown.
        The answer must be at most \(maxCharacters) characters long.
        """
    }

    /// The prompt for one rewrite of `transcript` at this level.
    func prompt(for transcript: String) -> String? {
        guard let styleInstruction else { return nil }
        return """
        \(styleInstruction)

        Achievement: \(transcript)
        """
    }

    private static func languageName(_ code: String) -> String {
        code == "es" ? "Spanish" : "English"
    }
}

/// Cleans what the model answered so it fits a sticky: no wrapping quotes or
/// stray whitespace, and never longer than the editor allows.
enum SparkOutput {
    static func clean(_ raw: String, maxCharacters: Int) -> String {
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let quotes: Set<Character> = ["\"", "“", "”", "«", "»", "'"]
        while let first = text.first, quotes.contains(first) { text.removeFirst() }
        while let last = text.last, quotes.contains(last) { text.removeLast() }
        text = text.replacingOccurrences(of: "**", with: "")
        text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return String(text.prefix(maxCharacters))
    }
}
