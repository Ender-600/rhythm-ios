import Foundation
import SwiftData
import SwiftUI
import UserNotifications

enum BuddyTab: String, CaseIterable {
    case chat, tasks, calendar

    var title: String {
        switch self {
        case .chat: "搭子"
        case .tasks: "任务"
        case .calendar: "日历"
        }
    }

    var symbol: String {
        switch self {
        case .chat: "bubble.left.and.bubble.right.fill"
        case .tasks: "checklist"
        case .calendar: "calendar"
        }
    }
}

enum BuddyRoute: Hashable {
    case welcome, permissions, empty, inbox, search, calendar
    case detail(UUID), edit(UUID), snooze(UUID), proposal(UUID, Date, fromCapture: Bool = false), focus(UUID), rest
    case capture(Bool), chat(UUID, positive: Bool = false), note(UUID?)
    case rewrite(UUID), saved(UUID), memory, insight(UUID?)
    case settings, privacy, reminders, hours, account
}

@MainActor @Observable
final class BuddyStore {
    // A mainContext is owned by its container, including in the isolated test store.
    let container: ModelContainer
    let context: ModelContext
    let speechService = SpeechService()
    let eventLogService = EventLogService()
    let notificationScheduler = NotificationScheduler()
    private let notificationRouter = BuddyNotificationRouter()
    let calendarService = CalendarService()
    let authService: AuthService
    let syncService: SyncService
    let autoPlanService: AutoPlanService
    let memory: PlanningMemory
    let feedback: FeedbackService
    let defaults: UserDefaults
    private let isolated: Bool
    var path: [BuddyRoute] = []
    var tab: BuddyTab = .chat
    var captureDraft = ""
    var composerRequest: UUID?
    var confirmedChatMove: UUID?
    var calendarEventID: UUID?
    var calendarDate = Date.now
    var calendarMode = "stacked"
    var calendarDayMode = "single"
    var calendarMonthMode = "stacked"
    var message: String?
    var undoDeletion: (() -> Void)?
    private var messageTimer: Task<Void, Never>?
    private var setup = false
    var onboarded: Bool { didSet { defaults.set(onboarded, forKey: "buddy.onboarded") } }
    var remember: Bool { didSet { defaults.set(remember, forKey: "buddy.remember") } }
    var bufferMinutes: Int { didSet { defaults.set(bufferMinutes, forKey: "buddy.buffer") } }
    var calendarEnabled: Bool {
        didSet {
            defaults.set(calendarEnabled, forKey: "buddy.calendar")
            calendarService.readingEnabled = calendarEnabled
            if !calendarEnabled { calendarService.refreshCalendarInfo() }
            autoPlanService.requestReplan()
        }
    }
    var exportEnabled: Bool {
        didSet {
            defaults.set(exportEnabled, forKey: CalendarService.addRhythmPlansToAppleCalendarKey)
            autoPlanService.updateExportedEvents = exportEnabled
        }
    }
    var voiceEnabled: Bool { didSet { defaults.set(voiceEnabled, forKey: "buddy.voice") } }
    var notificationsEnabled: Bool { didSet { defaults.set(notificationsEnabled, forKey: "buddy.notify") } }
    var checkIn: Bool { didSet { defaults.set(checkIn, forKey: "buddy.checkin") } }
    var quietDate: Date? { didSet { defaults.set(quietDate, forKey: "buddy.quietDate") } }
    var muteStart: Int { didSet { defaults.set(muteStart, forKey: "buddy.muteStart") } }
    var muteEnd: Int { didSet { defaults.set(muteEnd, forKey: "buddy.muteEnd") } }
    var leadMinutes: Int { didSet { defaults.set(leadMinutes, forKey: "buddy.lead") } }
    var flexible: Bool { didSet { defaults.set(flexible, forKey: "buddy.flexible") } }
    var openMinute: Int { didSet { defaults.set(openMinute, forKey: "buddy.open") } }
    var closeMinute: Int { didSet { defaults.set(closeMinute, forKey: "buddy.close") } }
    var protectLunch: Bool { didSet { defaults.set(protectLunch, forKey: "buddy.lunch") } }
    var morningEnabled: Bool { didSet { defaults.set(morningEnabled, forKey: "buddy.morning") } }
    var morningMinute: Int {
        didSet {
            defaults.set(morningMinute / 60, forKey: "morningPreviewHour")
            defaults.set(morningMinute % 60, forKey: "morningPreviewMinute")
        }
    }
    var sounds: Bool { didSet { defaults.set(sounds, forKey: "notificationSoundsEnabled") } }
    var quietToday: Bool {
        get { quietDate.map(Calendar.current.isDateInToday) ?? false }
        set { quietDate = newValue ? .now : nil; updateNotifications() }
    }
    var lastGreeting: String? { didSet { defaults.set(lastGreeting, forKey: "buddy.lastGreeting") } }

    init(context: ModelContext, defaults: UserDefaults = .standard, isolated: Bool = false) {
        self.container = context.container
        self.context = context
        self.defaults = defaults
        self.memory = PlanningMemory(defaults: defaults)
        self.feedback = FeedbackService(defaults: defaults)
        self.isolated = isolated
        notificationScheduler.isolated = isolated
        let auth = AuthService()
        authService = auth
        syncService = SyncService(authService: auth)
        autoPlanService = AutoPlanService(notificationScheduler: notificationScheduler, eventLogService: eventLogService, calendarService: calendarService)
        func flag(_ key: String, _ fallback: Bool = false) -> Bool { defaults.object(forKey: key) as? Bool ?? fallback }
        func number(_ key: String, _ fallback: Int) -> Int { defaults.object(forKey: key) as? Int ?? fallback }
        onboarded = flag("buddy.onboarded")
        remember = flag("buddy.remember")
        bufferMinutes = number("buddy.buffer", 15)
        calendarEnabled = flag("buddy.calendar", calendarService.accessLevel.canRead)
        exportEnabled = flag(CalendarService.addRhythmPlansToAppleCalendarKey)
        voiceEnabled = flag("buddy.voice", true)
        notificationsEnabled = flag("buddy.notify", true)
        checkIn = flag("buddy.checkin", true)
        quietDate = defaults.object(forKey: "buddy.quietDate") as? Date
        muteStart = number("buddy.muteStart", 22*60)
        muteEnd = number("buddy.muteEnd", 8*60)
        leadMinutes = number("buddy.lead", 10)
        flexible = flag("buddy.flexible", true)
        openMinute = number("buddy.open", 9*60)
        closeMinute = number("buddy.close", 21*60)
        protectLunch = flag("buddy.lunch", true)
        sounds = flag("notificationSoundsEnabled", true)
        morningEnabled = flag("buddy.morning", true)
        morningMinute = number("morningPreviewHour", AppConfig.morningPreviewHour) * 60 + number("morningPreviewMinute", AppConfig.morningPreviewMinute)
        lastGreeting = defaults.string(forKey: "buddy.lastGreeting")
        calendarService.readingEnabled = calendarEnabled
        autoPlanService.updateExportedEvents = exportEnabled
        autoPlanService.preferredGaps = { [weak self] tasks, now in
            guard let self else { return [] }
            return ContextBuilder.recoveryGaps(tasks: tasks, memory: self.memory, now: now)
        }
        autoPlanService.historyEstimate = { [weak self] task in
            self?.feedback.estimate(seriesID: task.seriesID)
        }
        autoPlanService.didApply = { [weak self] task, result, old, _, restored in
            guard let self else { return }
            if restored {
                self.feedback.undo(taskID: task.id)
            } else if let plan = self.autoPlanService.lastAppliedProposal {
                self.memory.recordUse(result.preferenceIDs, at: .now)
                self.feedback.propose(id: plan.decisionID, taskID: task.id, previousStart: old,
                    proposedStart: result.windowStart, minutes: task.buddyDurationMinutes,
                    preferenceIDs: result.preferenceIDs, source: self.estimateSource(for: task), automatic: true)
                self.feedback.respond(id: plan.decisionID, taskID: task.id, accepted: true, appliedStart: task.windowStart)
            }
        }
        configurePlanner()
        if !isolated {
            notificationRouter.store = self
            UNUserNotificationCenter.current().delegate = notificationRouter
        }
    }

    func estimateSource(for task: RhythmTask) -> FeedbackService.EstimateSource {
        if task.durationIsExplicit { return .explicit }
        return feedback.estimate(seriesID: task.seriesID) == nil ? .fallback : .history
    }

    func prepare() {
        guard !setup else { return }
        setup = true
        eventLogService.configure(with: context)
        eventLogService.logAppOpened()
        if !isolated { syncService.configure(with: context) }
        autoPlanService.configure(with: context)
        refreshPermissions()
    }

    func refreshPermissions() {
        calendarService.refreshAuthorizationStatus()
        autoPlanService.retryCalendarUpdates()
        Task {
            await speechService.checkPermissions()
            await notificationScheduler.checkAuthorization()
            updateNotifications()
        }
    }

    func configurePlanner() {
        autoPlanService.enabled = flexible
        var config = AutoPlanConfig()
        config.dayStartHour = openMinute / 60
        config.startMinute = openMinute % 60
        config.dayEndHour = closeMinute / 60
        config.endMinute = closeMinute % 60
        config.protectLunch = protectLunch
        autoPlanService.config = config
        if setup { autoPlanService.requestReplan() }
    }

    func updateNotifications() {
        guard !isolated else { return }
        notificationsRefresh?.cancel()
        let scheduler = notificationScheduler
        scheduler.allowReminders = notificationsEnabled
        scheduler.minutesBefore = leadMinutes
        scheduler.muteStart = muteStart
        scheduler.muteEnd = muteEnd
        scheduler.playSounds = sounds
        guard scheduler.isAuthorized, notificationsEnabled else {
            if !notificationsEnabled { scheduler.cancelAllNotifications() }
            return
        }
        let now = Date.now
        let all = (try? context.fetch(FetchDescriptor<RhythmTask>(sortBy: [SortDescriptor(\.windowStart)]))) ?? []
        let upcoming = all.filter { $0.isActiveItem && ($0.windowEnd ?? $0.windowStart ?? .distantPast) > now }
        notificationsRefresh = Task {
            await scheduler.cancelMorningPreview()
            if morningEnabled {
                let components = DateComponents(hour: morningMinute / 60, minute: morningMinute % 60)
                await scheduler.scheduleMorningPreview(taskCount: upcoming.count, topTaskTitle: nil, at: components)
            }
            for task in upcoming {
                guard !Task.isCancelled else { return }
                if task.modelContext != nil { await scheduler.rescheduleNotifications(for: task) }
            }
        }
    }
    private var notificationsRefresh: Task<Void, Never>?

    func home() {
        tab = .chat
        path.removeAll()
    }
    func push(_ route: BuddyRoute) {
        if route == .capture(false), onboarded {
            home()
            composerRequest = UUID()
        } else {
            path.append(route)
        }
    }
    func back() { if !path.isEmpty { path.removeLast() } }
    func showCalendar(_ date: Date, mode: String = "single") {
        calendarEventID = nil
        calendarDate = date
        calendarMode = mode
        if ["single","multi","agenda"].contains(mode) { calendarDayMode = mode }
        if ["compact","stacked","details","monthList"].contains(mode) { calendarMonthMode = mode }
        path = [.calendar]
    }

    func showEvent(_ item: RhythmTask) {
        guard item.itemType == .event else { return }
        showCalendar(item.windowStart ?? .now)
        calendarEventID = item.id
    }

    /// Participation is a local fact. Changing it never edits the Apple copy.
    @discardableResult
    func setEventOutcome(_ outcome: EventOutcome, for item: RhythmTask, now: Date = .now) -> Bool {
        guard task(item.id) === item, item.recordEventOutcome(outcome, now: now) else {
            toast("活动状态已变化，或还没有开始。")
            return false
        }
        do { try context.save() } catch {
            context.rollback()
            toast("活动状态未能保存，请重试。")
            return false
        }
        if outcome != .scheduled {
            notificationScheduler.cancelNotifications(for: item.id)
        } else {
            Task { [weak self] in
                guard let self, item.modelContext != nil else { return }
                await notificationScheduler.rescheduleNotifications(for: item)
            }
        }
        autoPlanService.requestReplan()
        return true
    }

    func task(_ id: UUID) -> RhythmTask? {
        var descriptor = FetchDescriptor<RhythmTask>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return try? context.fetch(descriptor).first
    }

    func toast(_ text: String) {
        messageTimer?.cancel()
        message = text
        undoDeletion = nil
        messageTimer = Task { [weak self] in
            try? await Task.sleep(for: .seconds(5))
            if !Task.isCancelled { self?.clearMessage() }
        }
    }

    func clearMessage() {
        messageTimer?.cancel()
        undoDeletion = nil
        message = nil
    }

    @discardableResult func save(_ tasks: [RhythmTask], created: Bool = false) -> Bool {
        guard tasks.allSatisfy({ $0.itemType == .task || ($0.isValidEventSlot && !$0.buddyInbox) }) else {
            context.rollback()
            toast("请为活动设置有效的开始和结束时间。")
            return false
        }
        let inserted = Set(context.insertedModelsArray.compactMap { ($0 as? RhythmTask)?.id })
        for task in tasks {
            if created && task.modelContext == nil { context.insert(task) }
            task.markDirty()
        }
        do { try context.save() }
        catch {
            context.rollback()
            toast("没有保存成功，请重试。")
            return false
        }
        for task in tasks {
            if task.itemType == .task && (created || inserted.contains(task.id)) { eventLogService.logTaskCreated(task) }
            if task.itemType == .task && task.status == .done {
                if task.skippedAt != nil { feedback.skip(task) }
                else { feedback.complete(task) }
            }
            if !isolated, exportEnabled, task.windowStart != nil, task.isActiveItem,
               task.appleCalendarEventIdentifier == nil || calendarService.accessLevel.canRead {
                do {
                    try calendarService.upsertCalendarEvent(for: task)
                    try context.save()
                } catch { toast("已保存在 Rhythm，系统日历未能同步。") }
            }
            let id = task.id
            Task { [weak self] in
                guard let self, let current = self.task(id) else { return }
                await notificationScheduler.rescheduleNotifications(for: current)
            }
        }
        autoPlanService.requestReplan()
        return true
    }

    func remove(_ task: RhythmTask) {
        let id = task.id
        let date = task.windowStart ?? Date()
        let exported = task.appleCalendarEventIdentifier != nil
        // SwiftData's undo stack cannot reliably snapshot cascading schedule changes.
        // Keep the data for this one task only while the undo affordance is visible.
        let snapshotType = task.itemType
        let snapshot = BuddyTaskSnapshot(task)
        context.delete(task)
        do {
            try context.save()
        } catch {
            context.rollback()
            toast("删除失败，请重试。")
            return
        }
        notificationScheduler.cancelNotifications(for: id)
        if snapshotType == .task { eventLogService.log(.taskDeleted, taskId: id) }
        showCalendar(date)
        toast(exported ? "已从 Rhythm 移除，系统日历保留原记录" : "已移除日程")
        undoDeletion = { [weak self] in
            guard let self, self.task(id) == nil else { return }
            let restored = snapshot.restore(in: self.context)
            do {
                try self.context.save()
                Task { await self.notificationScheduler.rescheduleNotifications(for: restored) }
                self.toast("已恢复日程")
            } catch {
                self.context.rollback()
                self.toast("无法恢复日程")
            }
        }
    }

    @discardableResult func addNote(_ text: String, task: RhythmTask?) -> UUID? {
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return nil }
        let note = BuddyNote(clean, task: task)
        context.insert(note)
        guard saveNotes() else { return nil }
        if let task { lastGreeting = task.id.uuidString }
        return note.id
    }

    @discardableResult func saveNotes() -> Bool {
        do { try context.save(); return true }
        catch { context.rollback(); toast("随记未能保存，请重试。"); return false }
    }

    func clearNotes() {
        do {
            try context.delete(model: BuddyNote.self)
            try context.save()
            let resetTime = Date()
            memory.clear(at: resetTime)
            feedback.clear(at: resetTime)
            proactiveCoordinator.reset(at: resetTime)
            lastGreeting = nil
            remember = false
            bufferMinutes = 15
            home()
            toast("随记和排程偏好已清空")
        } catch { context.rollback(); toast("清空失败，请重试。") }
    }
}

