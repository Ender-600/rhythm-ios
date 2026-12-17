import Foundation

/// Local fallback for Chinese speech and explicit clock times. Returns proposals only.
/// Unrecognised text stays in the title so the user can correct it at review.
enum BuddyLocalParser {
    private static let digits = "0-9零〇一二两三四五六七八九十"
    private static let clock = #"(?<!\d)([0-2]?\d)[:：]([0-5]\d)(?!\d)"#
    private static let chineseClock = "([\(digits)]{1,3})[点时](半|一刻|三刻|[\(digits)]{1,3}分?(?!钟))?"
    private static let period = "凌晨|早上|早晨|上午|中午|下午|傍晚|晚上|今晚|明晚|明早|今早"
    private static let duration = "([\(digits)]{1,3})\\s*(个半小时|个?小时|分钟|刻钟)|半小时"

    static func parse(_ text: String, now: Date = Date(), calendar: Calendar = .current) -> VoiceIntentResult? {
        guard text.range(of: #"\p{Han}"#, options: .regularExpression) != nil else { return nil }
        let parts = text.replacingOccurrences(
            of: #"(?:然后|还要|接着|另外|顺便|并且|[。；;！!\n]|[，,](?=\s*(?:再|还|[今明后下周]|早上|上午|中午|下午|晚上|[0-2]?\d[:：]|[0-9一二两三四五六七八九十]{1,3}[点时])))"#,
            with: "\n", options: .regularExpression
        ).components(separatedBy: "\n").flatMap { splitItems($0) }

        var creates: [CreateTaskIntent] = []
        var updates: [UpdateTaskIntent] = []
        var previous: Date?
        for part in parts {
            let policy = ItemRecognition.splitPolicy(part)
            var title = policy.title
            let due = takeDeadline(&title, now: now, calendar: calendar)
            let schedulingText = title
            let after = takeDelay(&title, now: now, calendar: calendar)
            let minutes = takeDuration(&title)
            let date = after.map { (start: $0, flexible: false) }
                ?? takeTime(&title, now: now, calendar: calendar, previous: previous)
            if let start = date.start { previous = start }
            let windows = date.start.flatMap { start -> [DateInterval]? in
                guard date.flexible, !schedulingText.contains("左右") else { return nil }
                let range: (Int, Int)
                if ["晚上","今晚","明晚","傍晚"].contains(where: schedulingText.contains) { range = (19, 22) }
                else if ["早上","早晨","上午","明早","今早"].contains(where: schedulingText.contains) { range = (9, 12) }
                else if schedulingText.contains("下午") { range = (13, 17) }
                else if schedulingText.contains("中午") { range = (12, 14) }
                else if schedulingText.contains("凌晨") { range = (0, 6) }
                else { return calendar.dateInterval(of: .day, for: start).map { [$0] } }
                guard let a = calendar.date(bySettingHour: range.0, minute: 0, second: 0, of: start),
                      let b = calendar.date(bySettingHour: range.1, minute: 0, second: 0, of: start) else { return nil }
                return [DateInterval(start: a, end: b)]
            }
            title = stripPrefix(title)
            if due != nil {
                // “五点前完成周报” describes a goal. It must never complete an existing task.
                title = title.replacingOccurrences(of: "^(完成|做完)", with: "", options: .regularExpression)
            }
            if let action = takeAction(&title, isAbsolute: date.start != nil) {
                let label = ItemRecognition.splitLabel(stripPrefix(title))
                let key = label.title
                let target = TaskTargetQuery(
                    titleKeywords: key.isEmpty ? nil : [key], reference: nil, timeReference: nil,
                    statusFilter: nil, priorityFilter: nil, isMultiple: false, rawDescription: key.isEmpty ? part : key,
                    itemType: label.type ?? ItemRecognition.type(of: key)
                )
                let params = ActionParameters(
                    snoozeDuration: action == .snooze ? minutes.map { Double($0) * 60 } : nil,
                    snoozeUntil: date.start,
                    newSchedule: date.start.map { ScheduleWindow(start: $0, end: nil, label: part, isFlexible: date.flexible, allowedWindows: windows) },
                    reason: nil, durationMinutes: action == .reschedule ? minutes : nil,
                    deadline: due?.date, deadlineIsHard: due?.hard
                )
                updates.append(UpdateTaskIntent(
                    action: action, targetQuery: target, parameters: params, rawUtterance: part, confidence: 0.5
                ))
                continue
            }

            let estimate = minutes ?? (part.contains("提醒") ? 15 : AppConfig.autoPlanDefaultEstimatedMinutes)
            let window = date.start.map { start in
                ScheduleWindow(
                    start: start, end: start.addingTimeInterval(TimeInterval(estimate * 60)),
                    label: part, isFlexible: date.flexible, allowedWindows: windows
                )
            }
            let priority: TaskPriority = part.contains("不急") ? .low :
                (part.contains("紧急") || part.contains("重要") ? .urgent : .normal)
            creates.append(CreateTaskIntent(
                title: title.isEmpty ? part : title, scheduleWindow: window,
                deadline: due?.date, priority: priority, note: nil, rawUtterance: part, confidence: 0.5,
                durationMinutes: estimate, deadlineIsHard: due?.hard ?? false, explicitDuration: minutes != nil,
                movePolicy: policy.policy
            ))
        }
        guard !creates.isEmpty || !updates.isEmpty else { return nil }
        return VoiceIntentResult(createIntents: creates, updateIntents: updates, rawUtterance: text,
                                 confidence: 0.5, source: .device)
    }

    /// A comma can separate two items (“面试，写周报”) or introduce a
    /// qualifier (“面试，不能改期”). Only split when both items are recognizable.
    private static func splitItems(_ clause: String) -> [String] {
        var items: [String] = []
        for fragment in clause.components(separatedBy: CharacterSet(charactersIn: "，,")) {
            let part = clean(fragment)
            guard !part.isEmpty else { continue }
            if let previous = items.last,
               ItemRecognition.type(of: previous) == nil || ItemRecognition.type(of: part) == nil ||
               part.range(of: #"^(?:必须|最晚|务必|截止|不得晚于|尽量|争取|希望)"#, options: .regularExpression) != nil {
                items[items.count - 1] += "，" + part
            } else {
                items.append(part)
            }
        }
        return items
    }

    private static func takeDeadline(_ title: inout String, now: Date, calendar: Calendar) -> (date: Date, hard: Bool)? {
        let day = #"今天|今日|明天|明日|后天|[下本这]?(?:周|礼拜|星期)[一二三四五六日天]|(?:\d{4}年)?\d{1,2}月\d{1,2}[日号]"#
        let when = "(?:(?:\(day))?\\s*(?:\(period))?\\s*(?:\(clock)|\(chineseClock)))"
        let hard = "必须|务必|最晚|截止到?|不得晚于"
        var remainder = title
        let marked = "(?:\(hard))(?:在|于)?\\s*\(when)\\s*(?:之?前|为止)?"
        let before = "(?:(?:尽量|希望|争取)?(?:在|于)?)\(when)\\s*(?:之?前|为止)"
        guard var match = extract(marked + "|" + before, from: &remainder)?.first else { return nil }
        let isHard = title.range(of: hard, options: .regularExpression) != nil
        guard let due = takeTime(&match, now: now, calendar: calendar, previous: nil).start else { return nil }
        title = clean(remainder.replacingOccurrences(of: hard, with: "", options: .regularExpression))
        return (due, isHard)
    }

    private static func takeAction(_ text: inout String, isAbsolute: Bool) -> TaskAction? {
        let actions: [(String, TaskAction)] = [
            ("往后推|向后推|往后挪|推迟到?|延后|延迟|(?<!可)(?<!可以)(?<!允许)(?<!不要)(?<!不能)改期到?|改到|移到|改成", isAbsolute ? .reschedule : .snooze),
            ("^(?:暂停|停止)", .pause), ("^(?:继续|恢复)", .resume),
            ("^(?:完成|做完)|(?:已完成|完成了|做完了)$", .complete), ("^开始", .start),
            ("^跳过", .skip), ("^(?:删除|取消)", .delete)
        ]
        for (pattern, action) in actions {
            if let range = text.range(of: pattern, options: .regularExpression) {
                text.removeSubrange(range)
                return action
            }
        }
        return nil
    }

    private static func takeDuration(_ title: inout String) -> Int? {
        guard let match = extract(duration, from: &title) else { return nil }
        guard match[0] != "半小时" else { return 30 }
        guard let n = number(match[1]) else { return nil }
        let minutes = switch match[2] {
        case "分钟": n
        case "刻钟": n * 15
        case "个半小时": n * 60 + 30
        default: n * 60
        }
        return (1...1440).contains(minutes) ? minutes : nil
    }

    private static func takeDelay(_ title: inout String, now: Date, calendar: Calendar) -> Date? {
        var text = title
        guard var amount = extract("(?:" + duration + ")\\s*(?:以|之)?后", from: &text)?.first,
              let minutes = takeDuration(&amount) else { return nil }
        title = text
        let base = calendar.dateInterval(of: .minute, for: now)?.start ?? now
        return calendar.date(byAdding: .minute, value: minutes, to: base)
    }

    private static func takeTime(_ title: inout String, now: Date, calendar: Calendar, previous: Date?) -> (start: Date?, flexible: Bool) {
        var expression = title
        let exact = extract(#"(?:(\d{4})年)?(\d{1,2})月(\d{1,2})[日号]"#, from: &expression)
        let relative = extract("今天|今日|明天|明日|后天|[下本这]?(?:周|礼拜|星期)[一二三四五六日天]", from: &expression)?.first
        let dayPart = extract(period, from: &expression)?.first
        var hour: Int?
        var minute = 0
        let numericClock = extract(clock, from: &expression)
        if let time = numericClock {
            hour = Int(time[1])
            minute = Int(time[2]) ?? 0
        } else if let time = extract(chineseClock, from: &expression) {
            hour = number(time[1])
            switch time[2] {
            case "半": minute = 30
            case "一刻": minute = 15
            case "三刻": minute = 45
            default: minute = number(time[2].replacingOccurrences(of: "分", with: "")) ?? 0
            }
        }
        guard relative != nil || dayPart != nil || hour != nil || exact != nil else { return (nil, true) }
        var anchor = now
        var offset = 0
        if let exact, let month = Int(exact[2]), let day = Int(exact[3]) {
            let year = Int(exact[1]) ?? calendar.component(.year, from: now)
            guard var date = calendar.date(from: DateComponents(year: year, month: month, day: day)),
                  calendar.component(.month, from: date) == month,
                  calendar.component(.day, from: date) == day else { return (nil, true) }
            if exact[1].isEmpty && date < calendar.startOfDay(for: now) {
                date = calendar.date(byAdding: .year, value: 1, to: date) ?? date
            }
            anchor = date
        } else if let relative, let last = relative.last,
           let i = Array("一二三四五六日").firstIndex(of: last == "天" ? "日" : last),
           relative.contains("周") || relative.contains("礼拜") || relative.contains("星期") {
            let weekday = (calendar.component(.weekday, from: now) + 5) % 7
            offset = i - weekday
            if relative.hasPrefix("下") || offset < 0 { offset += 7 }
        } else if ["明天", "明日"].contains(relative) || ["明早", "明晚"].contains(dayPart) {
            offset = 1
        } else if relative == "后天" {
            offset = 2
        } else if relative == nil, !["今早", "今晚"].contains(dayPart), let previous {
            // “明天下午三点开会，五点跑步” shares a date and day part.
            anchor = previous
            if dayPart == nil, numericClock == nil, let h = hour, h > 0, h < 12, calendar.component(.hour, from: previous) >= 12 {
                hour = h + 12
            }
        }
        let flexible = hour == nil || expression.contains("左右")
        let evening = ["晚上", "今晚", "明晚", "傍晚"].contains(dayPart)
        if let h = hour, h < 12, evening || dayPart == "下午" || (dayPart == "中午" && h <= 3) {
            hour = h + 12
        } else if hour == 12 && ["凌晨", "上午"].contains(dayPart) {
            hour = 0
        } else if hour == nil {
            hour = evening ? 19 : dayPart == "下午" ? 14 : dayPart == "中午" ? 12 : 9
        }
        guard let hour, (0...23).contains(hour), (0...59).contains(minute),
              let day = calendar.date(byAdding: .day, value: offset, to: anchor),
              let start = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day) else {
            return (nil, true)
        }
        title = expression.replacingOccurrences(of: "左右", with: "")
        return (start, flexible)
    }

    private static func stripPrefix(_ value: String) -> String {
        clean(value).replacingOccurrences(
            of: #"^(?:(?:再|请|帮我|提醒我|叫我|我要|记得|帮忙|安排一下|把|将|我想|我需要)[，,\s]*)+"#,
            with: "", options: .regularExpression
        )
    }

    private static func clean(_ value: String) -> String {
        value.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(.punctuationCharacters))
    }

    private static func extract(_ pattern: String, from text: inout String) -> [String]? {
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let result = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              let range = Range(result.range, in: text) else { return nil }
        let groups = (0..<result.numberOfRanges).map { i in
            Range(result.range(at: i), in: text).map { String(text[$0]) } ?? ""
        }
        text.removeSubrange(range)
        return groups
    }

    private static func number(_ token: String) -> Int? {
        if let n = Int(token) { return n }
        let numbers = Array("零一二三四五六七八九")
        let s = token.replacingOccurrences(of: "两", with: "二").replacingOccurrences(of: "〇", with: "零")
        if let tens = s.firstIndex(of: "十") {
            let high = s.prefix(upTo: tens).first.flatMap { numbers.firstIndex(of: $0) } ?? 1
            let low = s.suffix(from: s.index(after: tens)).first.flatMap { numbers.firstIndex(of: $0) } ?? 0
            return high * 10 + low
        }
        return Int(s.compactMap { numbers.firstIndex(of: $0) }.map(String.init).joined())
    }
}

