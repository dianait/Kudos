import SwiftData
import SwiftUI

struct SettingsView: View {
    @Environment(LocalizationManager.self) var languageManager
    @Environment(AppSettings.self) var appSettings
    @Environment(\.modelContext) private var modelContext

    @State private var onboardingPresentation: OnboardingPresentation?
    @State private var backupViewModel: BackupViewModel?
    @State private var showFileImporter = false
    @State private var showNotificationsDenied = false
    @State private var icloudStatus = ICloudSyncStatus.current()

    var onDataImported: ((ImportBackupResult) -> Void)?

    private let languages: [(code: String, flag: String, name: String)] = [
        ("es", "🇪🇸", "Español"),
        ("en", "🇬🇧", "English")
    ]

    var body: some View {
        @Bindable var appSettings = appSettings

        List {
            Section(Copies.LanguageSettingsView.title) {
                ForEach(languages, id: \.code) { lang in
                    Button {
                        languageManager.setLanguage(lang.code)
                    } label: {
                        HStack {
                            Text(lang.flag)
                            Text(lang.name)
                                .foregroundStyle(.primary)
                            Spacer()
                            if languageManager.currentLanguage == lang.code {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(.tint)
                            }
                        }
                    }
                }
            }

            Section(Copies.SettingsView.appearanceSection) {
                Picker(Copies.SettingsView.colorSchemeLabel, selection: $appSettings.colorSchemePreference) {
                    ForEach(AppColorScheme.allCases, id: \.self) { scheme in
                        Label(scheme.label, systemImage: scheme.icon)
                            .tag(scheme)
                    }
                }
                .pickerStyle(.segmented)
            }

            Section(Copies.SettingsView.generalSection) {
                Toggle(isOn: Binding(
                    get: { appSettings.weeklyReminderEnabled },
                    set: { newValue in Task { await setWeeklyReminder(newValue) } }
                )) {
                    Label(Copies.Reminder.toggle, systemImage: "bell")
                }

                Button {
                    presentOnboarding()
                } label: {
                    Label(Copies.SettingsView.showOnboarding, systemImage: "sparkles")
                        .foregroundStyle(.primary)
                }

                if let feedbackURL = FeedbackMail.current {
                    Link(destination: feedbackURL) {
                        Label(Copies.SettingsView.sendFeedback, systemImage: "envelope")
                            .foregroundStyle(.primary)
                    }
                    .accessibilityHint(A11y.SettingsView.sendFeedbackHint)
                }
            }

            backupSection
        }
        .scrollContentBackground(.hidden)
        .background(Color("MainBackground"))
        .task(id: languageManager.currentLanguage) {
            icloudStatus = ICloudSyncStatus.current()
            if appSettings.weeklyReminderEnabled {
                await WeeklyReminder.refreshIfAuthorized(repository: SwiftDataAccomplishmentRepository(modelContext: modelContext))
            }
            if backupViewModel == nil {
                backupViewModel = AppFactory.makeBackupViewModel(modelContext: modelContext)
            }
        }
        .onChange(of: backupViewModel?.importResult) { _, newValue in
            guard let newValue, newValue.imported > 0 else { return }
            backupViewModel?.importResult = nil
            onDataImported?(newValue)
        }
        .alert(Copies.Reminder.deniedTitle, isPresented: $showNotificationsDenied) {
            Button(Copies.ErrorAlert.dismiss, role: .cancel) { }
        } message: {
            Text(Copies.Reminder.deniedMessage)
        }
        .fullScreenCover(item: $onboardingPresentation) { presentation in
            OnboardingView(viewModel: presentation.viewModel)
                .environment(languageManager)
        }
        .fileExporter(
            isPresented: Binding(
                get: { backupViewModel?.pendingExport != nil },
                set: { newValue in
                    if !newValue { backupViewModel?.pendingExport = nil }
                }
            ),
            document: backupViewModel?.pendingExport.map { BackupDocument(data: $0.data) },
            contentType: .json,
            defaultFilename: backupViewModel?.pendingExport?.suggestedFilename
        ) { _ in
            backupViewModel?.pendingExport = nil
        }
        .fileImporter(
            isPresented: $showFileImporter,
            allowedContentTypes: [.json],
            allowsMultipleSelection: false
        ) { result in
            guard let url = try? result.get().first else { return }
            Task { await backupViewModel?.handleImport(from: url) }
        }
        .alert(
            Copies.Backup.importSuccessTitle,
            isPresented: Binding(
                get: { backupViewModel?.importResult != nil },
                set: { newValue in
                    if !newValue { backupViewModel?.importResult = nil }
                }
            ),
            presenting: backupViewModel?.importResult
        ) { _ in
            Button(Copies.Backup.actionOK, role: .cancel) {
                backupViewModel?.importResult = nil
            }
        } message: { result in
            Text(Copies.Backup.importSuccessMessage(imported: result.imported, skipped: result.skipped))
        }
        .alert(
            Copies.ErrorAlert.title,
            isPresented: Binding(
                get: { backupViewModel?.errorMessage != nil },
                set: { newValue in
                    if !newValue { backupViewModel?.errorMessage = nil }
                }
            ),
            presenting: backupViewModel?.errorMessage
        ) { _ in
            Button(Copies.ErrorAlert.dismiss, role: .cancel) {
                backupViewModel?.errorMessage = nil
            }
        } message: { message in
            Text(message)
        }
    }

    private func setWeeklyReminder(_ enabled: Bool) async {
        if enabled {
            let granted = await WeeklyReminder.enable(repository: SwiftDataAccomplishmentRepository(modelContext: modelContext))
            appSettings.weeklyReminderEnabled = granted
            showNotificationsDenied = !granted
        } else {
            WeeklyReminder.disable()
            appSettings.weeklyReminderEnabled = false
        }
    }

    private var isBackupDisabled: Bool {
        backupViewModel == nil || backupViewModel?.isWorking == true
    }

    @ViewBuilder
    private var backupSection: some View {
        Section {
            LabeledContent {
                Text(Copies.SettingsView.icloudStatus(icloudStatus))
            } label: {
                Label(Copies.SettingsView.icloudSync, systemImage: "icloud")
            }
            .accessibilityElement(children: .combine)

            Button {
                Task { await backupViewModel?.prepareExport() }
            } label: {
                Label(Copies.SettingsView.exportBackup, systemImage: "square.and.arrow.up")
                    .foregroundStyle(.primary)
            }
            .disabled(isBackupDisabled)

            Button {
                showFileImporter = true
            } label: {
                Label(Copies.SettingsView.importBackup, systemImage: "square.and.arrow.down")
                    .foregroundStyle(.primary)
            }
            .disabled(isBackupDisabled)

            if backupViewModel?.isWorking == true {
                ProgressView()
                    .frame(maxWidth: .infinity)
            }
        } header: {
            Text(Copies.SettingsView.dataSection)
        } footer: {
            Text(Copies.SettingsView.dataSectionFooter)
                .foregroundStyle(Color("SecondaryText"))
        }
    }

    private func presentOnboarding() {
        let viewModel = OnboardingViewModel { onboardingPresentation = nil }
        onboardingPresentation = OnboardingPresentation(viewModel: viewModel)
    }
}

private struct OnboardingPresentation: Identifiable {
    let id = UUID()
    let viewModel: OnboardingViewModel
}

#Preview {
    NavigationStack {
        SettingsView()
    }
    .environment(LocalizationManager.shared)
    .environment(AppSettings.shared)
}
