import Foundation
import UserNotifications

/// The UN delegate is weak. BuddyStore retains this router from app initialization.
@MainActor
final class BuddyNotificationRouter: NSObject, UNUserNotificationCenterDelegate {
    weak var store: BuddyStore?

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse
    ) async {
        let action = response.actionIdentifier
        guard action != UNNotificationDismissActionIdentifier else { return }
        let content = response.notification.request.content
        let id = (content.userInfo["taskId"] as? String).flatMap(UUID.init(uuidString:))
        let category = content.categoryIdentifier
        await store?.openReminder(id: id, action: action, category: category)
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        let category = notification.request.content.categoryIdentifier
        if category == NotificationScheduler.NotificationType.windowEnd.categoryIdentifier { return [] }
        return [.banner, .sound]
    }
}

extension BuddyStore {
    func openReminder(id: UUID?, action: String, category: String) async {
        guard let id else { showCalendar(.now); return }
        guard let item = task(id) else { toast("这件事已经移除了。"); return }
        // Also intercept task actions left on a notification created by a previous app version.
        if item.itemType == .event { showEvent(item); return }
        guard item.status != .done else { path = [.detail(id)]; return }
        switch action {
        case "start_task":
            path = [.detail(id), .focus(id)]
        case "snooze_10", "snooze_30":
            // Delay only this alert. Moving the actual appointment requires a separate confirmation.
            let minutes = action == "snooze_10" ? 10 : 30
            let time = Date.now.addingTimeInterval(Double(minutes) * 60)
            if NotificationScheduler.isMuted(time, from: muteStart, to: muteEnd) {
                toast("那时正好是免打扰时段，原日程不变。")
            } else {
                await notificationScheduler.scheduleSnoozeReminder(for: item, at: time)
            }
        case "mark_done", "skip_task":
            if action == "mark_done" { item.complete() } else { item.skip() }
            guard save([item]) else { return }
            if action == "mark_done" { eventLogService.logTaskCompleted(item) }
            else { eventLogService.logTaskSkipped(item) }
            showCalendar(item.windowStart ?? .now)
            toast(action == "mark_done" ? "已完成" : "这次先跳过")
        case "need_more_time":
            path = [.detail(id), item.movePolicy == .fixed ? .edit(id) : .snooze(id)]
        default:
            path = [.detail(id)]
        }
    }
}
