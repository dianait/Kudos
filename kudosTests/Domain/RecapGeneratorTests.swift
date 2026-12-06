import Foundation
import Testing
@testable import kudos

@Suite("RecapGenerator Tests")
@MainActor
struct RecapGeneratorTests {
    private var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(secondsFromGMT: 0)!
        return c
    }

    private func item(_ text: String, _ year: Int, _ month: Int) -> AccomplishmentItem {
        let date = calendar.date(from: DateComponents(year: year, month: month, day: 10))!
        return AccomplishmentItem(id: UUID().uuidString, date: date, text: text, colorHex: "#FFFFFF", photoData: nil)
    }

    private func makeSUT(writer: FakeRecapWriter? = nil) -> (RecapGenerator, FakeRecapWriter) {
        let writer = writer ?? FakeRecapWriter()
        return (RecapGenerator(writer: writer, languageCode: { "es" }, calendar: calendar), writer)
    }

    @Test("The same kudos are not sent to the model twice")
    func cachesRecap() async throws {
        let (sut, writer) = makeSUT()
        let items = [item("one", 2026, 3)]
        _ = try await sut.recap(for: items, year: 2026, month: 3)
        _ = try await sut.recap(for: items, year: 2026)
        #expect(writer.prompts.count == 1)
    }

    @Test("Month recap sends only that month's texts, in date order")
    func monthRecap() async throws {
        let (sut, writer) = makeSUT()
        let items = [item("later", 2026, 3), item("earlier", 2026, 3), item("other month", 2026, 4), item("other year", 2025, 3)]
        let result = try await sut.recap(for: items, year: 2026, month: 3)
        #expect(result == "recap")
        #expect(writer.prompts.count == 1)
        #expect(writer.prompts[0].contains("- later"))
        #expect(writer.prompts[0].contains("- earlier"))
        #expect(!writer.prompts[0].contains("other month"))
        #expect(!writer.prompts[0].contains("other year"))
        #expect(writer.instructions[0].contains("\"es\""))
    }

    @Test("Short year fits in one prompt")
    func shortYear() async throws {
        let (sut, writer) = makeSUT()
        _ = try await sut.recap(for: [item("a", 2026, 1), item("b", 2026, 5)], year: 2026)
        #expect(writer.prompts.count == 1)
    }

    @Test("Long year is summed up per month, then combined")
    func longYear() async throws {
        let (sut, writer) = makeSUT()
        let long = String(repeating: "x", count: RecapGenerator.maxPromptCharacters)
        _ = try await sut.recap(for: [item(long, 2026, 1), item(long, 2026, 2)], year: 2026)
        #expect(writer.prompts.count == 3)
        #expect(writer.prompts[2].contains("summaries"))
        #expect(writer.prompts[0].count < RecapGenerator.maxPromptCharacters + 200)
    }

    @Test("No kudos with text in the period throws noKudos")
    func noKudos() async {
        let (sut, writer) = makeSUT()
        await #expect(throws: RecapError.noKudos) {
            try await sut.recap(for: [item("a", 2025, 1), item("   ", 2026, 1)], year: 2026)
        }
        #expect(writer.prompts.isEmpty)
    }

    @Test("Instructions ask for short emoji lines and ban cheesy phrases")
    func playfulInstructions() {
        let instructions = RecapGenerator.instructions(language: "es")

        #expect(instructions.contains("emoji"))
        #expect(instructions.contains("3 to 5 short lines"))
        #expect(instructions.contains("Lo logré"))
        #expect(instructions.contains("celebramos cada paso"))
        #expect(instructions.contains("never invent"))
        #expect(instructions.contains("\"es\""))
    }

    @Test("Writer errors are passed on")
    func writerFails() async {
        let (sut, _) = makeSUT(writer: FakeRecapWriter(fails: true))
        await #expect(throws: TestError.generic) {
            try await sut.recap(for: [self.item("a", 2026, 1)], year: 2026)
        }
    }

    @Test("View model: done, empty and failed states")
    func viewModelStates() async {
        let (sut, _) = makeSUT()
        let ok = RecapViewModel(generator: sut, items: [item("a", 2026, 1)], year: 2026)
        await ok.generate()
        #expect(ok.state == .done("recap"))
        let empty = RecapViewModel(generator: sut, items: [], year: 2026)
        await empty.generate()
        #expect(empty.state == .empty)
        let (failing, _) = makeSUT(writer: FakeRecapWriter(fails: true))
        let bad = RecapViewModel(generator: failing, items: [item("a", 2026, 1)], year: 2026)
        await bad.generate()
        #expect(bad.state == .failed)
    }
}

@MainActor
private final class FakeRecapWriter: RecapWriting {
    var isAvailable = true
    private(set) var prompts: [String] = []
    private(set) var instructions: [String] = []
    private let fails: Bool

    init(fails: Bool = false) { self.fails = fails }

    func write(prompt: String, instructions: String) async throws -> String {
        if fails { throw TestError.generic }
        prompts.append(prompt)
        self.instructions.append(instructions)
        return "recap"
    }
}
