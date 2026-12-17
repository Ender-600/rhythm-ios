import AppIntents
import Foundation
import SwiftData
import SwiftUI
import Testing
@testable import Rhythm

@MainActor
struct CaptureShortcutRouterTests {
    private func makeStore() throws -> BuddyStore {
        let db = try ModelContainer(for: RhythmTask.self, BuddyNote.self, EventLog.self,
                                    configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        return BuddyStore(context: db.mainContext,
                          defaults: UserDefaults(suiteName: "ShortcutTests." + UUID().uuidString)!,
                          isolated: true)
    }

    @Test func shortcutsRequireForeground() {
        #expect(QuickAddIntent.supportedModes == .foreground(.immediate))
        #expect(AddTaskWithTitleIntent.supportedModes == .foreground(.immediate))
    }

    @Test func coldLaunchWaitsForActiveWindowAndCapturePage() throws {
        let router = CaptureShortcutRouter()
        router.submit(.voice)
        let store = try makeStore()
        router.present(in: store, phase: .background)
        router.present(in: store, phase: .inactive)
        #expect(store.path.isEmpty)
        #expect(router.take(phase: .inactive) == nil)
        router.present(in: store, phase: .active)
        router.present(in: store, phase: .active)
        #expect(store.path == [.capture(false)])
        #expect(router.take(phase: .active) == .voice)
        #expect(router.take(phase: .active) == nil)
        #expect(!store.onboarded)
    }

    @Test func repeatWhileNavigatingDeliversOnceAndNextTriggerStillWorks() throws {
        let router = CaptureShortcutRouter()
        let store = try makeStore()
        store.path = [.inbox, .capture(true)]
        store.captureDraft = "写报告"
        for _ in 0..<3 {
            router.submit(.voice)
            router.present(in: store, phase: .active)
        }
        #expect(store.path == [.inbox, .capture(true)])
        #expect(store.captureDraft == "写报告")
        #expect(router.take(phase: .active) == .voice)
        #expect(router.take(phase: .active) == nil)
        router.submit(.voice)
        #expect(router.take(phase: .active) == .voice)
    }

    @Test func titleSupersedesAnUnclaimedVoiceLaunch() {
        let router = CaptureShortcutRouter()
        router.submit(.voice)
        router.submit(.title("周五写报告"))
        #expect(router.take(phase: .active) == .title("周五写报告"))
        #expect(router.pendingID == nil)
    }

    @Test func staleOrCancelledRequestsCannotStartLater() throws {
        let router = CaptureShortcutRouter()
        let store = try makeStore()
        let start = ContinuousClock.now
        router.submit(.voice, now: start)
        router.present(in: store, phase: .active, now: start + .seconds(30))
        #expect(store.path.isEmpty)
        #expect(router.pendingID == nil)
        router.submit(.voice, now: start)
        #expect(router.take(phase: .active, now: start + .seconds(31)) == nil)
        router.submit(.voice)
        router.cancel()
        #expect(router.take(phase: .active) == nil)
    }

    @Test func coveredCaptureCannotRecordUnderAnotherPage() throws {
        let router = CaptureShortcutRouter()
        let store = try makeStore()
        store.path = [.capture(false), .permissions]
        router.submit(.voice)
        router.present(in: store, phase: .active)
        #expect(store.path == [.capture(false), .permissions])
        store.back()
        #expect(router.take(phase: .active) == nil)
    }

    @Test func shortcutsKeepEditorsAndReflectionsAnywhereInTheStack() throws {
        let router = CaptureShortcutRouter()
        let store = try makeStore()
        store.onboarded = true
        store.captureDraft = "原来的草稿"
        let id = UUID()
        let paths: [[BuddyRoute]] = [
            [.chat(id)], [.chat(id, positive: true), .memory], [.note(nil)], [.rewrite(id)],
            [.detail(id), .edit(id)], [.snooze(id)], [.proposal(id, .now, fromCapture: true)],
            [.focus(id)], [.rest], [.settings, .hours], [.account], [.permissions],
            [.search], [.memory, .insight(id)], [.privacy]
        ]
        for path in paths {
            for action in [CaptureShortcutRouter.Action.voice, .title("新增任务")] {
                store.tab = .tasks
                store.path = path
                store.clearMessage()
                router.submit(action)
                router.present(in: store, phase: .active)
                #expect(store.path == path)
                #expect(store.tab == .tasks)
                #expect(store.captureDraft == "原来的草稿")
                #expect(store.message != nil)
                store.home()
                #expect(router.take(phase: .active) == nil)
            }
        }
    }

    @Test func shortcutFromBrowsingReturnsToChatAndDeliversOnce() throws {
        let router = CaptureShortcutRouter()
        let store = try makeStore()
        store.onboarded = true
        store.tab = .tasks
        store.path = [.inbox, .detail(UUID())]
        router.submit(.voice)
        router.present(in: store, phase: .active)
        #expect(store.path.isEmpty)
        #expect(store.tab == .chat)
        router.present(in: store, phase: .active)
        #expect(router.take(phase: .active) == .voice)
        #expect(router.take(phase: .active) == nil)
    }

    @Test func calendarSheetMustNotHideAnActiveMicrophone() throws {
        let router = CaptureShortcutRouter()
        let store = try makeStore()
        store.path = [.calendar]
        router.calendarSheetVisible = true
        router.submit(.voice)
        router.present(in: store, phase: .active)
        #expect(store.path == [.calendar])
        router.calendarSheetVisible = false
        #expect(router.take(phase: .active) == nil)
        router.submit(.voice)
        router.present(in: store, phase: .active)
        #expect(store.path == [.calendar, .capture(false)])
    }
}
