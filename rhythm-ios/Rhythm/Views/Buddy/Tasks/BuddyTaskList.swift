import SwiftData
import SwiftUI

/// A task can have a time on the calendar without becoming an event.
struct BuddyTaskListData {
    enum Section: String, CaseIterable {
        case scheduled, inbox, completed, skipped

        var title: String {
            switch self {
            case .scheduled: "已安排"
            case .inbox: "待安排"
            case .completed: "已完成"
            case .skipped: "已跳过"
            }
        }
    }

    private var groups: [Section: [RhythmTask]] = [:]

    init(_ items: [RhythmTask], query: String = "") {
        let keyword = query.trimmingCharacters(in: .whitespacesAndNewlines)
        for item in items where item.itemType == .task {
            guard keyword.isEmpty || item.title.localizedCaseInsensitiveContains(keyword) else { continue }
            let section: Section
            if item.status == .done {
                section = item.skippedAt == nil ? .completed : .skipped
            } else {
                section = item.buddyInbox || item.windowStart == nil ? .inbox : .scheduled
            }
            groups[section, default: []].append(item)
        }

        groups[.scheduled]?.sort {
            if $0.status != $1.status { return $0.status == .inProgress }
            return ($0.windowStart ?? .distantFuture) < ($1.windowStart ?? .distantFuture)
        }
        // Match the ordering used by the scheduling inbox.
        groups[.inbox]?.sort {
            let lhs = $0.prioritizationRank ?? .infinity
            let rhs = $1.prioritizationRank ?? .infinity
            if lhs != rhs { return lhs < rhs }
            if $0.priority != $1.priority { return $0.priority.sortOrder < $1.priority.sortOrder }
            return $0.createdAt > $1.createdAt
        }
        groups[.completed]?.sort { ($0.completedAt ?? $0.createdAt) > ($1.completedAt ?? $1.createdAt) }
        groups[.skipped]?.sort { ($0.skippedAt ?? $0.createdAt) > ($1.skippedAt ?? $1.createdAt) }
    }

    subscript(_ section: Section) -> [RhythmTask] { groups[section] ?? [] }

    func sections(matching selection: Section?) -> [Section] {
        Section.allCases.filter { (selection == nil || selection == $0) && !self[$0].isEmpty }
    }
}

struct BuddyTaskList: View {
    @Environment(BuddyStore.self) private var store
    @Query private var tasks: [RhythmTask]
    @State private var selection: BuddyTaskListData.Section?
    @State private var searching = false
    @State private var query = ""
    @FocusState private var searchFocused: Bool

    var body: some View {
        let data = BuddyTaskListData(tasks, query: query)
        let sections = data.sections(matching: selection)
        VStack(spacing: 0) {
            header
            ScrollView(.horizontal) {
                HStack(spacing: 6) {
                    filter(nil)
                    ForEach(BuddyTaskListData.Section.allCases, id: \.self) { section in
                        if section != .skipped || selection == section || !data[section].isEmpty {
                            filter(section)
                        }
                    }
                }.padding(.horizontal, 20)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)

            ScrollView {
                if sections.isEmpty {
                    emptyState
                } else {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(sections, id: \.self) { section in
                            let items = data[section]
                            HStack(spacing: 8) {
                                Text(section.title)
                                Text(items.count, format: .number).monospacedDigit()
                            }
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(BuddyStyle.muted)
                            .padding(.leading, 6).padding(.top, 20).padding(.bottom, 9)
                            .accessibilityElement(children: .combine)
                            .accessibilityAddTraits(.isHeader)
                            ForEach(items) { item in
                                row(item, first: item.id == items.first?.id, last: item.id == items.last?.id)
                            }
                        }
                    }
                    .padding(.horizontal, 20).padding(.bottom, 24)
                }
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .scrollBounceBehavior(.basedOnSize)
        }
        .frame(maxWidth: 660)
    }

    private var header: some View {
        HStack(spacing: 8) {
            if searching {
                HStack {
                    Image(systemName: "magnifyingglass").foregroundStyle(BuddyStyle.muted)
                    TextField("搜索任务", text: $query)
                        .focused($searchFocused)
                        .submitLabel(.search)
                        .accessibilityIdentifier("tasks.query")
                        .onAppear { searchFocused = true }
                }
                .padding(.horizontal, 15).frame(minHeight: 46).background(.white, in: Capsule())
                Button("取消") {
                    query = ""
                    searching = false
                }.frame(minWidth: 44, minHeight: 44)
            } else {
                Text("任务").font(.largeTitle.bold()).lineLimit(1).minimumScaleFactor(0.6)
                    .accessibilityAddTraits(.isHeader).accessibilityIdentifier("tasks.title")
                Spacer(minLength: 0)
                BuddyCircle("magnifyingglass", "搜索任务") { searching = true }
                    .accessibilityIdentifier("tasks.search")
                BuddyCircle("tray", "打开待安排") { store.push(.inbox) }
                    .accessibilityIdentifier("tasks.inbox")
                Button { store.push(.capture(false)) } label: {
                    Image(systemName: "plus").font(.title3.weight(.semibold))
                        .foregroundStyle(.white).frame(width: 44, height: 44)
                        .background(BuddyStyle.ink, in: Circle())
                }
                .accessibilityLabel("添加任务").accessibilityIdentifier("tasks.add")
            }
        }
        .padding(.horizontal, 20).padding(.top, 9).padding(.bottom, 14)
    }

    private func filter(_ section: BuddyTaskListData.Section?) -> some View {
        let selected = section == selection
        return Button { selection = section } label: {
            Text(section?.title ?? "全部").font(.subheadline.weight(.semibold))
                .foregroundStyle(selected ? Color.white : BuddyStyle.muted)
                .padding(.horizontal, 14).padding(.vertical, 9)
                .background(selected ? BuddyStyle.ink : Color.white.opacity(0.58), in: Capsule())
                .frame(minHeight: 44).contentShape(Rectangle())
        }
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("tasks.filter." + (section?.rawValue ?? "all"))
    }

    private var emptyState: some View {
        let hasQuery = !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        return VStack(spacing: 14) {
            BuddyMascot(mood: .happy).frame(height: 142)
            Text(hasQuery ? "没有找到匹配的任务" : selection.map { "暂时没有\($0.title)的任务" } ?? "还没有任务")
                .font(.title3.bold())
            if hasQuery {
                BuddyPill(title: "清除搜索", symbol: "xmark") { query = "" }
            } else if selection != nil {
                BuddyPill(title: "查看全部任务", symbol: "checklist") { selection = nil }
            } else {
                BuddyPill(title: "记下第一件事", symbol: "plus") { store.push(.capture(false)) }
            }
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, 24).padding(.vertical, 56)
    }

    private func row(_ item: RhythmTask, first: Bool, last: Bool) -> some View {
        let done = item.status == .done
        let top: CGFloat = first ? 22 : 0
        let bottom: CGFloat = last ? 22 : 0
        return HStack(spacing: 4) {
            if !done {
                Button { complete(item) } label: {
                    Image(systemName: item.status.icon).font(.title2)
                        .foregroundStyle(item.status == .inProgress ? BuddyStyle.purple : BuddyStyle.muted)
                        .frame(width: 44, height: 44).contentShape(Rectangle())
                }
                .accessibilityLabel("完成任务，\(item.title)")
                .accessibilityIdentifier("tasks.complete.\(item.id)")
            }
            Button { store.push(.detail(item.id)) } label: {
                HStack(spacing: 4) {
                    if done {
                        Image(systemName: item.skippedAt == nil ? "checkmark.circle.fill" : "forward.circle")
                            .font(.title2).foregroundStyle(BuddyStyle.muted)
                            .frame(width: 44).accessibilityHidden(true)
                    }
                    VStack(alignment: .leading, spacing: 5) {
                        Text(item.title).font(.headline).strikethrough(done)
                            .foregroundStyle(done ? BuddyStyle.muted : BuddyStyle.ink)
                        Text(detail(item)).font(.subheadline).foregroundStyle(BuddyStyle.muted)
                    }
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if !done && item.priority == .urgent {
                        Image(systemName: "flag.fill").foregroundStyle(BuddyStyle.hot).accessibilityLabel("重要")
                    }
                    Image(systemName: "chevron.right").font(.footnote.bold())
                        .foregroundStyle(BuddyStyle.muted).padding(.leading, 5).accessibilityHidden(true)
                }
                .padding(.vertical, 15).contentShape(Rectangle())
            }
            .accessibilityIdentifier("tasks.row.\(item.id)")
        }
        .padding(.leading, 7).padding(.trailing, 18)
        .overlay(alignment: .bottom) { if !last { Divider().padding(.leading, 55) } }
        .background(.white, in: UnevenRoundedRectangle(topLeadingRadius: top, bottomLeadingRadius: bottom,
                                                     bottomTrailingRadius: bottom, topTrailingRadius: top))
    }

    private func detail(_ item: RhythmTask) -> String {
        if let skipped = item.skippedAt { return "已跳过 · \(BuddyStyle.stamp(skipped))" }
        if let completed = item.completedAt { return "已完成 · \(BuddyStyle.stamp(completed))" }
        let status = item.status == .inProgress ? (item.pausedAt == nil ? "进行中 · " : "已暂停 · ") : ""
        if item.buddyInbox || item.windowStart == nil {
            if let due = item.deadline { return status + "截止 \(BuddyStyle.stamp(due))" }
            return status + "预计 \(item.buddyDurationMinutes) 分钟"
        }
        return status + BuddyTaskDate.summary(item)
    }

    private func complete(_ item: RhythmTask) {
        guard item.itemType == .task, item.isActiveItem, item.modelContext != nil else { return }
        item.complete()
        guard store.save([item]) else { return }
        store.eventLogService.logTaskCompleted(item)
        store.toast("已完成「\(item.title)」")
    }
}
