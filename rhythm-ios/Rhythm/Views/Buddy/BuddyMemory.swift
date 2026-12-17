import SwiftUI
import SwiftData

struct BuddyChat: View {
    @Environment(BuddyStore.self) private var store
    @Query private var tasks: [RhythmTask]
    let taskID: UUID
    @State var positive: Bool
    var body: some View {
        let task = tasks.first { $0.id == taskID }
        let invitation = store.proactiveCoordinator.currentReview(taskID: taskID)
        VStack(spacing: 0) {
            BuddyHeader("和搭子聊聊") {
                BuddyCircle("book", "翻翻记忆") { store.push(.memory) }
            }
            ScrollView {
                VStack(spacing: 21) {
                    if let task {
                        Button {
                            if task.itemType == .event { store.showEvent(task) }
                            else { store.push(.detail(task.id)) }
                        } label: {
                            HStack {
                                Image(systemName: "calendar")
                                Text(task.title).lineLimit(1)
                                if let end = task.confirmedActivityEnd ?? task.windowEnd {
                                    Text("·  \(BuddyStyle.time(end)) 结束")
                                }
                                Image(systemName: "chevron.right")
                            }.font(.subheadline).padding(.horizontal, 16).frame(minHeight: 45)
                                .background(.white.opacity(0.68), in: Capsule())
                        }
                        BuddyHint(task.isInterview ? "面试结束啦！聊得怎么样？" : "刚才的\(task.title)，感觉怎么样？")
                        if positive {
                            Text("超顺利").fontWeight(.medium).foregroundStyle(.white)
                                .accessibilityIdentifier("buddy.positiveReply")
                                .padding(17).background(BuddyStyle.ink, in: UnevenRoundedRectangle(topLeadingRadius: 23, bottomLeadingRadius: 23, bottomTrailingRadius: 5, topTrailingRadius: 23))
                                .frame(maxWidth: .infinity, alignment: .trailing)
                            BuddyHint(task.isInterview ? "太好了！哪一刻让你觉得，\n“嗯，这题我答得真不错”？" : "太好了！有什么小细节，下次还想用上？")
                        }
                        HStack {
                            if positive {
                                BuddyPill(title: "记下这一刻", symbol: "pencil.line") { store.push(.note(taskID)) }
                            } else {
                                BuddyPill(title: "超顺利", symbol: "face.smiling") {
                                    if let invitation { store.proactiveCoordinator.respond(invitation.id, .engaged, at: .now) }
                                    positive = true
                                }
                            }
                            BuddyPill(title: "有点累", symbol: "cup.and.saucer") {
                                if let invitation { store.proactiveCoordinator.respond(invitation.id, .engaged, at: .now) }
                                store.suggestRest(tasks, after: task)
                            }
                        }
                    } else { Text("关联事项已经移除，仍可记录感受。") }
                }.padding(.horizontal, 21).padding(.vertical, 17)
            }.scrollIndicators(.hidden)
            HStack {
                if let invitation, invitation.response == nil, !positive {
                    ProactiveOptions(invitation: invitation) { store.home() }.frame(maxWidth: .infinity)
                } else {
                    BuddySecondary("回到首页") { store.home() }
                }
                BuddySecondary("休息 5 分钟") { store.push(.rest) }
            }
            BuddyVoiceBar(conversationID: taskID)
                .padding(.horizontal, 21).padding(.bottom, 8)
        }
    }
}

enum BuddyNoteInput: Hashable { case manual, keyboard, voice }

struct BuddyNoteEditor: View {
    @Environment(BuddyStore.self) private var store
    @Query private var notes: [BuddyNote]
    let taskID: UUID?
    let noteID: UUID?
    var input: BuddyNoteInput = .manual
    @State private var text = ""
    @State private var prefix = ""
    @State private var dictating = false
    @State private var request: Task<Void, Never>?
    @State private var initialized = false
    @FocusState private var focused: Bool
    private var original: BuddyNote? { notes.first { $0.id == noteID } }
    private var related: RhythmTask? { (taskID ?? original?.relatedID).flatMap(store.task) }
    private var speech: SpeechService { store.speechService }

    var body: some View {
        BuddySheet(title: noteID == nil ? "记一刻" : "修改随记") {
            BuddyHint("我在听，慢慢说\n一句话就好，随时可以回来改。")
            if let title = related?.title ?? original?.relatedTitle {
                HStack(spacing: 13) {
                    Image(systemName: "calendar").foregroundStyle(BuddyStyle.purple)
                    VStack(alignment: .leading, spacing: 5) {
                        Text(title).font(.callout.weight(.medium))
                        if let task = related, let start = task.windowStart {
                            Text(BuddyStyle.stamp(start) + (task.windowEnd.map { " – " + BuddyStyle.time($0) } ?? ""))
                                .font(.footnote).foregroundStyle(BuddyStyle.muted)
                        }
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "lock").foregroundStyle(BuddyStyle.purple)
                }.padding(18).buddyCard()
            }
            TextField("想留住哪个瞬间？", text: $text, axis: .vertical)
                .lineLimit(5...10).focused($focused).buddyField().accessibilityIdentifier("buddy.note.text")
            Button(action: dictation) {
                Label(dictating ? "停止录音" : "使用语音输入", systemImage: dictating ? "stop.fill" : "waveform")
                    .font(.subheadline.weight(.medium)).padding(.horizontal, 17)
                    .frame(minHeight: 44).background(BuddyStyle.lemon, in: Capsule())
            }.disabled(request != nil)
            Label("随记仅保存在本机，保存前可以修改。", systemImage: "lock")
                .font(.footnote).foregroundStyle(BuddyStyle.muted)
        } actions: {
            BuddyPrimary("保存到记忆", icon: "checkmark") {
                stop()
                let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !clean.isEmpty else { return }
                if let original {
                    original.text = clean
                    if store.saveNotes() { store.path = [.saved(original.id)] }
                } else if let id = store.addNote(clean, task: related) {
                    store.path = [.saved(id)]
                }
            }.disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || request != nil)
            BuddySecondary(noteID == nil ? "先不记了" : "取消") { store.back() }
        }
        .onAppear {
            guard !initialized else { return }
            text = original?.text ?? ""
            initialized = true
            if input == .keyboard { focused = true }
            if input == .voice {
                if store.voiceEnabled && speech.permissionStatus.canRecord { dictation() }
                else { store.toast("点击「使用语音输入」开启听写，也可以直接打字。") }
            }
        }
        .onChange(of: speech.currentTranscript) { _, value in
            if dictating && !value.isEmpty { text = prefix + value }
        }
        .onChange(of: speech.isRecording) { _, recording in
            if !recording && dictating {
                dictating = false
                if speech.error != nil { store.toast("听写中断，文字已保留。") }
            }
        }
        .onDisappear { stop() }
    }

    private func dictation() {
        if dictating { stop(); return }
        guard store.voiceEnabled else { store.push(.permissions); return }
        focused = false
        prefix = text
        request = Task {
            defer { request = nil }
            await speech.startRecording(locale: Locale(identifier: "zh-CN"))
            guard !Task.isCancelled else { return }
            dictating = speech.isRecording
            if !dictating { store.toast("请检查语音权限，或用键盘输入。") }
        }
    }

    private func stop() {
        request?.cancel()
        if dictating {
            if !speech.currentTranscript.isEmpty { text = prefix + speech.currentTranscript }
            speech.stopRecording()
            dictating = false
        }
    }
}

struct BuddySaved: View {
    @Environment(BuddyStore.self) private var store
    @Query private var notes: [BuddyNote]
    let noteID: UUID
    var body: some View {
        BuddySheet(title: "已保存") {
            VStack(spacing: 16) {
                Image(systemName: "book").font(.system(size: 31)).frame(width: 76, height: 76)
                    .buddyCard(BuddyStyle.lemon).rotationEffect(.degrees(-9))
                Text("这段话留下来了").font(.title2.bold())
                Text("之后可以在「我的记忆」中查看。").font(.subheadline).foregroundStyle(BuddyStyle.muted)
            }.frame(maxWidth: .infinity).padding(.vertical, 23)
            if let note = notes.first(where: { $0.id == noteID }) {
                Label(note.text, systemImage: "pencil.line").font(.body.weight(.medium))
                    .frame(maxWidth: .infinity, alignment: .leading).padding(20).buddyCard(BuddyStyle.lemon)
                BuddyRow(icon: "pencil", title: "修改这条随记") { store.push(.rewrite(noteID)) }
                BuddyRow(icon: "sparkles", title: "看看这次的排程偏好") { store.push(.insight(noteID)) }
            }
        } actions: {
            BuddyPrimary("打开我的记忆") { store.path = [.memory] }
            BuddySecondary("回到今天") { store.home() }
        }
    }
}

struct BuddyMemory: View {
    @Environment(BuddyStore.self) private var store
    @Query(sort: \BuddyNote.date, order: .reverse) private var notes: [BuddyNote]

    var body: some View {
        VStack(spacing: 0) {
            BuddyHeader("我的记忆") { BuddyCircle("slider.horizontal.3", "偏好设置") { store.push(.settings) } }
            ScrollView {
                VStack(spacing: 14) {
                    Button { store.push(.insight(nil)) } label: {
                        HStack(spacing: 0) {
                            VStack(alignment: .leading, spacing: 12) {
                                Label("排程偏好", systemImage: "sparkles").font(.subheadline)
                                Text("结束后，\n多留 \(store.bufferMinutes) 分钟。").font(.system(size: 24, weight: .bold)).fixedSize(horizontal: false, vertical: true)
                                HStack { Text(store.remember ? "已记住" : "暂未启用"); Image(systemName: "chevron.right") }.font(.footnote)
                            }
                            Spacer(minLength: 0)
                            BuddyMascot(mood: .sleepy).frame(width: 115)
                        }.padding(21).buddyCard(BuddyStyle.lemon, radius: 27)
                            .overlay(alignment: .top) { Rectangle().fill(.white.opacity(0.64)).frame(width: 66, height: 19).rotationEffect(.degrees(5)).offset(y: -8) }
                            .rotationEffect(.degrees(-1.6))
                    }.padding(.vertical, 12)
                    HStack {
                        Text("随记").font(.headline)
                        Spacer()
                        Label("仅自己可见", systemImage: "lock").font(.footnote).foregroundStyle(BuddyStyle.muted)
                    }.padding(.top, 12)
                    if notes.isEmpty {
                        BuddyHint("想留住的瞬间，都可以写在这里。")
                    }
                    ForEach(notes) { note in
                        Button { store.push(.insight(note.id)) } label: {
                            VStack(alignment: .leading, spacing: 12) {
                                HStack {
                                    Text(BuddyStyle.stamp(note.date))
                                    if let name = note.relatedTitle { Text("· " + name).lineLimit(1) }
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                }.font(.footnote).foregroundStyle(BuddyStyle.muted)
                                Text(note.text).lineLimit(4).multilineTextAlignment(.leading)
                            }.padding(18).buddyCard()
                        }
                    }
                }.padding(21)
            }.scrollIndicators(.hidden)
            BuddyPrimary("写一条随记", icon: "pencil.line") { store.push(.note(nil)) }
                .padding(.horizontal, 21).padding(.vertical, 8)
        }
    }
}

struct BuddyInsight: View {
    @Environment(BuddyStore.self) private var store
    @Query(sort: \BuddyNote.date, order: .reverse) private var notes: [BuddyNote]
    @Query private var tasks: [RhythmTask]
    @State private var confirming = false
    let noteID: UUID?
    private var note: BuddyNote? { noteID == nil ? notes.first : notes.first { $0.id == noteID } }
    var body: some View {
        @Bindable var store = store
        BuddySheet(title: "排程偏好") {
            BuddyHint("留点时间喘口气\n由你决定是否用于之后的建议。")
            BuddyToggle(icon: "sparkles", title: "结束后多留时间", caption: "下次点「有点累」时，优先使用这个间隔。", isOn: $store.remember)
            HStack {
                ForEach([15, 30, 45], id: \.self) { n in
                    Button {
                        store.bufferMinutes = n
                        store.remember = true
                    } label: {
                        Text("\(n) 分钟").font(.subheadline.weight(.medium)).frame(maxWidth: .infinity, minHeight: 44)
                            .foregroundStyle(n == store.bufferMinutes ? Color.white : BuddyStyle.ink)
                            .background(n == store.bufferMinutes ? BuddyStyle.ink : Color.white, in: Capsule())
                    }
                }
            }
            InterviewPreferenceEditor()
            Text("建议依据").font(.subheadline.weight(.medium)).foregroundStyle(BuddyStyle.muted)
            Label("按你选择的休息长度查找空档，确认后才会调整。固定日程不会自动移动。", systemImage: "clock")
                .padding(17).buddyCard(BuddyStyle.lemon)
            if let note {
                Text("回看随记").font(.subheadline).foregroundStyle(BuddyStyle.muted)
                Button { store.push(.rewrite(note.id)) } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 7) {
                            Text(note.text).multilineTextAlignment(.leading)
                            Text(BuddyStyle.stamp(note.date)).font(.footnote).foregroundStyle(BuddyStyle.muted)
                        }
                        Spacer()
                        Image(systemName: "pencil")
                    }.padding(17).buddyCard()
                }
            }
        } actions: {
            BuddyPrimary("预览今天的安排") { store.suggestRest(tasks) }
            if note != nil { BuddySecondary("删除这条随记") { confirming = true } }
        }
        .confirmationDialog("删除这条随记？", isPresented: $confirming, titleVisibility: .visible) {
            Button("删除随记", role: .destructive) {
                if let note {
                    store.context.delete(note)
                    if store.saveNotes() { store.path = [.memory] }
                }
            }
            Button("取消", role: .cancel) {}
        }
    }
}

struct BuddySearch: View {
    @Environment(BuddyStore.self) private var store
    @Query(sort: \RhythmTask.createdAt, order: .reverse) private var tasks: [RhythmTask]
    @Query(sort: \BuddyNote.date, order: .reverse) private var notes: [BuddyNote]
    private enum Scope: String, CaseIterable {
        case all = "全部", task = "任务", event = "活动", note = "随记"

        func includes(_ type: ItemType) -> Bool {
            switch self {
            case .all: true
            case .task: type == .task
            case .event: type == .event
            case .note: false
            }
        }
    }
    @State private var scope = Scope.all
    @State private var text = ""
    var body: some View {
        let items = tasks.filter { scope.includes($0.itemType) && (text.isEmpty || $0.title.localizedCaseInsensitiveContains(text)) }
        let matches = (scope == .all || scope == .note) ? notes.filter { text.isEmpty || $0.text.localizedCaseInsensitiveContains(text) } : []
        BuddySheet(title: "搜索") {
            HStack {
                Image(systemName: "magnifyingglass")
                TextField("搜索任务、活动和随记", text: $text)
            }.buddyField()
            Picker("分类", selection: $scope) {
                ForEach(Scope.allCases, id: \.self) { option in
                    Text(option.rawValue).tag(option)
                }
            }.pickerStyle(.segmented)
            LazyVStack(spacing: 8) {
                ForEach(items) { task in
                    let kind = task.itemType
                    let time = task.windowStart.map(BuddyStyle.stamp) ?? "待安排"
                    BuddyRow(icon: kind == .event ? "calendar" : "checklist", title: task.title,
                             detail: kind.label + " · " + time) {
                        if kind == .event { store.showEvent(task) }
                        else { store.push(.detail(task.id)) }
                    }
                }
                ForEach(matches) { note in
                    BuddyRow(icon: "pencil.line", title: note.text, detail: BuddyStyle.stamp(note.date)) { store.push(.insight(note.id)) }
                }
                if items.isEmpty && matches.isEmpty { BuddyHint("没找到合适的内容，换个关键词试试。") }
            }
        } actions: { EmptyView() }
    }
}

