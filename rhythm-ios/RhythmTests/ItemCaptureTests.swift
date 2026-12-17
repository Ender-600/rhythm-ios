import Foundation
import Testing
@testable import Rhythm

@MainActor
struct ItemCaptureTests {
    private func parse(_ input: String, tasks: [RhythmTask] = []) throws -> [BuddyCaptureDraft] {
        let result = try #require(BuddyLocalParser.parse(input))
        return BuddyCaptureDraft.prepare(result, tasks: tasks)
    }

    @Test func typeAndTimeAreIndependentAcrossTheSameUtterance() throws {
        let rows = try parse("明天下午三点面试，然后五点写周报，然后今晚准备面试，然后周五晚上和朋友吃饭")
        try #require(rows.count == 4)
        #expect(rows.map(\.itemType) == [.event, .task, .task, .event])
        #expect(rows.map(\.movePolicy) == [.fixed, .fixed, .proposeOnly, .fixed])
        #expect(rows.map(\.isInterview) == [true, false, false, false])
        #expect(!rows[0].needsConfirmation && !rows[1].needsConfirmation)
        #expect(rows[3].needsConfirmation && !rows[3].allowedWindows.isEmpty)
        let interview = rows[0].makeTask(transcript: "", seconds: nil)
        #expect(interview.itemType == .event && interview.isValidEventSlot && !interview.buddyInbox)
        #expect(interview.isInterview && !interview.canAutoPlan)
        let writing = rows[1].makeTask(transcript: "", seconds: nil)
        #expect(writing.itemType == .task && writing.movePolicy == .fixed)
    }

    @Test func clearTimeDoesNotResolveAnAmbiguousType() throws {
        var draft = try #require(parse("明天下午三点小王").first)
        #expect(draft.needsConfirmation && draft.start != nil)
        draft.seriesID = UUID()
        draft.selectType(.event)
        #expect(!draft.needsConfirmation && draft.seriesID == nil && draft.movePolicy == .fixed)
        draft.movePolicy = .proposeOnly
        let event = draft.makeTask(transcript: "", seconds: nil)
        #expect(event.itemType == .event && event.movePolicy == .proposeOnly)
        draft.selectType(.task)
        draft.movePolicy = .automatic
        let task = draft.makeTask(transcript: "", seconds: nil)
        #expect(task.itemType == .task && task.canAutoPlan)
    }

    @Test func eventNeedsAnActualSlotAndNeverBecomesAnInboxTask() throws {
        var event = try #require(parse("时间可以调整的会议").first)
        #expect(event.itemType == .event && event.movePolicy == .proposeOnly)
        #expect(event.needsConfirmation && event.needsNewSlot)
        event.selectType(.event)
        #expect(event.needsNewSlot)
        event.start = .now
        #expect(!event.needsNewSlot)
        event.minutes = 0
        #expect(event.needsNewSlot)
    }

    @Test func decoderSupportsLegacyAndTypedRowsAndRejectsAutomaticGrants() throws {
        let json = """
        {"confidence":0.95, "create_tasks":[
          {"title":"航班","schedule_start":"2027-06-01T10:00:00+08:00"},
          {"title":"检票","item_type":"event","move_policy":"proposeOnly","needs_confirmation":true,"is_interview":false},
          {"title":"访谈","item_type":"event","move_policy":"automatic","is_interview":true,"schedule_start":"2027-06-01T15:00:00+08:00"},
          {"title":"准备面试","item_type":"task","move_policy":"automatic","is_interview":true}],
          "update_tasks":[{"action":"task_rescheduled","target_description":"面试","item_type":"event"}]}
        """
        let result = try JSONDecoder().decode(LLMIntentResponse.self, from: Data(json.utf8))
            .toVoiceIntentResult(rawUtterance: "混合录入")
        #expect(result.createIntents.map(\.itemType) == [.event, .event, .event, .task])
        #expect(result.createIntents.map(\.movePolicy) == [.fixed, .proposeOnly, .fixed, .proposeOnly])
        #expect(result.createIntents.map(\.isInterview) == [false, false, true, false])
        #expect(result.createIntents[1].needsConfirmation)
        #expect(result.updateIntents.first?.targetQuery.itemType == .event)
    }

    @Test func onlyExplicitRequestsCanMoveEventsAndTypePolicyArePreserved() throws {
        let now = Date()
        let event = RhythmTask(title: "面试", windowStart: now, windowEnd: now.addingTimeInterval(3600))
        event.itemType = .event
        event.movePolicy = .fixed
        let sameName = RhythmTask(title: "面试")
        sameName.movePolicy = .proposeOnly
        let move = try #require(parse("把面试改到明天下午三点", tasks: [event, sameName]).first)
        #expect(move.targetID == event.id && !move.useSimpleMoveSheet)
        #expect(event.windowStart == now && move.stillTargets(event))
        move.apply(to: event)
        #expect(event.windowStart == move.start && event.movePolicy == .fixed && event.itemType == .event)
        #expect(event.windowDuration == TimeInterval(3600) && sameName.windowStart == nil)
        let delay = try #require(parse("帮我往后推半小时").first)
        #expect(!delay.canTarget(event))
        let again = try #require(parse("把面试改到明天下午五点", tasks: [event]).first)
        event.movePolicy = .proposeOnly
        #expect(!again.stillTargets(event))
        again.apply(to: event)
        #expect(event.windowStart == move.start && event.movePolicy == .proposeOnly)
        event.recordEventOutcome(.cancelled)
        #expect(!again.canTarget(event))
    }

    @Test func eventActionsDoNotCompleteDeleteOrFocusOnTasks() throws {
        let event = RhythmTask(title: "会议", windowStart: .now, windowEnd: .now.addingTimeInterval(3600))
        event.itemType = .event
        for request in ["完成会议", "开始会议", "跳过会议"] {
            let action = try #require(parse(request).first)
            #expect(!action.canTarget(event))
        }
        let cancel = try #require(parse("取消会议", tasks: [event]).first)
        #expect(cancel.opensEvent && cancel.targetID == event.id)
        cancel.apply(to: event)
        #expect(event.eventOutcome == .scheduled && event.status == .notStarted)
    }

    @Test func englishOfflineInputSupportsAppointmentsAndPreparationTasks() throws {
        let result = LLMService().generateFallbackIntentResult(from: "Interview tomorrow at 3pm and prepare for interview and write report tomorrow at 5pm")
        try #require(result.createIntents.count == 3)
        #expect(result.createIntents.map(\.itemType) == [.event, .task, .task])
        #expect(result.createIntents.map(\.movePolicy) == [.fixed, .proposeOnly, .fixed])
        let appointment = try #require(result.createIntents.first?.scheduleWindow?.start)
        #expect(Calendar.current.isDateInTomorrow(appointment))
        #expect(Calendar.current.component(.hour, from: appointment) == 15)
    }
}
