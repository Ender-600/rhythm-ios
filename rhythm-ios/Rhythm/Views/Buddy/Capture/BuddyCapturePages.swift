import SwiftUI

struct BuddyCaptureQuote: View {
    let text: String

    var body: some View {
        HStack(spacing: 13) {
            Image(systemName: "waveform").font(.title3)
            Text(text).font(.callout.weight(.medium)).lineSpacing(5)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(20).buddyCard(BuddyStyle.lemon, radius: 26)
    }
}

struct BuddyListeningPage: View {
    let speech: SpeechService
    let recording: Bool
    let finishing: Bool
    let finish: () -> Void
    let cancel: () -> Void

    var body: some View {
        BuddyTaskBody {
            Spacer(minLength: 10)
            BuddyMascot(mood: .headphones).frame(width: 185, height: 161)
            Spacer(minLength: 5)
            HStack(spacing: 8) {
                Circle().fill(BuddyStyle.hot).frame(width: 9, height: 9)
                Text(finishing ? "正在转写…" : recording ? "正在听 · \(speech.formattedDuration)" : "准备录音…")
                    .font(.subheadline.weight(.semibold)).monospacedDigit()
                    .foregroundStyle(BuddyStyle.muted)
            }
            Text(recording && speech.hasTranscript ? speech.currentTranscript : "想安排什么？")
                .font(.system(size: 25, weight: .semibold))
                .lineSpacing(9).multilineTextAlignment(.center)
                .lineLimit(6).minimumScaleFactor(0.8)
                .frame(minHeight: 81)
            Spacer(minLength: 8)
            BuddySpeechMeter(speech: speech)
            Spacer(minLength: 2)
        }
        HStack(spacing: 8) {
            Button("取消", action: cancel).frame(maxWidth: .infinity, minHeight: 44)
            Button(action: finish) {
                Image(systemName: "stop.fill").font(.system(size: 23)).foregroundStyle(.white)
                    .frame(width: 72, height: 72).background(BuddyStyle.hot, in: Circle())
                    .padding(7).background(.white.opacity(0.65), in: Circle())
            }
            .accessibilityLabel("结束录音并预览")
            .disabled(!recording || finishing)
            Button("说好了", action: finish).frame(maxWidth: .infinity, minHeight: 44).disabled(!recording || finishing)
        }
        .font(.callout.weight(.medium))
        .padding(.horizontal, 21).padding(.bottom, 9)
    }
}

private struct BuddySpeechMeter: View {
    let speech: SpeechService
    @State private var samples: [Float] = Array(repeating: 0, count: 45)
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Canvas { context, size in
            let step = size.width / CGFloat(samples.count)
            let width = min(step * 0.65, 4)
            for (i, amplitude) in samples.enumerated() {
                let height = 6 + CGFloat(amplitude) * (size.height - 6)
                let rect = CGRect(x: step * CGFloat(i), y: (size.height - height) / 2, width: width, height: height)
                context.fill(Path(roundedRect: rect, cornerRadius: width / 2),
                             with: .color(BuddyStyle.ink.opacity(amplitude > 0.03 ? 1 : 0.25)))
            }
        }
        .frame(height: 64).padding(.horizontal, 14)
        .accessibilityHidden(true)
        .task {
            guard !reduceMotion else { return }
            while !Task.isCancelled {
                samples.removeFirst()
                samples.append(speech.audioLevel)
                try? await Task.sleep(for: .milliseconds(70))
            }
        }
    }
}

struct BuddyReviewPage: View {
    let text: String
    @Binding var drafts: [BuddyCaptureDraft]
    let edit: (Int) -> Void
    let confirm: () -> Void
    let restart: () -> Void
    private var chosen: [BuddyCaptureDraft] { drafts.filter(\.enabled) }

    private var prompt: String {
        if chosen.isEmpty { return "想保留哪几件事？" }
        if chosen.contains(where: { $0.action != nil && $0.targetID == nil }) { return "选一下要调整的任务吧。" }
        if chosen.contains(where: { $0.action == .delete }) { return "确认一下要移除的任务。" }
        if chosen.allSatisfy({ $0.action == nil && $0.start == nil }) { return "先放到待安排，好吗？" }
        return chosen.count == 2 ? "这两件事，安排在这里好吗？" : "这样安排可以吗？"
    }

    private var cta: String {
        if chosen.contains(where: { $0.action != nil && $0.targetID == nil }) { return "选择任务" }
        if chosen.count == 1, let first = chosen.first, first.useSimpleMoveSheet { return "预览调整" }
        if chosen.contains(where: { $0.action != nil }) { return "确认操作 \(chosen.count) 项" }
        return "确认添加 \(chosen.count) 项"
    }

    var body: some View {
        BuddyTaskBody {
            Spacer(minLength: 0)
            Text(text).font(.callout).lineSpacing(6)
                .padding(.horizontal, 19).padding(.vertical, 16).foregroundStyle(.white)
                .background(BuddyStyle.ink, in: UnevenRoundedRectangle(topLeadingRadius: 24, bottomLeadingRadius: 24, bottomTrailingRadius: 5, topTrailingRadius: 24))
                .padding(.leading, 50)
                .frame(maxWidth: .infinity, alignment: .trailing)
            Spacer(minLength: 0)
            BuddyHint(prompt)
            Spacer(minLength: 0)
            VStack(spacing: 0) {
                ForEach(drafts.indices, id: \.self) { i in
                    if i > 0 { Divider() }
                    row(i)
                }
            }
            .padding(.horizontal, 17).buddyCard(radius: 26)
            if chosen.count > 1 && chosen.contains(where: { $0.action == .delete }) {
                BuddyTaskTip(symbol: "lock", text: "删除需要逐项确认，请仅勾选要删除的一项。")
            }
            if chosen.contains(where: \.opensFocus) {
                BuddyTaskTip(symbol: "timer", text: "一次只能专注一件事。开始后，其他正在计时的任务会暂停。")
            }
            if chosen.contains(where: { ($0.action == nil || $0.isMove) && ($0.end ?? .distantFuture) <= Date.now }) {
                BuddyTaskTip(symbol: "clock", text: "有一项安排的时间已过，请确认是否需要修改。")
            }
            Spacer(minLength: 0)
        }
        BuddyTaskActions {
            BuddyPrimary(cta, icon: "checkmark", action: confirm)
                .accessibilityIdentifier("capture.confirm").disabled(chosen.isEmpty)
            BuddySecondary("重新输入", action: restart).accessibilityIdentifier("capture.restart")
        }
    }

    private func subtitle(_ draft: BuddyCaptureDraft) -> String {
        if draft.action != nil && draft.targetID == nil { return "请选择要\(draft.verb)的任务" }
        let prefix = draft.action != nil ? draft.verb + "  " : ""
        if let start = draft.start, let end = draft.end {
            return prefix + BuddyTaskDate.day(start) + "  " + BuddyTaskDate.range(start, end, withDay: false)
        }
        return prefix + "待安排"
    }

    private func row(_ i: Int) -> some View {
        let item = drafts[i]
        return HStack(spacing: 10) {
            Button { edit(i) } label: {
                HStack(spacing: 11) {
                    Image(systemName: item.symbol).font(.title3)
                        .frame(width: 43, height: 43)
                        .buddyCard(i.isMultiple(of: 2) ? BuddyStyle.paper : BuddyStyle.lemon, radius: 15)
                    VStack(alignment: .leading, spacing: 6) {
                        Text(subtitle(item)).font(.footnote.weight(.medium)).foregroundStyle(BuddyStyle.muted)
                        Text(item.title).font(.headline).multilineTextAlignment(.leading)
                        if let deadline = item.deadline {
                            Text((item.deadlineIsHard ? "必须完成于 " : "期望完成于 ") + BuddyStyle.stamp(deadline))
                                .font(.footnote).foregroundStyle(BuddyStyle.muted)
                        }
                        if item.estimatedFromHistory { Text("同系列估时 \(item.minutes) 分钟").font(.footnote) }
                        if let message = item.planningMessage {
                            Text(message).font(.footnote).foregroundStyle(BuddyStyle.muted)
                        }
                        if let deadline = item.deadline {
                            Text((item.deadlineIsHard ? "须完成于 " : "期望完成于 ") + BuddyStyle.stamp(deadline))
                                .font(.footnote)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if i == 0 || drafts.count == 1 {
                        Image(systemName: item.action == nil ? "pencil" : "chevron.right").font(.body)
                    }
                }
                .foregroundStyle(item.action == .delete ? Color.red : BuddyStyle.ink)
                .opacity(item.enabled ? 1 : 0.48)
                .contentShape(Rectangle())
            }
            .accessibilityHint(item.action == nil ? "可修改这项安排" : "可重新选择任务")
            .accessibilityIdentifier("capture.item.\(i)")
            if drafts.count > 1 {
                Toggle("保留\(item.title)", isOn: $drafts[i].enabled)
                    .labelsHidden().tint(BuddyStyle.ink).fixedSize()
                    .accessibilityIdentifier("capture.keep.\(i)")
            }
        }.padding(.vertical, 19)
    }
}

struct BuddyCorrectPage: View {
    @Environment(BuddyStore.self) private var store
    let text: String
    let cancel: () -> Void
    let done: (BuddyCaptureDraft) -> Void
    @State private var edited: BuddyCaptureDraft
    @State private var start: Date
    @State private var scheduled: Bool
    @State private var duration: String
    @State private var warning: String?

    init(text: String, item: BuddyCaptureDraft, cancel: @escaping () -> Void, done: @escaping (BuddyCaptureDraft) -> Void) {
        self.text = text
        self.cancel = cancel
        self.done = done
        _edited = State(initialValue: item)
        _start = State(initialValue: item.start ?? BuddyAvailability.roundedUp(.now))
        _scheduled = State(initialValue: item.start != nil || item.isMove)
        _duration = State(initialValue: String(item.minutes))
    }

    var body: some View {
        BuddyTaskBody {
            BuddyTaskHeading(title: "核对这件事", detail: "只修改这一项，其他安排不变。")
            field("任务名称") {
                TextField("任务名称", text: $edited.title)
                    .autocorrectionDisabled()
                    .disabled(edited.action != nil).accessibilityIdentifier("capture.edit.title")
            }
            if !edited.isMove {
                Toggle("安排时间", isOn: $scheduled).tint(BuddyStyle.ink).padding(.horizontal, 10)
            }
            if scheduled {
                DatePicker("日期", selection: $start, displayedComponents: .date)
                    .padding(.horizontal, 16).padding(.vertical, 9).buddyCard()
                HStack(spacing: 9) {
                    field("开始时间") {
                        DatePicker("开始时间", selection: $start, displayedComponents: .hourAndMinute)
                            .labelsHidden().environment(\.locale, Locale(identifier: "zh_CN"))
                    }
                    length
                }
            } else { length }
            if edited.action == nil || edited.isMove {
                Toggle("设置完成期限", isOn: Binding(
                    get: { edited.deadline != nil },
                    set: { enabled in
                        edited.deadline = enabled ? start.addingTimeInterval(Double(edited.minutes) * 60) : nil
                        if !enabled { edited.deadlineIsHard = false }
                    }
                )).tint(BuddyStyle.ink).padding(.horizontal, 10)
                if let date = edited.deadline {
                    DatePicker("期限", selection: Binding(get: { edited.deadline ?? date }, set: { edited.deadline = $0 }))
                        .padding(.horizontal, 10)
                    Toggle("必须在期限前完成", isOn: $edited.deadlineIsHard).tint(BuddyStyle.ink).padding(.horizontal, 10)
                }
            }
            if edited.action == nil {
                if store.feedback.historyEnabled { BuddySeriesPicker(selection: $edited.seriesID) }
                Toggle("标记为面试", isOn: $edited.isInterview).tint(BuddyStyle.ink).padding(.horizontal, 10)
            }
            Text("原话").font(.subheadline.weight(.semibold)).foregroundStyle(BuddyStyle.muted)
                .frame(maxWidth: .infinity, alignment: .leading)
            BuddyCaptureQuote(text: text)
            if let warning { Text(warning).foregroundStyle(.red).font(.subheadline) }
            Spacer(minLength: 0)
        }
        BuddyTaskActions {
            BuddyPrimary("返回确认", icon: "checkmark") {
                let title = edited.title.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !title.isEmpty, let minutes = Int(duration), (1...1440).contains(minutes) else {
                    warning = "请输入任务名称和 1 到 1440 分钟的时长。"
                    return
                }
                edited.title = title
                if (scheduled && edited.start != start) || (!scheduled && edited.start != nil) {
                    edited.flexible = false
                    edited.userSelectedSlot = true
                    edited.allowedWindows = []
                }
                if minutes != edited.minutes { edited.durationIsExplicit = true }
                edited.planningMessage = nil
                edited.start = scheduled ? start : nil
                edited.minutes = minutes
                edited.enabled = true
                done(edited)
            }.accessibilityIdentifier("capture.edit.done")
            BuddySecondary("取消", action: cancel)
        }
    }

    private var length: some View {
        field("时长（分钟）") {
            TextField("分钟", text: $duration).keyboardType(.numberPad)
                .accessibilityIdentifier("capture.edit.duration")
        }
    }

    private func field<V: View>(_ name: String, @ViewBuilder content: () -> V) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(name).font(.footnote).foregroundStyle(BuddyStyle.muted)
            content().font(.headline).textFieldStyle(.plain).frame(minHeight: 32)
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 16).padding(.vertical, 12).buddyCard()
    }
}

struct BuddyChoosePage: View {
    let text: String
    let draft: BuddyCaptureDraft
    let tasks: [RhythmTask]
    let restart: () -> Void
    let cancel: () -> Void
    let choose: (RhythmTask) -> Void

    var body: some View {
        let choices = draft.candidates(in: tasks)
        BuddyTaskBody {
            BuddyTaskHeading(title: "你说的是哪件事？", detail: draft.isMove ? "选好后先看新的时间。" : "选好后再确认是否要\(draft.verb)。")
            BuddyCaptureQuote(text: text)
            Text(draft.isMove ? "可以调整" : "可以\(draft.verb)").font(.subheadline.weight(.semibold))
                .foregroundStyle(BuddyStyle.muted).frame(maxWidth: .infinity, alignment: .leading)
            LazyVStack(spacing: 0) {
                ForEach(choices) { item in
                    Button { choose(item) } label: {
                        HStack(spacing: 12) {
                            Image(systemName: draft.symbol).frame(width: 38, height: 38)
                                .buddyCard(BuddyStyle.lemon, radius: 14)
                            VStack(alignment: .leading, spacing: 5) {
                                Text(item.title).font(.callout.weight(.semibold))
                                Text(BuddyTaskDate.summary(item)).font(.footnote).foregroundStyle(BuddyStyle.muted)
                            }
                            .multilineTextAlignment(.leading)
                            Spacer()
                            Image(systemName: "chevron.right").font(.footnote)
                        }
                        .padding(.vertical, 16).contentShape(Rectangle())
                    }
                    if item.id != choices.last?.id { Divider() }
                }
                if choices.isEmpty {
                    Text("暂时没有可以\(draft.verb)的任务。").padding(.vertical, 24)
                }
            }
            .padding(.horizontal, 16).buddyPaper()
            if draft.isMove { BuddyTaskTip(symbol: "lock", text: "不会自动修改固定的日程。") }
            Spacer(minLength: 0)
        }
        BuddyTaskActions {
            BuddyPrimary("重新输入", action: restart)
            BuddySecondary("先不改了", action: cancel)
        }
    }
}

struct BuddyCaptureConflictPage: View {
    let item: BuddyCaptureDraft
    let conflict: BuddyCaptureDraft.Conflict
    let cancel: () -> Void
    let edit: () -> Void
    let accept: (Date) -> Void

    var body: some View {
        BuddyTaskBody {
            BuddyTaskHeading(title: "时间撞上啦", detail: "先看看别的时段，确认之前不会更改。")
            HStack(alignment: .top, spacing: 9) {
                if let start = item.start, let end = item.end {
                    ticket("想要安排", item.title, start, end)
                }
                ticket("已有安排", conflict.other.title, conflict.other.start, conflict.other.end, color: BuddyStyle.lemon)
            }
            if let next = conflict.alternative {
                let end = next.addingTimeInterval(Double(item.minutes) * 60)
                ticket("建议改到", item.title, next, end, color: BuddyStyle.green)
            }
            BuddyTaskTip(symbol: "lock", text: "其他安排保持原来的时间。")
            Spacer(minLength: 0)
        }
        BuddyTaskActions {
            if let date = conflict.alternative {
                BuddyPrimary("采用建议时间") { accept(date) }
                    .accessibilityIdentifier("capture.conflict.accept")
                BuddySecondary("自己选时间", action: edit)
            } else {
                BuddyPrimary("自己选时间", action: edit)
                BuddySecondary("返回确认", action: cancel)
            }
        }
    }

    private func ticket(_ label: String, _ title: String, _ start: Date, _ end: Date, color: Color = .white) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(label).font(.caption).foregroundStyle(BuddyStyle.muted)
            Text(title).font(.headline).lineLimit(3)
            Text(BuddyTaskDate.range(start, end)).font(.footnote.monospacedDigit())
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(17).buddyCard(color)
    }
}

