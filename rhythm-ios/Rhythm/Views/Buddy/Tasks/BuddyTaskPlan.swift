import SwiftUI
import SwiftData

/// Stages every change locally. Neither the activity record, the user's buffer
/// preference nor the calendar is touched while a suggestion is being reviewed.
struct BuddyTaskPlan: View {
    enum Source: Equatable {
        case edit, snooze, suggest(Date)
    }

    private enum Phase: Equatable {
        case loading, edit, remove, snooze, custom, preview, conflict, tomorrow, receipt, unavailable

        var title: String {
            switch self {
            case .loading, .preview: "安排预览"
            case .edit: "编辑任务"
            case .remove: "移除任务"
            case .snooze: "稍后再做"
            case .custom: "自定义时间"
            case .conflict: "时间冲突"
            case .tomorrow: "确认改期"
            case .receipt: "已更新"
            case .unavailable: "查看安排"
            }
        }
    }

    private struct Original {
        let start: Date?
        let end: Date?
        let estimate: Int?
        let policy: MovePolicy
        let rawPolicy: String?
        let source: ScheduleSource
        let confirmed: Bool
        let inInbox: Bool
        let snoozes: Int
        let snoozedAt: Date?
        let remember: Bool
        let allowedWindows: [DateInterval]
        let durationIsExplicit: Bool
        let deadline: Date?
        let deadlineIsHard: Bool
        let isInterview: Bool
        let seriesID: UUID?
        let status: TaskStatus

        init(_ item: RhythmTask, remember: Bool) {
            start = item.windowStart
            end = item.windowEnd
            estimate = item.estimatedMinutes
            policy = item.movePolicy
            rawPolicy = item.movePolicyRaw
            source = item.scheduleSource
            confirmed = item.buddyConfirmed
            inInbox = item.buddyInbox
            snoozes = item.snoozeCount
            snoozedAt = item.lastSnoozedAt
            self.remember = remember
            allowedWindows = item.allowedWindows
            durationIsExplicit = item.durationIsExplicit
            deadline = item.deadline
            deadlineIsHard = item.deadlineIsHard
            isInterview = item.isInterview
            seriesID = item.seriesID
            status = item.status
        }

        var range: String {
            guard let start else { return "待安排" }
            let until = end ?? start.addingTimeInterval(Double(estimate ?? 30) * 60)
            return BuddyTaskDate.range(start, until)
        }

        func restore(_ item: RhythmTask) {
            item.windowStart = start
            item.windowEnd = end
            item.movePolicyRaw = rawPolicy
            item.scheduleSource = source
            item.buddyConfirmed = confirmed
            item.buddyInbox = inInbox
            item.estimatedMinutes = estimate
            item.snoozeCount = snoozes
            item.lastSnoozedAt = snoozedAt
            item.allowedWindows = allowedWindows
            item.durationIsExplicit = durationIsExplicit
        }
    }

    let item: RhythmTask
    let source: Source
    @Environment(BuddyStore.self) private var store
    @Query private var tasks: [RhythmTask]

    @State private var phase = Phase.loading
    @State private var history: [Phase] = []
    @State private var original: Original?
    @State private var name = ""
    @State private var notes = ""
    @State private var minutes = ""
    @State private var priority: TaskPriority = .normal
    @State private var pinned = false
    @State private var allowAutomatic = false
    @State private var scheduled = true
    @State private var start = Date()
    @State private var end = Date()
    @State private var baseline = Date()
    @State private var choice: SnoozeOption?
    @State private var remember = true
    @State private var requestedMove = false
    @State private var interview = false
    @State private var restRequest: RestRequest?
    @State private var memoryRevision: UUID?
    @State private var usedPreferences: [UUID] = []
    @State private var proposalAnchor: Date?
    @State private var proposalIssue: AutoPlanIssue?
    @State private var selectedSeries: UUID?
    @State private var decisionID = UUID()
    @State private var learnedMinutes: Int?
    @State private var greetingID: UUID?
    @State private var collision: BuddyBusyTime?
    @State private var alternative: Date?
    @State private var issue = ""
    @State private var explanation = ""

    private let cal = Calendar.current
    private let stamp: BuddyTaskDate.Type = BuddyTaskDate.self

    private var targetMinutes: Int { max(1, Int((end.timeIntervalSince(start) / 60).rounded())) }
    private var schedulingFromInbox: Bool { original?.start == nil || original?.inInbox == true }
    private var reflectsPreference: Bool {
        if case .suggest = source { return !schedulingFromInbox && !requestedMove }
        return false
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            BuddyTaskBody {
                switch phase {
                case .loading: ProgressView()
                case .edit: editForm
                case .remove: confirmation
                case .snooze: snoozeOptions
                case .custom: customForm
                case .preview: preview
                case .conflict: conflict
                case .tomorrow, .receipt: receipt
                case .unavailable: unavailable
                }
                if !issue.isEmpty {
                    Text(issue).font(.subheadline.weight(.medium)).foregroundStyle(Color.red)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityLabel("无法保存，" + issue)
                }
            }
            .id(phase)
            BuddyTaskActions { buttons }
        }
        .onAppear { if phase == .loading { initialize() } }
    }

    private var header: some View {
        HStack {
            BuddyCircle("chevron.left", "返回", action: back)
            Spacer()
            if phase == .edit {
                BuddyCircle("trash", "删除任务") { move(.remove) }
            }
        }
        .foregroundStyle(BuddyStyle.ink)
        .overlay { Text(phase.title).font(.headline) }
        .padding(.horizontal, 22).padding(.vertical, 7)
    }

    @ViewBuilder private var buttons: some View {
        switch phase {
        case .loading:
            EmptyView()
        case .edit:
            BuddyPrimary("保存更改", icon: "checkmark", action: submitEdit)
                .accessibilityIdentifier("task.save")
            BuddySecondary("取消", action: back)
        case .remove:
            Button { store.remove(item) } label: {
                Text("确认删除").font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 58)
                    .foregroundStyle(.white)
                    .background(Color(red: 0.75, green: 0.22, blue: 0.12), in: Capsule())
            }
            BuddySecondary("保留任务", action: back)
        case .snooze:
            BuddyPrimary("自己选时间", icon: "clock") {
                setSlot(baseline.addingTimeInterval(1_800), minutes: item.buddyDurationMinutes)
                choice = nil
                move(.custom)
            }
        case .custom:
            BuddyPrimary("预览调整", action: submitCustom)
            BuddySecondary("取消", action: back)
        case .preview:
            BuddyPrimary(schedulingFromInbox ? "加入日程" : "就这样调整", icon: "checkmark", action: apply)
                .accessibilityIdentifier("task.confirm")
            BuddySecondary(schedulingFromInbox ? "再想想" : "保留原安排", action: rejectSuggestion)
        case .conflict:
            if let alternative {
                BuddyPrimary("采用 \(shortLabel(alternative)) 的安排") {
                    setSlot(alternative, minutes: targetMinutes)
                    apply()
                }.accessibilityIdentifier("task.alternative")
            }
            BuddySecondary("自己选时间") {
                if let alternative { setSlot(alternative, minutes: targetMinutes) }
                move(.custom)
            }
        case .tomorrow:
            BuddyPrimary("确认调整", action: apply)
            BuddySecondary("保留原安排", action: rejectSuggestion)
        case .receipt:
            BuddyPrimary("查看日程") { store.showCalendar(start) }
            BuddySecondary("撤销调整", action: undo)
        case .unavailable:
            if item.status != .done {
                BuddyPrimary("手动设置时间") {
                    if source == .edit { back() }
                    else { store.push(.edit(item.id)) }
                }
            }
            BuddySecondary("返回", action: back)
        }
    }

    // MARK: - Navigation and validation

    private func move(_ next: Phase) {
        issue = ""
        if phase != next && phase != .loading { history.append(phase) }
        phase = next
        if next == .preview || next == .tomorrow {
            decisionID = UUID()
            recordProposal()
        }
    }

    private func recordProposal() {
        let fromHistory = learnedMinutes != nil
        let source: FeedbackService.EstimateSource = fromHistory ? .history : (item.durationIsExplicit ? .explicit : .fallback)
        store.feedback.propose(id: decisionID, taskID: item.id, previousStart: item.windowStart,
            proposedStart: start, minutes: targetMinutes, preferenceIDs: usedPreferences,
            interactionID: restRequest?.interactionID, source: source)
    }

    private func rejectSuggestion() {
        store.feedback.respond(id: decisionID, taskID: item.id, accepted: false, appliedStart: nil)
        store.back()
    }

    private func back() {
        issue = ""
        if phase == .receipt { store.showCalendar(start) }
        else if let last = history.popLast() { phase = last }
        else { store.back() }
    }

    private func initialize() {
        original = Original(item, remember: store.remember)
        remember = store.remember
        interview = item.isInterview
        selectedSeries = item.seriesID
        memoryRevision = store.memory.revision
        name = item.title
        notes = item.notes ?? ""
        priority = item.priority
        pinned = item.movePolicy == .fixed
        allowAutomatic = item.movePolicy == .automatic && !item.buddyInbox
        minutes = String(item.buddyDurationMinutes)
        baseline = max(item.windowStart ?? .distantPast, BuddyAvailability.roundedUp(.now))
        scheduled = item.windowStart != nil
        setSlot(item.windowStart ?? baseline, minutes: item.buddyDurationMinutes)
        if source == .edit {
            move(.edit)
            return
        }
        guard item.status != .done, !pinned else {
            unavailableReason(item.status == .done ? "这件事已经完成了。" : "这件事的时间已固定。可以手动编辑，或先解除固定。")
            return
        }
        if source == .snooze {
            move(.snooze)
            return
        }
        guard case .suggest(let date) = source else { return }
        // A proposed move from dictation already has a time chosen by the user.
        // Keep it exact even outside of the automatic planning window.
        if case .proposal(_, _, true)? = store.path.last {
            requestedMove = true
            setSlot(date, minutes: item.buddyDurationMinutes)
            if !showConflictIfNeeded(schedule(from: date)) { move(.preview) }
            return
        }
        if let rest = store.memory.rest, rest.targetID == item.id, rest.expiresAt > Date.now {
            restRequest = rest
            store.memory.rest = nil
            remember = false
        }
        guard store.flexible else {
            unavailableReason("灵活排程已关闭。可以手动设定时间，也可以先在设置中开启。")
            return
        }
        let earliest = max(date, BuddyAvailability.roundedUp(.now))
        let available = schedule(from: earliest)
        if !schedulingFromInbox {
            // The greeting belongs to the previous activity, not the task being moved.
            if case .chat(let id, _)? = store.path.dropLast().last {
                greetingID = id
            } else {
                greetingID = BuddyDecisions.recent(tasks, now: .now)?.id
            }
            setSlot(earliest, minutes: item.buddyDurationMinutes)
            if showConflictIfNeeded(available) { return }
        }
        if schedulingFromInbox && !item.durationIsExplicit {
            learnedMinutes = store.feedback.estimate(seriesID: item.seriesID)
        }
        let proposal = available.proposal(from: earliest, minutes: learnedMinutes ?? item.buddyDurationMinutes, preserveStart: !schedulingFromInbox)
        guard let proposed = proposal.windowStart else {
            unavailableReason(proposal.issue == .deadlineConflict ? "截止前没有完整空档，请修改条件。" : "允许的时间里没有足够长的空档。")
            return
        }
        proposalAnchor = earliest
        usedPreferences = proposal.preferenceIDs
        proposalIssue = proposal.issue
        setSlot(proposed, minutes: learnedMinutes ?? item.buddyDurationMinutes)
        move(.preview)
    }

    private func unavailableReason(_ message: String) {
        explanation = message
        move(.unavailable)
    }

    private func schedule(from date: Date) -> BuddyAvailability {
        BuddyAvailability(store: store, tasks: tasks, from: date, excluding: item.id)
    }

    private func setSlot(_ date: Date, minutes: Int) {
        start = date
        end = date.addingTimeInterval(Double(minutes) * 60)
    }

    private func shortLabel(_ date: Date) -> String {
        (cal.isDateInToday(date) ? "" : stamp.day(date) + " ") + stamp.clock(date)
    }

    private func showConflictIfNeeded(_ available: BuddyAvailability) -> Bool {
        guard let overlap = available.conflict(start: start, end: end) else { return false }
        collision = overlap
        alternative = available.available(from: max(start, .now), minutes: targetMinutes)
        move(.conflict)
        return true
    }

    private func choose(_ date: Date, option: SnoozeOption) {
        proposalAnchor = nil
        usedPreferences = []
        choice = option
        setSlot(date, minutes: item.buddyDurationMinutes)
        guard !showConflictIfNeeded(schedule(from: start)) else { return }
        move(option == .tomorrow ? .tomorrow : .preview)
    }

    private func submitCustom() {
        guard end > start, end.timeIntervalSince(start) <= 86_400 else {
            issue = "请设置 1 分钟到 24 小时内的时段。"
            return
        }
        guard start >= (cal.dateInterval(of: .minute, for: .now)?.start ?? Date.now) else {
            issue = "请选还没过去的时间。"
            return
        }
        choice = nil
        proposalAnchor = nil
        restRequest = nil
        usedPreferences = []
        guard !showConflictIfNeeded(schedule(from: start)) else { return }
        move(.preview)
    }

    private func submitEdit() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { issue = "写个任务名称吧。"; return }
        guard let duration = Int(minutes), (1...1_440).contains(duration) else {
            issue = "时长应在 1 到 1440 分钟之间。"
            return
        }
        name = trimmed
        setSlot(start, minutes: duration)
        apply()
    }

    private func logChange(from previousStart: Date?, until previousEnd: Date?, restored: Bool = false) {
        let change = TaskScheduleChange(
            changeType: restored ? .restored : source == .snooze ? .snoozed : .rescheduled,
            previousWindowStart: previousStart,
            previousWindowEnd: previousEnd,
            newWindowStart: item.windowStart,
            newWindowEnd: item.windowEnd,
            snoozeOption: restored ? nil : choice
        )
        store.context.insert(change)
        change.task = item
    }

    private func apply() {
        guard let original else { return }
        let isEdit = source == .edit
        let hasSlot = !isEdit || scheduled
        let changed = hasSlot && (start != original.start || targetMinutes != item.buddyDurationMinutes)
        guard item.itemType == .task, item.movePolicy == original.policy,
              item.windowStart == original.start, item.windowEnd == original.end,
              item.scheduleSource == original.source, item.status == original.status,
              item.allowedWindows == original.allowedWindows, item.deadline == original.deadline,
              item.deadlineIsHard == original.deadlineIsHard, item.isInterview == original.isInterview,
              item.seriesID == original.seriesID, item.durationIsExplicit == original.durationIsExplicit,
              item.buddyConfirmed == original.confirmed, item.estimatedMinutes == original.estimate,
              (isEdit || memoryRevision == store.memory.revision) else {
            store.back()
            store.toast("安排已经变化，请重新确认。")
            return
        }
        if !isEdit && (item.movePolicy == .fixed || item.status == .done) {
            unavailableReason("任务状态已经变化，请回到详情重新查看。")
            return
        }
        if changed {
            if item.deadlineIsHard, let due = item.deadline, end > due {
                issue = "无法在截止前完成，请另选时间。"
                return
            }
            if let request = restRequest {
                guard request.expiresAt > .now, let activity = store.task(request.activityID),
                      activity.isInterview, let end = activity.confirmedActivityEnd, end == request.confirmedEnd else {
                    unavailableReason("这条休息建议已失效，请重新查看日程。")
                    return
                }
            }
            if let anchor = proposalAnchor {
                if schedulingFromInbox && !item.durationIsExplicit && store.feedback.estimate(seriesID: item.seriesID) != learnedMinutes {
                    unavailableReason("历史估时有变化，请重新查看建议。")
                    return
                }
                let refreshed = schedule(from: anchor).proposal(from: anchor, minutes: targetMinutes, preserveStart: !schedulingFromInbox)
                guard store.flexible, refreshed.windowStart == start, refreshed.preferenceIDs == usedPreferences,
                      start >= (cal.dateInterval(of: .minute, for: .now)?.start ?? Date.now) else {
                    unavailableReason("可用时间或偏好已经改变，请重新选择。")
                    return
                }
            }
            if showConflictIfNeeded(schedule(from: start)) { return }
            if !item.allowedWindows.isEmpty && !item.allowedWindows.contains(where: { $0.start <= start && end <= $0.end }) {
                // Only an explicit user edit can replace an earlier time restriction.
                guard isEdit || source == .snooze || requestedMove else {
                    unavailableReason("这项安排超出了你指定的时段。")
                    return
                }
                item.allowedWindows = []
            }
            if targetMinutes != item.buddyDurationMinutes && learnedMinutes == nil { item.durationIsExplicit = true }
        }
        if isEdit {
            item.title = name
            item.notes = notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : notes
            item.priority = priority
            item.isInterview = interview
            item.seriesID = selectedSeries
            if Int(minutes) != item.buddyDurationMinutes { item.durationIsExplicit = true }
        }
        if source == .snooze {
            item.snoozeCount += 1
            item.lastSnoozedAt = Date()
        }
        // Editing a title or note must not pin an automatic placement or invent an end time.
        if changed || !isEdit {
            item.windowStart = start
            item.windowEnd = end
            item.estimatedMinutes = targetMinutes
            logChange(from: original.start, until: original.end)
        } else if !hasSlot {
            item.estimatedMinutes = targetMinutes
        }
        let chosen: MovePolicy = pinned ? .fixed : (allowAutomatic ? .automatic : .proposeOnly)
        if hasSlot && (changed || !isEdit || chosen != original.policy) {
            item.buddyInbox = false
            // A confirmed one-off move is protected against immediate background replanning.
            item.movePolicy = isEdit ? chosen : .proposeOnly
        }
        guard store.save([item]) else { return }
        if changed {
            if !store.feedback.decisions.contains(where: { $0.id == decisionID }) {
                store.feedback.propose(id: decisionID, taskID: item.id, previousStart: original.start,
                    proposedStart: start, minutes: targetMinutes, preferenceIDs: usedPreferences,
                    interactionID: restRequest?.interactionID, source: .explicit)
            }
            store.feedback.respond(id: decisionID, taskID: item.id, accepted: true, appliedStart: start, appliedMinutes: targetMinutes)
        }
        if requestedMove {
            store.captureDraft = ""
            store.confirmedChatMove = item.id
        }
        if source == .snooze {
            let option = choice ?? .custom(Int(start.timeIntervalSinceNow / 60))
            store.eventLogService.logTaskSnoozed(item, option: option, newTime: start)
        } else if changed {
            store.eventLogService.logTaskRescheduled(item)
        }
        store.memory.recordUse(usedPreferences, at: .now)
        if let rest = restRequest {
            if remember { store.memory.confirm(minutes: rest.minutes, source: .restPreview) }
            store.lastGreeting = rest.activityID.uuidString
        } else if reflectsPreference {
            store.remember = remember
            if let greetingID { store.lastGreeting = greetingID.uuidString }
        }
        if isEdit {
            store.back()
            store.toast("已保存修改")
        } else {
            move(.receipt)
        }
    }

    private func undo() {
        guard let original else { return }
        guard item.windowStart == start, item.windowEnd == end,
              item.itemType == .task, item.status == original.status, item.movePolicy == .proposeOnly,
              store.feedback.decisions.contains(where: { $0.taskID == item.id && $0.id == decisionID && $0.active }) else {
            store.toast("安排已经变动，无法撤销。")
            return
        }
        let previousStart = item.windowStart, previousEnd = item.windowEnd
        original.restore(item)
        logChange(from: previousStart, until: previousEnd, restored: true)
        guard store.save([item]) else { return }
        store.eventLogService.logTaskRescheduled(item)
        store.feedback.undo(taskID: item.id, decisionID: decisionID)
        if reflectsPreference && restRequest == nil { store.remember = original.remember }
        if let old = original.start { store.showCalendar(old) }
        else { store.home(); store.push(.inbox) }
        let retained = original.start == nil && item.appleCalendarEventIdentifier != nil
        store.toast(retained ? "已回到待安排，系统日历保留原记录" : "已撤销调整")
    }
}

private extension BuddyTaskPlan {
    @ViewBuilder var editForm: some View {
        VStack(alignment: .leading, spacing: 11) {
            BuddyTaskHeading(title: "任务信息", detail: scheduled ? stamp.full(start) : "还没有安排时间")
            editField("任务名称") {
                TextField("想做什么？", text: $name)
                    .submitLabel(.done).accessibilityLabel("任务名称")
                    .accessibilityIdentifier("task.name")
            }
            if original?.start == nil {
                Toggle("安排时间", isOn: $scheduled)
                    .tint(BuddyStyle.ink).padding(.horizontal, 10)
            }
            if scheduled {
                DatePicker("日期", selection: $start, displayedComponents: .date)
                    .font(.subheadline.weight(.medium)).padding(.horizontal, 10)
            }
            HStack(spacing: 10) {
                if scheduled {
                    editField("开始时间") {
                        DatePicker("开始时间", selection: $start, displayedComponents: .hourAndMinute)
                            .labelsHidden().datePickerStyle(.compact)
                    }
                }
                editField("时长（分钟）") {
                    TextField("30", text: $minutes)
                        .keyboardType(.numberPad).accessibilityLabel("时长（分钟）")
                }
            }
            if original?.isInterview == true {
                Toggle("保留原面试标记", isOn: $interview).tint(BuddyStyle.ink)
                    .accessibilityIdentifier("task.interview")
            }
            if store.feedback.historyEnabled && item.status != .done { BuddySeriesPicker(selection: $selectedSeries) }
            label("优先级")
            HStack(spacing: 8) {
                ForEach([TaskPriority.low, .normal, .urgent], id: \.self) { level in
                    Button { priority = level } label: {
                        Text(level == .low ? "从容" : level == .normal ? "普通" : "优先")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .foregroundStyle(priority == level ? Color.white : BuddyStyle.ink)
                            .background(priority == level ? BuddyStyle.ink : Color.white, in: Capsule())
                    }.accessibilityAddTraits(priority == level ? .isSelected : [])
                }
            }
            if scheduled {
                Toggle(isOn: $pinned) {
                    HStack(spacing: 10) {
                        iconBadge("lock")
                        VStack(alignment: .leading, spacing: 3) {
                            Text("固定此时段").font(.headline)
                            Text("自动排程不会移动它").font(.footnote).foregroundStyle(BuddyStyle.muted)
                        }
                    }
                }.tint(BuddyStyle.ink).padding(13).buddyPaper()
                if !pinned && item.status == .notStarted && (store.flexible || allowAutomatic) {
                    Toggle(isOn: $allowAutomatic) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("允许自动调整时间").font(.headline)
                            Text(allowAutomatic ? "排程开启时，可在允许范围内自动改期。" : "每次改期都需要你确认。")
                                .font(.footnote).foregroundStyle(BuddyStyle.muted)
                        }
                    }.tint(BuddyStyle.ink).padding(13).buddyPaper().accessibilityIdentifier("task.allowAutomatic")
                }
            }
            label("备注")
            TextField("最小的一步是什么？", text: $notes, axis: .vertical)
                .lineLimit(2...5).accessibilityLabel("备注")
                .padding(.horizontal, 16).padding(.vertical, 12).buddyCard()
        }
    }

    func editField<Content: View>(_ title: String, @ViewBuilder field: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.footnote).foregroundStyle(BuddyStyle.muted)
            field().font(.headline).frame(minHeight: 28)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 15).padding(.vertical, 11).buddyCard()
    }

    func iconBadge(_ symbol: String) -> some View {
        Image(systemName: symbol).font(.system(size: 18)).frame(width: 38, height: 38)
            .background(BuddyStyle.lemon, in: RoundedRectangle(cornerRadius: 13))
    }

    func label(_ title: String) -> some View {
        Text(title).font(.subheadline.weight(.semibold))
            .foregroundStyle(BuddyStyle.muted).frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder var confirmation: some View {
        Spacer(minLength: 12)
        BuddyTaskStamp(symbol: "trash", title: "删除这项任务？", message: "删除后会从日程和任务列表中移除。")
        BuddyTaskSummary(item: item)
        BuddyTaskTip(symbol: "clock.arrow.circlepath", text: "确认删除后，仍可在回执中撤销。")
        Spacer(minLength: 40)
    }

    @ViewBuilder var snoozeOptions: some View {
        BuddyTaskHeading(title: "留出一点时间", detail: "选择新的开始时间，确认前不会生效。")
        BuddyTaskSummary(item: item)
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                preset("15 分钟后", 15, .fifteenMinutes)
                preset("30 分钟后", 30, .thirtyMinutes)
            }
            HStack(spacing: 10) {
                preset("1 小时后", 60, .oneHour)
                preset("2 小时后", 120, .twoHours)
            }
            VStack(spacing: 0) {
                if let evening = cal.date(bySettingHour: 19, minute: 0, second: 0, of: .now),
                   cal.isDateInToday(baseline), baseline < evening {
                    laterRow("今晚", "moon", evening, .tonight)
                    Divider()
                }
                if let next = cal.date(byAdding: .day, value: 1, to: baseline) {
                    let minute = max(store.openMinute, 540)
                    if let morning = cal.date(bySettingHour: minute / 60, minute: minute % 60, second: 0, of: next) {
                        let title = cal.isDateInTomorrow(morning) ? (minute < 720 ? "明天上午" : "明天") : "次日 · " + stamp.monthDay(morning)
                        laterRow(title, "sun.max", morning, .tomorrow)
                    }
                }
            }.padding(.horizontal, 16).buddyPaper()
        }
        Spacer(minLength: 0)
    }

    func preset(_ title: String, _ offset: Int, _ option: SnoozeOption) -> some View {
        let date = baseline.addingTimeInterval(Double(offset) * 60)
        return Button { choose(date, option: option) } label: {
            VStack(alignment: .leading, spacing: 7) {
                Text(title).font(.headline)
                Text(shortLabel(date) + " 开始")
                    .font(.footnote).foregroundStyle(BuddyStyle.muted)
                    .lineLimit(2).minimumScaleFactor(0.8)
            }
            .padding(15).frame(maxWidth: .infinity, minHeight: 80, alignment: .leading)
            .buddyCard(offset == 15 ? BuddyStyle.lemon : .white)
        }.accessibilityIdentifier("task.postpone.\(offset)")
    }

    func laterRow(_ title: String, _ icon: String, _ time: Date, _ option: SnoozeOption) -> some View {
        Button { choose(time, option: option) } label: {
            HStack(spacing: 12) {
                iconBadge(icon)
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(.headline)
                    Text(stamp.clock(time)).font(.subheadline).foregroundStyle(BuddyStyle.muted)
                }
                Spacer()
                Image(systemName: "chevron.right").font(.footnote).foregroundStyle(BuddyStyle.muted)
            }.frame(minHeight: 72).contentShape(Rectangle())
        }
    }

    @ViewBuilder var customForm: some View {
        BuddyTaskHeading(title: "换个时段", detail: stamp.full(start))
        BuddyTaskSummary(item: item)
        DatePicker("日期", selection: Binding(get: { start }, set: {
            setSlot($0, minutes: targetMinutes)
        }), displayedComponents: .date)
            .font(.subheadline.weight(.medium)).padding(.horizontal, 15)
        HStack(spacing: 10) {
            editField("开始") {
                DatePicker("开始", selection: Binding(get: { start }, set: {
                    setSlot($0, minutes: targetMinutes)
                }), displayedComponents: .hourAndMinute)
                    .labelsHidden()
            }
            editField(cal.isDate(start, inSameDayAs: end) ? "结束" : "结束 · 次日") {
                DatePicker("结束", selection: Binding(get: { end }, set: setEndTime), displayedComponents: .hourAndMinute)
                    .labelsHidden()
            }
        }
        let others = tasks.filter {
            $0.id != item.id && $0.isActiveItem && $0.windowStart.map { cal.isDate($0, inSameDayAs: start) } == true
        }.sorted { ($0.windowStart ?? .distantFuture) < ($1.windowStart ?? .distantFuture) }
        if !others.isEmpty {
            label("当天其他安排")
            VStack(spacing: 0) {
                ForEach(others) { other in
                    HStack(spacing: 12) {
                        Image(systemName: "calendar").foregroundStyle(BuddyStyle.purple)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(other.title).font(.headline)
                            Text(stamp.summary(other)).font(.subheadline).foregroundStyle(BuddyStyle.muted)
                        }
                        Spacer()
                        if other.movePolicy == .fixed { Image(systemName: "lock").foregroundStyle(BuddyStyle.purple) }
                    }.padding(.vertical, 13)
                    if other.id != others.last?.id { Divider() }
                }
            }.padding(.horizontal, 16).buddyPaper()
        }
        BuddyTaskTip(symbol: "checkmark.shield", text: "如果新时间有冲突，会先提供其他空档。")
        Spacer(minLength: 0)
    }

    func setEndTime(_ time: Date) {
        let hour = cal.component(.hour, from: time)
        let minute = cal.component(.minute, from: time)
        guard let sameDay = cal.date(bySettingHour: hour, minute: minute, second: cal.component(.second, from: start), of: start) else { return }
        if cal.isDate(sameDay, equalTo: start, toGranularity: .minute) { end = start }
        else if sameDay > start { end = sameDay }
        else { end = cal.date(byAdding: .day, value: 1, to: sameDay) ?? time }
    }
}

private extension BuddyTaskPlan {
    var question: String {
        if let rest = restRequest { return "面试后先歇 \(rest.minutes) 分钟，怎么样？" }
        if !usedPreferences.isEmpty { return "按你的偏好，面试后留出休息时间。" }
        if schedulingFromInbox { return "这里刚好有空！" }
        guard reflectsPreference, case .suggest(let requested) = source else { return "换到这个时间，怎么样？" }
        guard start == requested else { return "下一个空档在这里，怎么样？" }
        let delay = original?.remember == true ? store.bufferMinutes : 15
        return "多歇 \(delay) 分钟再开始吧？"
    }

    @ViewBuilder var preview: some View {
        Spacer(minLength: 0)
        BuddyHint(question)
        Spacer(minLength: 0)
        VStack(alignment: .leading, spacing: 15) {
            Label(name, systemImage: "square.and.pencil").font(.title3.weight(.semibold))
            Divider()
            if let original, !schedulingFromInbox {
                shift("原来", original.range, before: true)
            }
            shift(schedulingFromInbox ? "建议" : "现在", stamp.range(start, end), before: false)
        }.frame(maxWidth: .infinity, alignment: .leading).padding(22).buddyPaper()
        if let fixed = nextFixed, let time = fixed.windowStart {
            Button {
                if fixed.itemType == .event { store.showEvent(fixed) }
                else { store.push(.detail(fixed.id)) }
            } label: {
                HStack(spacing: 7) {
                    Image(systemName: "lock")
                    Text("\(stamp.clock(time)) \(fixed.title)保持不变")
                    Image(systemName: "chevron.right")
                }
                .font(.subheadline.weight(.medium))
                .foregroundStyle(BuddyStyle.muted).frame(minHeight: 44)
            }
        }
        Spacer(minLength: 0)
        if let learnedMinutes {
            Text("同系列最近三次有效用时的中位数为 \(learnedMinutes) 分钟。").font(.footnote)
        }
        if proposalIssue == .late || (item.deadline.map { end > $0 } ?? false) {
            Text("此安排会超过原定截止时间").font(.footnote).foregroundStyle(.orange)
        }
        if let rest = restRequest {
            Toggle("以后面试后也留 \(rest.minutes) 分钟", isOn: $remember)
                .tint(BuddyStyle.ink).padding(18).buddyPaper()
                .accessibilityIdentifier("plan.rememberInterview")
            Text("关闭时只调整这一次，已有偏好保持不变。").font(.footnote)
        } else if reflectsPreference {
            Toggle(isOn: $remember) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("记住我的偏好").font(.headline)
                    Text("结束后多留 \(store.bufferMinutes) 分钟休息")
                        .font(.footnote).foregroundStyle(BuddyStyle.muted)
                }
            }.tint(BuddyStyle.ink).padding(18).buddyPaper()
        }
        Spacer(minLength: 0)
    }

    var nextFixed: RhythmTask? {
        tasks.filter { task in
            guard let begins = task.windowStart else { return false }
            return task.id != item.id && (task.movePolicy == .fixed || task.itemType == .event) && task.isActiveItem &&
                cal.isDate(begins, inSameDayAs: start) && begins >= start
        }.min { ($0.windowStart ?? .distantFuture) < ($1.windowStart ?? .distantFuture) }
    }

    func shift(_ label: String, _ value: String, before: Bool) -> some View {
        HStack(spacing: 12) {
            Text(label).font(.footnote.weight(.semibold)).padding(8)
                .background(before ? BuddyStyle.paper.opacity(0.68) : BuddyStyle.lemon, in: RoundedRectangle(cornerRadius: 11))
            Text(value)
                .strikethrough(before)
                .font(.system(size: before ? 20 : 25, weight: .bold))
                .monospacedDigit().minimumScaleFactor(0.72).lineLimit(2)
                .foregroundStyle(before ? BuddyStyle.muted : BuddyStyle.ink)
        }
    }

    @ViewBuilder var conflict: some View {
        BuddyTaskHeading(title: "时间撞上啦", detail: "优先保留已有日程，换到下一个空档。")
        if let collision {
            HStack(spacing: 10) {
                clashCard("想要安排", title: name, from: start, to: end, busy: false)
                clashCard("已有安排", title: collision.title, from: collision.start, to: collision.end, busy: true)
            }
        }
        if let alternative {
            label("建议改到").padding(.top, 12)
            BuddyTaskSummary(item: item, name: name, time: stamp.range(alternative, alternative.addingTimeInterval(end.timeIntervalSince(start))))
            BuddyTaskTip(symbol: "clock", text: "留出 5 分钟过渡，仍然保留 \(targetMinutes) 分钟。")
        } else {
            BuddyTaskTip(symbol: "clock", text: "未来七天没有足够长的空档，可以手动选时间。")
        }
        Spacer(minLength: 0)
    }

    func clashCard(_ caption: String, title: String, from: Date, to: Date, busy: Bool) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 5) {
                if busy { Image(systemName: "lock") }
                Text(caption)
            }.font(.footnote)
            Text(title).font(.headline).lineLimit(3)
            Text(stamp.range(from, to)).font(.subheadline).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, minHeight: 84, alignment: .leading)
        .padding(16)
        .buddyCard(busy ? BuddyStyle.lemon : .white)
    }

    @ViewBuilder var receipt: some View {
        let applied = phase == .receipt
        Spacer(minLength: 10)
        BuddyTaskStamp(
            symbol: applied ? "checkmark" : "calendar",
            title: applied ? "安排好了" : "改到\(stamp.day(start))吗？",
            message: applied ? "可以回到日程，也可以撤销这次修改。" : "只移动这一项，不改变任务时长。"
        )
        VStack(spacing: 14) {
            Text(name).font(.headline)
            if let original, original.start != nil {
                Text(original.range).strikethrough().foregroundStyle(BuddyStyle.muted)
            }
            Text(stamp.range(start, end)).font(.title2.bold()).monospacedDigit().minimumScaleFactor(0.78)
        }.multilineTextAlignment(.center)
            .frame(maxWidth: .infinity).padding(26).buddyCard(BuddyStyle.lemon)
        if applied && schedulingFromInbox && item.appleCalendarEventIdentifier != nil {
            BuddyTaskTip(symbol: "calendar", text: "已导出到系统日历。撤销时系统日历仍会保留这条记录。")
        } else {
            BuddyTaskTip(symbol: "lock", text: "其他安排保持原来的时间。")
        }
        Spacer(minLength: 14)
    }

    @ViewBuilder var unavailable: some View {
        Spacer()
        BuddyHint(explanation)
        Spacer()
    }
}
