import Foundation
import Testing
@testable import kudos

@MainActor
@Suite("WeeklyReminderComposer")
struct WeeklyReminderComposerTests {
    private final class FakeWriter: ReminderWriting {
        var isAvailable = true
        var result = "3 kudos this week 🎉"
        var error: Error?
        var received: [[String]] = []

        func body(forKudos texts: [String], languageCode: String) async throws -> String {
            received.append(texts)
            if let error { throw error }
            return result
        }
    }

    private struct Boom: Error {}

    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private let fixed = ReminderContent(title: "T", body: "fixed")

    private func item(_ text: String, daysAgo: Double) -> AccomplishmentItem {
        AccomplishmentItem(
            id: UUID().uuidString,
            date: now.addingTimeInterval(-daysAgo * 86_400),
            text: text,
            colorHex: "#FFFFFF",
            photoData: nil
        )
    }

    private func composer(_ writer: FakeWriter) -> WeeklyReminderComposer {
        WeeklyReminderComposer(writer: writer, fixed: fixed)
    }

    @Test func personalTextWhenTheWeekHasKudos() async {
        let writer = FakeWriter()
        let content = await composer(writer).content(items: [item("a", daysAgo: 1)], now: now, languageCode: "en")

        #expect(content == ReminderContent(title: "T", body: "3 kudos this week 🎉"))
        #expect(writer.received == [["a"]])
    }

    @Test func emptyWeekKeepsFixedTextWithoutCallingTheModel() async {
        let writer = FakeWriter()
        let content = await composer(writer).content(items: [item("old", daysAgo: 10)], now: now, languageCode: "en")

        #expect(content == fixed)
        #expect(writer.received.isEmpty)
    }

    @Test func unavailableModelKeepsFixedText() async {
        let writer = FakeWriter()
        writer.isAvailable = false
        let content = await composer(writer).content(items: [item("a", daysAgo: 1)], now: now, languageCode: "en")

        #expect(content == fixed)
        #expect(writer.received.isEmpty)
    }

    @Test func failingOrBlankModelKeepsFixedText() async {
        let failing = FakeWriter()
        failing.error = Boom()
        let blank = FakeWriter()
        blank.result = "  \n "
        let items = [item("a", daysAgo: 1)]

        #expect(await composer(failing).content(items: items, now: now, languageCode: "en") == fixed)
        #expect(await composer(blank).content(items: items, now: now, languageCode: "en") == fixed)
    }

    @Test func weekTextsAreNewestFirstCappedAndSkipPhotoOnlyKudos() {
        let items = (0..<12).map { item("k\($0)", daysAgo: Double($0) * 0.5) } + [item("", daysAgo: 0.1)]
        let texts = WeeklyReminderComposer.weekTexts(items: items, now: now)

        #expect(texts.count == WeeklyReminderComposer.maxKudosInPrompt)
        #expect(texts.first == "k0")
        #expect(!texts.contains(""))
    }

    @Test func cleanMakesOneShortLineWithoutQuotes() {
        #expect(WeeklyReminderComposer.clean("\"Hola\nmundo\"") == "Hola mundo")
        let long = WeeklyReminderComposer.clean(String(repeating: "a", count: 300))
        #expect(long.count == WeeklyReminderComposer.maxBodyCharacters)
        #expect(long.hasSuffix("…"))
    }
}
