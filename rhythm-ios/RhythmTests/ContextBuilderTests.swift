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

    @Test func noCompletedOrExternalEvents() {
        let t = RhythmTask(title: "日历会议")
        t.buddyCalendarEntry = true
        let x = RhythmTask(title: "已结束")
        x.complete()
        #expect(ContextBuilder.parse("开始下一项", tasks: [t,x], now: .now).isEmpty)
    }
}
