import SwiftUI

struct BuddyCalendarFilters: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var filter: Int
    let systemEnabled: Bool

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("日历分类")
                Spacer()
                Button("完成") { dismiss() }.frame(minHeight: 44)
            }
            .frame(height: 58)
            .font(.system(size: 16, weight: .semibold))
            ForEach(BuddyCalendarCategory.allCases) { category in
                if category != .system || systemEnabled {
                    Divider()
                    Button { filter ^= category.bit } label: {
                        HStack(spacing: 12) {
                            Circle().fill(category.tone).frame(width: 12, height: 12)
                            Text(category.rawValue)
                            Spacer()
                            if filter & category.bit != 0 {
                                Image(systemName: "checkmark").fontWeight(.semibold)
                            }
                        }
                        .frame(height: 57)
                        .contentShape(.rect)
                    }
                    .accessibilityAddTraits(filter & category.bit != 0 ? .isSelected : [])
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .buttonStyle(.plain)
        .foregroundStyle(BuddyCalendarColor.ink)
        .presentationDetents([.height(systemEnabled ? 380 : 325)])
    }
}

struct BuddyCalendarSearch: View {
    @Environment(\.dismiss) private var dismiss
    let events: [BuddyCalendarItem]
    let kindLabel: String
    let selected: Date
    let includesSystem: Bool
    let open: (BuddyCalendarItem) -> Void
    @State private var query = ""
    @FocusState private var active: Bool

    private var results: [Date: [BuddyCalendarItem]] {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let from = BuddyDates.day(selected)
        let matches = events.filter { item in
            guard !text.isEmpty else { return item.end > from }
            return item.title.localizedCaseInsensitiveContains(text)
                || item.location?.localizedCaseInsensitiveContains(text) == true
        }
        return Dictionary(grouping: matches) { BuddyDates.day($0.start) }
    }

    var body: some View {
        let groups = results
        VStack(spacing: 12) {
            HStack(spacing: 10) {
                HStack {
                    Image(systemName: "magnifyingglass")
                    TextField("搜索\(kindLabel)", text: $query)
                        .focused($active)
                        .submitLabel(.search)
                        .accessibilityIdentifier("calendar.searchField")
                    if !query.isEmpty {
                        Button { query = "" } label: {
                            Image(systemName: "xmark.circle.fill")
                        }
                        .accessibilityLabel("清空搜索")
                    }
                }
                .padding(.horizontal, 14)
                .frame(height: 48)
                .background(BuddyCalendarColor.background.opacity(0.4), in: RoundedRectangle(cornerRadius: 15))
                Button("取消") { dismiss() }.font(.system(size: 16, weight: .semibold)).frame(minHeight: 44)
            }
            if includesSystem {
                Text("系统日历搜索范围为所选月份前后各一年")
                    .font(.caption)
                    .foregroundStyle(BuddyCalendarColor.muted)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            ScrollView {
                LazyVStack(spacing: 0, pinnedViews: .sectionHeaders) {
                    ForEach(groups.keys.sorted(), id: \.self) { day in
                        Section {
                            ForEach(groups[day] ?? []) { item in
                                Divider()
                                BuddyCalendarRow(item: item, select: open)
                            }
                        } header: {
                            Text(BuddyDates.long(day, year: BuddyDates.year(day) != BuddyDates.year(.now)))
                                .font(.system(size: 14, weight: .semibold))
                                .frame(maxWidth: .infinity, minHeight: 43, alignment: .leading)
                                .background(.white)
                        }
                    }
                    if groups.isEmpty {
                        Text(query.isEmpty ? "还没有\(kindLabel)" : "没有匹配的\(kindLabel)")
                            .foregroundStyle(BuddyCalendarColor.muted).padding()
                    }
                }
            }
            .scrollDismissesKeyboard(.immediately)
        }
        .padding(.horizontal, 20)
        .padding(.top, 18)
        .foregroundStyle(BuddyCalendarColor.ink)
        .buttonStyle(.plain)
        .presentationDetents([.fraction(0.64), .large])
        .onAppear { active = true }
    }
}

struct BuddyCalendarDetail: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(BuddyStore.self) private var store
    @State private var item: BuddyCalendarItem
    @State private var confirmingCancellation = false
    @State private var error: String?
    let edit: (BuddyCalendarItem) -> Void

    init(item: BuddyCalendarItem, edit: @escaping (BuddyCalendarItem) -> Void) {
        _item = State(initialValue: item)
        self.edit = edit
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button("关闭") { dismiss() }.accessibilityIdentifier("calendar.closeEvent")
                Spacer()
                if item.canEditEvent {
                    Button("编辑") { edit(item) }.fontWeight(.semibold)
                        .accessibilityIdentifier("calendar.edit")
                }
            }
            .frame(height: 50)
            .overlay(Text(item.kindLabel).fontWeight(.semibold))
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(item.source ?? item.category.rawValue)
                        .font(.system(size: 13, weight: .semibold))
                        .padding(.vertical, 7).padding(.horizontal, 10)
                        .background(item.category.tint, in: RoundedRectangle(cornerRadius: 10))
                        .foregroundStyle(item.category.text)
                    Text(item.title)
                        .font(.system(size: 25, weight: .bold))
                        .foregroundStyle(BuddyCalendarColor.ink)
                        .padding(.bottom, 6)
                    Label(item.dateLabel, systemImage: "calendar")
                    Label(item.timeLabel, systemImage: "clock")
                    if let place = item.location, !place.isEmpty {
                        Label(place, systemImage: "mappin.and.ellipse")
                    }
                    if item.isLocalEvent {
                        Label(item.movePolicy.label, systemImage: item.movePolicy == .fixed ? "lock" : "calendar.badge.clock")
                        if item.isInterview || item.priority == .urgent {
                            HStack(spacing: 14) {
                                if item.isInterview { Label("面试", systemImage: "person.2") }
                                if item.priority == .urgent { Label("重要活动", systemImage: "star.fill") }
                            }
                        }
                        Divider()
                        if let error { Text(error).font(.footnote).foregroundStyle(.red) }
                        participation
                    } else {
                        Text("这项安排来自系统日历，如需修改请在「日历」中编辑。").font(.footnote)
                    }
                }
                .foregroundStyle(BuddyCalendarColor.muted)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 18)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .foregroundStyle(BuddyCalendarColor.ink)
        .padding(.horizontal, 20)
        .padding(.top, 10)
        .buttonStyle(.plain)
        .presentationDetents([.height(item.isLocalEvent ? 560 : 375), .large])
        .alert("取消这项活动？", isPresented: $confirmingCancellation) {
            Button("保留活动", role: .cancel) {}
            Button("确认取消", role: .destructive) { record(.cancelled) }
        } message: {
            Text(item.hasExport
                 ? "Rhythm 将取消本机提醒并保留活动记录。Apple 日历中的副本会保留。"
                 : "Rhythm 将取消本机提醒。之后可以从日历恢复活动。")
        }
    }

    @ViewBuilder private var participation: some View {
        if item.eventOutcome == .scheduled {
            TimelineView(.everyMinute) { clock in
                let ready = item.canConfirmAttendance(at: clock.date)
                VStack(alignment: .leading, spacing: 10) {
                    Text(!item.hasValidEventSlot ? "请先编辑活动，补全起止时间。" :
                            ready ? "活动结束后再确认。提前结束也可以，确认时间将记作实际结束时间。" : "活动开始后，可在结束时确认参加。")
                        .font(.footnote)
                    Button { record(.attended) } label: {
                        Label("已参加并结束", systemImage: "checkmark.circle")
                            .font(.headline)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity, minHeight: 48)
                            .background(BuddyCalendarColor.ink, in: Capsule())
                    }
                    .disabled(!ready)
                    .opacity(ready ? 1 : 0.4)
                    .accessibilityIdentifier("calendar.attend")
                }
            }
            Button("取消活动", role: .destructive) { confirmingCancellation = true }
                .foregroundStyle(.red)
                .frame(maxWidth: .infinity, minHeight: 44)
                .accessibilityIdentifier("calendar.cancelEvent")
        } else {
            HStack {
                Text(item.statusLabel ?? "").font(.headline).foregroundStyle(BuddyCalendarColor.ink)
                    .accessibilityIdentifier("calendar.eventStatus")
                if let date = item.eventOutcomeAt { Text(BuddyStyle.stamp(date)).font(.footnote) }
            }
            if item.cancelled && item.hasExport {
                Text("Apple 日历中的副本仍保留，请在系统日历中单独处理。").font(.footnote)
            }
            Button(item.cancelled ? "恢复活动" : "撤销参加记录") { record(.scheduled) }
                .font(.headline).foregroundStyle(BuddyCalendarColor.ink)
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(BuddyCalendarColor.line, in: Capsule())
                .accessibilityIdentifier("calendar.restoreEvent")
        }
    }

    private func record(_ outcome: EventOutcome) {
        guard let id = item.taskID, let event = store.task(id), item.isLocalEvent,
              BuddyCalendarItem.local(event) == item else {
            error = "活动已有变化，请关闭后重新查看。"
            return
        }
        guard store.setEventOutcome(outcome, for: event), let updated = BuddyCalendarItem.local(event) else {
            error = "活动状态未更新，请检查活动时间后重试。"
            return
        }
        error = nil
        item = updated
    }
}

struct BuddyCalendarEditor: View {
    @Environment(BuddyStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let item: BuddyCalendarItem?
    let saved: (Date, BuddyCalendarCategory) -> Void
    @State private var title: String
    @State private var location: String
    @State private var allDay: Bool
    @State private var day: Date
    @State private var start: Date
    @State private var end: Date
    @State private var overnight: Bool
    @State private var category: BuddyCalendarCategory
    @State private var movePolicy: MovePolicy
    @State private var isInterview: Bool
    @State private var important: Bool
    @State private var error: String?
    @State private var confirmDeletion = false

    init(item: BuddyCalendarItem?, date: Date, saved: @escaping (Date, BuddyCalendarCategory) -> Void) {
        self.item = item
        self.saved = saved
        let day = BuddyDates.day(date)
        let start = item?.allDay == true ? BuddyDates.preferredEventTime(on: day) : (item?.start ?? date)
        let end = (item?.allDay == false ? item?.end : nil) ?? start.addingTimeInterval(3600)
        _day = State(initialValue: day)
        _start = State(initialValue: start)
        _end = State(initialValue: end)
        _overnight = State(initialValue: BuddyDates.day(end) > day)
        _allDay = State(initialValue: item?.allDay ?? false)
        _title = State(initialValue: item?.title ?? "")
        _location = State(initialValue: item?.location ?? "")
        _category = State(initialValue: item?.category ?? .work)
        _movePolicy = State(initialValue: item?.movePolicy ?? .fixed)
        _isInterview = State(initialValue: item?.isInterview ?? false)
        _important = State(initialValue: item?.priority == .urgent)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button("取消") { dismiss() }
                Spacer()
                Button("保存", action: save).fontWeight(.semibold)
                    .accessibilityIdentifier("calendar.save")
            }
            .buttonStyle(.plain)
            .frame(height: 54)
            .overlay(Text(item == nil ? "新建活动" : "编辑活动").fontWeight(.semibold))
            if let error {
                Text(error).font(.footnote).foregroundStyle(.red).frame(maxWidth: .infinity, alignment: .leading)
            }
            ScrollView {
                VStack(spacing: 0) {
                    TextField("活动标题", text: $title)
                        .font(.system(size: 22, weight: .semibold))
                        .frame(height: 74)
                        .accessibilityIdentifier("calendar.title")
                    Divider()
                    DatePicker("日期", selection: $day, displayedComponents: .date).frame(height: 56)
                    Divider()
                    Toggle("全天", isOn: $allDay).frame(height: 56)
                        .accessibilityIdentifier("calendar.allDay")
                    if !allDay {
                        Divider()
                        HStack(spacing: 5) {
                            Text("时间").fixedSize()
                            Spacer(minLength: 0)
                            DatePicker("开始", selection: $start, displayedComponents: .hourAndMinute).labelsHidden()
                            Text("至")
                            DatePicker("结束", selection: $end, displayedComponents: .hourAndMinute).labelsHidden()
                        }
                        .frame(height: 56)
                        if overnight || BuddyDates.minute(end) <= BuddyDates.minute(start) {
                            Toggle("次日结束", isOn: $overnight).frame(minHeight: 44)
                        }
                    }
                    if let slot, item?.replacesWindows(with: slot) == true {
                        Text("新时间超出原可选范围，保存后将以新时段为准。")
                            .font(.footnote).foregroundStyle(.orange)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    Divider()
                    HStack {
                        Text("日历")
                        Spacer()
                        Picker("日历", selection: $category) {
                            ForEach(BuddyCalendarCategory.allCases.filter { $0 != .system }) { option in
                                Text(option.rawValue).tag(option)
                            }
                        }
                        .labelsHidden()
                    }
                    .frame(height: 56)
                    Divider()
                    TextField("地点（选填）", text: $location)
                        .frame(height: 56)
                        .accessibilityIdentifier("calendar.location")
                    Divider()
                    VStack(alignment: .leading, spacing: 8) {
                        Picker("改期方式", selection: $movePolicy) {
                            Text(MovePolicy.fixed.label).tag(MovePolicy.fixed)
                            Text(MovePolicy.proposeOnly.label).tag(MovePolicy.proposeOnly)
                        }
                        .pickerStyle(.segmented)
                        .accessibilityIdentifier("calendar.movePolicy")
                        Text(movePolicy == .fixed ? "仅在你手动编辑或明确要求改期时更改时间。" : "搭子可以建议新时段，你确认后才会改期。")
                            .font(.footnote).foregroundStyle(BuddyCalendarColor.muted)
                    }
                    .padding(.vertical, 12)
                    Divider()
                    Toggle("标记为面试", isOn: $isInterview).frame(minHeight: 48)
                        .accessibilityIdentifier("calendar.interview")
                    Divider()
                    Toggle("重要活动", isOn: $important).frame(minHeight: 48)
                        .accessibilityIdentifier("calendar.important")
                    if item != nil {
                        Divider()
                        Button("删除活动", role: .destructive) { confirmDeletion = true }
                            .foregroundStyle(.red)
                            .frame(minHeight: 48)
                    }
                }
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)
        }
        .alert("删除这项活动？", isPresented: $confirmDeletion) {
            Button("取消", role: .cancel) {}
            Button("删除", role: .destructive) {
                guard let item, item.canEditEvent, let id = item.taskID, let task = store.task(id),
                      BuddyCalendarItem.local(task) == item else {
                    error = "活动已有变化，请重新查看。"
                    return
                }
                dismiss()
                store.remove(task)
            }
        } message: {
            Text(item?.title ?? "")
        }
        .presentationDetents([.large])
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .tint(BuddyCalendarColor.ink)
        .foregroundStyle(BuddyCalendarColor.ink)
    }

    private var slot: DateInterval? {
        if allDay {
            let begins = BuddyDates.day(day)
            return DateInterval(start: begins, end: BuddyDates.adding(.day, 1, to: begins))
        }
        let endDay = overnight ? BuddyDates.adding(.day, 1, to: day) : day
        guard let a = BuddyDates.settingClock(start, on: day),
              let b = BuddyDates.settingClock(end, on: endDay), b > a else { return nil }
        // Editing a location or a tag should not truncate stored seconds.
        if let item, item.hasValidEventSlot, !item.allDay,
           BuddyDates.calendar.isDate(a, equalTo: item.start, toGranularity: .minute),
           BuddyDates.calendar.isDate(b, equalTo: item.end, toGranularity: .minute) {
            return DateInterval(start: item.start, end: item.end)
        }
        return DateInterval(start: a, end: b)
    }

    private func save() {
        let name = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let place = location.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { error = "请填写活动标题。"; return }
        guard let slot else {
            error = "请确认起止时间有效，结束时间应晚于开始时间。"
            return
        }
        let begins = slot.start, ends = slot.end
        let task: RhythmTask
        if let item {
            guard item.canEditEvent, let id = item.taskID, let existing = store.task(id),
                  BuddyCalendarItem.local(existing) == item else {
                error = "活动已有变化，请重新查看。"
                return
            }
            task = existing
            if task.windowStart != begins || task.windowEnd != ends {
                if let deadline = item.hardDeadline, ends > deadline {
                    error = "活动结束时间超出原定截止时间，请重新选择。"
                    return
                }
                if item.replacesWindows(with: slot) { task.allowedWindows = [] }
                let change = TaskScheduleChange(changeType: .rescheduled, previousWindowStart: task.windowStart,
                                                previousWindowEnd: task.windowEnd, newWindowStart: begins, newWindowEnd: ends)
                task.scheduleChanges?.append(change)
            }
        } else {
            task = RhythmTask(title: name)
        }
        task.title = name
        task.windowStart = begins
        task.windowEnd = ends
        task.itemType = .event
        task.movePolicy = movePolicy
        task.isInterview = isInterview
        task.priority = important ? .urgent : (item?.priority == .low ? .low : .normal)
        task.buddyLocation = place.isEmpty ? nil : place
        task.buddyAllDay = allDay
        task.buddyCategory = category.rawValue
        task.estimatedMinutes = max(1, Int(ends.timeIntervalSince(begins) / 60))
        guard store.save([task], created: item == nil) else {
            error = "没有保存成功，请重试。"
            return
        }
        saved(begins, category)
    }
}
