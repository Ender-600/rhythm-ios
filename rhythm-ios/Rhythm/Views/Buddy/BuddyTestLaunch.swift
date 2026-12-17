#if DEBUG
import SwiftData
import Foundation

extension BuddyStore {
    /// Only used in the separate in-memory UI test container.
    func prepareUITest() {
        let args = ProcessInfo.processInfo.arguments
        calendarEnabled = false
        exportEnabled = false
        notificationsEnabled = false
        muteStart = 0
        muteEnd = 0
        if args.contains("-VoiceOff") { voiceEnabled = false }
        if args.contains("-VoiceShortcut") { CaptureShortcutRouter.shared.submit(.voice) }
        if args.contains("-TitleShortcut") { CaptureShortcutRouter.shared.submit(.title("周五写报告")) }
        guard !args.contains("-FirstRun") else { return }
        onboarded = true
        let now = Date()
        func make(_ title: String, offset: Double, length: Int, category: String, fixed: Bool = false) -> RhythmTask {
            let start = now.addingTimeInterval(offset * 60)
            let t = RhythmTask(title: title, windowStart: start, windowEnd: start.addingTimeInterval(Double(length) * 60))
            t.estimatedMinutes = length
            t.scheduleSource = fixed ? .manual : .auto
            t.buddyConfirmed = true
            t.buddyCategory = category
            context.insert(t)
            return t
        }
        let interview = make("产品经理面试", offset: -70, length: 60, category: "会面", fixed: true)
        interview.isInterview = true
        interview.complete(actualMinutes: 60)
        interview.completedAt = now.addingTimeInterval(-600)
        let next = make("整理面试笔记", offset: 30, length: 30, category: "工作")
        next.notes = "先写下一个自己答得好的问题。"
        let meeting = make("产品周会", offset: 90, length: 45, category: "工作", fixed: true)
        meeting.itemType = .event
        meeting.movePolicy = .fixed
        _ = make("沿河慢跑", offset: 180, length: 40, category: "运动")
        for title in ["给小林回邮件", "取快递"] {
            let task = RhythmTask(title: title)
            task.buddyInbox = true
            task.estimatedMinutes = 15
            context.insert(task)
        }
        context.insert(BuddyNote("先讲结论，再举例，回答清楚多了。", task: interview, date: now.addingTimeInterval(-86400)))
        try? context.save()
        if let i = args.firstIndex(of: "-BuddyPage"), i + 1 < args.count {
            let destinations: [String: BuddyRoute] = [
                "month": .calendar, "day": .calendar, "week": .calendar, "inbox": .inbox,
                "memory": .memory, "chat": .chat(interview.id), "detail": .detail(next.id),
                "focus": .focus(next.id), "capture": .capture(false), "settings": .settings,
                "plan": .proposal(next.id, next.windowStart!.addingTimeInterval(900)), "rest": .rest
            ]
            let key = args[i + 1]
            if key == "tasks" { tab = .tasks }
            if key == "calendar" { tab = .calendar }
            if key == "day" { calendarMode = "single" }
            if key == "week" { calendarMode = "week" }
            if let route = destinations[key] { path = [route] }
        }
    }
}
#endif

