import SwiftUI
import SwiftData

enum BuddyDecisions {
    static func recent(_ tasks: [RhythmTask], now: Date) -> RhythmTask? {
        tasks.filter {
            guard !$0.buddyAllDay, $0.skippedAt == nil, let end = $0.completedAt ?? $0.windowEnd else { return false }
            return end <= now && now.timeIntervalSince(end) < 3 * 3600
        }.max { ($0.completedAt ?? $0.windowEnd ?? .distantPast) < ($1.completedAt ?? $1.windowEnd ?? .distantPast) }
    }

    static func upcoming(_ tasks: [RhythmTask], now: Date) -> [RhythmTask] {
        tasks.filter { task in
            guard task.status != .done, !task.buddyInbox, let start = task.windowStart else { return false }
            return (task.windowEnd ?? start.addingTimeInterval(Double(task.buddyDurationMinutes) * 60)) > now
        }.sorted { ($0.windowStart ?? .distantFuture) < ($1.windowStart ?? .distantFuture) }
    }
}

extension BuddyStore {
    func suggestRest(_ tasks: [RhythmTask]) {
        guard flexible else { toast("请先在「可安排时段」开启灵活排程。"); return }
        let now = Date()
        guard let item = BuddyDecisions.upcoming(tasks, now: now).first(where: {
            $0.status == .notStarted && $0.scheduleSource != .manual && !$0.buddyCalendarEntry && !$0.buddyAllDay &&
                ($0.windowStart.map(Calendar.current.isDateInToday) ?? false)
        }), let start = item.windowStart else {
            toast("今天没有可以挪动的任务。固定日程保持不变。")
            return
        }
        let target = max(now, start).addingTimeInterval(Double(remember ? bufferMinutes : 15) * 60)
        push(.proposal(item.id, target))
    }
}

private struct ChatTail: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: .zero)
        p.addLine(to: CGPoint(x: rect.maxX, y: 0))
        p.addQuadCurve(to: CGPoint(x: 0, y: rect.maxY), control: CGPoint(x: rect.midX, y: rect.maxY))
        p.addQuadCurve(to: .zero, control: CGPoint(x: 6, y: rect.midY))
        return p
    }
}

struct BuddyHome: View {
    @Environment(BuddyStore.self) private var store
    @Query private var tasks: [RhythmTask]
    @Environment(\.verticalSizeClass) private var heightClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var entered = false

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { timeline in
            let now = timeline.date
            let latest = BuddyDecisions.recent(tasks, now: now)
            let muted = store.quietToday || !store.checkIn || NotificationScheduler.isMuted(now, from: store.muteStart, to: store.muteEnd)
            let recent = latest.flatMap { !muted && store.lastGreeting != $0.id.uuidString ? $0 : nil }
            let next = BuddyDecisions.upcoming(tasks, now: now).first
            GeometryReader { geo in
                ScrollView {
                    VStack(spacing: 0) {
                        header
                        Spacer(minLength: 18)
                        bubble(recent, muted: muted, empty: tasks.isEmpty)
                        Button {
                            if let recent { store.push(.chat(recent.id)) }
                            else { store.push(.note(nil)) }
                        } label: {
                            BuddyMascot(mood: muted ? .sleepy : .happy)
                                .frame(height: max(145, min(229, geo.size.height * 0.29)))
                        }.accessibilityLabel("和搭子聊聊")
                            .padding(.top, 14)
                        replies(recent)
                            .padding(.top, 19)
                        Spacer(minLength: 25)
                        ticket(next)
                        BuddyVoiceBar().padding(.top, 14)
                    }
                    .frame(maxWidth: 495)
                    .frame(minHeight: max(0, geo.size.height - 10))
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 22).padding(.bottom, 10)
                }
                .scrollIndicators(.hidden)
                .scrollBounceBehavior(.basedOnSize)
            }
        }
        .onAppear {
            guard !entered else { return }
            withAnimation(reduceMotion ? nil : .spring(duration: 0.36, bounce: 0.18)) { entered = true }
        }
    }

    private var header: some View {
        HStack(spacing: 9) {
            Button { store.push(.memory) } label: {
                HStack(spacing: 0) {
                    Text("Rhythm")
                    Text(".").foregroundStyle(BuddyStyle.hot)
                }
                .font(.system(size: 31, weight: .heavy)).tracking(-1.7)
                .lineLimit(1).minimumScaleFactor(0.7).frame(minHeight: 44)
            }.accessibilityLabel("Rhythm 我的记忆").accessibilityIdentifier("buddy.memory")
            Spacer(minLength: 0)
            BuddyCircle("tray", "待安排") { store.push(.inbox) }.accessibilityIdentifier("buddy.inbox")
            BuddyCircle(store.quietToday ? "bell.slash" : "slider.horizontal.3", "偏好设置") {
                store.push(.settings)
            }.accessibilityIdentifier("buddy.settings")
            BuddyCircle("calendar", "查看日程") { store.push(.calendar) }.accessibilityIdentifier("buddy.calendar")
        }.padding(.top, 7)
    }

    private func bubble(_ recent: RhythmTask?, muted: Bool, empty: Bool) -> some View {
        let greeting: String
        if let recent {
            greeting = recent.title.contains("面试") ? "面试结束啦！\n聊得怎么样？" : "「\(recent.title)」\n感觉怎么样？"
        } else if muted {
            greeting = "好呀，\n想聊的时候叫我。"
        } else if empty {
            greeting = "嗨，今天想\n做点什么？"
        } else {
            greeting = "我在呢，\n慢慢来就好。"
        }
        return Text(greeting)
            .font(.system(size: 28, weight: .bold)).tracking(-0.7).lineSpacing(4)
            .lineLimit(3).minimumScaleFactor(0.76).multilineTextAlignment(.leading)
            .padding(.horizontal, 30).padding(.vertical, 22)
            .buddyCard(radius: 35)
            .overlay(alignment: .bottomLeading) {
                ChatTail().fill(.white).frame(width: 39, height: 30).offset(x: 30, y: 17)
            }.compositingGroup().shadow(color: BuddyStyle.lilac, radius: 0, y: 4)
            .rotationEffect(.degrees(entered ? 2.6 : -2)).scaleEffect(entered ? 1 : 0.9)
            .padding(.leading, 40)
    }

    @ViewBuilder private func replies(_ recent: RhythmTask?) -> some View {
        HStack(spacing: 9) {
            if let recent {
                BuddyPill(title: "超顺利", symbol: "face.smiling") { store.push(.chat(recent.id, positive: true)) }
                BuddyPill(title: "有点累", symbol: "cup.and.saucer") { store.suggestRest(tasks) }
                Button("晚点聊") {
                    store.lastGreeting = recent.id.uuidString
                    store.toast("好，晚点再聊。")
                }.font(.subheadline).foregroundStyle(BuddyStyle.muted).frame(minHeight: 44)
            } else if tasks.isEmpty {
                BuddyPill(title: "记一件事", symbol: "plus") { store.push(.capture(false)) }
                BuddyPill(title: "看看今天", symbol: "calendar") { store.push(.empty) }
            } else {
                BuddyPill(title: "说点什么", symbol: "message") { store.push(.note(nil)) }
                BuddyPill(title: "翻翻记忆", symbol: "book") { store.push(.memory) }
            }
        }.lineLimit(1).minimumScaleFactor(0.75)
    }

    private func ticket(_ next: RhythmTask?) -> some View {
        Button {
            if let next {
                if next.buddyCalendarEntry { store.showCalendar(next.windowStart ?? .now) }
                else { store.push(.detail(next.id)) }
            } else if tasks.isEmpty { store.push(.empty) }
            else if tasks.contains(where: { $0.status != .done && $0.windowStart == nil }) { store.push(.inbox) }
            else { store.showCalendar(.now) }
        } label: {
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(next?.windowStart.map { Calendar.current.isDateInToday($0) ? ($0 <= Date.now ? "进行中" : "接下来") : BuddyStyle.date($0) } ?? "今天")
                        .font(.system(size: 13)).foregroundStyle(BuddyStyle.muted).lineLimit(1).minimumScaleFactor(0.7)
                    Text(next.map { $0.buddyAllDay ? "全天" : $0.windowStart.map(BuddyStyle.time) ?? "待定" } ?? "空闲")
                        .font(.system(size: 23, weight: .bold)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.75)
                }.frame(width: 72, alignment: .leading)
                Path { line in
                    line.move(to: CGPoint(x: 1, y: 0))
                    line.addLine(to: CGPoint(x: 1, y: 63))
                }.stroke(style: StrokeStyle(lineWidth: 2, dash: [5,4]))
                    .foregroundStyle(BuddyStyle.paper).frame(width: 2, height: 63)
                    .overlay {
                        VStack(spacing: 0) {
                            Circle().fill(BuddyStyle.paper).frame(width: 13)
                            Spacer()
                            Circle().fill(BuddyStyle.paper).frame(width: 13)
                        }.frame(width: 13, height: 99)
                    }
                VStack(alignment: .leading, spacing: 5) {
                    Text(next?.title ?? "暂时没有安排").font(.system(size: 17, weight: .semibold))
                    Text(next.map { $0.buddyAllDay ? "查看全天安排" : "\($0.buddyDurationMinutes) 分钟" } ?? "看看日程")
                        .font(.system(size: 13)).foregroundStyle(BuddyStyle.muted)
                }.lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right").font(.footnote.bold())
            }.padding(.horizontal, 19).frame(height: 86).buddyCard(radius: 21)
        }.accessibilityIdentifier("buddy.ticket")
    }
}

struct BuddyVoiceBar: View {
    @Environment(BuddyStore.self) private var store
    var conversationID: UUID?

    private func open(voice: Bool) {
        if let conversationID {
            store.push(.note(conversationID, input: voice ? .voice : .keyboard))
        } else {
            store.push(.capture(voice))
        }
    }

    var body: some View {
        HStack(spacing: 0) {
            Button { open(voice: true) } label: {
                HStack(spacing: 9) {
                    Image(systemName: "waveform").font(.title2)
                    Text(conversationID == nil ? "和我说说" : "接着说").font(.system(size: 17, weight: .semibold))
                }.padding(.leading, 42).frame(maxWidth: .infinity, minHeight: 62).contentShape(Rectangle())
            }.accessibilityIdentifier("buddy.voice")
            Button { open(voice: false) } label: {
                Image(systemName: "keyboard").font(.title3).frame(width: 44, height: 44)
                    .background(.white.opacity(0.15), in: Circle())
            }.padding(.trailing, 9).accessibilityLabel("用键盘输入").accessibilityIdentifier("buddy.type")
        }.foregroundStyle(.white).background(BuddyStyle.ink, in: Capsule())
    }
}

