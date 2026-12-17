import SwiftUI
import SwiftData
import EventKit

enum BuddyDecisions {
    static func recent(_ tasks: [RhythmTask], now: Date) -> RhythmTask? {
        tasks.filter {
            guard !$0.buddyAllDay, let end = $0.confirmedActivityEnd else { return false }
            return end <= now && now.timeIntervalSince(end) < 3 * 3600
        }.max { ($0.confirmedActivityEnd ?? .distantPast) < ($1.confirmedActivityEnd ?? .distantPast) }
    }

    static func upcoming(_ tasks: [RhythmTask], now: Date) -> [RhythmTask] {
        tasks.filter { task in
            guard task.isActiveItem, !task.buddyInbox, let start = task.windowStart else { return false }
            return (task.windowEnd ?? start.addingTimeInterval(Double(task.buddyDurationMinutes) * 60)) > now
        }.sorted { ($0.windowStart ?? .distantFuture) < ($1.windowStart ?? .distantFuture) }
    }
}

extension BuddyStore {
    func suggestRest(_ tasks: [RhythmTask], after activity: RhythmTask? = nil) {
        guard flexible else { toast("请先在「可安排时段」开启灵活排程。"); return }
        let now = Date()
        guard let item = BuddyDecisions.upcoming(tasks, now: now).first(where: {
            $0.status == .notStarted && $0.movePolicy != .fixed && $0.itemType == .task && !$0.buddyAllDay &&
                ($0.windowStart.map(Calendar.current.isDateInToday) ?? false)
        }), let start = item.windowStart else {
            toast("今天没有可以挪动的任务。固定日程保持不变。")
            return
        }
        let target: Date
        memory.rest = nil
        if let activity, activity.isInterview, let end = activity.confirmedActivityEnd {
            let minutes = memory.active(at: now)?.minutes ?? 30
            target = max(now, start, end.addingTimeInterval(Double(minutes) * 60))
            guard target > start else { toast("面试后的休息时间已经留好了。"); return }
            memory.rest = RestRequest(activityID: activity.id, targetID: item.id, minutes: minutes,
                                      expiresAt: now.addingTimeInterval(3600),
                                      interactionID: proactiveCoordinator.recentInteractionID(taskID: activity.id),
                                      confirmedEnd: end)
        } else {
            target = max(now, start).addingTimeInterval(Double(remember ? bufferMinutes : 15) * 60)
        }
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
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var entered = false
    @State private var invitation: ProactiveInteraction?

    private var visible: Bool { store.path.isEmpty && scenePhase == .active }

    private func refreshInvitation() {
        guard visible else { invitation = nil; return }
        let (context, triggers) = ProactiveContextBuilder.snapshot(store: store, tasks: tasks, now: .now)
        invitation = store.proactiveCoordinator.reserve(triggers, context: context, visibleID: invitation?.id)
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { timeline in
            let now = timeline.date
            let muted = store.quietToday || !store.checkIn || NotificationScheduler.isMuted(now, from: store.muteStart, to: store.muteEnd)
            let recent = visible && !muted ? tasks.first { $0.id == invitation?.trigger.taskID } : nil
            let next = BuddyDecisions.upcoming(tasks, now: now).first
            GeometryReader { geo in
                ScrollView {
                    VStack(spacing: 0) {
                        header
                        Spacer(minLength: 18)
                        bubble(recent, muted: muted, empty: tasks.isEmpty)
                            .id(invitation?.id)
                            .onAppear {
                                if let invitation, recent != nil, invitation.reservedAt != nil {
                                    _ = store.proactiveCoordinator.shown(invitation, at: .now)
                                }
                            }
                        Button {
                            if let recent, let invitation {
                                if invitation.trigger.topic == .reflection { store.push(.chat(recent.id)) }
                                else { openTask(recent, invitation: invitation) }
                            }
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
            .onChange(of: timeline.date) { refreshInvitation() }
        }
        .onChange(of: visible, initial: true) { refreshInvitation() }
        .onReceive(NotificationCenter.default.publisher(for: ModelContext.didSave, object: store.context)) { _ in
            refreshInvitation()
        }
        .onReceive(NotificationCenter.default.publisher(for: .EKEventStoreChanged)) { _ in refreshInvitation() }
        .onDisappear { invitation = nil }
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
        if let recent, let invitation {
            switch invitation.trigger.topic {
            case .reflection:
                greeting = recent.isInterview ? "刚才的面试，\n有什么想记下来？" : "「\(recent.title)」\n感觉怎么样？"
            case .deadline:
                greeting = "「\(recent.title)」截止前\n空档不够，要调整吗？"
            case .repeatedDelay:
                greeting = "「\(recent.title)」挪了几次，\n要换个时间吗？"
            }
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

    private func openTask(_ item: RhythmTask, invitation: ProactiveInteraction) {
        store.proactiveCoordinator.respond(invitation.id, .engaged, at: .now)
        store.push(.detail(item.id))
    }

    @ViewBuilder private func replies(_ recent: RhythmTask?) -> some View {
        HStack(spacing: 9) {
            if let recent, let invitation {
                if invitation.trigger.topic == .reflection {
                    BuddyPill(title: "超顺利", symbol: "face.smiling") {
                        store.proactiveCoordinator.respond(invitation.id, .engaged, at: .now)
                        store.push(.chat(recent.id, positive: true))
                    }
                    BuddyPill(title: "有点累", symbol: "cup.and.saucer") {
                        store.proactiveCoordinator.respond(invitation.id, .engaged, at: .now)
                        self.invitation = nil
                        store.suggestRest(tasks, after: recent)
                    }
                } else {
                    BuddyPill(title: "看看安排", symbol: "calendar") { openTask(recent, invitation: invitation) }
                }
                ProactiveOptions(invitation: invitation) { self.invitation = nil }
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
                if next.itemType == .event { store.showEvent(next) }
                else { store.push(.detail(next.id)) }
            } else if tasks.isEmpty { store.push(.empty) }
            else if tasks.contains(where: { $0.itemType == .task && $0.status != .done && $0.windowStart == nil }) { store.push(.inbox) }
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
                    Text(next.map { $0.buddyAllDay ? "全天活动" : "\($0.itemType.label) · \($0.buddyDurationMinutes) 分钟" } ?? "看看日程")
                        .font(.system(size: 13)).foregroundStyle(BuddyStyle.muted)
                }.lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right").font(.footnote.bold())
            }.padding(.horizontal, 19).frame(height: 86).buddyCard(radius: 21)
        }.accessibilityIdentifier("buddy.ticket")
    }
}

struct ProactiveOptions: View {
    @Environment(BuddyStore.self) private var store
    let invitation: ProactiveInteraction
    let close: () -> Void

    var body: some View {
        let choices = [5, 10, 20].filter {
            !invitation.isRetry && Date.now.addingTimeInterval(Double($0 * 60)) < invitation.trigger.expiresAt
        }
        Menu {
            ForEach(choices, id: \.self) { minutes in
                Button("\(minutes) 分钟后再问") {
                    let now = Date.now
                    let later = now.addingTimeInterval(Double(minutes * 60))
                    if store.proactiveCoordinator.respond(invitation.id, .later, at: now, retryAt: later) {
                        store.toast("好，稍后有空时再聊。")
                    }
                    close()
                }
            }
            Button("这次不用了") {
                store.proactiveCoordinator.respond(invitation.id, .declined, at: .now)
                close()
            }
            Button("今天先别问我") {
                store.proactiveCoordinator.respond(invitation.id, .quiet, at: .now)
                store.quietToday = true
                close()
            }
        } label: {
            Text(choices.isEmpty ? "先不聊" : "晚点聊")
                .font(.subheadline).foregroundStyle(BuddyStyle.muted).frame(minHeight: 44)
        }.accessibilityIdentifier("buddy.proactive.options")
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

