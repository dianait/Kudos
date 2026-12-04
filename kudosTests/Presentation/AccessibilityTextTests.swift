import Foundation
import Testing
@testable import kudos

// NOTE: These tests assert Spanish (ES) strings. Each test sets the language to "es"
// right before asserting. The suite is nested in AppLanguageSuite (.serialized) so it
// never runs in parallel with other suites that change the global app language.
extension AppLanguageSuite {
@Suite("Accessibility Text Tests")
@MainActor
struct AccessibilityTextTests {

    private func useSpanish() {
        LocalizationManager.shared.setLanguage("es")
    }

    @Test("Jar label with different counts", arguments: [
        (0, "Tarro con 0 logros guardados"),
        (1, "Tarro con 1 logro guardado"),
        (2, "Tarro con 2 logros guardados"),
        (5, "Tarro con 5 logros guardados"),
        (10, "Tarro con 10 logros guardados"),
        (100, "Tarro con 100 logros guardados")
    ] as [(Int, String)])
    func jarLabel(count: Int, expected: String) {
        useSpanish()
        #expect(A11y.Jar.label(count: count) == expected)
    }

    @Test("Stickies view label", arguments: [
        ("", "Escribe aquí..."),
        ("Hola", "Hola"),
        ("Mi primer logro", "Mi primer logro"),
        ("   ", "Escribe aquí..."),
        (" texto ", " texto ")
    ] as [(String, String)])
    func stickiesViewLabel(message: String, expected: String) {
        useSpanish()
        #expect(A11y.StickiesView.label(lastMessage: message) == expected)
    }

    @Test("Date label follows the app language, not the system's")
    func dateLabelInAppLanguage() {
        useSpanish()
        let date = Calendar(identifier: .gregorian).date(from: DateComponents(year: 2026, month: 12, day: 4))!
        #expect(A11y.StickyView.dateLabel(date: date).hasPrefix("Guardado el 4 dic"))
    }
}
}
