//
//  NotificationScheduler.swift
//  Rhythm
//
//  Schedules local notifications for the Preview → Invite rhythm
//  Never commanding - always invitational and gentle
//

import Foundation
import UserNotifications

@Observable
final class NotificationScheduler: @unchecked Sendable {
    // MARK: - Published State
    
    private(set) var isAuthorized = false
    private(set) var pendingNotifications: [UNNotificationRequest] = []
    
    // MARK: - Private Properties
    
    var allowReminders = true
    var isolated = false
    var playSounds = true
    var minutesBefore = AppConfig.windowReminderMinutesBefore
    var muteStart = 22 * 60
    var muteEnd = 8 * 60

    static func isMuted(_ date: Date, from start: Int, to end: Int, calendar: Calendar = .current) -> Bool {
        let minute = calendar.component(.hour, from: date) * 60 + calendar.component(.minute, from: date)
        return start > end ? minute >= start || minute < end : minute >= start && minute < end
    }

    private func allowed(_ date: Date) -> Bool {
        allowReminders && isAuthorized && !Self.isMuted(date, from: muteStart, to: muteEnd)
    }

    func cancelMorningPreview() async {
        center.removePendingNotificationRequests(withIdentifiers: ["morning_preview"])
    }

    private let center = UNUserNotificationCenter.current()
    
    // MARK: - Notification Types
    
    enum NotificationType: String {
        case morningPreview = "morning_preview"
        case windowStart = "window_start"
        case windowEnd = "window_end"
        case snoozeReminder = "snooze_reminder"
        
        nonisolated var categoryIdentifier: String {
            "rhythm_\(rawValue)"
        }
    }
    
    // MARK: - Initialization
    
    init() {
        Task {
            await checkAuthorization()
            await cancelLegacyCheckIns()
            await registerCategories()
        }
    }
    
    // MARK: - Authorization
    
    @MainActor
    func checkAuthorization() async {
        let settings = await center.notificationSettings()
        isAuthorized = settings.authorizationStatus == .authorized
    }
    
    @MainActor
    func requestAuthorization() async -> Bool {
        do {
            let granted = try await center.requestAuthorization(options: [.alert, .sound, .badge])
            isAuthorized = granted
            
            if granted {
                await registerCategories()
            }
            
            return granted
        } catch {
            print("Notification authorization error: \(error)")
            return false
        }
    }
    
    // MARK: - Category Registration
    
    private func registerCategories() async {
        // Morning preview actions
        let viewPlanAction = UNNotificationAction(
            identifier: "view_plan",
            title: "查看今天",
            options: .foreground
        )
        
        let morningCategory = UNNotificationCategory(
            identifier: NotificationType.morningPreview.categoryIdentifier,
            actions: [viewPlanAction],
            intentIdentifiers: []
        )
        
        // Window start actions
        let startAction = UNNotificationAction(
            identifier: "start_task",
            title: "开始专注",
            options: .foreground
        )
        
        let snooze10Action = UNNotificationAction(
            identifier: "snooze_10",
            title: "10 分钟后再提醒",
            options: []
        )
        
        let snooze30Action = UNNotificationAction(
            identifier: "snooze_30",
            title: "30 分钟后再提醒",
            options: []
        )
        
        let windowStartCategory = UNNotificationCategory(
            identifier: NotificationType.windowStart.categoryIdentifier,
            actions: [startAction, snooze10Action, snooze30Action],
            intentIdentifiers: []
        )
        
        // Window end actions
        let doneAction = UNNotificationAction(
            identifier: "mark_done",
            title: "已完成",
            options: .foreground
        )
        
        let moreTimeAction = UNNotificationAction(
            identifier: "need_more_time",
            title: "再给我一点时间",
            options: .foreground
        )
        
        let skipAction = UNNotificationAction(
            identifier: "skip_task",
            title: "今天先不做",
            options: [.foreground, .destructive]
        )
        
        let windowEndCategory = UNNotificationCategory(
            identifier: NotificationType.windowEnd.categoryIdentifier,
            actions: [doneAction, moreTimeAction, skipAction],
            intentIdentifiers: []
        )
        
        center.setNotificationCategories([
            morningCategory,
            windowStartCategory,
            windowEndCategory
        ])
    }
    
    // MARK: - Schedule Notifications
    
    /// Schedule morning preview notification
    func scheduleMorningPreview(
        taskCount: Int,
        topTaskTitle: String?,
        at time: DateComponents? = nil
    ) async {
        guard isAuthorized, allowReminders else { return }

        let content = UNMutableNotificationContent()
        content.title = "早上好"
        content.body = "看看今天的安排，选一件想先做的事吧。"
        content.sound = playSounds ? .default : nil
        content.categoryIdentifier = NotificationType.morningPreview.categoryIdentifier
        
        var triggerComponents = time ?? DateComponents()
        if triggerComponents.hour == nil {
            triggerComponents.hour = AppConfig.morningPreviewHour
            triggerComponents.minute = AppConfig.morningPreviewMinute
        }
        
        if let date = Calendar.current.date(from: triggerComponents), !allowed(date) { return }
        let trigger = UNCalendarNotificationTrigger(dateMatching: triggerComponents, repeats: true)
        
        let request = UNNotificationRequest(
            identifier: "morning_preview",
            content: content,
            trigger: trigger
        )
        
        do {
            try await center.add(request)
        } catch {
            print("Failed to schedule morning preview: \(error)")
        }
    }
    
    /// Schedule window start notification (invite style)
    func scheduleWindowStart(for task: RhythmTask) async {
        guard isAuthorized, task.isActiveItem, let windowStart = task.windowStart else { return }
        
        // Schedule notification a few minutes before window starts
        let notificationTime = windowStart.addingTimeInterval(
            -Double(minutesBefore * 60)
        )
        
        guard notificationTime > Date(), allowed(notificationTime) else { return }
        
        let content = UNMutableNotificationContent()
        content.title = task.itemType == .event ? "活动即将开始" : "准备开始「\(task.title)」吗？"
        if task.itemType == .event {
            content.body = "轻点查看日程。"
        } else if let openingAction = task.openingAction {
            content.body = "第一步是\(openingAction)"
        } else {
            content.body = "快到时间了，准备好就开始吧。"
        }
        
        content.sound = playSounds ? .default : nil
        if task.itemType == .task { content.categoryIdentifier = NotificationType.windowStart.categoryIdentifier }
        content.userInfo = ["taskId": task.id.uuidString]
        
        let trigger = UNTimeIntervalNotificationTrigger(
            timeInterval: notificationTime.timeIntervalSinceNow,
            repeats: false
        )
        
        let request = UNNotificationRequest(
            identifier: "window_start_\(task.id.uuidString)",
            content: content,
            trigger: trigger
        )
        
        do {
            try await center.add(request)
        } catch {
            print("Failed to schedule window start: \(error)")
        }
    }
    
    /// Legacy view models still call this entry point. A planned end by itself
    /// is not a completion signal. Only the visible home screen can invite.
    func scheduleWindowEnd(for task: RhythmTask) async {
        guard !isolated else { return }
        center.removePendingNotificationRequests(withIdentifiers: ["window_end_\(task.id.uuidString)"])
    }

    private func cancelLegacyCheckIns() async {
        guard !isolated else { return }
        let category = NotificationType.windowEnd.categoryIdentifier
        let pending = await center.pendingNotificationRequests()
        let identifiers = pending.filter { $0.content.categoryIdentifier == category }.map(\.identifier)
        if !identifiers.isEmpty { center.removePendingNotificationRequests(withIdentifiers: identifiers) }
        let delivered = await center.deliveredNotifications()
        let old = delivered.filter { $0.request.content.categoryIdentifier == category }.map(\.request.identifier)
        if !old.isEmpty { center.removeDeliveredNotifications(withIdentifiers: old) }
    }
    
    /// Schedule snooze reminder
    func scheduleSnoozeReminder(for task: RhythmTask, at time: Date) async {
        guard task.itemType == .task, allowed(time), time > Date() else { return }
        
        let content = UNMutableNotificationContent()
        content.title = "再看看「\(task.title)」吗？"
        content.body = "休息结束了，要继续吗？"
        content.sound = playSounds ? .default : nil
        if task.itemType == .task { content.categoryIdentifier = NotificationType.windowStart.categoryIdentifier }
        content.userInfo = ["taskId": task.id.uuidString]
        
        let trigger = UNTimeIntervalNotificationTrigger(
            timeInterval: time.timeIntervalSinceNow,
            repeats: false
        )
        
        let request = UNNotificationRequest(
            identifier: "snooze_\(task.id.uuidString)_\(Int(time.timeIntervalSince1970))",
            content: content,
            trigger: trigger
        )
        
        do {
            try await center.add(request)
        } catch {
            print("Failed to schedule snooze reminder: \(error)")
        }
    }
    
    // MARK: - Manage Notifications
    
    /// Cancel all notifications for a task
    func cancelNotifications(for taskId: UUID) {
        guard !isolated else { return }
        let identifiers = [
            "window_start_\(taskId.uuidString)",
            "window_end_\(taskId.uuidString)"
        ]
        center.removePendingNotificationRequests(withIdentifiers: identifiers)
        
        // Also remove any snooze reminders
        Task {
            let pending = await center.pendingNotificationRequests()
            let snoozeIds = pending
                .filter { $0.identifier.starts(with: "snooze_\(taskId.uuidString)") }
                .map { $0.identifier }
            center.removePendingNotificationRequests(withIdentifiers: snoozeIds)
        }
    }
    
    /// Cancel all pending notifications
    func cancelAllNotifications() {
        center.removeAllPendingNotificationRequests()
    }
    
    /// Refresh the list of pending notifications
    @MainActor
    func refreshPendingNotifications() async {
        pendingNotifications = await center.pendingNotificationRequests()
    }
    
    /// Reschedule notifications for a task (after snooze/reschedule)
    func rescheduleNotifications(for task: RhythmTask) async {
        guard !isolated else { return }
        cancelNotifications(for: task.id)
        
        if task.isActiveItem && !task.buddyAllDay && !task.buddyInbox {
            await scheduleWindowStart(for: task)
        }
    }
}

// MARK: - Notification Content Helpers

extension NotificationScheduler {
    /// Generate gentle, varied notification copy
    static func gentleWindowStartCopy(for task: RhythmTask) -> (title: String, body: String) {
        let titles = [
            "准备开始「\(task.title)」吗？",
            "Time for \(task.title)",
            "\(task.title) window is here",
            "Your \(task.title) time"
        ]
        
        let bodies: [String]
        if let opening = task.openingAction {
            bodies = [
                "第一步是\(opening)",
                "First step: \(opening)",
                "Begin by: \(opening)"
            ]
        } else {
            bodies = [
                "Your window is opening up",
                "Ready when you are",
                "A good time to start"
            ]
        }
        
        return (
            titles.randomElement() ?? titles[0],
            bodies.randomElement() ?? bodies[0]
        )
    }
}

