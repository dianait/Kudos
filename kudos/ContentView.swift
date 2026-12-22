import Combine
import CoreData
import SwiftData
import SwiftUI
import WidgetKit

struct ContentView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @Environment(LocalizationManager.self) var languageManager
    @State private var viewModel: MainViewModel?
    @State private var selectedTab: Int = 0
    @State private var openKudoId: String?

    var body: some View {
        let _ = languageManager.currentLanguage
        Group {
            if let viewModel {
                TabView(selection: $selectedTab) {
                    Tab(Copies.homeTab, systemImage: "house.fill", value: 0) {
                        MainView(viewModel: viewModel, onShowMyKudos: { selectedTab = 1 })
                    }

                    Tab(Copies.carouselTab, systemImage: "rectangle.stack.fill", value: 1) {
                        NavigationStack {
                            CarouselView(
                                accomplishments: viewModel.accomplishments,
                                onDelete: { item in viewModel.delete(item) },
                                onEdit: { item, text in viewModel.edit(item, newText: text) },
                                onAddNew: { selectedTab = 0 },
                                onSetArea: viewModel.canTagAreas ? { item, area in viewModel.setArea(area, for: item) } : nil,
                                showsAreaFilter: viewModel.canTagAreas,
                                openKudoId: $openKudoId
                            )
                            .navigationTitle(Copies.carouselTab)
                            .navigationBarTitleDisplayMode(.inline)
                        }
                    }

                    Tab(Copies.settingsTitle, systemImage: "gear", value: 2) {
                        NavigationStack {
                            SettingsView(onDataImported: { [weak viewModel] result in
                                viewModel?.didImportBackup(result)
                                selectedTab = 0
                            })
                        }
                    }

                    Tab(Copies.aboutTitle, systemImage: "info.circle", value: 3) {
                        NavigationStack {
                            AboutView()
                        }
                    }
                }
            } else {
                ProgressView()
            }
        }
        .task {
            guard viewModel == nil else { return }
            let vm = AppFactory.makeMainViewModel(modelContext: modelContext)
            vm.loadAccomplishments()
            viewModel = vm
            LaunchSignpost.end()
            openEditorIfRequested()
            openKudoIfRequested()
            await vm.tagAreas()
        }
        .onChange(of: ReminderTapHandler.shared.opensEditor) {
            openEditorIfRequested()
        }
        .onChange(of: EditorOpenRequest.shared.isPending) {
            openEditorIfRequested()
        }
        .onChange(of: KudoOpenRequest.shared.kudoId) {
            openKudoIfRequested()
        }
        // kudos://kudo/<id>, from the widget.
        .onOpenURL { url in
            guard url.host() == "kudo" else { return }
            KudoOpenRequest.shared.kudoId = url.lastPathComponent
        }
        // Kudos can arrive from outside this screen: iCloud from other devices
        // or Siri. The list is a snapshot, so reload it when that happens.
        .onReceive(Self.storeChanges) { _ in
            viewModel?.loadAccomplishments()
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active:
                viewModel?.loadAccomplishments()
                Task { await viewModel?.tagAreas() }
            case .background:
                WidgetCenter.shared.reloadAllTimelines()
                refreshWeeklyReminder()
                refreshSpotlight()
            default:
                break
            }
        }
    }

    /// The reminder text is fixed when scheduled: rewrite it with this week's
    /// kudos each time the app leaves the screen.
    private func refreshWeeklyReminder() {
        guard AppSettings.shared.weeklyReminderEnabled else { return }
        let repository = SwiftDataAccomplishmentRepository(modelContext: modelContext)
        // Runs as the app leaves the screen: ask iOS for time to finish.
        let backgroundTask = UIApplication.shared.beginBackgroundTask()
        Task {
            await WeeklyReminder.refreshIfAuthorized(repository: repository)
            UIApplication.shared.endBackgroundTask(backgroundTask)
        }
    }

    /// Spotlight shows kudos as they were when the app last left the screen.
    private func refreshSpotlight() {
        let repository = SwiftDataAccomplishmentRepository(modelContext: modelContext)
        guard let items = try? repository.fetchAllSortedByDateDescending() else { return }
        let backgroundTask = UIApplication.shared.beginBackgroundTask()
        Task {
            await KudoSpotlight.reindex(items)
            UIApplication.shared.endBackgroundTask(backgroundTask)
        }
    }

    /// The weekly reminder, the widget button and the Control Center control
    /// ask for a kudo: they land on the editor. Called again once the view
    /// model exists, for requests that launched the app.
    private func openEditorIfRequested() {
        guard ReminderTapHandler.shared.opensEditor || EditorOpenRequest.shared.isPending,
              let viewModel else { return }
        ReminderTapHandler.shared.opensEditor = false
        EditorOpenRequest.shared.isPending = false
        selectedTab = 0
        viewModel.mode = .edit
    }

    /// `OpenKudoIntent` (Siri, Shortcuts, Spotlight) asks for one kudo: show it
    /// on the carousel. Also runs after launch, for requests that started the app.
    private func openKudoIfRequested() {
        guard let id = KudoOpenRequest.shared.kudoId, viewModel != nil else { return }
        KudoOpenRequest.shared.kudoId = nil
        viewModel?.loadAccomplishments()
        openKudoId = id
        selectedTab = 1
    }

    /// Remote changes are posted on background queues and in bursts during an
    /// iCloud import: deliver them on main, once per burst.
    private static let storeChanges = NotificationCenter.default
        .publisher(for: .NSPersistentStoreRemoteChange)
        .merge(with: NotificationCenter.default.publisher(for: .kudosDidChangeExternally))
        .debounce(for: .milliseconds(500), scheduler: DispatchQueue.main)
}

extension Notification.Name {
    /// Posted after something outside the main screen (e.g. an App Intent)
    /// saved a kudo in this process.
    static let kudosDidChangeExternally = Notification.Name("kudosDidChangeExternally")
}

#Preview {
    ContentView()
        .modelContainer(for: AccomplishmentEntity.self, inMemory: true)
        .environment(LocalizationManager.shared)
}
