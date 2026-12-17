import Foundation

extension BuddyCaptureDraft {
    /// A window is permission to choose a slot for review, never to widen it.
    @MainActor mutating func plan(in store: BuddyStore, tasks: [RhythmTask], now: Date) {
        guard enabled, action == nil || (isMove && targetID != nil) else { return }
        planningMessage = nil
        if action == nil && itemType == .task {
            if originalMinutes == nil { originalMinutes = minutes }
            let learned = durationIsExplicit ? nil : store.feedback.estimate(seriesID: seriesID)
            estimatedFromHistory = learned != nil
            if !durationIsExplicit { minutes = learned ?? originalMinutes ?? minutes }
        }
        preferenceIDs = []
        if !allowedWindows.isEmpty, !userSelectedSlot {
            let first = allowedWindows.map(\.start).min() ?? now
            let anchor = max(now, first, minimumStart ?? .distantPast)
            let available = BuddyAvailability(store: store, tasks: tasks, from: anchor, excluding: targetID)
            let suggested = available.proposal(from: anchor, minutes: minutes, allowedWindows: allowedWindows,
                                               deadline: deadline, deadlineIsHard: deadlineIsHard)
            start = store.flexible ? suggested.windowStart : nil
            if start == nil {
                planningMessage = store.flexible ? "指定时段没有完整空档" : "灵活排程已关闭"
                let remedy = isMove ? "，保留原安排，请另选时间。" :
                    (itemType == .event ? "，请为活动选择其他时间。" : "，可先放入待安排。")
                planningMessage = (planningMessage ?? "") + remedy
                return
            }
            preferenceIDs = suggested.preferenceIDs
            if !preferenceIDs.isEmpty { planningMessage = "按你的偏好，面试后留出休息时间。" }
        }
        if let deadline, let end, end > deadline {
            planningMessage = deadlineIsHard ? "超出硬截止，请修改时间。" : "这项安排会晚于期望时间。"
        }
    }

    @MainActor func recordPreview(in feedback: FeedbackService) {
        guard itemType == .task, !needsConfirmation else { return }
        guard (action == nil || (isMove && targetID != nil)), start != nil else { return }
        let source: FeedbackService.EstimateSource = estimatedFromHistory ? .history :
            (durationIsExplicit ? .explicit : .fallback)
        feedback.propose(id: id, taskID: targetID ?? newTaskID, previousStart: previousStart,
                         proposedStart: start, minutes: minutes, preferenceIDs: preferenceIDs, source: source)
    }

    var needsNewSlot: Bool {
        if itemType == .event && !opensEvent {
            guard let start, let end, end > start, (1...1440).contains(minutes) else { return true }
        }
        if isMove, targetID != nil, start == nil { return true }
        guard let start, let end else { return false }
        if deadlineIsHard, let deadline, deadline < end { return true }
        return !allowedWindows.isEmpty && !allowedWindows.contains { $0.start <= start && end <= $0.end }
    }

    /// A move with new constraints has already been previewed here. The legacy
    /// single-task sheet can only carry a date, so it cannot commit these fields.
    var useSimpleMoveSheet: Bool {
        itemType == .task && movePolicy == .proposeOnly && isMove && allowedWindows.isEmpty && intent?.parameters?.deadline == nil &&
        intent?.parameters?.newSchedule == nil && intent?.parameters?.durationMinutes == nil
    }
}
