import SwiftUI
import SwiftData

@main
struct RhythmApp: App {
    private let container: ModelContainer
    @State private var store: BuddyStore

    init() {
        let schema = Schema([RhythmTask.self, Utterance.self, Tag.self, TaskScheduleChange.self, EventLog.self, BuddyNote.self])
        var testLaunch = false
        #if DEBUG
        testLaunch = ProcessInfo.processInfo.arguments.contains("-BuddyUITest")
        #endif
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: testLaunch, cloudKitDatabase: .none)
        do {
            if !testLaunch {
                try FileManager.default.createDirectory(at: URL.applicationSupportDirectory, withIntermediateDirectories: true)
            }
            let db = try ModelContainer(for: schema, configurations: [config])
            container = db
            let defaults = testLaunch ? UserDefaults(suiteName: "BuddyTests." + UUID().uuidString)! : .standard
            let session = BuddyStore(context: db.mainContext, defaults: defaults, isolated: testLaunch)
            #if DEBUG
            if testLaunch { session.prepareUITest() }
            #endif
            _store = State(initialValue: session)
        } catch {
            fatalError("Could not open the local Rhythm store: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-designLab") {
                NavigationStack { DesignLabView() }
            } else { content }
            #else
            content
            #endif
        }
    }

    private var content: some View {
        MainTabView()
            .modelContainer(container)
            .environment(store)
            .onAppear { store.prepare() }
            .onReceive(NotificationCenter.default.publisher(for: .quickAddIntentTriggered)) { _ in
                store.path = [.capture(true)]
            }
            .onReceive(NotificationCenter.default.publisher(for: .addTaskIntentTriggered)) { message in
                if let title = message.userInfo?["title"] as? String {
                    store.captureDraft = title
                    store.path = [.capture(false)]
                }
            }
    }
}
