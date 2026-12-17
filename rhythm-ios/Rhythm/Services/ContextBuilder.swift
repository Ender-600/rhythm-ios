import Foundation

/// Only user-created, relevant summaries can cross the parsing boundary.
/// No EventKit entries, IDs, attendance, notes, locations or learned preferences.
struct ParseIntentTaskContext: Encodable, Equatable {
    let itemType: ItemType
    let movePolicy: MovePolicy
    let title: String
    let status: String
    let priority: String
    let windowStart: String?
    let windowEnd: String?

    enum CodingKeys: String, CodingKey {
        case itemType = "item_type"
        case movePolicy = "move_policy"
        case title, status, priority
        case windowStart = "window_start"
        case windowEnd = "window_end"
    }
}

enum ContextBuilder {
    static func parse(_ utterance: String, tasks: [RhythmTask], now: Date,
                      calendar: Calendar = .current) -> [ParseIntentTaskContext] {
        let text = utterance.lowercased()
        let actions = ["开始","完成","跳过","删除","取消","暂停","继续","推迟","延后","延迟","往后","向后","改到","改成","改期","移到","挪到","移动","改为","推到","做完","恢复","停止","下一项","刚才","刚刚","上一个","这件","那个"]
        let englishAction = #"\b(done|complete[d]?|finish(ed)?|start|resume|skip|snooze|pause|move|delete|reschedule|cancel|next (?:task|appointment|event|one))\b"#
        guard actions.contains(where: text.contains) ||
                text.range(of: englishAction, options: .regularExpression) != nil else { return [] }

        // A goal such as “明天五点前完成周报” is a new task even if its
        // title already exists. A genuine second action still needs context.
        if text.contains("完成") || text.contains("做完"),
           let local = BuddyLocalParser.parse(utterance, now: now, calendar: calendar),
           local.updateIntents.isEmpty, local.createIntents.contains(where: { $0.deadline != nil }) {
            return []
        }
        if text.range(of: #"\b(?:complete|finish)\b.+\bby\b"#, options: .regularExpression) != nil,
           text.range(of: #"\b(?:start|resume|skip|snooze|pause|move|delete|reschedule|cancel)\b"#, options: .regularExpression) == nil {
            return []
        }
        // Do not attach a user's whole calendar to "push it back". Only an
        // explicit calendar operation may use a matching, scheduled local event.
        let eventAction = text.range(of: #"改到|改成|改期|改为|移到|挪到|移动|推到|推迟|延后|往后|取消|删除|\b(?:move|reschedule|cancel|delete)\b"#,
                                     options: .regularExpression) != nil
        let candidates = tasks.filter { item in
            guard item.isActiveItem, !item.title.isEmpty else { return false }
            return item.itemType == .task || (eventAction && text.contains(item.title.lowercased()))
        }
        let named = candidates.filter { text.contains($0.title.lowercased()) }
        let pool: [RhythmTask]
        if !named.isEmpty {
            pool = named
        } else if ["下一项","下一个","next"].contains(where: text.contains) {
            pool = candidates.filter { ($0.windowStart ?? .distantPast) >= now }
        } else if ["暂停","继续","pause","resume"].contains(where: text.contains) {
            pool = candidates.filter { $0.status == .inProgress }
        } else {
            // A time after a move verb describes the destination, not necessarily the source.
            let source = text.components(separatedBy: "改到").first ?? text
            if source.contains("今天") || source.contains("today") {
                pool = candidates.filter { $0.windowStart.map { calendar.isDate($0, inSameDayAs: now) } ?? false }
            } else {
                pool = candidates
            }
        }
        let formatter = ISO8601DateFormatter()
        return pool.sorted { lhs, rhs in
            let a = lhs.windowStart.map { abs($0.timeIntervalSince(now)) } ?? .infinity
            let b = rhs.windowStart.map { abs($0.timeIntervalSince(now)) } ?? .infinity
            if a != b { return a < b }
            return lhs.id.uuidString < rhs.id.uuidString
        }.prefix(20).map {
            ParseIntentTaskContext(itemType: $0.itemType, movePolicy: $0.movePolicy,
                                   title: $0.title, status: $0.statusRaw, priority: $0.priorityRaw,
                                   windowStart: $0.windowStart.map(formatter.string),
                                   windowEnd: $0.windowEnd.map(formatter.string))
        }
    }
}
