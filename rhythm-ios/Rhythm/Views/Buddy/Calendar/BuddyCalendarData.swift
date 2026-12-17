import Foundation

/// Month tiles and time columns use local wall-clock dates, including across DST.
enum BuddyDates {
    static var calendar: Calendar {
        var result = Calendar(identifier: .gregorian)
        result.timeZone = .autoupdatingCurrent
        result.firstWeekday = 2
        return result
    }

    static let weekdays = ["一", "二", "三", "四", "五", "六", "日"]
    static func day(_ date: Date) -> Date { calendar.startOfDay(for: date) }
    static func month(_ date: Date) -> Date { calendar.dateInterval(of: .month, for: date)?.start ?? day(date) }
    static func year(_ date: Date) -> Date { calendar.dateInterval(of: .year, for: date)?.start ?? month(date) }
    static func weekday(_ date: Date) -> Int { (calendar.component(.weekday, from: date) + 5) % 7 }
    static func monday(_ date: Date) -> Date { adding(.day, -weekday(date), to: day(date)) }
    static func number(_ field: Calendar.Component, _ date: Date) -> Int { calendar.component(field, from: date) }

    static func adding(_ unit: Calendar.Component, _ offset: Int, to date: Date) -> Date {
        calendar.date(byAdding: unit, value: offset, to: date) ?? date
    }

    static func monthLength(_ date: Date) -> Int { calendar.range(of: .day, in: .month, for: date)?.count ?? 30 }

    static func select(_ ordinal: Int, in monthStart: Date) -> Date {
        adding(.day, max(0, min(ordinal, monthLength(monthStart)) - 1), to: month(monthStart))
    }

    static func label(_ date: Date, year: Bool = false) -> String {
        let prefix = year ? "\(number(.year, date)) 年 " : ""
        return "\(prefix)\(number(.month, date)) 月 \(number(.day, date)) 日"
    }

    static func long(_ date: Date, year: Bool = false) -> String {
        "\(label(date, year: year)) · 星期\(weekdays[weekday(date)])"
    }

    static func time(_ date: Date) -> String {
        String(format: "%02d:%02d", number(.hour, date), number(.minute, date))
    }

    static func minute(_ date: Date) -> Int {
        number(.hour, date) * 60 + number(.minute, date)
    }

    static func preferredEventTime(on date: Date, now: Date = .now) -> Date {
        let hour = calendar.isDate(date, inSameDayAs: now) ? min(23, number(.hour, now) + 1) : 9
        return calendar.date(bySettingHour: hour, minute: 0, second: 0, of: date) ?? day(date)
    }

    static func settingClock(_ time: Date, on day: Date) -> Date? {
        let hh = number(.hour, time), mm = number(.minute, time)
        guard let result = calendar.date(bySettingHour: hh, minute: mm, second: 0, of: day),
              calendar.isDate(result, inSameDayAs: day),
              number(.hour, result) == hh, number(.minute, result) == mm else { return nil }
        return result
    }
}

enum BuddyCalendarCategory: String, CaseIterable, Identifiable {
    case work = "工作"
    case life = "生活"
    case exercise = "运动"
    case social = "会面"
    case system = "系统日历"

    var id: String { rawValue }
    var bit: Int {
        switch self {
        case .work: 1
        case .life: 2
        case .exercise: 4
        case .social: 8
        case .system: 16
        }
    }
}

/// A snapshot keeps deleted SwiftData objects out of presented sheets. A recurring Apple
/// event can have the same EventKit ID on several dates, hence the occurrence timestamp.
struct BuddyCalendarItem: Identifiable, Hashable {
    let id: String
    let taskID: UUID?
    let title: String
    let start: Date
    let end: Date
    let category: BuddyCalendarCategory
    var location: String?
    var source: String?
    var allDay = false
    var done = false
    var itemType: ItemType = .event
    var movePolicy: MovePolicy = .fixed
    var eventOutcome: EventOutcome = .scheduled
    var eventOutcomeAt: Date?
    var isInterview = false
    var priority: TaskPriority = .normal
    var hasExport = false
    var hasValidEventSlot = false
    var allowedWindows: [DateInterval] = []
    var hardDeadline: Date?

    var isEntry: Bool { itemType == .event }
    var isLocalEvent: Bool { isEntry && taskID != nil }
    var canEditEvent: Bool { isLocalEvent && eventOutcome == .scheduled }
    func canConfirmAttendance(at now: Date) -> Bool {
        canEditEvent && hasValidEventSlot && start <= now
    }
    func replacesWindows(with slot: DateInterval) -> Bool {
        let moved = start != slot.start || end != slot.end
        return moved && !allowedWindows.isEmpty && !allowedWindows.contains { $0.start <= slot.start && slot.end <= $0.end }
    }
    var cancelled: Bool { isLocalEvent && eventOutcome == .cancelled }
    var inHeader: Bool { allDay || cancelled }
    var kindLabel: String { taskID == nil ? "Apple 日历" : itemType.label }
    var kindIcon: String {
        if taskID == nil { return "calendar" }
        if itemType == .task { return done ? "checkmark.circle.fill" : "circle" }
        switch eventOutcome {
        case .attended: return "calendar.badge.checkmark"
        case .cancelled: return "calendar.badge.minus"
        case .scheduled: return "calendar"
        }
    }
    var statusLabel: String? {
        if done { return "已完成" }
        guard isLocalEvent else { return nil }
        switch eventOutcome {
        case .attended: return "已参加"
        case .cancelled: return "已取消"
        case .scheduled: return nil
        }
    }
    var summary: String {
        [kindLabel, title, timeLabel, category.rawValue, statusLabel].compactMap { $0 }.joined(separator: "，")
    }

    static func local(_ task: RhythmTask) -> Self? {
        guard !task.buddyInbox, task.skippedAt == nil, let start = task.windowStart else { return nil }
        let fallback = task.buddyAllDay
            ? BuddyDates.adding(.day, 1, to: BuddyDates.day(start))
            : start.addingTimeInterval(Double(max(task.estimatedMinutes ?? 30, 1)) * 60)
        let end = task.windowEnd.flatMap { $0 > start ? $0 : nil } ?? fallback
        return Self(id: task.id.uuidString, taskID: task.id, title: task.title,
                    start: start, end: end, category: BuddyCalendarCategory(rawValue: task.buddyCategory) ?? .work,
                    location: task.buddyLocation, allDay: task.buddyAllDay,
                    done: task.itemType == .task && task.status == .done,
                    itemType: task.itemType, movePolicy: task.movePolicy,
                    eventOutcome: task.eventOutcome, eventOutcomeAt: task.eventOutcomeAt,
                    isInterview: task.isInterview, priority: task.priority,
                    hasExport: task.appleCalendarEventIdentifier != nil, hasValidEventSlot: task.isValidEventSlot,
                    allowedWindows: task.itemType == .event ? task.allowedWindows : [],
                    hardDeadline: task.deadlineIsHard ? task.deadline : nil)
    }

    static func system(_ event: AppleCalendarEvent) -> Self {
        Self(id: "ek:\(event.id):\(event.startDate.timeIntervalSinceReferenceDate)", taskID: nil,
             title: event.title, start: event.startDate, end: event.endDate,
             category: .system, location: event.location, source: event.calendarTitle, allDay: event.isAllDay)
    }

    var dateLabel: String {
        let first = BuddyDates.long(start, year: BuddyDates.year(start) != BuddyDates.year(.now))
        guard allDay else { return first }
        // EventKit returns an exclusive end for an all-day span.
        let last = end.addingTimeInterval(-1)
        guard BuddyDates.day(last) > BuddyDates.day(start) else { return first }
        return first + " – " + BuddyDates.label(last, year: BuddyDates.year(start) != BuddyDates.year(last))
    }

    var timeLabel: String {
        if allDay { return "全天" }
        let prefix = BuddyDates.day(start) == BuddyDates.day(end) ? ""
            : BuddyDates.label(end, year: BuddyDates.year(start) != BuddyDates.year(end)) + " "
        return BuddyDates.time(start) + " – " + prefix + BuddyDates.time(end)
    }
}

struct BuddyCalendarIndex {
    let events: [BuddyCalendarItem]
    let byDay: [Date: [BuddyCalendarItem]]
    let scope: ItemType?
    var kindLabel: String { scope?.label ?? "日程" }

    init(tasks: [RhythmTask], systemEvents: [AppleCalendarEvent], filter: Int, scope: ItemType? = nil) {
        var visible: [BuddyCalendarItem] = []
        var exported = Set<String>()
        for task in tasks {
            // A hidden task must not reappear as an external event in the event-only view.
            if let id = task.appleCalendarEventIdentifier { exported.insert(id) }
            guard scope == nil || scope == task.itemType else { continue }
            if let item = BuddyCalendarItem.local(task), filter & item.category.bit != 0 {
                visible.append(item)
            }
        }
        if scope != .task, filter & BuddyCalendarCategory.system.bit != 0 {
            for event in systemEvents where !exported.contains(event.id) {
                visible.append(.system(event))
            }
        }
        self.init(visible, scope: scope)
    }

    init(_ items: [BuddyCalendarItem]) {
        self.init(items, scope: nil)
    }

    private init(_ items: [BuddyCalendarItem], scope: ItemType?) {
        self.scope = scope
        let cal = BuddyDates.calendar
        events = items.sorted {
            if $0.start != $1.start { return $0.start < $1.start }
            if $0.allDay != $1.allDay { return $0.allDay }
            return $0.id < $1.id
        }
        var grouped: [Date: [BuddyCalendarItem]] = [:]
        for item in events {
            var day = cal.startOfDay(for: item.start)
            // Intervals are half open. Midnight endings do not occupy the next day.
            repeat {
                grouped[day, default: []].append(item)
                guard let next = cal.date(byAdding: .day, value: 1, to: day), next > day else { break }
                day = next
            } while day < item.end
        }
        byDay = grouped
    }

    subscript(_ date: Date) -> [BuddyCalendarItem] { byDay[BuddyDates.day(date)] ?? [] }
}

/// Layout uses separate collision groups so non-overlapping appointments regain full width.
struct BuddyCalendarSlot: Identifiable {
    let item: BuddyCalendarItem
    let top: CGFloat
    let bottom: CGFloat
    var lane = 0
    var lanes = 1
    var id: String { item.id }

    static func layout(_ items: [BuddyCalendarItem], on day: Date, hourHeight: CGFloat, compact: Bool) -> [Self] {
        let start = BuddyDates.day(day)
        let end = BuddyDates.adding(.day, 1, to: start)
        let minimum: CGFloat = compact ? 19 : 23
        var result: [Self] = []
        for event in items where !event.inHeader && event.start < end && event.end > start {
            let startMinute = event.start <= start ? 0 : BuddyDates.minute(event.start)
            let endMinute = event.end >= end ? 1440 : BuddyDates.minute(event.end)
            let y = min(CGFloat(startMinute) * hourHeight / 60, 24 * hourHeight - minimum)
            let bottom = max(y + minimum, CGFloat(endMinute) * hourHeight / 60)
            result.append(Self(item: event, top: y, bottom: bottom))
        }
        result.sort { $0.top == $1.top ? $0.bottom > $1.bottom : $0.top < $1.top }
        var group = 0
        var ends: [CGFloat] = []
        var groupEnd: CGFloat = 0
        for i in result.indices {
            let y = result[i].top
            if y >= groupEnd {
                for j in group..<i { result[j].lanes = ends.count }
                group = i
                ends = []
            }
            let lane = ends.firstIndex { $0 <= y } ?? ends.count
            if lane == ends.count { ends.append(0) }
            result[i].lane = lane
            ends[lane] = result[i].bottom
            groupEnd = max(groupEnd, result[i].bottom)
        }
        for j in group..<result.count { result[j].lanes = ends.count }
        return result
    }
}
