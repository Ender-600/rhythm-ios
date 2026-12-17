import SwiftUI
import SwiftData

@MainActor @ViewBuilder
func buddyTaskDestination(_ route: BuddyRoute) -> some View {
    switch route {
    case .inbox:
        BuddyInbox()
    case .detail(let id), .edit(let id), .snooze(let id), .proposal(let id, _, _), .focus(let id):
        BuddyTaskScreen(id: id, route: route)
    case .rest:
        BuddyFocusView(item: nil)
    default:
        EmptyView()
    }
}

private struct BuddyTaskScreen: View {
    let id: UUID
    let route: BuddyRoute
    @Environment(BuddyStore.self) private var store

    var body: some View {
        if let item = store.task(id), item.itemType == .event {
            Color.clear.onAppear { store.showEvent(item) }
        } else if let item = store.task(id) {
            switch route {
            case .detail: BuddyTaskDetail(item: item)
            case .edit: BuddyTaskPlan(item: item, source: .edit)
            case .snooze: BuddyTaskPlan(item: item, source: .snooze)
            case .proposal(_, let date, _): BuddyTaskPlan(item: item, source: .suggest(date))
            case .focus: BuddyFocusView(item: item)
            default: EmptyView()
            }
        } else {
            BuddyHeader("任务")
            Spacer()
            BuddyHint("这件事已移除。")
            Spacer()
        }
    }
}

/// Keep the action visible on short screens and when a keyboard is present.
struct BuddyTaskBody<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        GeometryReader { geometry in
            ScrollView {
                VStack(spacing: 16, content: content)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 22)
                    .padding(.vertical, 12)
                    .frame(minHeight: geometry.size.height)
            }
            .scrollDismissesKeyboard(.interactively)
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
        }
        .foregroundStyle(BuddyStyle.ink)
    }
}

struct BuddyTaskActions<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(spacing: 4, content: content)
            .padding(.horizontal, 22)
            .padding(.top, 8)
            .padding(.bottom, 6)
    }
}

extension View {
    func buddyPaper(_ fill: Color = .white, radius: CGFloat = 26) -> some View {
        background(fill, in: RoundedRectangle(cornerRadius: radius))
            .background(
                RoundedRectangle(cornerRadius: radius)
                    .fill(Color(red: 0.812, green: 0.756, blue: 0.946))
                    .offset(y: 3)
            )
    }
}

enum BuddyTaskDate {
    static func clock(_ date: Date) -> String {
        BuddyStyle.time(date)
    }

    static func day(_ date: Date) -> String {
        let cal = Calendar.current
        if cal.isDateInToday(date) { return "今天" }
        if cal.isDateInTomorrow(date) { return "明天" }
        if cal.isDateInYesterday(date) { return "昨天" }
        return monthDay(date)
    }

    static func monthDay(_ date: Date) -> String {
        let cal = Calendar.current
        let year = cal.component(.year, from: date)
        let prefix = year != cal.component(.year, from: .now) ? "\(year) 年 " : ""
        return prefix + "\(cal.component(.month, from: date)) 月 \(cal.component(.day, from: date)) 日"
    }

    static func full(_ date: Date) -> String {
        let prefix = day(date)
        return prefix == monthDay(date) ? prefix : prefix + " · " + monthDay(date)
    }

    static func range(_ start: Date, _ end: Date, withDay: Bool = true) -> String {
        let cal = Calendar.current
        let prefix = withDay && !cal.isDateInToday(start) ? day(start) + " " : ""
        let suffix = cal.isDate(start, inSameDayAs: end) ? "" : day(end) + " "
        return prefix + clock(start) + " – " + suffix + clock(end)
    }

    static func summary(_ task: RhythmTask) -> String {
        guard let start = task.windowStart else { return "待安排 · \(task.buddyDurationMinutes) 分钟" }
        if task.buddyAllDay { return full(start) + " · 全天" }
        let end = task.windowEnd ?? start.addingTimeInterval(TimeInterval(task.buddyDurationMinutes * 60))
        return range(start, end)
    }
}

struct BuddyTaskHeading: View {
    let title: String
    let detail: String

    var body: some View {
        HStack(alignment: .bottom, spacing: 10) {
            BuddyMascot(mood: .happy).frame(width: 66, height: 62)
            VStack(alignment: .leading, spacing: 6) {
                Text(title).font(.system(size: 23, weight: .bold))
                Text(detail).font(.subheadline).foregroundStyle(BuddyStyle.muted).lineSpacing(3)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16).padding(.vertical, 15)
            .background(.white, in: UnevenRoundedRectangle(topLeadingRadius: 23, bottomLeadingRadius: 5, bottomTrailingRadius: 23, topTrailingRadius: 23))
        }
        .padding(.bottom, 4)
    }
}

struct BuddyTaskSummary: View {
    let item: RhythmTask
    var name: String? = nil
    var time: String? = nil

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "square.and.pencil")
                .font(.title2).foregroundStyle(Color.indigo)
            VStack(alignment: .leading, spacing: 4) {
                Text(name ?? item.title).font(.headline)
                Text(time ?? BuddyTaskDate.summary(item))
                    .font(.subheadline).foregroundStyle(BuddyStyle.muted)
            }
            Spacer(minLength: 1)
            if item.movePolicy == .fixed { Image(systemName: "lock").font(.subheadline) }
        }.padding(20).buddyPaper()
    }
}

struct BuddyTaskTip: View {
    let symbol: String
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: symbol)
            Text(text).frame(maxWidth: .infinity, alignment: .leading)
        }
        .font(.footnote)
        .foregroundStyle(BuddyStyle.muted)
        .padding(.vertical, 4)
    }
}

struct BuddyTaskStamp: View {
    let symbol: String
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 31, weight: .medium))
                .frame(width: 82, height: 82)
                .buddyPaper(BuddyStyle.lemon)
                .rotationEffect(.degrees(-8))
                .padding(.bottom, 12)
            Text(title).font(.title.bold())
            Text(message).font(.subheadline).foregroundStyle(BuddyStyle.muted)
        }
        .multilineTextAlignment(.center)
        .padding(.vertical, 16)
    }
}

private struct BuddyInbox: View {
    @Environment(BuddyStore.self) private var store
    @Query private var tasks: [RhythmTask]

    private var items: [RhythmTask] {
        tasks.filter { $0.status != .done && $0.itemType == .task && ($0.buddyInbox || $0.windowStart == nil) }
            .sorted {
                if $0.prioritizationRank != $1.prioritizationRank {
                    return ($0.prioritizationRank ?? .infinity) < ($1.prioritizationRank ?? .infinity)
                }
                if $0.priority != $1.priority { return $0.priority.sortOrder < $1.priority.sortOrder }
                return $0.createdAt > $1.createdAt
            }
    }

    var body: some View {
        VStack(spacing: 0) {
            BuddyHeader("待安排") {
                HStack(spacing: 6) {
                    BuddyCircle("magnifyingglass", "搜索任务、活动和随记") { store.push(.search) }
                        .accessibilityIdentifier("inbox.search")
                    BuddyCircle("plus", "添加任务或活动") { store.push(.capture(false)) }
                }
            }
            BuddyTaskBody {
                HStack(spacing: 4) {
                    BuddyMascot(mood: .happy)
                        .frame(width: 122, height: 120)
                        .offset(y: 20)
                    Text(items.isEmpty ? "都安排好啦！" : "先放这儿，\n有空再安排。")
                        .font(.system(size: 21, weight: .bold))
                        .lineSpacing(4)
                        .padding(22)
                        .buddyPaper()
                        .overlay(alignment: .bottomLeading) {
                            RoundedRectangle(cornerRadius: 4).fill(.white)
                                .frame(width: 22, height: 22)
                                .rotationEffect(.degrees(45))
                                .offset(x: 26, y: 8)
                        }
                        .rotationEffect(.degrees(4))
                        .offset(y: -22)
                    Spacer(minLength: 0)
                }.padding(.vertical, 37)
                LazyVStack(spacing: 22) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                        slip(item: item, yellow: index.isMultiple(of: 2) == false)
                    }
                    if items.isEmpty {
                        Text("暂时没有待安排的事").font(.subheadline).foregroundStyle(BuddyStyle.muted)
                        Button("记一件事") { store.push(.capture(false)) }.font(.headline)
                    }
                }.padding(.horizontal, 6)
                Spacer(minLength: 0)
            }
            BuddyTaskActions {
                BuddyPrimary("看看今天的日程", icon: "calendar") { store.showCalendar(.now) }
            }
        }
    }

    private func slip(item: RhythmTask, yellow: Bool) -> some View {
        HStack(spacing: 6) {
            Button {
                store.push(.detail(item.id))
            } label: {
                VStack(alignment: .leading, spacing: 7) {
                    Text(item.title).font(.headline).lineLimit(3)
                    Text("\(item.buddyDurationMinutes) 分钟").font(.subheadline).foregroundStyle(BuddyStyle.muted)
                }.frame(maxWidth: .infinity, alignment: .leading)
            }
            Button {
                store.push(store.flexible ? .proposal(item.id, .now) : .edit(item.id))
            } label: {
                HStack(spacing: 4) {
                    Text(store.flexible ? "找个空档" : "设置时间")
                    Image(systemName: "arrow.up.right")
                }.font(.subheadline.weight(.semibold)).frame(minHeight: 44)
            }
            .fixedSize(horizontal: true, vertical: false)
            .accessibilityIdentifier("inbox.schedule")
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 22)
        .padding(.vertical, 21)
        .frame(minHeight: 106)
        .buddyPaper(yellow ? BuddyStyle.lemon : .white, radius: 23)
        .overlay(alignment: .topLeading) {
            Image(systemName: "paperclip").font(.title2.weight(.semibold))
                .foregroundStyle(yellow ? BuddyStyle.hot : Color.indigo)
                .rotationEffect(.degrees(-28)).offset(x: 21, y: -10)
        }
        .rotationEffect(.degrees(yellow ? 2 : -2))
    }
}

private struct BuddyTaskDetail: View {
    let item: RhythmTask
    @Environment(BuddyStore.self) private var store

    var body: some View {
        VStack(spacing: 0) {
            BuddyHeader("任务详情") {
                BuddyCircle("pencil", "编辑任务") { store.push(.edit(item.id)) }
                    .accessibilityIdentifier("task.edit")
            }
            BuddyTaskBody {
                Spacer(minLength: 10)
                ticket
                if item.status != .done && store.remember && item.movePolicy != .fixed {
                    Button {
                        store.push(.insight(nil))
                    } label: {
                        Label("休息偏好 · \(store.bufferMinutes) 分钟", systemImage: "sparkles")
                            .font(.subheadline).foregroundStyle(BuddyStyle.muted)
                    }
                }
                Spacer(minLength: 10)
            }
            BuddyTaskActions {
                if item.status == .done {
                    BuddyPrimary("聊聊刚才", icon: "message") { store.push(.chat(item.id)) }
                    BuddySecondary("标为未完成", action: reopen)
                } else {
                    BuddyPrimary(item.status == .inProgress ? "继续专注" : "开始专注", icon: "play") {
                        store.push(.focus(item.id))
                    }.accessibilityIdentifier("task.focus")
                    if item.movePolicy == .fixed {
                        BuddySecondary("查看全天安排") { store.showCalendar(item.windowStart ?? .now) }
                    } else {
                        BuddySecondary("晚点再做") { store.push(.snooze(item.id)) }
                    }
                }
            }
        }
    }

    private var ticket: some View {
        VStack(spacing: 12) {
            Image(systemName: "square.and.pencil")
                .font(.system(size: 30, weight: .medium))
                .frame(width: 68, height: 68)
                .background(BuddyStyle.lemon, in: RoundedRectangle(cornerRadius: 23))
                .rotationEffect(.degrees(-7))
            Text(item.status == .done ? (item.skippedAt == nil ? "已完成" : "已跳过") : item.movePolicy.label)
                .font(.subheadline).foregroundStyle(BuddyStyle.muted)
            Text(item.title).font(.system(size: 25, weight: .bold)).multilineTextAlignment(.center)
            GeometryReader { strip in
                Path {
                    $0.move(to: CGPoint(x: 0, y: 1))
                    $0.addLine(to: CGPoint(x: strip.size.width, y: 1))
                }.stroke(BuddyStyle.lilac, style: StrokeStyle(lineWidth: 1.6, dash: [6, 5]))
            }
            .frame(height: 2)
            .overlay {
                HStack {
                    Circle().fill(BuddyStyle.paper)
                    Spacer()
                    Circle().fill(BuddyStyle.paper)
                }.frame(height: 21).padding(.horizontal, -10)
            }
            .padding(.horizontal, -24).padding(.vertical, 13)
            if let start = item.windowStart {
                Text(BuddyTaskDate.full(start)).font(.body)
                let end = item.windowEnd ?? start.addingTimeInterval(Double(item.buddyDurationMinutes * 60))
                Text(item.buddyAllDay ? "全天" : BuddyTaskDate.range(start, end, withDay: false))
                    .font(.system(size: 32, weight: .bold)).monospacedDigit()
                    .minimumScaleFactor(0.65).lineLimit(1)
            } else {
                Text("待安排").font(.title2.bold())
            }
            Label("\(item.status == .done ? "实际" : "共") \(item.actualMinutes ?? item.buddyDurationMinutes) 分钟", systemImage: "clock")
                .font(.subheadline).foregroundStyle(BuddyStyle.muted)
            if let details = item.notes?.nilUnlessContent ?? item.openingAction?.nilUnlessContent ?? item.buddyLocation?.nilUnlessContent {
                Label(details, systemImage: "pencil.line").font(.subheadline)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
                    .background(BuddyStyle.paper.opacity(0.52), in: RoundedRectangle(cornerRadius: 17))
                    .padding(.top, 10)
            }
        }.padding(24).buddyPaper(radius: 30)
    }

    private func reopen() {
        item.status = .notStarted
        item.completedAt = nil
        item.skippedAt = nil
        item.pausedAt = nil
        item.openedAt = nil
        item.totalActiveSeconds = 0
        item.actualMinutes = nil
        if store.save([item]) {
            store.feedback.reopen(taskID: item.id)
            store.toast("已恢复任务")
        }
    }
}

private extension String {
    var nilUnlessContent: String? {
        trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : self
    }
}
