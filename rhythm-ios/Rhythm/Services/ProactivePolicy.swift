import Foundation

/// A task may produce several different topics. The occurrence stays stable across
/// timeline refreshes and launches, even if the task title changes.
struct ProactiveTrigger: Equatable, Codable {
    enum Topic: Int, Codable, CaseIterable { case deadline, reflection, repeatedDelay }

    let topic: Topic
    let taskID: UUID
    let occurrence: Date

    var eligibleAt: Date {
        switch topic {
        case .deadline: occurrence.addingTimeInterval(-86400)
        case .reflection: occurrence.addingTimeInterval(300)
        case .repeatedDelay: occurrence
        }
    }

    var expiresAt: Date {
        switch topic {
        case .deadline: occurrence
        case .reflection: occurrence.addingTimeInterval(3600)
        case .repeatedDelay: occurrence.addingTimeInterval(86400)
        }
    }
}

/// Only dates and IDs are retained. This ledger never enters the synced EventLog.
struct ProactiveInteraction: Identifiable, Codable, Equatable {
    enum Response: String, Codable { case engaged, declined, later, quiet }
    let id: UUID
    let trigger: ProactiveTrigger
    var eligibleAt: Date
    var reservedAt: Date?
    var shownAt: Date?
    var respondedAt: Date?
    var response: Response?
    var retryAt: Date?
    var retryShownAt: Date?
    var isRetry: Bool { retryShownAt != nil || retryAt != nil }
}

struct ProactiveContext {
    var now: Date
    var calendar: Calendar = .current
    var enabled = true
    var quietDate: Date?
    var muteStart = 22 * 60
    var muteEnd = 8 * 60
    var focusing = false
    var busy: [DateInterval] = []
}

enum ProactiveDecision: Equatable {
    case silence
    case deferUntil(Date)
    case showOnHome
}

enum ProactivePolicy {
    /// The home screen is the only proactive delivery channel in v1.
    static func evaluate(_ trigger: ProactiveTrigger, context: ProactiveContext,
                         history: [ProactiveInteraction], visibleID: UUID? = nil) -> ProactiveDecision {
        let now = context.now
        let calendar = context.calendar
        guard context.enabled, context.quietDate.map({ !calendar.isDate($0, inSameDayAs: now) }) ?? true,
              now < trigger.expiresAt, !context.focusing else { return .silence }

        let existing = history.first { $0.trigger == trigger }
        let continuing = visibleID != nil && visibleID == existing?.id
        if !continuing {
            // A brief reservation prevents a second scene from displaying a different
            // question before the first one appears. An abandoned claim times out.
            if history.contains(where: { ($0.reservedAt ?? .distantPast) > now.addingTimeInterval(-30) }) {
                return .silence
            }
            if existing?.shownAt != nil {
                guard existing?.response == .later, existing?.retryAt != nil,
                      existing?.retryShownAt == nil else { return .silence }
            } else if history.contains(where: { item in
                item.shownAt.map { calendar.isDate($0, inSameDayAs: now) } ?? false
            }) {
                return .silence
            }
            let explicit = history.filter {
                $0.trigger.topic == trigger.topic && ($0.response == .declined || $0.response == .engaged)
            }.sorted { ($0.respondedAt ?? .distantPast) > ($1.respondedAt ?? .distantPast) }
            if explicit.count >= 2, explicit[0].response == .declined, explicit[1].response == .declined,
               let last = explicit[0].respondedAt,
               let until = calendar.date(byAdding: .day, value: 7, to: last), now < until {
                return .silence
            }
        }

        var earliest = max(now, trigger.eligibleAt, existing?.retryAt ?? .distantPast)
        for block in context.busy.sorted(by: { $0.start < $1.start }) where block.duration > 0 {
            if block.start <= earliest.addingTimeInterval(600), earliest < block.end {
                earliest = block.end
            }
        }
        let minute = calendar.component(.hour, from: earliest) * 60 + calendar.component(.minute, from: earliest)
        let start = context.muteStart, end = context.muteEnd
        let muted = start > end ? minute >= start || minute < end : minute >= start && minute < end
        if muted {
            let components = DateComponents(hour: end / 60, minute: end % 60)
            guard let after = calendar.nextDate(after: earliest, matching: components,
                                                 matchingPolicy: .nextTime) else { return .silence }
            earliest = after
        }
        guard earliest < trigger.expiresAt else { return .silence }
        return earliest <= now ? .showOnHome : .deferUntil(earliest)
    }

    static func precedes(_ lhs: ProactiveTrigger, _ rhs: ProactiveTrigger) -> Bool {
        if lhs.topic != rhs.topic { return lhs.topic.rawValue < rhs.topic.rawValue }
        if lhs.expiresAt != rhs.expiresAt { return lhs.expiresAt < rhs.expiresAt }
        return lhs.taskID.uuidString < rhs.taskID.uuidString
    }
}
