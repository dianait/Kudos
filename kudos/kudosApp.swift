import os
import SwiftData
import SwiftUI
import UIKit
import UserNotifications

@main
struct KudosApp: App {
    @State private var languageManager = LocalizationManager.shared
    @State private var appSettings = AppSettings.shared
    @State private var modelContainerError: Error?
    @State private var modelContainer: ModelContainer?
    @State private var isUsingInMemoryFallback: Bool = false
    @State private var showInMemoryWarning: Bool = false

    nonisolated private static let isUITesting = CommandLine.arguments.contains("-UITesting")
    /// Unit tests run inside the app. Their builds are unsigned on CI, and
    /// CloudKit traps (not throws) without the iCloud entitlement, so the host
    /// app must not open the real store.
    private static let isUnitTesting =
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
    /// Profiling with a heavy in-memory data set (Debug only, see PerformanceSeed).
    private static var isPerformanceSeed: Bool {
        #if DEBUG
        return PerformanceSeed.isRequested
        #else
        return false
        #endif
    }

    init() {
        LaunchSignpost.begin()
        let schema = KudosStore.schema
        UNUserNotificationCenter.current().delegate = ReminderTapHandler.shared
        let isUITesting = Self.isUITesting
        if isUITesting {
            // UI tests wait for the app to be idle: animations only slow them down.
            UIView.setAnimationsEnabled(false)
        }

        do {
            let container: ModelContainer
            if isUITesting || Self.isUnitTesting {
                let configuration = ModelConfiguration(
                    schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
                container = try ModelContainer(for: schema, configurations: [configuration])
            } else if Self.isPerformanceSeed {
                #if DEBUG
                let configuration = ModelConfiguration(
                    schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
                container = try ModelContainer(for: schema, configurations: [configuration])
                try PerformanceSeed.fill(container)
                #else
                container = try KudosStore.appContainer.get()
                #endif
            } else {
                // Shared with App Intents (Siri), which can run in this process.
                container = try KudosStore.appContainer.get()
            }
            _modelContainer = State(initialValue: container)
            _isUsingInMemoryFallback = State(initialValue: false)
        } catch {
            // Instead of fatalError, save the error and use an in-memory container as fallback
            print("Error creating ModelContainer: \(error.localizedDescription)")
            _modelContainerError = State(initialValue: error)
            // Try to create an in-memory container as fallback
            do {
                let fallbackConfiguration = ModelConfiguration(
                    schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
                _modelContainer = State(initialValue: try ModelContainer(for: schema, configurations: [fallbackConfiguration]))
                _isUsingInMemoryFallback = State(initialValue: true)
                _showInMemoryWarning = State(initialValue: true)
                print("Using in-memory ModelContainer as fallback")
            } catch {
                print("Error creating fallback ModelContainer: \(error.localizedDescription)")
                _modelContainer = State(initialValue: nil)
            }
        }
    }

    var body: some Scene {
        WindowGroup {
            if let modelContainer {
                RootView()
                    .background(Color("MainBackground"))
                    .environment(languageManager)
                    .environment(appSettings)
                    .modelContainer(modelContainer)
                    .preferredColorScheme(appSettings.colorSchemePreference.colorScheme)
                    .transaction { @Sendable transaction in
                        if Self.isUITesting { transaction.disablesAnimations = true }
                    }
                    .alert(Copies.InMemoryWarning.title, isPresented: $showInMemoryWarning) {
                        Button(Copies.InMemoryWarning.okButton, role: .cancel) {
                            showInMemoryWarning = false
                        }
                    } message: {
                        Text(Copies.InMemoryWarning.message)
                    }
            } else {
                ErrorView(error: modelContainerError)
                    .environment(languageManager)
                    .environment(appSettings)
                    .preferredColorScheme(appSettings.colorSchemePreference.colorScheme)
            }
        }
    }
}

/// "Launch" in Instruments' Points of Interest: from the app's init until the
/// main screen has its kudos. Contains "Open store" and the first "Fetch kudos".
@MainActor
enum LaunchSignpost {
    private static var interval: OSSignpostIntervalState?

    static func begin() {
        interval = KudosStore.signposter.beginInterval("Launch")
    }

    static func end() {
        guard let interval else { return }
        KudosStore.signposter.endInterval("Launch", interval)
        self.interval = nil
    }
}
