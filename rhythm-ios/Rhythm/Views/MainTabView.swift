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
                if store.onboarded { BuddyTabs() }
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
                .padding(.leading, 140)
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
        case .chat(let id, let positive): BuddyCaptureView(voice: false, reflectionID: id, positive: positive)
        case .note(let id): BuddyNoteEditor(taskID: id, noteID: nil)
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

private struct BuddyTabs: View {
    @Environment(BuddyStore.self) private var store

    var body: some View {
        ZStack {
            // Keep unsent text and the pending review alive across tab changes.
            BuddyCaptureView(voice: false, isHome: true)
                .opacity(store.tab == .chat ? 1 : 0)
                .allowsHitTesting(store.tab == .chat)
                .accessibilityHidden(store.tab != .chat)
            if store.tab != .chat {
                VStack(spacing: 0) {
                    Group {
                        if store.tab == .tasks { BuddyTaskList() }
                        else { BuddyCalendarView(standalone: true) }
                    }.frame(maxWidth: .infinity, maxHeight: .infinity)
                    BuddyTabBar()
                }
            }
        }
    }
}

struct BuddyTabBar: View {
    @Environment(BuddyStore.self) private var store

    var body: some View {
        HStack(spacing: 5) {
            ForEach(BuddyTab.allCases, id: \.self) { tab in
                let selected = tab == store.tab
                Button {
                    store.tab = tab
                } label: {
                    HStack(spacing: 7) {
                        Image(systemName: tab.symbol).font(.system(size: 17, weight: .medium))
                        Text(tab.title).font(.subheadline.weight(.semibold))
                    }
                    .lineLimit(1).minimumScaleFactor(0.8)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .foregroundStyle(selected ? .white : BuddyStyle.muted)
                    .background(selected ? BuddyStyle.ink : .clear, in: Capsule())
                    .contentShape(Capsule())
                }
                .accessibilityIdentifier("buddy." + tab.rawValue)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(5).background(.white.opacity(0.94), in: Capsule())
        .shadow(color: BuddyStyle.ink.opacity(0.06), radius: 9, y: 3)
        .frame(maxWidth: 490)
        .padding(.horizontal, 16).padding(.vertical, 6)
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
