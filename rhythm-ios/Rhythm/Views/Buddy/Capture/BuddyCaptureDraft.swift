import Foundation
import SwiftData

/// Value copies keep editing and selecting targets side-effect free until the final confirmation.
struct BuddyCaptureDraft: Identifiable {
    let id = UUID()
    let newTaskID = UUID()
    var title: String
    var start: Date?
    var minutes: Int
    var itemType: ItemType = .task
    var movePolicy: MovePolicy = .proposeOnly
    var needsConfirmation = false
    var priority: TaskPriority = .normal
    var flexible = false
    var note: String?
    var deadline: Date?
    var deadlineIsHard = false
    var durationIsExplicit = false
    var allowedWindows: [DateInterval] = []
    var isInterview = false
    var planningMessage: String?
    var preferenceIDs: [UUID] = []
    var seriesID: UUID?
    var estimatedFromHistory = false
    var originalMinutes: Int?
    var userSelectedSlot = false
    var minimumStart: Date?
    var enabled = true
    var intent: UpdateTaskIntent?
    var targetID: UUID?
    var previousStart: Date?
    var previousEnd: Date?
    var previousStatus: TaskStatus?
    private var previousConstraints: Constraints?

    private struct Constraints: Equatable {
        let windows: [DateInterval]
        let deadline: Date?
        let hard: Bool
        let explicit: Bool
        let minutes: Int?
        let confirmed: Bool
        let source: ScheduleSource
        let type: ItemType
        let policy: MovePolicy

        init(_ task: RhythmTask) {
            windows = task.allowedWindows
            deadline = task.deadline
            hard = task.deadlineIsHard
            explicit = task.durationIsExplicit
            minutes = task.estimatedMinutes
            confirmed = task.buddyConfirmed
            source = task.scheduleSource
            type = task.itemType
            policy = task.movePolicy
        }
    }

    var action: TaskAction? { intent?.action }
    var isMove: Bool { action == .reschedule || action == .snooze }
    var opensFocus: Bool { action == .start || action == .resume }
    var opensEvent: Bool { itemType == .event && action == .delete }
    var end: Date? { start?.addingTimeInterval(Double(minutes) * 60) }

    var verb: String {
        switch action {
        case .start: "开始"
        case .pause: "暂停"
        case .resume: "继续"
        case .complete: "完成"
        case .skip: "跳过"
        case .delete: opensEvent ? "查看活动" : "删除"
        case .snooze: "推迟"
        case .reschedule: "改期"
        case nil: "添加"
        }
    }

    var symbol: String {
        switch action {
        case .start, .resume: "play"
        case .pause: "pause"
        case .complete: "checkmark"
        case .skip: "forward.end"
        case .delete: "trash"
        case .snooze, .reschedule: "clock.arrow.circlepath"
        case nil: itemType == .event ? "calendar" : "checklist"
        }
    }

    init(create: CreateTaskIntent) {
        title = create.title.trimmingCharacters(in: .whitespacesAndNewlines)
        itemType = create.itemType
        movePolicy = create.movePolicy == .automatic ? .proposeOnly : create.movePolicy
        needsConfirmation = create.needsConfirmation
        isInterview = create.isInterview
        start = create.scheduleWindow?.start
        allowedWindows = create.scheduleWindow?.allowedWindows ?? []
        durationIsExplicit = create.explicitDuration ?? (create.durationMinutes != nil || create.scheduleWindow?.end != nil)
        if let estimate = create.durationMinutes { minutes = estimate }
        else if allowedWindows.isEmpty, let start, let end = create.scheduleWindow?.end, end > start {
            minutes = max(1, Int((end.timeIntervalSince(start) / 60).rounded()))
        } else {
            minutes = AppConfig.autoPlanDefaultEstimatedMinutes
        }
        priority = create.priority
        flexible = create.scheduleWindow?.isFlexible == true
        note = create.note
        deadline = itemType == .task ? create.deadline : nil
        deadlineIsHard = itemType == .task && create.deadlineIsHard
    }

    init(update: UpdateTaskIntent) {
        intent = update
        itemType = update.targetQuery.itemType ?? .task
        title = update.targetQuery.rawDescription
        minutes = AppConfig.autoPlanDefaultEstimatedMinutes
    }

    mutating func selectType(_ type: ItemType) {
        guard action == nil else { return }
        needsConfirmation = false
        guard type != itemType else { return }
        itemType = type
        if type == .event {
            seriesID = nil
            if estimatedFromHistory { minutes = originalMinutes ?? AppConfig.autoPlanDefaultEstimatedMinutes }
            estimatedFromHistory = false
            deadline = nil
            deadlineIsHard = false
            isInterview = ItemRecognition.isInterview(title)
            movePolicy = .fixed
        } else {
            isInterview = false
            movePolicy = start != nil && !flexible ? .fixed : .proposeOnly
        }
    }

    func canTarget(_ task: RhythmTask) -> Bool {
        guard let intent, task.isActiveItem else { return false }
        if let requested = intent.targetQuery.itemType, requested != task.itemType { return false }
        if let when = intent.targetQuery.timeReference, !Self.matches(when, start: task.windowStart) { return false }
        if task.itemType == .event {
            // A vague “push it back” must not move appointments. Cancellation opens
            // the dedicated event detail and never uses the task deletion flow.
            guard intent.targetQuery.itemType == .event || matchesTitle(task) else { return false }
            if intent.action == .delete { return true }
            return isMove && !task.buddyAllDay && task.isValidEventSlot
        }
        if let status = intent.targetQuery.statusFilter, task.status != status { return false }
        if let priority = intent.targetQuery.priorityFilter, task.priority != priority { return false }
        switch intent.action {
        case .pause: return task.status == .inProgress && task.pausedAt == nil
        case .resume: return task.status == .inProgress && task.pausedAt != nil
        case .start: return task.status == .notStarted
        case .snooze, .reschedule:
            if intent.action == .snooze && task.windowStart == nil { return false }
            return task.movePolicy != .fixed && task.status != .inProgress && !task.buddyAllDay
        default: return true
        }
    }

    private static func matches(_ reference: String, start: Date?) -> Bool {
        let text = reference.lowercased()
        func has(_ words: String...) -> Bool { words.contains { text.contains($0) } }
        let hours: Range<Int>?
        if has("morning", "早上", "上午", "今早", "明早") { hours = 6..<12 }
        else if has("afternoon", "下午") { hours = 12..<17 }
        else if has("evening", "tonight", "傍晚", "晚上", "今晚", "明晚") { hours = 17..<24 }
        else { hours = nil }
        let cal = Calendar.current
        let tomorrow = has("tomorrow", "明天", "明早", "明晚")
        guard hours != nil || tomorrow || has("today", "今天") else { return true }
        guard let start, tomorrow ? cal.isDateInTomorrow(start) : cal.isDateInToday(start) else { return false }
        return hours?.contains(cal.component(.hour, from: start)) ?? true
    }

    private func matchesTitle(_ task: RhythmTask) -> Bool {
        guard let query = intent?.targetQuery else { return false }
        return (query.titleKeywords ?? []).contains { !$0.isEmpty && task.title.localizedCaseInsensitiveContains($0) } ||
            query.rawDescription.caseInsensitiveCompare(task.title) == .orderedSame
    }

    func candidates(in tasks: [RhythmTask]) -> [RhythmTask] {
        let allowed = tasks.filter { canTarget($0) }
        let exact = allowed.filter { matchesTitle($0) }
        return exact.isEmpty ? allowed : exact
    }

    func stillTargets(_ task: RhythmTask) -> Bool {
        canTarget(task) && targetID == task.id && title == task.title &&
        previousStatus == task.status && previousStart == task.windowStart && previousEnd == task.windowEnd &&
        previousConstraints == Constraints(task)
    }

    mutating func target(_ task: RhythmTask, now: Date = Date()) {
        guard let intent, canTarget(task) else { return }
        targetID = task.id
        itemType = task.itemType
        movePolicy = task.movePolicy
        isInterview = task.isInterview
        previousStart = task.windowStart
        previousEnd = task.windowEnd
        previousStatus = task.status
        previousConstraints = Constraints(task)
        title = task.title
        minutes = task.buddyDurationMinutes
        start = task.windowStart
        guard isMove else { return }
        let params = intent.parameters
        allowedWindows = params?.newSchedule == nil ? task.allowedWindows : params?.newSchedule?.allowedWindows ?? []
        userSelectedSlot = false
        deadline = itemType == .task ? (params?.deadline ?? task.deadline) : nil
        deadlineIsHard = itemType == .task && (params?.deadline != nil ? params?.deadlineIsHard == true : task.deadlineIsHard)
        durationIsExplicit = task.durationIsExplicit
        let delay = params?.snoozeDuration ?? 900
        let anchor = task.windowStart.flatMap { $0 >= now ? $0 : nil } ?? BuddyAvailability.roundedUp(now)
        start = params?.newSchedule?.start ?? params?.snoozeUntil ?? anchor.addingTimeInterval(delay)
        if itemType == .event, params?.newSchedule?.start == nil, params?.snoozeUntil == nil, params?.snoozeDuration == nil {
            start = nil
        }
        minimumStart = params?.newSchedule == nil ? start : nil
        if let duration = params?.durationMinutes {
            minutes = duration
            durationIsExplicit = true
        } else if let end = params?.newSchedule?.end, let start, end > start {
            durationIsExplicit = true
            minutes = max(1, Int((end.timeIntervalSince(start) / 60).rounded()))
        }
    }

    static func prepare(_ result: VoiceIntentResult, tasks: [RhythmTask]) -> [Self] {
        var drafts = result.createIntents.map { Self(create: $0) }
        for intent in result.updateIntents {
            var draft = Self(update: intent)
            let choices = draft.candidates(in: tasks)
            let query = intent.targetQuery
            let matches = choices.filter { draft.matchesTitle($0) }
            if query.isMultiple, !matches.isEmpty {
                for item in matches {
                    var child = Self(update: intent)
                    child.target(item)
                    drafts.append(child)
                }
            } else {
                if matches.count == 1, let task = matches.first { draft.target(task) }
                drafts.append(draft)
            }
        }
        return drafts
    }

    func makeTask(transcript: String, seconds: TimeInterval?) -> RhythmTask {
        let task = RhythmTask(title: title, utteranceText: transcript, windowStart: start, windowEnd: end, priority: priority)
        task.id = newTaskID
        task.seriesID = itemType == .task ? seriesID : nil
        task.estimatedMinutes = start == nil && estimatedFromHistory ? originalMinutes : minutes
        task.deadline = itemType == .task ? deadline : nil
        task.allowedWindows = allowedWindows
        task.deadlineIsHard = itemType == .task && deadlineIsHard
        task.durationIsExplicit = durationIsExplicit
        task.isInterview = itemType == .event && isInterview
        task.notes = note
        task.buddyInbox = itemType == .task && start == nil
        task.itemType = itemType
        task.movePolicy = task.buddyInbox ? .proposeOnly : movePolicy
        let record = Utterance(rawText: transcript, durationSeconds: seconds)
        record.markParsed()
        task.utterance = record
        return task
    }

    func apply(to task: RhythmTask) {
        guard let action, stillTargets(task), !opensEvent else { return }
        switch action {
        case .complete: task.complete()
        case .pause: task.pause()
        case .skip: task.skip()
        case .snooze, .reschedule:
            guard !needsNewSlot, let start, let end else { return }
            if action == .snooze && itemType == .task {
                task.snooze(to: start, newEnd: end, reason: intent?.parameters?.reason)
            } else {
                let change = TaskScheduleChange(changeType: .rescheduled, previousWindowStart: task.windowStart,
                    previousWindowEnd: task.windowEnd, newWindowStart: start, newWindowEnd: end,
                    reason: intent?.parameters?.reason)
                task.scheduleChanges?.append(change)
                task.windowStart = start
                task.windowEnd = end
            }
            task.allowedWindows = allowedWindows
            task.deadline = deadline
            task.deadlineIsHard = deadlineIsHard
            task.durationIsExplicit = durationIsExplicit
            task.estimatedMinutes = minutes
            task.buddyInbox = false
            task.movePolicy = movePolicy
        case .delete, .start, .resume: return // Removal and focus use the same flows as the task screen.
        }
        task.markDirty()
    }

    @MainActor func recordUpdate(to task: RhythmTask, in log: EventLogService) {
        guard task.itemType == .task else { return }
        switch action {
        case .complete: log.logTaskCompleted(task)
        case .pause: log.logTaskPaused(task)
        case .skip: log.logTaskSkipped(task)
        case .snooze:
            let delay = start?.timeIntervalSince(previousStart ?? .now) ?? 0
            log.logTaskSnoozed(task, option: .custom(Int(delay / 60)), newTime: start)
        case .reschedule: log.logTaskRescheduled(task)
        case .delete, .start, .resume, nil: break
        }
    }

    struct Conflict {
        let index: Int
        let other: BuddyBusyTime
        let alternative: Date?
    }

    /// Recheck at confirmation, including overlap between items from this same utterance.
    @MainActor static func conflict(_ drafts: [Self], tasks: [RhythmTask], store: BuddyStore) -> Conflict? {
        var reserved: [BuddyBusyTime] = []
        for (i, draft) in drafts.enumerated() where draft.enabled && (draft.action == nil || draft.isMove) {
            guard let start = draft.start, let end = draft.end else { continue }
            let schedule = BuddyAvailability(store: store, tasks: tasks, from: start, excluding: draft.targetID, extra: reserved)
            if let block = schedule.conflict(start: start, end: end) {
                let next = store.flexible ? schedule.available(from: start, minutes: draft.minutes,
                    allowedWindows: draft.allowedWindows, deadline: draft.deadline, deadlineIsHard: draft.deadlineIsHard) : nil
                return Conflict(index: i, other: block, alternative: next)
            }
            reserved.append(BuddyBusyTime(title: draft.title, start: start, end: end))
        }
        return nil
    }
}

