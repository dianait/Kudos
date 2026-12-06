import SwiftUI
import Observation

enum AppColorScheme: String, CaseIterable {
    case system
    case light
    case dark

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }

    var label: String {
        switch self {
        case .system: return Copies.SettingsView.colorSchemeSystem
        case .light: return Copies.SettingsView.colorSchemeLight
        case .dark: return Copies.SettingsView.colorSchemeDark
        }
    }

    var icon: String {
        switch self {
        case .system: return "circle.lefthalf.filled"
        case .light: return "sun.max"
        case .dark: return "moon"
        }
    }
}

@Observable
@MainActor
final class AppSettings {
    var colorSchemePreference: AppColorScheme {
        didSet { UserDefaults.standard.set(colorSchemePreference.rawValue, forKey: Self.colorSchemeKey) }
    }

    var hasCompletedOnboarding: Bool {
        didSet { UserDefaults.standard.set(hasCompletedOnboarding, forKey: Self.onboardingKey) }
    }

    var weeklyReminderEnabled: Bool {
        didSet { UserDefaults.standard.set(weeklyReminderEnabled, forKey: Self.weeklyReminderKey) }
    }

    static let shared = AppSettings()
    private static let weeklyReminderKey = "weeklyReminderEnabled"
    private static let colorSchemeKey = "selectedColorScheme"
    private static let onboardingKey = "hasCompletedOnboarding"

    private init() {
        if let saved = UserDefaults.standard.string(forKey: Self.colorSchemeKey),
           let scheme = AppColorScheme(rawValue: saved) {
            self.colorSchemePreference = scheme
        } else {
            self.colorSchemePreference = .system
        }

        // UI tests start on a clean simulator: skip the onboarding overlay
        // (set in init, so didSet does not persist it).
        self.hasCompletedOnboarding = CommandLine.arguments.contains("-UITesting")
            || UserDefaults.standard.bool(forKey: Self.onboardingKey)
        self.weeklyReminderEnabled = UserDefaults.standard.bool(forKey: Self.weeklyReminderKey)
    }
}
