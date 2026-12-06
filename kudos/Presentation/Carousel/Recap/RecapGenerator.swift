import Foundation

/// Builds the recap of a month or a year of kudos. Only the texts and dates
/// go to the model, never the photos.
@MainActor
final class RecapGenerator {
    /// Most characters of kudo text sent in one prompt. The model's real
    /// context size is not documented here, so this is a cautious guess;
    /// a longer period is summed up month by month first.
    static let maxPromptCharacters = 6000

    private let writer: RecapWriting
    private let languageCode: () -> String
    private let calendar: Calendar
    /// Recaps already written, by language and kudo texts: switching months
    /// back and forth must not ask the model again.
    private var written: [String: String] = [:]

    init(writer: RecapWriting, languageCode: @escaping () -> String, calendar: Calendar = .current) {
        self.writer = writer
        self.languageCode = languageCode
        self.calendar = calendar
    }

    var isAvailable: Bool { writer.isAvailable }

    /// Recap of `year`, or of one `month` (1...12) of it.
    func recap(for items: [AccomplishmentItem], year: Int, month: Int? = nil) async throws -> String {
        let inPeriod = items
            .filter { $0.hasText }
            .filter { calendar.component(.year, from: $0.date) == year }
            .filter { month == nil || calendar.component(.month, from: $0.date) == month }
            .sorted { $0.date < $1.date }
        guard !inPeriod.isEmpty else { throw RecapError.noKudos }

        let language = languageCode()
        let instructions = Self.instructions(language: language)
        let key = ([language] + inPeriod.map(\.text)).joined(separator: "\n")
        if let recap = written[key] { return recap }
        let recap = try await write(inPeriod, instructions: instructions)
        written[key] = recap
        return recap
    }

    private func write(_ inPeriod: [AccomplishmentItem], instructions: String) async throws -> String {
        let texts = inPeriod.map(\.text)
        if Self.length(of: texts) <= Self.maxPromptCharacters {
            return try await writer.write(prompt: Self.prompt(texts: texts), instructions: instructions)
        }

        // Too long for one prompt: sum up each month, then sum up the months.
        let byMonth = Dictionary(grouping: inPeriod) { calendar.component(.month, from: $0.date) }
        var summaries: [String] = []
        for key in byMonth.keys.sorted() {
            let monthTexts = Self.fit(byMonth[key, default: []].map(\.text))
            let summary = try await writer.write(prompt: Self.prompt(texts: monthTexts), instructions: instructions)
            summaries.append(summary)
        }
        return try await writer.write(
            prompt: Self.prompt(texts: Self.fit(summaries), isSummaries: true),
            instructions: instructions
        )
    }

    // MARK: - Prompt pieces

    static func instructions(language: String) -> String {
        """
        You write a fun, light recap of a person's personal achievements ("kudos"), like a text from a friend. \
        Write 3 to 5 short lines; start each line with one fitting emoji (🚀 🎉 💪 🧠 ❤️ 🎨 📱 ✨ and similar). \
        Each line names one highlight in a few words. You may end with one short playful line full of emojis. \
        No cheesy or solemn phrases: never write "I did it", "Lo logré", "celebramos cada paso", "chispa de triunfo" or similar. \
        No intro sentence and no moral at the end. \
        Use only what is in the kudos; never invent details. At most 80 words. \
        Write in the language with code "\(language)".
        """
    }

    static func prompt(texts: [String], isSummaries: Bool = false) -> String {
        let intro = isSummaries
            ? "These are summaries of each month. Write one recap of the whole period:"
            : "These are the kudos of the period. Write the recap:"
        return intro + "\n" + texts.map { "- \($0)" }.joined(separator: "\n")
    }

    static func length(of texts: [String]) -> Int {
        texts.reduce(0) { $0 + $1.count }
    }

    /// Keeps texts, in order, until the budget is full.
    static func fit(_ texts: [String]) -> [String] {
        var used = 0
        var kept: [String] = []
        for text in texts {
            let room = maxPromptCharacters - used
            guard room > 0 else { break }
            let piece = String(text.prefix(room))
            kept.append(piece)
            used += piece.count
        }
        return kept
    }
}
