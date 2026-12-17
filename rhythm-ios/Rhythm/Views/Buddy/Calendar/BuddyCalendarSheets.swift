import SwiftUI

struct BuddyCalendarFilters: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var filter: Int
    let systemEnabled: Bool

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("日历")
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
                    TextField("搜索日程", text: $query)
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
                        Text(query.isEmpty ? "还没有日程" : "没有匹配的日程")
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
    let item: BuddyCalendarItem
    let edit: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button("关闭") { dismiss() }.accessibilityIdentifier("calendar.closeEvent")
                Spacer()
                if item.taskID != nil {
                    Button("编辑", action: edit).fontWeight(.semibold)
                        .accessibilityIdentifier("calendar.edit")
                }
            }
            .frame(height: 50)
            .overlay(Text("日程").fontWeight(.semibold))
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
                    if item.source != nil {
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
        .presentationDetents([.height(item.source == nil ? 320 : 375), .large])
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
    @State private var category: BuddyCalendarCategory
    @State private var error: String?
    @State private var confirmDeletion = false

    init(item: BuddyCalendarItem?, date: Date, saved: @escaping (Date, BuddyCalendarCategory) -> Void) {
        self.item = item
        self.saved = saved
        let day = BuddyDates.day(date)
        let start = item?.allDay == true ? BuddyDates.preferredEventTime(on: day) : (item?.start ?? date)
        let limit = BuddyDates.adding(.day, 1, to: day).addingTimeInterval(-60)
        let end = item?.allDay == false ? item?.end : nil
        _day = State(initialValue: day)
        _start = State(initialValue: start)
        _end = State(initialValue: end ?? min(start.addingTimeInterval(3600), limit))
        _allDay = State(initialValue: item?.allDay ?? false)
        _title = State(initialValue: item?.title ?? "")
        _location = State(initialValue: item?.location ?? "")
        _category = State(initialValue: item?.category ?? .work)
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
            .overlay(Text(item == nil ? "新建日程" : "编辑日程").fontWeight(.semibold))
            if let error {
                Text(error).font(.footnote).foregroundStyle(.red).frame(maxWidth: .infinity, alignment: .leading)
            }
            ScrollView {
                VStack(spacing: 0) {
                    TextField("日程标题", text: $title)
                        .font(.system(size: 22, weight: .semibold))
                        .frame(height: 74)
                        .accessibilityIdentifier("calendar.title")
                    Divider()
                    DatePicker("日期", selection: $day, displayedComponents: .date).frame(height: 56)
                    Divider()
                    Toggle("全天", isOn: $allDay).frame(height: 56)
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
                    if item != nil {
                        Divider()
                        Button("删除日程", role: .destructive) { confirmDeletion = true }
                            .foregroundStyle(.red)
                            .frame(minHeight: 48)
                    }
                }
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)
        }
        .alert("删除这项日程？", isPresented: $confirmDeletion) {
            Button("取消", role: .cancel) {}
            Button("删除", role: .destructive) {
                guard let id = item?.taskID, let task = store.task(id), task.buddyCalendarEntry else { return }
                dismiss()
                store.remove(task)
            }
        } message: {
            Text(item?.title ?? "")
        }
        .presentationDetents([.height(item == nil ? 455 : 510), .large])
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .tint(BuddyCalendarColor.ink)
        .foregroundStyle(BuddyCalendarColor.ink)
    }

    private func save() {
        let name = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let place = location.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { error = "请填写日程标题。"; return }
        let begins: Date
        let ends: Date
        if allDay {
            begins = BuddyDates.day(day)
            ends = BuddyDates.adding(.day, 1, to: begins)
        } else {
            guard let a = BuddyDates.settingClock(start, on: day),
                  let b = BuddyDates.settingClock(end, on: day), b > a else {
                error = "请确认起止时间有效，结束时间应晚于开始时间。"
                return
            }
            begins = a
            ends = b
        }
        let task: RhythmTask
        if let item {
            guard let id = item.taskID, let existing = store.task(id), existing.buddyCalendarEntry else {
                error = "这项日程已经不存在。"
                return
            }
            task = existing
            if task.windowStart != begins || task.windowEnd != ends {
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
        task.scheduleSource = .manual
        task.buddyConfirmed = true
        task.buddyCalendarEntry = true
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
