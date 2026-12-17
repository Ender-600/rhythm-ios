//
//  RhythmTask.swift
//  Rhythm
//
//  Core task entity - the heart of the app
//  Named RhythmTask to avoid conflict with Swift's Task type
//

import Foundation
import SwiftData

/// Who owns a task's current time window.
enum ScheduleSource: String, Codable {
    case none   // No window assigned
    case manual // Set by the user (pinned; the auto-planner never moves it)
    case auto   // Set by the auto-planner (may be moved or cleared on replan)
}

@Model
final class RhythmTask {
    // MARK: - Core Identity
    
    var id: UUID
    var title: String
    var utteranceText: String? // Original speech, preserved
    var createdAt: Date
    
    // Optional for lightweight migration. Older rows are interpreted without
    // reclassifying a title or changing any previous scheduling permissions.
    var itemTypeRaw: String?
    var movePolicyRaw: String?
    var eventOutcomeRaw: String?
    var eventOutcomeAt: Date?

    var itemType: ItemType {
        get {
            if let itemTypeRaw { return ItemType(rawValue: itemTypeRaw) ?? .event }
            return buddyCalendarEntry ? .event : .task
        }
        set {
            itemTypeRaw = newValue.rawValue
            buddyCalendarEntry = newValue == .event
            if newValue == .event {
                buddyInbox = false
                seriesID = nil
                if movePolicyRaw == MovePolicy.automatic.rawValue { movePolicy = .fixed }
            } else {
                eventOutcomeRaw = nil
                eventOutcomeAt = nil
            }
        }
    }

    var movePolicy: MovePolicy {
        get {
            if let movePolicyRaw {
                return (MovePolicy(rawValue: movePolicyRaw) ?? .fixed).allowed(for: itemType)
            }
            if itemType == .event || scheduleSource == .manual || buddyAllDay { return .fixed }
            if buddyConfirmed || buddyInbox || itemTypeRaw != nil { return .proposeOnly }
            // The old scheduler owned unconfirmed .auto and unslotted non-inbox tasks.
            return .automatic
        }
        set {
            let policy = newValue.allowed(for: itemType)
            movePolicyRaw = policy.rawValue
            // Compatibility for old views. These fields never override an explicit policy.
            buddyConfirmed = policy != .automatic
            scheduleSource = windowStart == nil ? .none : (policy == .fixed ? .manual : .auto)
        }
    }

    var eventOutcome: EventOutcome {
        get { eventOutcomeRaw.flatMap(EventOutcome.init(rawValue:)) ?? .scheduled }
        set { eventOutcomeRaw = newValue.rawValue }
    }

    var isValidEventSlot: Bool {
        guard let windowStart, let windowEnd else { return false }
        return windowStart < windowEnd
    }

    var isActiveItem: Bool {
        itemType == .task ? status != .done : eventOutcome == .scheduled
    }

    var canAutoPlan: Bool {
        itemType == .task && movePolicy == .automatic && status == .notStarted && !buddyInbox && !buddyAllDay
    }

    /// An elapsed time slot alone is never evidence of participation.
    var confirmedActivityEnd: Date? {
        if itemType == .event { return eventOutcome == .attended ? eventOutcomeAt : nil }
        return status == .done && skippedAt == nil ? completedAt : nil
    }

    @discardableResult
    func recordEventOutcome(_ outcome: EventOutcome, now: Date = .now) -> Bool {
        guard itemType == .event, isValidEventSlot, let start = windowStart,
              outcome != eventOutcome, eventOutcome == .scheduled || outcome == .scheduled,
              outcome != .attended || start <= now else { return false }
        eventOutcome = outcome
        eventOutcomeAt = outcome == .scheduled ? nil : now
        markDirty()
        return true
    }

    // MARK: - Time Window (flexible, not rigid deadlines)
    
    var windowStart: Date?
    var windowEnd: Date?
    var deadline: Date?
    // Existing tasks keep their estimates and the original best-effort deadline.
    var deadlineIsHard: Bool = false
    var durationIsExplicit: Bool = true
    var isInterview: Bool = false
    var seriesID: UUID?
    private var allowedWindowData: Data?
    var allowedWindows: [DateInterval] {
        get {
            guard let allowedWindowData else { return [] }
            // Never broaden a corrupt constraint to "any time".
            return (try? JSONDecoder().decode([DateInterval].self, from: allowedWindowData))
                ?? [DateInterval(start: .distantPast, duration: 0)]
        }
        set {
            if newValue.isEmpty { allowedWindowData = nil }
            else if let data = try? JSONEncoder().encode(newValue) { allowedWindowData = data }
        }
    }
    var bufferMinutes: Int // Extra time before/after
    var scheduleSourceRaw: String = ScheduleSource.none.rawValue // ScheduleSource raw value; inline default enables lightweight migration
    
    // MARK: - Status & Priority
    
    var statusRaw: String // TaskStatus raw value
    var priorityRaw: String // TaskPriority raw value
    var prioritizationRank: Double? // User-defined order; lower means higher priority
    
    // MARK: - Lifecycle Timestamps
    
    var openedAt: Date? // When user first started
    var pausedAt: Date? // Last pause time
    var completedAt: Date?
    var skippedAt: Date?
    
    // MARK: - Duration Tracking
    
    var estimatedMinutes: Int?
    var actualMinutes: Int? // User-adjusted after completion
    var totalActiveSeconds: Double // Accumulated active time
    
    // MARK: - Snooze Tracking (no shame!)
    
    var snoozeCount: Int
    var lastSnoozedAt: Date?
    
    // MARK: - Plan Sketch
    
    var openingAction: String? // Suggested first step
    var notes: String?
    
    // MARK: - Sync Fields
    
    var serverId: String?
    var dirtyFlag: Bool
    var lastSyncedAt: Date?

    // MARK: - Apple Calendar

    var appleCalendarEventIdentifier: String?
    var appleCalendarSyncedAt: Date?
    /// Local digest of the last EventKit export. Older tasks have only the sync date.
    var appleCalendarFingerprint: Data?

    // Stored defaults keep pre-Buddy tasks readable during lightweight migration.
    var buddyCategory: String = "工作"
    var buddyLocation: String?
    var buddyAllDay: Bool = false
    var buddyCalendarEntry: Bool = false
    var buddyInbox: Bool = false
    /// A user-approved flexible time may be changed by another preview, never silently.
    var buddyConfirmed: Bool = false
    
    // MARK: - Relationships
    
    var utterance: Utterance?
    
    @Relationship(deleteRule: .nullify)
    var tags: [Tag]?
    
    @Relationship(deleteRule: .cascade)
    var scheduleChanges: [TaskScheduleChange]?
    
    // MARK: - Computed Properties
    
    var status: TaskStatus {
        get { TaskStatus(rawValue: statusRaw) ?? .notStarted }
        set { statusRaw = newValue.rawValue }
    }
    
    var priority: TaskPriority {
        get { TaskPriority(rawValue: priorityRaw) ?? .normal }
        set { priorityRaw = newValue.rawValue }
    }

    var scheduleSource: ScheduleSource {
        get {
            let raw = ScheduleSource(rawValue: scheduleSourceRaw) ?? .none
            // Windows that predate this field were all user/voice-set: treat as pinned.
            if raw == .none && windowStart != nil { return .manual }
            return raw
        }
        set { scheduleSourceRaw = newValue.rawValue }
    }
    
    // MARK: - Initialization
    
    init(
        title: String,
        utteranceText: String? = nil,
        windowStart: Date? = nil,
        windowEnd: Date? = nil,
        priority: TaskPriority = .normal,
        openingAction: String? = nil,
        itemType: ItemType? = nil,
        movePolicy: MovePolicy? = nil
    ) {
        self.id = UUID()
        self.title = title
        self.utteranceText = utteranceText
        self.createdAt = Date()
        self.windowStart = windowStart
        self.windowEnd = windowEnd
        self.bufferMinutes = 15 // Default 15-minute buffer
        self.scheduleSourceRaw = (windowStart != nil ? ScheduleSource.manual : ScheduleSource.none).rawValue
        self.statusRaw = TaskStatus.notStarted.rawValue
        self.priorityRaw = priority.rawValue
        self.prioritizationRank = nil
        self.snoozeCount = 0
        self.totalActiveSeconds = 0
        self.openingAction = openingAction
        self.serverId = nil
        self.dirtyFlag = true
        self.lastSyncedAt = nil
        self.appleCalendarEventIdentifier = nil
        self.appleCalendarSyncedAt = nil
        self.tags = []
        self.scheduleChanges = []
        if let itemType { self.itemType = itemType }
        if let movePolicy { self.movePolicy = movePolicy }
    }
}

// MARK: - Lifecycle Actions

extension RhythmTask {
    /// Start working on the task
    func start() {
        guard itemType == .task, status != .inProgress else { return }
        
        if openedAt == nil {
            openedAt = Date()
        }
        pausedAt = nil
        status = .inProgress
        markDirty()
    }
    
    /// Pause the task
    func pause() {
        guard itemType == .task, status == .inProgress else { return }
        
        // Accumulate active time
        if let opened = openedAt, pausedAt == nil {
            let elapsed = Date().timeIntervalSince(opened)
            totalActiveSeconds += elapsed
        }
        
        pausedAt = Date()
        markDirty()
    }
    
    /// Resume from pause
    func resume() {
        guard itemType == .task, status == .inProgress, pausedAt != nil else { return }
        pausedAt = nil
        openedAt = Date() // Reset for new active period
        markDirty()
    }
    
    /// Mark as complete
    func complete(actualMinutes: Int? = nil) {
        guard itemType == .task else { return }
        // Finalize active time
        if status == .inProgress, pausedAt == nil, let opened = openedAt {
            totalActiveSeconds += Date().timeIntervalSince(opened)
        }
        
        status = .done
        completedAt = Date()
        self.actualMinutes = actualMinutes ?? Int(totalActiveSeconds / 60)
        markDirty()
    }
    
    /// Skip the task (no shame)
    func skip() {
        guard itemType == .task else { return }
        status = .done
        skippedAt = Date()
        markDirty()
    }
    
    /// Snooze to a new time
    func snooze(
        to newStart: Date?,
        newEnd: Date? = nil,
        option: SnoozeOption? = nil,
        reason: String? = nil
    ) {
        guard itemType == .task else { return }
        // Record the change
        let change = TaskScheduleChange(
            changeType: .snoozed,
            previousWindowStart: windowStart,
            previousWindowEnd: windowEnd,
            newWindowStart: newStart,
            newWindowEnd: newEnd,
            reason: reason,
            snoozeOption: option,
            wasUserInitiated: true
        )
        scheduleChanges?.append(change)
        
        // Update window
        let previousDuration = windowDuration
        windowStart = newStart
        if let end = newEnd {
            windowEnd = end
        } else if let start = newStart, let duration = previousDuration {
            windowEnd = start.addingTimeInterval(duration)
        } else {
            windowEnd = nil
        }
        
        snoozeCount += 1
        lastSnoozedAt = Date()
        movePolicy = .fixed
        markDirty()
    }
    
    /// Snooze by a predefined option
    func snooze(for option: SnoozeOption) {
        let newStart = option.calculateNewTime()
        snooze(to: newStart, option: option)
    }
    
    /// Snooze until a specific time
    func snoozeUntil(_ date: Date) {
        snooze(to: date, option: .custom(Int(date.timeIntervalSinceNow / 60)))
    }
}

// MARK: - Time Window Helpers

extension RhythmTask {
    /// Duration of the time window
    var windowDuration: TimeInterval? {
        guard let start = windowStart, let end = windowEnd else { return nil }
        return end.timeIntervalSince(start)
    }
    
    /// Whether the task is currently within its window
    var isInWindow: Bool {
        guard let start = windowStart, let end = windowEnd else { return false }
        let now = Date()
        return now >= start && now <= end
    }
    
    /// Whether the window has passed
    var isOverdue: Bool {
        guard let end = windowEnd else { return false }
        return itemType == .task && Date() > end && status != .done
    }
    
    /// Time until window starts
    var timeUntilWindow: TimeInterval? {
        guard let start = windowStart else { return nil }
        let interval = start.timeIntervalSinceNow
        return interval > 0 ? interval : nil
    }
    
    /// Friendly window description
    var windowDescription: String? {
        guard let start = windowStart else { return nil }
        
        let formatter = DateFormatter()
        let calendar = Calendar.current
        
        if calendar.isDateInToday(start) {
            formatter.dateFormat = "h:mm a"
            let startStr = formatter.string(from: start)
            if let end = windowEnd {
                let endStr = formatter.string(from: end)
                return "Today, \(startStr) - \(endStr)"
            }
            return "Today, \(startStr)"
        } else if calendar.isDateInTomorrow(start) {
            formatter.dateFormat = "h:mm a"
            let startStr = formatter.string(from: start)
            return "Tomorrow, \(startStr)"
        } else {
            formatter.dateFormat = "EEE, MMM d 'at' h:mm a"
            return formatter.string(from: start)
        }
    }
}

// MARK: - Sync Helpers

extension RhythmTask {
    func markDirty() {
        self.dirtyFlag = true
    }
    
    func markSynced(serverId: String) {
        self.serverId = serverId
        self.dirtyFlag = false
        self.lastSyncedAt = Date()
    }
}
