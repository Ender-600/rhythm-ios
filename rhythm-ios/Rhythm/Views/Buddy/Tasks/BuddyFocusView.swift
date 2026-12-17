import SwiftUI
import SwiftData

/// Use an absolute end time so suspending the app or dropping display ticks
/// never extends a running session. Paused time does not count as active time.
struct BuddyFocusClock {
    let length: TimeInterval
    private(set) var remaining: TimeInterval
    private(set) var deadline: Date?

    init(minutes: Int, elapsed: TimeInterval = 0) {
        length = Double(max(1, minutes)) * 60
        remaining = max(0, length - max(0, elapsed))
    }

    mutating func resume(at date: Date) {
        guard deadline == nil, remaining > 0 else { return }
        deadline = date.addingTimeInterval(remaining)
    }

    mutating func pause(at date: Date) {
        remaining = remaining(at: date)
        deadline = nil
    }

    func remaining(at date: Date) -> TimeInterval {
        guard let deadline else { return remaining }
        return min(remaining, max(0, deadline.timeIntervalSince(date)))
    }

    func text(at date: Date) -> String {
        let seconds = Int(remaining(at: date).rounded(.up))
        return String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }

    func progress(at date: Date) -> Double {
        1 - remaining(at: date) / length
    }
}

struct BuddyFocusView: View {
    let item: RhythmTask?
    @Environment(BuddyStore.self) private var store
    @Environment(\.scenePhase) private var scene
    @Query private var tasks: [RhythmTask]
    @State private var clock = BuddyFocusClock(minutes: 25)
    @State private var phase = Phase.ready
    @State private var actual = 25
    @State private var reflection = ""

    enum Phase { case ready, running, paused, reviewing }

    private var resting: Bool { item == nil }
    private var heading: String {
        switch phase {
        case .reviewing: "完成确认"
        case .paused: "已暂停"
        default: resting ? "休息一下" : "专注中"
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                BuddyCircle("chevron.left", "返回") { goBack() }
                Spacer()
                if phase == .paused {
                    BuddyCircle("xmark", "结束计时") { store.home() }
                }
            }
            .overlay { Text(heading).font(.headline) }
            .padding(.horizontal, 22).padding(.vertical, 7)
            BuddyTaskBody {
                if phase == .reviewing, let item {
                    finishForm(item)
                } else {
                    Spacer(minLength: 4)
                    dial
                    explanation.padding(.top, 20)
                    Spacer(minLength: 6)
                }
            }
            BuddyTaskActions { actions }
        }
        .onAppear(perform: start)
        .onDisappear {
            if phase == .running, !resting, scene == .active { pause() }
        }
        .onChange(of: scene) { _, current in
            if current == .active { checkDeadline() }
        }
        .task(id: clock.deadline) {
            guard let deadline = clock.deadline else { return }
            while !Task.isCancelled && Date.now < deadline {
                do { try await Task.sleep(for: .seconds(max(0.02, deadline.timeIntervalSinceNow))) }
                catch { return }
            }
            if !Task.isCancelled { checkDeadline() }
        }
    }

    @ViewBuilder private var actions: some View {
        switch phase {
        case .ready:
            ProgressView()
        case .running:
            BuddyPrimary("暂停一下", icon: "pause", action: pause)
                .accessibilityIdentifier("focus.pause")
            BuddySecondary(resting ? "结束休息" : "我做完了") {
                if resting { store.home() }
                else { review() }
            }
        case .paused:
            if clock.remaining > 0 {
                BuddyPrimary(resting ? "继续休息" : "继续专注", icon: "play", action: resume)
                    .accessibilityIdentifier("focus.resume")
            } else if !resting {
                BuddyPrimary("确认用时", icon: "checkmark", action: review)
            }
            if let item {
                if item.scheduleSource != .manual {
                    BuddySecondary("换个时间") { store.push(.snooze(item.id)) }
                } else {
                    BuddySecondary("返回任务") { store.back() }
                }
            } else {
                BuddySecondary("结束休息") { store.home() }
            }
        case .reviewing:
            BuddyPrimary("确认完成", icon: "checkmark", action: finish)
                .accessibilityIdentifier("focus.finish")
            BuddySecondary("返回任务") { store.back() }
        }
    }

    @ViewBuilder private var dial: some View {
        if phase == .paused {
            VStack(spacing: 12) {
                BuddyMascot(mood: resting ? .sleepy : .happy).frame(width: 68, height: 60)
                Text(clock.text(at: .now))
                    .font(.system(size: 46, weight: .semibold, design: .rounded)).monospacedDigit()
                Text(resting ? "剩余休息时间" : "剩余专注时间").font(.footnote).foregroundStyle(BuddyStyle.muted)
            }
            .frame(maxWidth: 265)
            .aspectRatio(1, contentMode: .fit)
            .background(.white, in: Circle())
            .overlay(Circle().strokeBorder(BuddyStyle.rgb(0xC1A9FF), lineWidth: 9))
        } else {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                ZStack {
                    Circle()
                        .fill(resting ? BuddyStyle.rgb(0xFCF7DF) : BuddyStyle.rgb(0xF8F6FF))
                        .shadow(color: BuddyStyle.lilac, radius: 0, y: 7)
                    Circle().strokeBorder(resting ? BuddyStyle.rgb(0xFFDA73) : BuddyStyle.rgb(0xC9B9FF), lineWidth: 9)
                    Circle()
                        .trim(from: 0, to: clock.progress(at: context.date))
                        .stroke(resting ? BuddyStyle.purple : BuddyStyle.hot, style: StrokeStyle(lineWidth: 9, lineCap: .round))
                        .rotationEffect(.degrees(-90)).padding(4.5)
                    ticks
                    VStack(spacing: 10) {
                        BuddyMascot(mood: resting ? .sleepy : .headphones)
                            .frame(maxWidth: 142, maxHeight: 123)
                            .overlay(alignment: .topTrailing) {
                                if resting {
                                    Text("z z Z").font(.headline.bold()).foregroundStyle(BuddyStyle.purple)
                                        .rotationEffect(.degrees(-25)).offset(x: 26, y: -2)
                                }
                            }
                        Text(clock.text(at: context.date))
                            .font(.system(size: 58, weight: .bold, design: .rounded))
                            .monospacedDigit().tracking(-2).lineLimit(1).minimumScaleFactor(0.6)
                    }
                    .padding(42)
                }
                .aspectRatio(1, contentMode: .fit)
                .frame(maxWidth: 320)
            }
        }
    }

    private var ticks: some View {
        Canvas { context, size in
            let radius = min(size.width, size.height) / 2 - 15
            context.translateBy(x: size.width / 2, y: size.height / 2)
            for tick in 0..<60 {
                let length: CGFloat = tick.isMultiple(of: 5) ? 9 : 5
                let mark = Path(CGRect(x: -0.7, y: -radius, width: 1.4, height: length))
                context.fill(mark, with: .color(BuddyStyle.rgb(0xBDAAF5)))
                context.rotate(by: .degrees(6))
            }
        }.accessibilityHidden(true)
    }

    private var explanation: some View {
        VStack(spacing: 14) {
            Text(item?.title ?? (phase == .paused ? "先停一下" : "放松肩膀，慢慢呼吸。"))
                .font(.system(size: 24, weight: .bold))
            Group {
                if phase == .paused {
                    Text("准备好了，再从这里继续。")
                } else if resting {
                    if let next = nextTask, let time = next.windowStart {
                        Text("接下来 · \(BuddyTaskDate.clock(time)) \(next.title)")
                    } else {
                        Text("留五分钟给自己。")
                    }
                } else {
                    Text("这 \(Int(clock.length / 60)) 分钟，专心做一件事。")
                }
            }.font(.body).foregroundStyle(BuddyStyle.muted)
        }.multilineTextAlignment(.center)
    }

    private var nextTask: RhythmTask? {
        tasks.filter { $0.status != .done && ($0.windowStart ?? .distantPast) >= .now }
            .min { ($0.windowStart ?? .distantFuture) < ($1.windowStart ?? .distantFuture) }
    }

    @ViewBuilder private func finishForm(_ item: RhythmTask) -> some View {
        BuddyTaskHeading(title: "辛苦啦！", detail: "花了多久？可以改成实际用时。")
        BuddyTaskSummary(item: item)
        HStack {
            BuddyCircle("minus", "减少五分钟") { actual = max(1, actual - 5) }
                .disabled(actual <= 1)
            Spacer()
            HStack(alignment: .lastTextBaseline, spacing: 4) {
                Text("\(actual)").font(.system(size: 34, weight: .bold)).monospacedDigit()
                Text("分钟").font(.headline)
            }
            Spacer()
            BuddyCircle("plus", "增加五分钟") { actual = min(1_440, actual + 5) }
                .disabled(actual >= 1_440)
        }.padding(.horizontal, 12).padding(.vertical, 24)
        VStack(alignment: .leading, spacing: 8) {
            Text("留句话给自己（选填）").font(.subheadline).foregroundStyle(BuddyStyle.muted)
            TextField("有什么下次还想用的方法？", text: $reflection, axis: .vertical)
                .lineLimit(4...8).buddyField()
        }
        BuddyTaskTip(symbol: "book", text: "写下的心得会保存在随记里。")
        Spacer(minLength: 0)
    }

    // MARK: - Persistent activity tracking

    private func start() {
        guard phase == .ready else { return }
        if let item {
            guard item.status != .done else { store.back(); return }
            let oldTasks = tasks.filter { $0.id != item.id && $0.status == .inProgress && $0.pausedAt == nil }
            for other in oldTasks { other.pause() }
            let resuming = item.status == .inProgress
            if resuming { item.resume() }
            else { item.start() }
            if item.openedAt == nil { item.openedAt = .now }
            guard store.save(oldTasks + [item]) else { store.back(); return }
            for other in oldTasks { store.eventLogService.logTaskPaused(other) }
            if resuming { store.eventLogService.logTaskResumed(item) }
            else { store.eventLogService.logTaskStarted(item) }
            clock = BuddyFocusClock(minutes: min(25, item.buddyDurationMinutes), elapsed: item.totalActiveSeconds)
            clock.resume(at: item.openedAt ?? .now)
        } else {
            clock = BuddyFocusClock(minutes: 5)
            clock.resume(at: .now)
        }
        phase = .running
        checkDeadline()
    }

    private func pause() {
        guard phase == .running else { return }
        var frozen = clock
        frozen.pause(at: .now)
        if let item, item.modelContext != nil, item.status == .inProgress, item.pausedAt == nil {
            let previous = item.totalActiveSeconds
            item.pause()
            item.totalActiveSeconds = max(previous, frozen.length - frozen.remaining)
            guard store.save([item]) else { return }
            store.eventLogService.logTaskPaused(item)
        }
        clock = frozen
        phase = .paused
    }

    private func resume() {
        guard phase == .paused else { return }
        if let item {
            item.resume()
            guard store.save([item]) else { return }
            store.eventLogService.logTaskResumed(item)
        }
        clock.resume(at: .now)
        phase = .running
        checkDeadline()
    }

    private func checkDeadline() {
        guard phase == .running, clock.remaining(at: .now) <= 0 else { return }
        if resting {
            clock.pause(at: .now)
            phase = .paused
            store.home()
            store.toast("休息结束，按自己的节奏来。")
        } else {
            review()
        }
    }

    private func review() {
        if phase == .running { pause() }
        guard phase == .paused else { return }
        let elapsed = max(item?.totalActiveSeconds ?? 0, clock.length - clock.remaining)
        actual = min(1_440, max(1, Int((elapsed / 60).rounded(.up))))
        phase = .reviewing
    }

    private func finish() {
        guard let item, phase == .reviewing, item.status != .done else { return }
        item.complete(actualMinutes: actual)
        if item.windowStart == nil {
            let end = item.completedAt ?? .now
            item.windowStart = end.addingTimeInterval(-Double(actual) * 60)
            item.windowEnd = end
            item.scheduleSource = .auto
            item.buddyInbox = false
            item.buddyConfirmed = true
        }
        let text = reflection.trimmingCharacters(in: .whitespacesAndNewlines)
        if !text.isEmpty { store.context.insert(BuddyNote(text, task: item)) }
        guard store.save([item]) else { return }
        if !text.isEmpty { store.lastGreeting = item.id.uuidString }
        store.notificationScheduler.cancelNotifications(for: item.id)
        store.eventLogService.logTaskCompleted(item)
        store.showCalendar(item.windowStart ?? .now)
        store.toast("已完成 · \(actual) 分钟")
    }

    private func goBack() {
        if phase == .reviewing { phase = .paused }
        else {
            if phase == .running { pause() }
            store.back()
        }
    }
}
