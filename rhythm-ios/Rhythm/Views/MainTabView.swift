import SwiftUI

/// The companion is the home screen. Pushed views share the session and its calendar selection.
struct MainTabView: View {
    @Environment(BuddyStore.self) private var store
    @Environment(CaptureShortcutRouter.self) private var shortcuts
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        @Bindable var store = store
        NavigationStack(path: $store.path) {
            Group {
                if store.onboarded { BuddyHome() }
                else { BuddyWelcome() }
            }
            .buddyPage()
            .navigationDestination(for: BuddyRoute.self) { route in
                destination(route).buddyPage()
            }
        }
        .preferredColorScheme(.light)
        .tint(BuddyStyle.ink)
        .buttonStyle(.plain)
        .onChange(of: scenePhase == .active ? shortcuts.pendingID : nil, initial: true) {
            shortcuts.present(in: store, phase: scenePhase)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { store.refreshPermissions() }
            if phase == .background { shortcuts.cancel() }
        }
        #if DEBUG
        .overlay(alignment: .topLeading) {
            if ProcessInfo.processInfo.arguments.contains("-BuddyUITest"),
               ProcessInfo.processInfo.arguments.contains("-StubVoice") {
                Button("唤醒") {
                    Task { _ = try? await QuickAddIntent().perform() }
                }
                .frame(width: 60, height: 44)
                .accessibilityIdentifier("test.voiceShortcut")
                .accessibilityValue(String(store.speechService.stubStartCount))
                .padding(.leading, 76)
            }
        }
        #endif
        .overlay(alignment: .bottom) { BuddyMessage() }
    }

    @ViewBuilder private func destination(_ route: BuddyRoute) -> some View {
        switch route {
        case .welcome: BuddyWelcome()
        case .permissions: BuddyPermissions()
        case .empty: BuddyEmpty()
        case .calendar: BuddyCalendarView()
        case .capture(let voice): BuddyCaptureView(voice: voice)
        case .chat(let id, let positive): BuddyChat(taskID: id, positive: positive)
        case .note(let id, let input): BuddyNoteEditor(taskID: id, noteID: nil, input: input)
        case .rewrite(let id): BuddyNoteEditor(taskID: nil, noteID: id)
        case .saved(let id): BuddySaved(noteID: id)
        case .memory: BuddyMemory()
        case .insight(let id): BuddyInsight(noteID: id)
        case .search: BuddySearch()
        case .settings: BuddySettings()
        case .privacy: BuddyPrivacy()
        case .reminders: BuddyReminders()
        case .hours: BuddyHours()
        case .account: BuddyAccount()
        case .inbox, .detail, .edit, .snooze, .proposal, .focus, .rest:
            buddyTaskDestination(route)
        }
    }
}

struct BuddyMessage: View {
    @Environment(BuddyStore.self) private var store

    var body: some View {
        if let message = store.message {
            HStack(spacing: 12) {
                Text(message).font(.subheadline.weight(.medium))
                Spacer(minLength: 4)
                if let undo = store.undoDeletion {
                    Button("撤销", action: undo).fontWeight(.bold).foregroundStyle(BuddyStyle.lemon)
                } else {
                    Button { store.clearMessage() } label: {
                        Image(systemName: "xmark").frame(width: 38, height: 44)
                    }.accessibilityLabel("关闭提示")
                }
            }.foregroundStyle(.white).padding(.horizontal, 16).frame(minHeight: 54)
                .background(BuddyStyle.ink, in: RoundedRectangle(cornerRadius: 20))
                .padding(.horizontal, 18).padding(.bottom, 8)
                .accessibilityElement(children: .contain)
        }
    }
}
