import Testing
import SwiftUI
@testable import kudos

@Suite("Accomplishment Color Tests")
struct AccomplishmentColorTests {

    @Test("Random color string returns a value from the available palette")
    func randomColorString() {
        let randomColor = AccomplishmentColor.randomColorString()
        #expect(AccomplishmentColor.availableColorStrings.contains(randomColor))
    }

    @Test("Known color name resolves to itself, ignoring case", arguments: AccomplishmentColor.allCases)
    func knownNameResolves(colorCase: AccomplishmentColor) {
        #expect(AccomplishmentColor(name: colorCase.rawValue) == colorCase)
        #expect(AccomplishmentColor(name: colorCase.rawValue.uppercased()) == colorCase)
    }

    @Test("Unknown color name falls back to yellow")
    func unknownNameFallsBackToYellow() {
        #expect(AccomplishmentColor(name: "nonexistent") == .yellow)
        #expect(AccomplishmentColor(name: "#FFCC00") == .yellow)
        #expect(AccomplishmentColor(name: "") == .yellow)
    }

    @Test("Palette contains exactly six colors")
    func allColorCasesCount() {
        #expect(AccomplishmentColor.allCases.count == 6)
    }

    @Test("Each color has RGB values in the 0–1 range", arguments: AccomplishmentColor.allCases)
    func rgbValuesValidation(colorCase: AccomplishmentColor) {
        let rgb = colorCase.rgbValues
        #expect(rgb.red >= 0.0 && rgb.red <= 1.0)
        #expect(rgb.green >= 0.0 && rgb.green <= 1.0)
        #expect(rgb.blue >= 0.0 && rgb.blue <= 1.0)
    }

    @Test("Color instance is built from its own RGB definition", arguments: AccomplishmentColor.allCases)
    func colorInstanceMatchesRGB(colorCase: AccomplishmentColor) {
        let rgb = colorCase.rgbValues
        let expected = Color(red: rgb.red, green: rgb.green, blue: rgb.blue)
        #expect(colorCase.color == expected)
    }
}
