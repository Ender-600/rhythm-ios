import SwiftUI
import SwiftData
import AVFAudio

struct BuddyCaptureView: View {
    let voice: Bool
    var isHome = false
    var reflectionID: UUID?
    var positive = false

    @State private var turns: [BuddyTurn] = []
    @FocusState private var focused: Bool

    @Environment(BuddyStore.self) private var store
    @Environment(CaptureShortcutRouter.self) private var shortcuts
    @Environment(\.scenePhase) private var scenePhase
    @Query(sort: \RhythmTask.windowStart) private var tasks: [RhythmTask]

    private enum Step {
        case compose, listening, parsing, review, edit(Int), choose(Int)
        case interrupted(String)
        case conflict(BuddyCaptureDraft.Conflict)

        var isInThread: Bool {
            switch self {
            case .edit, .choose, .conflict: false
            default: true
            }
        }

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
            // Keep the conversation state mounted across tab changes, but remove
            // the inactive controls from the accessibility and hit-testing trees.
            if !isHome || store.tab == .chat { chatContent }
        }
        .buddyPage()
        .onChange(of: visible && scenePhase == .active ? shortcuts.pendingID : nil, initial: true) {
            if visible { handleLaunch() }
        }
        .onChange(of: visible, initial: true) {
            if visible {
                handleLaunch()
            } else {
                leaveThread()
            }
        }
        .onChange(of: isHome && visible ? store.composerRequest : nil) { _, id in
            guard id != nil else { return }
            store.composerRequest = nil
            if case .compose = step { focused = true }
        }
        .onChange(of: store.confirmedChatMove) { _, id in
            guard let id, case .review = step, selected.count == 1, selected.first?.targetID == id else { return }
            store.confirmedChatMove = nil
            finishTurn(BuddyTurn(input: cleaned, reply: "已调整这项任务。", link: .tasks))
        }
        .onDisappear { leaveThread() }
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
                store.remove(task)
                if store.task(id) == nil { finishTurn(BuddyTurn(input: cleaned, reply: "已移除这项任务。")) }
            }
        } message: { _ in
            Text(selected.first?.title ?? "")
        }
    }

    @ViewBuilder private var chatContent: some View {
        header
        switch step {
        case .compose, .listening, .parsing, .review, .interrupted:
            thread
            if composing { composer }
            if isHome && !focused { BuddyTabBar() }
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
                    store.push(.proposal(task.id, start, fromCapture: true))
                }
            }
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

    private func leaveThread() {
        focused = false
        if case .listening = step {
            stopAndPreserve()
            step = .interrupted("听写已暂停，刚才的话还在输入框里。")
        }
        if !isHome, case .parsing = step { restart() }
    }

    private func handleLaunch() {
        guard scenePhase == .active, visible, reflectionID == nil else { return }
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

    private var visible: Bool {
        if isHome { return store.path.isEmpty && store.tab == .chat }
        if let reflectionID, case .chat(let id, _) = store.path.last { return id == reflectionID }
        if case .capture = store.path.last { return reflectionID == nil }
        return false
    }

    private var composing: Bool {
        switch step {
        case .compose, .listening, .interrupted: true
        default: false
        }
    }

    @ViewBuilder private var header: some View {
        if isHome && step.isInThread {
            BuddyChatHeader()
        } else {
            Text(step.isInThread ? (reflectionID == nil ? "搭子" : "和搭子聊聊") : step.title)
                .font(.headline)
                .frame(maxWidth: .infinity, minHeight: 46)
                .overlay(alignment: .leading) {
                    BuddyCircle("chevron.left", "返回", action: back).accessibilityIdentifier("capture.back")
                }
                .overlay(alignment: .trailing) {
                    if reflectionID != nil {
                        BuddyCircle("book", "翻翻记忆") { store.push(.memory) }
                    }
                }
                .padding(.horizontal, 20).padding(.vertical, 6)
        }
    }

    private var thread: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 15) {
                    if let reflectionID {
                        BuddyChat(taskID: reflectionID, positive: positive)
                    } else if isHome {
                        BuddyHome(expanded: turns.isEmpty, idle: composing, type: { focused = true }, today: {
                            respondLocally("看看今天")
                        })
                    } else {
                        BuddyBubble(text: "想安排什么？可以打字，也可以点麦克风。")
                    }
                    ForEach(turns) { turn in
                        BuddyBubble(text: turn.input, mine: true)
                        BuddyBubble(text: turn.reply)
                        if let link = turn.link {
                            Button { follow(link, turn: turn) } label: {
                                HStack {
                                    Text(link.label)
                                    Image(systemName: "arrow.up.right")
                                }
                                .font(.subheadline.weight(.semibold)).foregroundStyle(BuddyStyle.purple)
                                .padding(.horizontal, 16).frame(minHeight: 44)
                                .background(.white.opacity(0.8), in: Capsule())
                            }
                            .frame(maxWidth: .infinity, alignment: .leading).padding(.leading, 50)
                            .accessibilityLabel(link.label).accessibilityIdentifier("chat.link")
                        }
                    }
                    switch step {
                    case .parsing, .review:
                        BuddyBubble(text: cleaned, mine: true)
                        if case .review = step {
                            BuddyReviewPage(drafts: $drafts, edit: edit, confirm: confirm, restart: restart)
                                .onChange(of: visible, initial: true) {
                                    if visible { for draft in drafts { draft.recordPreview(in: store.feedback) } }
                                }
                        } else {
                            parsing
                        }
                    case .interrupted(let reason):
                        interrupted(reason)
                    default: EmptyView()
                    }
                    Color.clear.frame(height: 1).id("end")
                }
                .padding(.top, 8).padding(.horizontal, 18)
                .frame(maxWidth: 535).frame(maxWidth: .infinity)
            }
            .scrollDismissesKeyboard(.interactively)
            .scrollBounceBehavior(.basedOnSize)
            .accessibilityIdentifier("chat.thread")
            .onChange(of: scrollKey, initial: true) {
                withAnimation(.easeOut(duration: 0.2)) { proxy.scrollTo("end", anchor: .bottom) }
            }
        }
    }

    private var scrollKey: String {
        "\(step.title)-\(turns.count)-\(focused)-\(visible)"
    }

    @ViewBuilder private var composer: some View {
        VStack(spacing: 6) {
            if case .listening = step {
                BuddyDictationBar(speech: speech, recording: listening, finishing: finishing,
                                  finish: finishRecording, keyboard: {
                    stopAndPreserve()
                    restart()
                    focused = true
                }, cancel: {
                    stopAndPreserve()
                    text = priorText
                    restart()
                })
            } else {
                if reflectionID == nil {
                    shortcutsRow
                } else {
                    Label("回顾文字不会发给日程解析服务", systemImage: "lock")
                        .font(.footnote).foregroundStyle(BuddyStyle.muted)
                }
                HStack(alignment: .bottom, spacing: 4) {
                    Button(action: beginRecording) {
                        Image(systemName: "waveform").font(.title3.weight(.semibold))
                            .frame(width: 44, height: 44).foregroundStyle(.white)
                            .background(BuddyStyle.ink, in: Circle())
                    }.accessibilityLabel("语音输入").accessibilityIdentifier("buddy.voice")
                    TextField(reflectionID == nil ? "和搭子说说…" : "想留住哪个瞬间？", text: $text, axis: .vertical)
                        .lineLimit(1...5).focused($focused).textFieldStyle(.plain)
                        .autocorrectionDisabled()
                        .padding(.horizontal, 8).padding(.vertical, 11)
                        .accessibilityLabel("发给搭子的消息")
                        .accessibilityIdentifier("capture.text")
                    if focused {
                        Button { focused = false } label: {
                            Image(systemName: "keyboard.chevron.compact.down").frame(width: 44, height: 44)
                        }.accessibilityLabel("收起键盘")
                    }
                    if !focused || !cleaned.isEmpty {
                        Button(action: preview) {
                            Image(systemName: "arrow.up").font(.title3.bold())
                                .frame(width: 44, height: 44)
                                .foregroundStyle(cleaned.isEmpty ? BuddyStyle.muted : .white)
                                .background(cleaned.isEmpty ? BuddyStyle.paper : BuddyStyle.purple, in: Circle())
                        }.disabled(cleaned.isEmpty)
                            .accessibilityLabel("发送").accessibilityIdentifier("capture.preview")
                    }
                }
                .padding(7).buddyCard(radius: 29)
                .shadow(color: BuddyStyle.ink.opacity(0.06), radius: 8, y: 3)
            }
        }
        .frame(maxWidth: 490)
        .padding(.horizontal, 16).padding(.bottom, 6)
    }

    private var shortcutsRow: some View {
        HStack(spacing: 8) {
            if cleaned.isEmpty && !focused {
                Button { respondLocally("看看任务") } label: {
                    Label("看看任务", systemImage: "checklist")
                }
                Button {
                    text = "帮我往后推半小时"
                    if let result = BuddyLocalParser.parse(text) { review(result) }
                } label: {
                    Label("往后推半小时", systemImage: "clock.arrow.circlepath")
                }.accessibilityIdentifier("capture.delay")
                Button { store.push(.note(nil)) } label: {
                    Label("随记", systemImage: "square.and.pencil")
                }
            } else {
                Label("发送日程时会提交文字和相关事项摘要", systemImage: "lock")
                    .font(.caption).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                if !cleaned.isEmpty {
                    Button(action: addToInbox) {
                        Label("存为任务", systemImage: "tray.and.arrow.down").lineLimit(1)
                    }.accessibilityIdentifier("capture.inbox")
                }
            }
        }
        .font(.footnote.weight(.medium)).foregroundStyle(BuddyStyle.muted)
        .buttonStyle(BuddyChatActionStyle())
        .lineLimit(2).minimumScaleFactor(0.8)
        .frame(maxWidth: .infinity, minHeight: 36)
    }

    private var parsing: some View {
        HStack {
            ProgressView().tint(BuddyStyle.ink)
            Text("正在整理…").font(.subheadline)
            Spacer(minLength: 2)
            if text.range(of: #"\p{Han}"#, options: .regularExpression) != nil {
                Button("本地识别") {
                    operation?.cancel()
                    if let result = BuddyLocalParser.parse(cleaned) { review(result) } else { restart() }
                }.foregroundStyle(BuddyStyle.purple)
            }
            Button("取消", action: restart).padding(.leading, 8)
        }.font(.subheadline.weight(.medium)).frame(minHeight: 48).padding(.horizontal, 14).buddyCard()
    }

    private func interrupted(_ reason: String) -> some View {
        let disabled = !store.voiceEnabled || speech.permissionStatus == .denied || speech.permissionStatus == .restricted
        return VStack(spacing: 12) {
            BuddyBubble(text: reason)
            HStack {
                BuddyPill(title: disabled ? "前往语音设置" : "再说一次") {
                    if disabled { store.push(.permissions) } else { beginRecording() }
                }
                BuddyPill(title: "改用键盘") { restart(); focused = true }
            }
        }
    }

    private func respondLocally(_ input: String) {
        if let turn = BuddyTurn.local(input, tasks: tasks) { turns.append(turn) }
    }

    private func finishTurn(_ turn: BuddyTurn) {
        turns.append(turn)
        if reflectionID == nil { store.captureDraft = "" }
        text = ""
        priorText = ""
        seconds = nil
        step = .compose
    }

    private func follow(_ link: BuddyTurn.Link, turn: BuddyTurn) {
        switch link {
        case .calendar(let date): store.showCalendar(date)
        case .tasks: store.home(); store.tab = .tasks
        case .inbox: store.push(.inbox)
        case .memory: store.push(.memory)
        case .saveNote:
            guard let index = turns.firstIndex(where: { $0.id == turn.id }),
                  store.addNote(turn.input, task: reflectionID.flatMap(store.task)) != nil else { return }
            turns[index].reply = "这句话已经留在你的记忆里了。"
            turns[index].link = .memory
        }
    }

    private func back() {
        switch step {
        case .compose, .interrupted:
            if reflectionID == nil { store.captureDraft = cleaned }
            store.back()
        case .listening:
            stopAndPreserve()
            text = priorText
            restart()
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
        focused = false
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
        step = .compose
    }

    private func combined(with speech: String) -> String {
        priorText.isEmpty ? speech : priorText + "\n" + speech
    }

    private func preview() {
        guard !cleaned.isEmpty else { store.toast("先写一件想做的事"); return }
        focused = false
        let sentence = cleaned
        if let reflectionID {
            if let invitation = store.proactiveCoordinator.currentReview(taskID: reflectionID) {
                store.proactiveCoordinator.respond(invitation.id, .engaged, at: .now)
            }
            finishTurn(BuddyTurn(input: sentence, reply: "谢谢你跟我说这些。要给下次的自己留一句吗？", link: .saveNote))
            return
        }
        if let reply = BuddyTurn.local(sentence, tasks: tasks) {
            finishTurn(reply)
            return
        }
        step = .parsing
        operation?.cancel()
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
            finishTurn(BuddyTurn(input: cleaned, reply: "我还没弄清这件事。可以告诉我时间和要做的事吗？"))
            return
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
        focused = false
        finishTurn(BuddyTurn(input: cleaned, reply: "已把「\(item.title)」放入待安排。", link: .inbox))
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
            finishTurn(BuddyTurn(input: cleaned, reply: "请在活动详情里核对并确认操作。"))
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
            store.push(.proposal(target, start, fromCapture: true))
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
        let link: BuddyTurn.Link
        if let date = changed.compactMap(\.windowStart).first { link = .calendar(date) }
        else if changed.contains(where: \.buddyInbox) { link = .inbox }
        else { link = .tasks }
        let lines = changed.map { task in
            let time = task.windowStart.map { " · " + BuddyTaskDate.day($0) + " " + BuddyStyle.time($0) } ?? ""
            return "\(task.itemType.label) · \(task.title)\(time)"
        }
        let message = lines.isEmpty ? "准备开始专注。" : "已确认 \(lines.count) 项安排。\n" + lines.joined(separator: "\n")
        finishTurn(BuddyTurn(input: cleaned, reply: message, link: link))
        if let id = focus.first?.targetID { store.push(.focus(id)) }
    }
}
