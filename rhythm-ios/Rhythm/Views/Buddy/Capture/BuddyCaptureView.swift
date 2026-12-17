import SwiftUI
import SwiftData
import AVFAudio

struct BuddyCaptureView: View {
    let voice: Bool

    @Environment(BuddyStore.self) private var store
    @Environment(CaptureShortcutRouter.self) private var shortcuts
    @Environment(\.scenePhase) private var scenePhase
    @Query(sort: \RhythmTask.windowStart) private var tasks: [RhythmTask]

    private enum Step {
        case compose, listening, parsing, review, edit(Int), choose(Int)
        case interrupted(String)
        case conflict(BuddyCaptureDraft.Conflict)

        var title: String {
            switch self {
            case .compose: "快速添加"
            case .listening: "语音记录"
            case .parsing: "整理日程"
            case .review: "确认日程"
            case .edit: "修正识别"
            case .choose: "确认对象"
            case .interrupted: "语音输入"
            case .conflict: "时间冲突"
            }
        }
    }

    @State private var started = false
    @State private var step: Step = .compose
    @State private var text = ""
    @State private var priorText = ""
    @State private var drafts: [BuddyCaptureDraft] = []
    @State private var operation: Task<Void, Never>?
    @State private var listening = false
    @State private var finishing = false
    @State private var seconds: TimeInterval?
    @State private var pendingRemoval: UUID?
    @State private var busy = false

    private var speech: SpeechService { store.speechService }
    private var selected: [BuddyCaptureDraft] { drafts.filter(\.enabled) }
    private var cleaned: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        VStack(spacing: 0) {
            header
            switch step {
            case .compose: composer
            case .listening:
                BuddyListeningPage(speech: speech, recording: listening, finishing: finishing,
                                   finish: finishRecording, cancel: back)
            case .parsing: parsing
            case .review:
                BuddyReviewPage(text: text, drafts: $drafts, edit: edit, confirm: confirm, restart: restart)
                    .onAppear { for draft in drafts { draft.recordPreview(in: store.feedback) } }
            case .edit(let index):
                BuddyCorrectPage(text: text, item: drafts[index], cancel: back) { draft in
                    drafts[index] = draft
                    drafts[index].plan(in: store, tasks: tasks, now: .now)
                    step = .review
                }.id(index)
            case .choose(let index):
                BuddyChoosePage(text: text, draft: drafts[index], tasks: tasks, restart: restart, cancel: back) { task in
                    drafts[index].target(task)
                    step = .review
                    drafts[index].plan(in: store, tasks: tasks, now: .now)
                    if drafts.count == 1, drafts[index].useSimpleMoveSheet,
                       drafts[index].minutes == task.buddyDurationMinutes,
                       let start = drafts[index].start {
                        store.push(.proposal(task.id, start))
                    }
                }
            case .interrupted(let message): interrupted(message)
            case .conflict(let block):
                BuddyCaptureConflictPage(item: drafts[block.index], conflict: block, cancel: back) {
                    step = .edit(block.index)
                } accept: { date in
                    drafts[block.index].start = date
                    drafts[block.index].userSelectedSlot = true
                    drafts[block.index].plan(in: store, tasks: tasks, now: .now)
                    step = .review
                }
            }
        }
        .buddyPage()
        .onChange(of: shortcuts.pendingID) { _, id in
            if id != nil { handleLaunch() }
        }
        .onDisappear {
            operation?.cancel()
            if case .listening = step { stopAndPreserve() }
        }
        .onChange(of: scenePhase, initial: true) { _, phase in
            if phase == .active { handleLaunch() }
            if phase == .background, case .listening = step {
                stopAndPreserve()
                step = .interrupted("录音已暂停，可以继续编辑草稿。")
            }
        }
        .onChange(of: speech.isRecording) { _, active in
            if !active, listening { finishRecording() }
        }
        .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.interruptionNotification)) { event in
            guard listening, !finishing,
                  let raw = event.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
                  AVAudioSession.InterruptionType(rawValue: raw) == .began else { return }
            stopAndPreserve()
            step = .interrupted("录音被打断了。可以再说一次，或继续编辑草稿。")
        }
        .onChange(of: speech.error?.localizedDescription) { _, error in
            guard error != nil, listening else { return }
            stopAndPreserve()
            step = .interrupted("识别中断了。可以重试，或继续编辑草稿。")
        }
        .alert("确认删除这项任务？", isPresented: Binding(
            get: { pendingRemoval != nil },
            set: { if !$0 { pendingRemoval = nil } }
        ), presenting: pendingRemoval) { id in
            Button("保留任务", role: .cancel) {}
            Button("确认删除", role: .destructive) {
                guard let task = store.task(id), let draft = selected.first, draft.stillTargets(task) else {
                    store.toast("任务已变更，请重新确认")
                    return
                }
                store.captureDraft = ""
                store.remove(task)
            }
        } message: { _ in
            Text(selected.first?.title ?? "")
        }
    }

    private func handleLaunch() {
        guard scenePhase == .active, case .capture = store.path.last else { return }
        let first = !started
        if first {
            started = true
            text = store.captureDraft
        }
        guard let action = shortcuts.take(phase: scenePhase) else {
            if first && voice { beginRecording() }
            return
        }

        // Consume even a duplicate while asking for permission, listening or
        // finishing. It must never restart the microphone after the user stops.
        switch step {
        case .compose, .interrupted:
            switch action {
            case .voice:
                beginRecording()
            case .title(let value):
                let title = value.trimmingCharacters(in: .whitespacesAndNewlines)
                if !title.isEmpty, cleaned != title, !cleaned.hasSuffix("\n" + title) {
                    text = cleaned.isEmpty ? title : cleaned + "\n" + title
                }
                step = .compose
            }
        case .listening:
            if case .title = action { store.toast("请先结束当前录音。") }
        default:
            store.toast("请先核对当前安排，或返回输入再录音。")
        }
    }

    private var header: some View {
        Text(step.title)
            .font(.system(size: 18, weight: .semibold))
            .frame(maxWidth: .infinity, minHeight: 46)
            .overlay(alignment: .leading) {
                BuddyCircle("chevron.left", "返回", action: back).accessibilityIdentifier("capture.back")
            }
            .overlay(alignment: .trailing) {
                if case .listening = step {
                    BuddyCircle("keyboard", "切换键盘") {
                        stopAndPreserve()
                        restart()
                    }
                }
            }
            .padding(.horizontal, 21).padding(.vertical, 6)
    }

    private var composer: some View {
        Group {
            BuddyTaskBody {
                BuddyTaskHeading(title: "交给我来记吧", detail: "可以一次说几件事，确认后再加入日程。")
                Spacer(minLength: 0)
                Button(action: beginRecording) {
                    VStack(spacing: 20) {
                        Image(systemName: "waveform")
                            .font(.system(size: 39, weight: .semibold)).foregroundStyle(.white)
                            .frame(width: 108, height: 108).background(BuddyStyle.hot, in: Circle())
                            .padding(12).background(.white.opacity(0.55), in: Circle())
                        Text("点按开始语音").font(.subheadline.weight(.semibold))
                    }
                }.accessibilityIdentifier("capture.microphone")
                Spacer(minLength: 0)
                draftField
                if cleaned.isEmpty {
                    Button {
                        text = "帮我往后推半小时"
                        if let result = BuddyLocalParser.parse(text) { review(result) }
                    } label: {
                        Label("“帮我往后推半小时”", systemImage: "arrow.up.right")
                            .font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 14).frame(minHeight: 44).buddyCard(BuddyStyle.lemon, radius: 18)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityIdentifier("capture.delay")
                }
                BuddyTaskTip(symbol: "lock.shield", text: "预览时会将输入和相关任务或活动摘要发给解析服务。")
            }
            BuddyTaskActions {
                BuddyPrimary("预览安排", action: preview).accessibilityIdentifier("capture.preview")
                BuddySecondary("作为任务放入待安排", action: addToInbox).accessibilityIdentifier("capture.inbox")
            }
        }
    }

    private var draftField: some View {
        TextField("例如，20:00 读书半小时", text: $text, axis: .vertical)
            .textFieldStyle(.plain)
            .autocorrectionDisabled()
            .lineLimit(3...6)
            .padding(16).buddyCard(radius: 26)
            .accessibilityLabel("想安排的事")
            .accessibilityIdentifier("capture.text")
    }

    private var parsing: some View {
        Group {
            BuddyTaskBody {
                Spacer()
                BuddyMascot().frame(width: 136)
                ProgressView("正在整理你的安排…").tint(BuddyStyle.ink)
                BuddyCaptureQuote(text: text)
                Spacer()
            }
            BuddyTaskActions {
                if text.range(of: #"\p{Han}"#, options: .regularExpression) != nil {
                    BuddyPrimary("使用本地识别") {
                        operation?.cancel()
                        if let result = BuddyLocalParser.parse(cleaned) { review(result) } else { restart() }
                    }
                }
                BuddySecondary("返回输入", action: restart)
            }
        }
    }

    @ViewBuilder private func interrupted(_ reason: String) -> some View {
        let disabled = !store.voiceEnabled || speech.permissionStatus == .denied || speech.permissionStatus == .restricted
        BuddyTaskBody {
            BuddyTaskStamp(symbol: "mic.slash", title: disabled ? "语音未开启" : "没听清最后一句", message: reason)
            Text("保留的草稿").font(.subheadline).foregroundStyle(BuddyStyle.muted)
                .frame(maxWidth: .infinity, alignment: .leading)
            draftField
            BuddyTaskTip(symbol: "lock", text: "还没有更改日程。")
            Spacer(minLength: 0)
        }
        BuddyTaskActions {
            BuddyPrimary(disabled ? "前往语音设置" : "再说一次") {
                if disabled { store.push(.permissions) } else { beginRecording() }
            }
            BuddySecondary("改用键盘", action: restart)
        }
    }

    private func back() {
        switch step {
        case .compose:
            store.captureDraft = cleaned
            store.back()
        case .listening:
            stopAndPreserve()
            text = priorText
            if voice && cleaned.isEmpty { store.back() } else { restart() }
        case .choose:
            if drafts.count == 1, drafts.first?.targetID == nil { restart() } else { step = .review }
        case .edit, .conflict: step = .review
        default: restart()
        }
    }

    private func restart() {
        operation?.cancel()
        step = .compose
    }

    private func beginRecording() {
        guard scenePhase == .active, !speech.hasSession else { return }
        priorText = cleaned
        guard store.voiceEnabled else {
            step = .interrupted("可以在权限设置中开启语音，或用键盘记录。")
            return
        }
        step = .listening
        seconds = nil
        operation?.cancel()
        operation = Task {
            await speech.startRecording(locale: Locale(identifier: "zh-CN"))
            guard !Task.isCancelled else { return }
            guard speech.isRecording else {
                step = .interrupted(speech.permissionStatus.canRecord
                    ? "暂时无法录音，请检查麦克风或网络后重试。"
                    : "请允许使用麦克风和语音识别，或改用键盘。")
                return
            }
            store.eventLogService.logVoiceInputStarted()
            listening = true
        }
    }

    private func stopAndPreserve() {
        operation?.cancel()
        finishing = false
        if listening {
            listening = false
            let recognised = speech.currentTranscript
            if !recognised.isEmpty { text = combined(with: recognised) }
            store.eventLogService.logVoiceInputCancelled(duration: speech.recordingDuration)
        }
        speech.cancelRecording()
    }

    private func finishRecording() {
        guard listening, !finishing else { return }
        finishing = true
        operation = Task {
            await speech.finishTranscription()
            guard !Task.isCancelled else { return }
            finishing = false
            reviewTranscript()
        }
    }

    private func reviewTranscript() {
        listening = false
        let spoken = speech.currentTranscript.trimmingCharacters(in: .whitespacesAndNewlines)
        seconds = speech.recordingDuration
        store.eventLogService.logVoiceInputCompleted(duration: speech.recordingDuration, transcriptLength: spoken.count)
        guard !spoken.isEmpty else {
            step = .interrupted("还没有听到内容。可以再说一次，或继续填写草稿。")
            return
        }
        text = combined(with: spoken)
        preview()
    }

    private func combined(with speech: String) -> String {
        priorText.isEmpty ? speech : priorText + "\n" + speech
    }

    private func preview() {
        guard !cleaned.isEmpty else { store.toast("先写一件想做的事"); return }
        step = .parsing
        operation?.cancel()
        let sentence = cleaned
        // ContextBuilder only sends relevant summaries. All target resolution
        // and write permissions are checked again on device.
        let context = tasks.filter(\.isActiveItem)
        operation = Task {
            let result = await LLMService().parseIntents(from: sentence, existingTasks: context)
            guard !Task.isCancelled else { return }
            review(result)
        }
    }

    private func review(_ result: VoiceIntentResult) {
        drafts = BuddyCaptureDraft.prepare(result, tasks: tasks)
        if drafts.isEmpty {
            let create = CreateTaskIntent(title: cleaned, scheduleWindow: nil, deadline: nil, priority: .normal,
                                          note: nil, rawUtterance: cleaned, confidence: 0)
            drafts = [BuddyCaptureDraft(create: create)]
        }
        for i in drafts.indices { drafts[i].plan(in: store, tasks: tasks, now: .now) }
        if drafts.count == 1, drafts[0].intent != nil, drafts[0].targetID == nil {
            step = .choose(0)
        } else {
            step = .review
        }
    }

    private func edit(_ index: Int) {
        step = drafts[index].intent == nil ? .edit(index) : .choose(index)
    }

    private func addToInbox() {
        guard !cleaned.isEmpty else { store.toast("先写一件想做的事"); return }
        let item = RhythmTask(title: cleaned, utteranceText: cleaned)
        item.durationIsExplicit = false
        item.buddyInbox = true
        item.itemType = .task
        item.movePolicy = .proposeOnly
        guard store.save([item], created: true) else { return }
        store.captureDraft = ""
        store.push(.inbox)
        text = ""
    }

    private func confirm() {
        guard case .review = step, !busy, !selected.isEmpty else { return }
        let targetIDs = selected.compactMap(\.targetID)
        guard Set(targetIDs).count == targetIDs.count else {
            store.toast("同一事项有多个操作，请先选择一个")
            return
        }
        var targets: [UUID: RhythmTask] = [:]
        for i in drafts.indices where drafts[i].enabled {
            let draft = drafts[i]
            if draft.intent != nil {
                guard let id = draft.targetID, let target = store.task(id), draft.stillTargets(target) else {
                    step = .choose(i)
                    return
                }
                targets[id] = target
            } else if draft.title.isEmpty || draft.needsConfirmation {
                step = .edit(i)
                return
            }
        }
        if let event = selected.first(where: \.opensEvent) {
            guard selected.count == 1, let id = event.targetID, let target = targets[id] else {
                store.toast("请单独选择这项活动，在详情页确认操作。")
                return
            }
            store.captureDraft = ""
            store.showEvent(target)
            return
        }
        if selected.contains(where: { $0.action == .delete }) {
            guard selected.count == 1 else { store.toast("删除需要逐项确认，请仅勾选要删除的一项"); return }
            pendingRemoval = selected.first?.targetID
            return
        }
        let focus = selected.filter(\.opensFocus)
        guard focus.count < 2 else {
            store.toast("一次只能专注一件事，请选一项开始")
            return
        }
        for i in drafts.indices where drafts[i].enabled {
            let previous = drafts[i]
            drafts[i].plan(in: store, tasks: tasks, now: .now)
            let refreshed = drafts[i]
            if previous.start != refreshed.start || previous.minutes != refreshed.minutes || previous.preferenceIDs != refreshed.preferenceIDs {
                store.toast("空档或偏好有变化，请核对新的建议。")
                return
            }
            guard !refreshed.needsNewSlot else {
                store.toast(refreshed.itemType == .event ? "请为活动选择具体时间。" : "请另选时间，或保留原安排。")
                step = .edit(i)
                return
            }
        }
        if selected.count == 1, let item = selected.first, item.useSimpleMoveSheet, let target = item.targetID, let start = item.start,
           targets[target]?.buddyDurationMinutes == item.minutes {
            store.push(.proposal(target, start))
            return
        }
        if let conflict = BuddyCaptureDraft.conflict(drafts, tasks: tasks, store: store) {
            step = .conflict(conflict)
            return
        }
        busy = true
        defer { busy = false }
        var changed: [RhythmTask] = []
        let edits = selected.filter { !$0.opensFocus }
        for item in edits {
            if let id = item.targetID, let task = targets[id] {
                item.apply(to: task)
                changed.append(task)
            } else {
                let task = item.makeTask(transcript: cleaned, seconds: seconds)
                store.context.insert(task)
                changed.append(task)
            }
        }
        store.clearMessage()
        guard changed.isEmpty || store.save(changed) else { return }
        for draft in drafts where !draft.enabled && draft.itemType == .task {
            store.feedback.respond(id: draft.id, taskID: draft.targetID ?? draft.newTaskID, accepted: false, appliedStart: nil)
        }
        for (draft, task) in zip(edits, changed) {
            draft.recordUpdate(to: task, in: store.eventLogService)
            store.memory.recordUse(draft.preferenceIDs, at: .now)
            if task.itemType == .task && (draft.isMove || draft.action == nil) && draft.start != nil {
                draft.recordPreview(in: store.feedback)
                store.feedback.respond(id: draft.id, taskID: task.id, accepted: true,
                                       appliedStart: task.windowStart, appliedMinutes: draft.minutes)
            }
        }
        store.captureDraft = ""
        if let id = focus.first?.targetID {
            store.push(.focus(id))
        } else if let date = changed.compactMap(\.windowStart).first {
            store.showCalendar(date)
        } else if let first = changed.first, first.status != .done, !first.buddyInbox {
            store.push(.detail(first.id))
        } else if changed.contains(where: \.buddyInbox) {
            store.push(.inbox)
        } else {
            store.home()
        }
        let count = selected.count
        text = ""
        step = .compose
        if store.message == nil && focus.isEmpty { store.toast("已确认 \(count) 项安排") }
    }
}

