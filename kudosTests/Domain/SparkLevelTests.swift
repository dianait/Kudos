import Testing
@testable import kudos

@Suite("SparkLevel")
struct SparkLevelTests {
    @Test func asIsNeverCallsTheModel() {
        #expect(!SparkLevel.asIs.rewrites)
        #expect(SparkLevel.asIs.prompt(for: "hola") == nil)
    }

    @Test(arguments: [SparkLevel.touch, .spark, .allOut])
    func rewritingLevelsPromptWithTheTranscript(_ level: SparkLevel) throws {
        let prompt = try #require(level.prompt(for: "he terminado la tesis"))

        #expect(level.rewrites)
        #expect(prompt.contains("he terminado la tesis"))
    }

    @Test func onlyTheLivelierLevelsAskForEmojis() {
        #expect(SparkLevel.touch.styleInstruction?.contains("No emojis") == true)
        #expect(SparkLevel.allOut.styleInstruction?.contains("emojis") == true)
    }

    @Test(arguments: [SparkLevel.spark, .allOut])
    func livelierLevelsAskForEmojisAndBanCheesyPhrases(_ level: SparkLevel) throws {
        let instruction = try #require(level.styleInstruction)

        #expect(instruction.contains("emojis"))
        #expect(!instruction.contains("No emojis"))
        #expect(instruction.contains("Lo logré"))
        #expect(instruction.contains("Do not"))
    }

    @Test func allOutAsksForMoreEmojisThanSpark() throws {
        #expect(try #require(SparkLevel.spark.styleInstruction).contains("one or two"))
        #expect(try #require(SparkLevel.allOut.styleInstruction).contains("three to five"))
    }

    @Test func levelsAreOrderedFromPlainToFestive() {
        #expect(SparkLevel.allCases == [.asIs, .touch, .spark, .allOut])
        #expect(SparkLevel.asIs < SparkLevel.allOut)
    }

    @Test(arguments: zip(["es", "en"], ["Spanish", "English"]))
    func instructionsNameTheLanguageAndTheLimit(_ code: String, _ language: String) {
        let instructions = SparkLevel.instructions(maxCharacters: 140, language: code)

        #expect(instructions.contains(language))
        #expect(instructions.contains("140"))
    }

    @Test(arguments: zip(
        ["\"¡Lo logré!\"", "  «Hecho» \n", "**Bravo** por mí", "sin cambios"],
        ["¡Lo logré!", "Hecho", "Bravo por mí", "sin cambios"]
    ))
    func cleanStripsQuotesMarkdownAndSpaces(_ raw: String, _ expected: String) {
        #expect(SparkOutput.clean(raw, maxCharacters: 140) == expected)
    }

    @Test func cleanCutsToTheLimit() {
        #expect(SparkOutput.clean(String(repeating: "b", count: 200), maxCharacters: 140).count == 140)
    }
}
