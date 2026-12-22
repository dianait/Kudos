import XCTest

/// Runs Xcode's accessibility audit on each main screen.
@MainActor
final class AccessibilityAuditTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() async throws {
        try await super.setUp()
        continueAfterFailure = true
        app = XCUIApplication()
        app.launchArguments = ["-UITesting"]
        app.launch()
        XCTAssert(app.buttons["Main Stickie"].waitForExistence(timeout: 10))
    }

    /// Runs every check except labels of decorative SF Symbols and `skipped`. Findings checked
    /// by hand and accepted (#119) are listed in `accepted`; anything else fails.
    private func audit(skipping skipped: XCUIAccessibilityAuditType = []) throws {
        let types = XCUIAccessibilityAuditType.all.subtracting(skipped.union(.sufficientElementDescription))
        try app.performAccessibilityAudit(for: types) { issue in
            let names = [issue.element?.identifier, issue.element?.label].compactMap { $0 }
            return Self.accepted.contains { type, name in issue.auditType == type && names.contains(name) }
        }
    }

    /// (audit type, element identifier or label)
    private static let accepted: [(XCUIAccessibilityAuditType, String)] = [
        // Plain text, not a button.
        (.hitRegion, "Character counter: 0 of 140"),
        // Capped on purpose so Home, the editor and the empty My Kudos card fit (#152, #119).
        (.dynamicType, "It's time to celebrate your achievements!"),
        (.dynamicType, "Tap on the note below to start"),
        (.dynamicType, "0"),
        (.dynamicType, "Write here..."),
        (.dynamicType, "Save your achievements!"),
        (.textClipped, "Save your achievements!"),
        // Text on a fixed-size note shrinks to fit; at accessibility sizes the detail shows plain text.
        // The notes behind the main one are decoration, hidden from VoiceOver and partly covered.
        (.dynamicType, "Ran my first 10K"),
        (.dynamicType, "Another one"),
        (.dynamicType, "One more!"),
        (.dynamicType, "🎉 Your first achievement here"),
        (.textClipped, "🎉 Your first achievement here"),
        (.contrast, "Another one"),
        (.contrast, "One more!"),
        // System toolbar button on Liquid Glass, not styled by the app.
        (.contrast, "Edit achievement"),
        (.dynamicType, "Edit achievement"),
        // Not reproduced on the simulator: nothing in code fixes their size, and they read fine on screen.
        (.dynamicType, "Developed with ❤️ by @Dianait"),
        (.dynamicType, "You can find me on:"),
        (.dynamicType, "gitHub"),
        (.dynamicType, "twitter"),
        (.dynamicType, "linkedin"),
        (.textClipped, "About me Title"),
        (.dynamicType, "Send feedback"),
        (.dynamicType, "Import backup"),
    ]

    func testHome() throws { try audit() }

    func testEditor() throws {
        app.buttons["Main Stickie"].tap()
        XCTAssert(app.textViews["Text Editor"].waitForExistence(timeout: 5))
        try audit()
    }

    /// Contrast: white text measures 5.3:1 on the card, but the audit fails it over the background circles.
    func testEmptyCarousel() throws {
        app.tabBars.buttons.element(boundBy: 1).tap()
        try audit(skipping: .contrast)
    }

    /// Contrast and clipped text: the audit flags the flag emoji and gives no element to match.
    func testSettings() throws {
        app.tabBars.buttons.element(boundBy: 2).tap()
        try audit(skipping: [.contrast, .textClipped])
    }

    func testAbout() throws {
        app.tabBars.buttons.element(boundBy: 3).tap()
        try audit()
    }

    func testCarouselAndDetail() throws {
        app.buttons["Main Stickie"].tap()
        app.textViews["Text Editor"].typeText("Ran my first 10K")
        app.buttons["Save Button"].tap()
        if app.buttons["Continue Button"].waitForExistence(timeout: 5) { app.buttons["Continue Button"].tap() }
        app.tabBars.buttons.element(boundBy: 1).tap()
        XCTAssert(app.buttons["Achievement 1 Button"].waitForExistence(timeout: 5))
        try audit()
        app.buttons["Achievement 1 Button"].tap()
        XCTAssert(app.buttons["Delete achievement"].waitForExistence(timeout: 5))
        try audit()
    }
}
