import SwiftData

/// Keep an independent copy for the lifetime of the deletion receipt.
/// SwiftData deletes the task's history with it, but keeps tags and utterances.
@MainActor
struct BuddyTaskSnapshot {
    private let copy: RhythmTask
    private let history: [TaskScheduleChange]?
    private let tags: [Tag]?
    private let utterance: Utterance?

    init(_ task: RhythmTask) {
        let copy = RhythmTask(
            title: task.title,
            utteranceText: task.utteranceText,
            windowStart: task.windowStart,
            windowEnd: task.windowEnd,
            openingAction: task.openingAction
        )
        copy.id = task.id
        copy.createdAt = task.createdAt
        copy.deadline = task.deadline
        copy.deadlineIsHard = task.deadlineIsHard
        copy.durationIsExplicit = task.durationIsExplicit
        copy.allowedWindows = task.allowedWindows
        copy.isInterview = task.isInterview
        copy.seriesID = task.seriesID
        copy.bufferMinutes = task.bufferMinutes
        copy.scheduleSourceRaw = task.scheduleSourceRaw
        copy.statusRaw = task.statusRaw
        copy.priorityRaw = task.priorityRaw
        copy.prioritizationRank = task.prioritizationRank
        copy.openedAt = task.openedAt
        copy.pausedAt = task.pausedAt
        copy.completedAt = task.completedAt
        copy.skippedAt = task.skippedAt
        copy.estimatedMinutes = task.estimatedMinutes
        copy.actualMinutes = task.actualMinutes
        copy.totalActiveSeconds = task.totalActiveSeconds
        copy.snoozeCount = task.snoozeCount
        copy.lastSnoozedAt = task.lastSnoozedAt
        copy.notes = task.notes
        copy.serverId = task.serverId
        copy.dirtyFlag = task.dirtyFlag
        copy.lastSyncedAt = task.lastSyncedAt
        copy.appleCalendarEventIdentifier = task.appleCalendarEventIdentifier
        copy.appleCalendarSyncedAt = task.appleCalendarSyncedAt
        copy.appleCalendarFingerprint = task.appleCalendarFingerprint
        copy.buddyCategory = task.buddyCategory
        copy.buddyLocation = task.buddyLocation
        copy.buddyAllDay = task.buddyAllDay
        copy.buddyCalendarEntry = task.buddyCalendarEntry
        copy.buddyInbox = task.buddyInbox
        copy.buddyConfirmed = task.buddyConfirmed
        copy.itemTypeRaw = task.itemTypeRaw
        copy.movePolicyRaw = task.movePolicyRaw
        copy.eventOutcomeRaw = task.eventOutcomeRaw
        copy.eventOutcomeAt = task.eventOutcomeAt
        self.copy = copy

        tags = task.tags
        utterance = task.utterance
        history = task.scheduleChanges?.map { entry in
            let change = TaskScheduleChange(
                changeType: entry.changeType,
                previousWindowStart: entry.previousWindowStart,
                previousWindowEnd: entry.previousWindowEnd,
                newWindowStart: entry.newWindowStart,
                newWindowEnd: entry.newWindowEnd,
                reason: entry.reason,
                wasUserInitiated: entry.wasUserInitiated
            )
            change.id = entry.id
            change.changedAt = entry.changedAt
            change.snoozeOption = entry.snoozeOption
            change.serverId = entry.serverId
            change.dirtyFlag = entry.dirtyFlag
            change.lastSyncedAt = entry.lastSyncedAt
            return change
        }
    }

    func restore(in context: ModelContext) -> RhythmTask {
        context.insert(copy)
        for change in history ?? [] { context.insert(change) }
        // Only attach live relationships after insertion so taking the snapshot
        // cannot change the original task or either side of its inverse links.
        copy.scheduleChanges = history
        copy.tags = tags
        copy.utterance = utterance
        return copy
    }
}
