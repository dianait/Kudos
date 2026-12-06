import Testing
@testable import kudos

struct ReviewPromptTests {
    @Test(arguments: [0, 1, 9])
    func doesNotAskBeforeEnoughKudos(count: Int) {
        #expect(!ReviewPrompt.shouldAsk(kudoCount: count, lastAskedVersion: "", currentVersion: "1.14"))
    }

    @Test(arguments: [10, 11, 500])
    func asksOnceTheJarHasEnoughKudos(count: Int) {
        #expect(ReviewPrompt.shouldAsk(kudoCount: count, lastAskedVersion: "", currentVersion: "1.14"))
    }

    @Test func asksAtMostOncePerVersion() {
        #expect(!ReviewPrompt.shouldAsk(kudoCount: 20, lastAskedVersion: "1.14", currentVersion: "1.14"))
        #expect(ReviewPrompt.shouldAsk(kudoCount: 20, lastAskedVersion: "1.13", currentVersion: "1.14"))
    }

    @Test func doesNotAskWithoutAKnownVersion() {
        #expect(!ReviewPrompt.shouldAsk(kudoCount: 20, lastAskedVersion: "", currentVersion: ""))
    }
}
