import SwiftUI

/// The foreground intents and the app share one process. A launch can arrive
/// before the window exists, or while Siri still has the app inactive.
@MainActor @Observable
final class CaptureShortcutRouter {
    static let shared = CaptureShortcutRouter()

    enum Action: Equatable {
        case voice
        case title(String)
    }

    private struct Request {
        let id = UUID()
        let action: Action
        let expires: ContinuousClock.Instant
    }

    private var pending: Request?
    var pendingID: UUID? { pending?.id }
    var calendarSheetVisible = false

    /// Only the most recent shortcut may open the microphone. Never persist it.
    func submit(_ action: Action, now: ContinuousClock.Instant = .now) {
        pending = Request(action: action, expires: now + .seconds(30))
    }

    func cancel() { pending = nil }

    /// Navigation doesn't acknowledge delivery. The visible capture page does.
    func present(in store: BuddyStore, phase: ScenePhase, now: ContinuousClock.Instant = .now) {
        guard phase == .active, let pending else { return }
        guard now < pending.expires else { cancel(); return }
        if case .capture = store.path.last { return }
        guard !store.speechService.hasSession else {
            cancel()
            store.toast("请先结束当前听写。")
            return
        }
        if calendarSheetVisible {
            cancel()
            store.toast("请先关闭日历弹窗，再使用快捷指令。")
            return
        }
        if store.path.contains(.capture(false)) || store.path.contains(.capture(true)) {
            cancel()
            store.toast("请先返回快速添加，当前草稿已保留。")
            return
        }
        store.push(.capture(false))
    }

    func take(phase: ScenePhase, now: ContinuousClock.Instant = .now) -> Action? {
        guard phase == .active, let pending else { return nil }
        cancel()
        return now < pending.expires ? pending.action : nil
    }
}
