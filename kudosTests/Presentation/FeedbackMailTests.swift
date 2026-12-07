import Foundation
import Testing
@testable import kudos

struct FeedbackMailTests {
    @Test func subjectCarriesVersionBuildAndOS() {
        #expect(FeedbackMail.subject(version: "1.14", build: "8", osVersion: "26.1.0") == "Kudos 1.14 (8) · iOS 26.1.0")
    }

    @Test func urlIsAMailtoToTheFeedbackAddress() throws {
        let url = try #require(FeedbackMail.url(version: "1.14", build: "8", osVersion: "26.1.0"))
        #expect(url.scheme == "mailto")
        let components = try #require(URLComponents(url: url, resolvingAgainstBaseURL: false))
        #expect(components.path == FeedbackMail.address)
        #expect(components.queryItems?.first { $0.name == "subject" }?.value == "Kudos 1.14 (8) · iOS 26.1.0")
    }

    @Test func subjectIsPercentEncoded() throws {
        let url = try #require(FeedbackMail.url(version: "1.14", build: "8", osVersion: "26.1.0"))
        #expect(!url.absoluteString.contains(" "))
    }
}
