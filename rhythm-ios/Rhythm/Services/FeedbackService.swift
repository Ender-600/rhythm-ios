import Foundation
import Observation

/// Local, bounded decision history. Each series member has its own task UUID.
/// The persisted types intentionally contain no titles, transcripts, notes or context.
@MainActor @Observable
final class FeedbackService {
    enum EstimateSource: String, Codable { case explicit, history, fallback, unspecified }

    struct PlanDecision: Codable {
        let id: UUID
        let taskID: UUID
        let createdAt: Date
        let automatic: Bool
        var shownAt: Date? { automatic ? nil : createdAt }
        let previousStart: Date?
        let proposedStart: Date?
        let minutes: Int
        let source: EstimateSource
        let preferenceIDs: [UUID]
        let interactionID: UUID?
        var response: PlanResponse?

        var active: Bool {
            guard let response else { return false }
            return response.appliedRevision != nil && response.replacedBy == nil && response.undoneAt == nil
        }
    }

    struct PlanResponse: Codable {
        enum Choice: String, Codable { case accepted, adjusted, rejected }
        let choice: Choice
        let at: Date
        let appliedStart: Date?
        let appliedMinutes: Int?
        let appliedRevision: UUID?
        var replacedBy: UUID?
        var undoneAt: Date?
    }

    struct TaskOutcome: Codable, Equatable {
        enum Kind: String, Codable { case completed, skipped, reopened }
        enum Measurement: String, Codable { case focus, user }
        let taskID: UUID
        let decisionID: UUID?
        let appliedRevision: UUID?
        let kind: Kind
        let lastStartedAt: Date?
        let occurredAt: Date
        let seriesID: UUID?
        let minutes: Int?
        let measurement: Measurement?
    }

    private struct State: Codable {
        var clearedAt = Date.distantPast
        var historyEnabled = false
        var decisions: [PlanDecision] = []
        var outcomes: [TaskOutcome] = []
    }

    private static let key = "buddy.feedback.v1"
    private static let limit = 128
    private let defaults: UserDefaults
    private var state: State

    init(defaults: UserDefaults) {
        self.defaults = defaults
        state = defaults.data(forKey: Self.key).flatMap {
            try? PropertyListDecoder().decode(State.self, from: $0)
        } ?? State()
    }

    var decisions: [PlanDecision] { state.decisions }
    var outcomes: [TaskOutcome] { state.outcomes }

    var historyEnabled: Bool {
        get { state.historyEnabled }
        set {
            guard newValue != state.historyEnabled else { return }
            state.historyEnabled = newValue
            persist()
        }
    }

    func clear(at date: Date) {
        state = State(clearedAt: max(date, state.clearedAt))
        persist()
    }

    func propose(id: UUID, taskID: UUID, previousStart: Date?, proposedStart: Date?,
                 minutes: Int, preferenceIDs: [UUID], interactionID: UUID? = nil,
                 source: EstimateSource = .unspecified, automatic: Bool = false, now: Date = .now) {
        guard now > state.clearedAt, (1...1440).contains(minutes),
              !decisions.contains(where: { $0.id == id && $0.taskID == taskID }) else { return }
        state.decisions.append(PlanDecision(id: id, taskID: taskID, createdAt: now, automatic: automatic,
            previousStart: previousStart, proposedStart: proposedStart, minutes: minutes, source: source,
            preferenceIDs: Array(preferenceIDs.prefix(16)), interactionID: interactionID))
        if decisions.count > Self.limit { state.decisions.removeFirst() }
        persist()
    }

    func respond(id: UUID, taskID: UUID, accepted: Bool, appliedStart: Date?, appliedMinutes: Int? = nil, now: Date = .now) {
        guard let index = decisions.firstIndex(where: { $0.id == id && $0.taskID == taskID }),
              decisions[index].response == nil, decisions[index].createdAt <= now else { return }
        let minutes = appliedMinutes ?? decisions[index].minutes
        let changed = appliedStart != decisions[index].proposedStart || minutes != decisions[index].minutes
        if accepted, let current = decisions.lastIndex(where: { $0.taskID == taskID && $0.active }) {
            // A delayed callback from an old draft must not supersede a newer application.
            guard index > current else { return }
            state.decisions[current].response?.replacedBy = id
        }
        state.decisions[index].response = PlanResponse(
            choice: accepted ? (changed ? .adjusted : .accepted) : .rejected,
            at: now, appliedStart: accepted ? appliedStart : nil,
            appliedMinutes: accepted ? minutes : nil, appliedRevision: accepted ? UUID() : nil)
        persist()
    }

    func undo(taskID: UUID, decisionID: UUID? = nil, now: Date = .now) {
        // When an older caller has no ID, target the last *application*, including
        // an already undone one. A duplicate callback cannot undo its predecessor.
        guard let index = decisions.lastIndex(where: {
            $0.taskID == taskID && $0.response?.appliedRevision != nil && (decisionID == nil || $0.id == decisionID)
        }), decisions[index].active else { return }
        let id = decisions[index].id
        state.decisions[index].response?.undoneAt = now
        if let previous = decisions.lastIndex(where: { $0.taskID == taskID && $0.response?.replacedBy == id }) {
            state.decisions[previous].response?.replacedBy = nil
        }
        persist()
    }

    func complete(_ task: RhythmTask, now: Date = .now) {
        guard task.itemType == .task, task.status == .done, let end = task.completedAt, task.skippedAt == nil else { return }
        let series = historyEnabled ? task.seriesID : nil
        let measured = series == nil ? nil : measurement(task)
        record(taskID: task.id, kind: .completed, started: task.openedAt, at: end,
               seriesID: series, measured: measured, now: now)
    }

    func skip(_ task: RhythmTask, now: Date = .now) {
        guard task.itemType == .task, task.status == .done, let end = task.skippedAt else { return }
        record(taskID: task.id, kind: .skipped, at: end,
               seriesID: historyEnabled ? task.seriesID : nil, now: now)
    }

    func reopen(taskID: UUID, now: Date = .now) {
        record(taskID: taskID, kind: .reopened, at: now, now: now)
    }

    func estimate(seriesID: UUID?) -> Int? {
        guard historyEnabled, let seriesID else { return nil }
        // Outcomes are sorted by event time, not by the order callbacks arrive.
        let recent = outcomes.reversed().lazy.compactMap {
            $0.kind == .completed && $0.seriesID == seriesID ? $0.minutes : nil
        }.prefix(3).sorted()
        return recent.count == 3 ? recent[1] : nil
    }

    private func measurement(_ task: RhythmTask) -> (Int, TaskOutcome.Measurement)? {
        let active = task.totalActiveSeconds / 60
        let timed = active.isFinite && active > 0 && active <= 1440
        if let actual = task.actualMinutes {
            guard (1...1440).contains(actual) else { return nil }
            // The task model truncates active time while focus review rounds up.
            if timed, Int(active) == actual || Int(active.rounded(.up)) == actual {
                return (actual, .focus)
            }
            return (actual, .user)
        }
        guard timed, active >= 1 else { return nil }
        return (Int(active), .focus)
    }

    private func record(taskID: UUID, kind: TaskOutcome.Kind, started: Date? = nil, at event: Date,
                        seriesID: UUID? = nil, measured: (Int, TaskOutcome.Measurement)? = nil, now: Date) {
        guard event > state.clearedAt, now > state.clearedAt else { return }
        let plan = decisions.last { $0.taskID == taskID && $0.active }
        let index = outcomes.firstIndex { $0.taskID == taskID }
        guard plan != nil || seriesID != nil || index != nil else { return }
        let outcome = TaskOutcome(taskID: taskID, decisionID: plan?.id, appliedRevision: plan?.response?.appliedRevision,
            kind: kind, lastStartedAt: started, occurredAt: event, seriesID: seriesID,
            minutes: measured?.0, measurement: measured?.1)
        if let index {
            let old = outcomes[index]
            guard event >= old.occurredAt, old != outcome else { return }
            // A correction may change the measurement, never the decision that
            // earned the outcome. Late callbacks must not reattribute a result.
            if old.occurredAt == event {
                guard historyEnabled, old.kind == kind, old.appliedRevision == outcome.appliedRevision,
                      old.seriesID == seriesID else { return }
            }
            state.outcomes.remove(at: index)
        }
        state.outcomes.append(outcome)
        state.outcomes.sort { $0.occurredAt < $1.occurredAt }
        if outcomes.count > Self.limit { state.outcomes.removeFirst() }
        persist()
    }

    private func persist() {
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary
        if let data = try? encoder.encode(state) { defaults.set(data, forKey: Self.key) }
    }
}
