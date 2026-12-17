import Foundation
import Testing
@testable import Rhythm

@MainActor struct ContextBuilderTests {
    @Test func minimalRemoteContext() throws {
        let now = Date()
        let rows = (0..<32).map { RhythmTask(title: "任务\($0)", windowStart: now.addingTimeInterval(Double($0) * 60)) }
        rows[0].buddyCalendarEntry = true
        rows[1].skip()
        rows[2].notes = "private"
        rows[2].utteranceText = "private"
        #expect(ContextBuilder.parse("今晚阅读半小时", tasks: rows, now: now).isEmpty)
        let limited = ContextBuilder.parse("帮我往后推半小时", tasks: rows.reversed(), now: now)
        #expect(limited.count == 20 && limited.first?.title == "任务2")
        let encoded = String(decoding: try JSONEncoder().encode(limited), as: UTF8.self)
        #expect(!encoded.contains("private") && !encoded.contains(rows[2].id.uuidString))
        let far = RhythmTask(title: "准备汇报", windowStart: now.addingTimeInterval(36000))
        let selected = ContextBuilder.parse("把准备汇报改到明早", tasks: rows + [far], now: now)
        #expect(selected.map(\.title) == ["准备汇报"])
    }

    @Test func goalsDoNotSendTaskSummaries() {
        let task = RhythmTask(title: "周报")
        let now = Date()
        for request in ["明天下午五点前完成周报", "完成周报，必须在明天17:00前",
                        "finish report by 17:00", "read it next Monday"] {
            #expect(ContextBuilder.parse(request, tasks: [task], now: now).isEmpty)
        }
        #expect(ContextBuilder.parse("完成周报", tasks: [task], now: now).count == 1)
        #expect(ContextBuilder.parse("明天五点前完成周报，然后把周报改到今晚", tasks: [task], now: now).count == 1)
    }

    @Test func eventsOnlyContributeMinimalSummariesForNamedEdits() throws {
        let now = Date()
        let event = RhythmTask(title: "周会", windowStart: now, windowEnd: now.addingTimeInterval(3600),
                               itemType: .event, movePolicy: .fixed)
        event.buddyLocation = "private venue"
        event.notes = "private notes"
        let other = RhythmTask(title: "面试", windowStart: now, itemType: .event)
        let items = [event, other]
        for input in ["开始周会", "完成周会", "帮我往后推半小时", "参加面试"] {
            #expect(ContextBuilder.parse(input, tasks: items, now: now).isEmpty)
        }
        let row = ContextBuilder.parse("把周会改到明天", tasks: items, now: now)
        #expect(row.count == 1 && row.first?.itemType == .event && row.first?.movePolicy == .fixed)
        let encoded = String(decoding: try JSONEncoder().encode(row), as: UTF8.self)
        #expect(encoded.contains("item_type") && encoded.contains("move_policy") && !encoded.contains("private"))
        event.recordEventOutcome(.cancelled, now: now)
        #expect(ContextBuilder.parse("取消周会", tasks: items, now: now).isEmpty)
    }

    @Test func noCompletedOrExternalEvents() {
        let t = RhythmTask(title: "日历会议")
        t.buddyCalendarEntry = true
        let x = RhythmTask(title: "已结束")
        x.complete()
        #expect(ContextBuilder.parse("开始下一项", tasks: [t,x], now: .now).isEmpty)
    }
}
