import Foundation

/// Writes the body of the weekly reminder from the week's kudos.
@MainActor
protocol ReminderWriting: AnyObject {
    /// False when Apple Intelligence is off, not ready or unsupported.
    var isAvailable: Bool { get }
    func body(forKudos texts: [String], languageCode: String) async throws -> String
}

struct ReminderContent: Equatable {
    let title: String
    let body: String
}

/// Chooses the text of the weekly reminder: personal when the on-device
/// model is available and the week has kudos, the fixed text otherwise.
@MainActor
struct WeeklyReminderComposer {
    static let maxBodyCharacters = 120
    static let maxKudosInPrompt = 10

    let writer: ReminderWriting
    let fixed: ReminderContent

    func content(
        items: [AccomplishmentItem],
        now: Date = .now,
        languageCode: String
    ) async -> ReminderContent {
        let texts = Self.weekTexts(items: items, now: now)
        guard !texts.isEmpty, writer.isAvailable,
              let written = try? await writer.body(forKudos: texts, languageCode: languageCode)
        else { return fixed }
        let body = Self.clean(written)
        return body.isEmpty ? fixed : ReminderContent(title: fixed.title, body: body)
    }

    /// Texts of the kudos from the last 7 days, newest first, capped.
    static func weekTexts(items: [AccomplishmentItem], now: Date) -> [String] {
        let start = now.addingTimeInterval(-7 * 24 * 60 * 60)
        return items
            .filter { $0.date >= start && $0.date <= now && $0.hasText }
            .sorted { $0.date > $1.date }
            .prefix(maxKudosInPrompt)
            .map(\.text)
    }

    /// One line, trimmed, no wrapping quotes, cut to the notification limit.
    static func clean(_ raw: String) -> String {
        var text = raw.split(whereSeparator: \.isNewline).joined(separator: " ")
        text = text.trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: "\"“”")))
        guard text.count > maxBodyCharacters else { return text }
        return String(text.prefix(maxBodyCharacters - 1)) + "…"
    }
}
