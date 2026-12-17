import SwiftUI
import SwiftData
import EventKit
import UIKit
import Combine

private enum CalendarPanel: Identifiable {
    case search, filters
    case event(BuddyCalendarItem)
    case editor(BuddyCalendarItem?, Date)

    var id: String {
        switch self {
        case .search: "search"
        case .filters: "filters"
        case let .event(item): "event-" + item.id
        case let .editor(item, _): "edit-" + (item?.id ?? "new")
        }
    }
}

struct BuddyCalendarView: View {
    let standalone: Bool
    @Environment(BuddyStore.self) private var store
    @Environment(CaptureShortcutRouter.self) private var shortcuts
    @Environment(\.scenePhase) private var phase
    @Environment(\.verticalSizeClass) private var vertical
    @Environment(\.horizontalSizeClass) private var horizontal
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query private var tasks: [RhythmTask]
    private static let filterKey = "buddy.calendar.filter.v1"
    @State private var filter = BuddyCalendarCategory.allCases.reduce(0) { $0 | $1.bit }
    @State private var scope: ItemType?
    @State private var systemEvents: [AppleCalendarEvent] = []
    @State private var reload = 0
    @State private var focusRevision = 0
    @State private var panel: CalendarPanel?
    @State private var showMenu = false
    @State private var manualWeek: Bool?
    @State private var dayHeight: CGFloat = 82
    @State private var weekHeight: CGFloat = 54
    @State private var dayStart: CGFloat?
    @State private var weekStart: CGFloat?
    @State private var pendingTask: UUID?

    init(standalone: Bool = false) {
        self.standalone = standalone
    }

    private var selected: Date { store.calendarDate }
    private var portrait: BuddyCalendarMode { BuddyCalendarMode(rawValue: store.calendarMode) ?? .stacked }
    private var canRead: Bool {
        store.calendarEnabled && store.calendarService.accessLevel.canRead
    }

    private struct LoadKey: Equatable {
        let enabled: Bool
        let month: Date
        let radius: Int
        let revision: Int
    }

    private var queryKey: LoadKey {
        let searching = panel?.id == "search"
        let loading = scope != .task && canRead && filter & BuddyCalendarCategory.system.bit != 0 && (portrait != .year || searching)
        return LoadKey(enabled: loading, month: BuddyDates.month(selected),
                       radius: searching || portrait == .agenda ? 12 : 3, revision: reload)
    }

    var body: some View {
        let items = BuddyCalendarIndex(tasks: tasks, systemEvents: canRead ? systemEvents : [], filter: filter, scope: scope)
        let key = queryKey
        GeometryReader { proxy in
            let landscape = vertical == .compact || (horizontal == .regular && proxy.size.width > proxy.size.height)
            let wide = manualWeek ?? (portrait == .week || (landscape && portrait != .year))
            let mode: BuddyCalendarMode = wide ? .week : portrait
            ZStack(alignment: .topTrailing) {
                VStack(spacing: 0) {
                    header(mode, width: proxy.size.width)
                    if !wide || proxy.size.width < 640 {
                        scopeBar(mode, width: proxy.size.width)
                    }
                    content(mode, items)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                        .id("\(mode.rawValue)-\(focusRevision)")
                    if !wide && !standalone { footer(mode) }
                }
                .accessibilityHidden(showMenu)
                if showMenu {
                    modeMenu(mode)
                }
            }
            .onChange(of: landscape) { _, _ in
                manualWeek = nil
                showMenu = false
            }
            .onChange(of: mode) { _, _ in showMenu = false }
        }
        .background(BuddyCalendarColor.background.ignoresSafeArea())
        .foregroundStyle(BuddyCalendarColor.ink)
        .buttonStyle(.plain)
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            if let stored = store.defaults.object(forKey: Self.filterKey) as? Int { filter = stored }
        }
        .onChange(of: store.calendarEventID, initial: true) { _, id in
            // A notification may push a second calendar over the selected tab.
            guard let id, !standalone || store.path.isEmpty else { return }
            store.calendarEventID = nil
            guard let task = store.task(id), let item = BuddyCalendarItem.local(task), item.isLocalEvent else {
                store.toast("暂时找不到这项活动。")
                return
            }
            if scope == .task { scope = nil }
            panel = .event(item)
        }
        .onChange(of: filter) { _, value in store.defaults.set(value, forKey: Self.filterKey) }
        .sheet(item: $panel, onDismiss: presentPendingTask) { value in
            sheet(value, items)
                .overlay(alignment: .bottom) { BuddyMessage() }
                .onAppear { shortcuts.calendarSheetVisible = true }
                .onDisappear { shortcuts.calendarSheetVisible = false }
                .environment(\.locale, Locale(identifier: "zh_CN"))
                .preferredColorScheme(.light)
                .presentationBackground(.white)
                .presentationDragIndicator(.hidden)
        }
        .onChange(of: phase) { _, state in
            if state == .active {
                store.calendarService.refreshAuthorizationStatus()
                reload += 1
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .EKEventStoreChanged)) { _ in reload += 1 }
        .task(id: key) {
            guard key.enabled else { systemEvents = []; return }
            // Only the last visible month after a fling is worth asking EventKit about.
            try? await Task.sleep(for: .milliseconds(140))
            guard !Task.isCancelled, store.calendarEnabled else { return }
            let start = BuddyDates.adding(.month, -key.radius, to: key.month)
            let end = BuddyDates.adding(.month, key.radius + 1, to: key.month)
            systemEvents = store.calendarService.events(from: start, to: end, includeAllDay: true)
        }
    }

    @ViewBuilder private func content(_ mode: BuddyCalendarMode, _ items: BuddyCalendarIndex) -> some View {
        switch mode {
        case .year, .compact, .stacked, .details:
            BuddyCalendarPeriods(mode: mode, selected: selected, index: items, choose: { date in
                select(date)
                switchMode(mode == .year ? monthMode : dayMode)
            }, browse: select, zoom: switchMode)
        case .monthList:
            BuddyCalendarMonthList(selected: selected, index: items, choose: select, open: open)
        case .agenda:
            BuddyCalendarAgenda(selected: selected, index: items, choose: { date in
                select(date)
                switchMode(.single)
            }, browse: select, open: open)
        case .week, .single, .multi:
            BuddyCalendarDay(mode: mode, selected: selected, index: items,
                             hourHeight: mode == .week ? $weekHeight : $dayHeight,
                             startHour: mode == .week ? $weekStart : $dayStart,
                             choose: { date, picked in
                store.calendarDate = date
                if mode == .week && picked {
                    // A tap on a week header selects that day for the return to portrait.
                    store.calendarDayMode = "single"
                    store.calendarMode = "single"
                    dayStart = weekStart
                } else if mode == .single && picked {
                    // Picking a day reveals its first appointment. Swiping keeps the same hours.
                    dayStart = nil
                    focusRevision += 1
                }
            }, open: open, create: { panel = .editor(nil, $0) })
        }
    }

    private var monthMode: BuddyCalendarMode {
        let choice = BuddyCalendarMode(rawValue: store.calendarMonthMode) ?? .stacked
        return choice.isMonth ? choice : .stacked
    }
    private var dayMode: BuddyCalendarMode {
        let choice = BuddyCalendarMode(rawValue: store.calendarDayMode) ?? .single
        return BuddyCalendarMode.days.contains(choice) ? choice : .single
    }
    private var transition: Animation? { reduceMotion ? nil : .easeOut(duration: 0.2) }

    private func switchMode(_ mode: BuddyCalendarMode) {
        withAnimation(transition) {
            showMenu = false
            if mode.isMonth { store.calendarMonthMode = mode.rawValue }
            if BuddyCalendarMode.days.contains(mode) { store.calendarDayMode = mode.rawValue }
            store.calendarMode = mode.rawValue
        }
    }

    private func select(_ date: Date) {
        store.calendarDate = date
        dayStart = nil
        weekStart = nil
    }

    private func today() {
        select(.now)
        focusRevision += 1
    }

    private func rotate(toWeek: Bool) {
        if !toWeek && portrait == .week { switchMode(dayMode) }
        manualWeek = toWeek
        guard let scene = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .first(where: { $0.activationState == .foregroundActive }) else { return }
        // The manual fallback also provides a week when orientation is locked.
        scene.requestGeometryUpdate(.iOS(interfaceOrientations: toWeek ? .landscape : .portrait)) { _ in }
    }

    private var todayButton: some View {
        Button("今天", action: today)
            .font(.system(size: 16, weight: .semibold))
            .padding(.horizontal, 17)
            .frame(height: 44)
            .background {
                Capsule().fill(.white).shadow(color: BuddyCalendarColor.shadow, radius: 0, y: 3)
            }
            .accessibilityIdentifier("calendar.today")
    }

    private var scopePicker: some View {
        HStack(spacing: 6) {
            scopeButton(nil)
            scopeButton(.event)
            scopeButton(.task)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("日历内容")
    }

    private func scopeButton(_ type: ItemType?) -> some View {
        let selected = scope == type
        return Button {
            guard scope != type else { return }
            scope = type
        } label: {
            Text(type?.label ?? "全部")
                .font(.subheadline.weight(.semibold))
                .lineLimit(1).minimumScaleFactor(0.7)
                .frame(minWidth: 44, maxWidth: .infinity, minHeight: 38)
                .foregroundStyle(selected ? Color.white : BuddyCalendarColor.muted)
                .background(selected ? BuddyCalendarColor.ink : Color.white.opacity(0.58), in: Capsule())
                .frame(minHeight: 44)
                .contentShape(.rect)
        }
        .accessibilityIdentifier("calendar.scope." + (type?.rawValue ?? "all"))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func scopeBar(_ mode: BuddyCalendarMode, width: CGFloat) -> some View {
        HStack(spacing: 5) {
            scopePicker
            if standalone && mode != .week {
                Button("今天", action: today)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1).minimumScaleFactor(0.7)
                    .frame(width: 44, height: 44)
                    .accessibilityIdentifier("calendar.today")
                BuddyCircle("line.3.horizontal.decrease", "筛选日历分类") { panel = .filters }
                    .accessibilityIdentifier("calendar.filters")
                let year = mode == .year
                BuddyCircle(year ? "calendar" : "rectangle.landscape.rotate", year ? "月视图" : "横屏周视图") {
                    if year { switchMode(monthMode) } else { rotate(toWeek: true) }
                }.accessibilityIdentifier("calendar.orientation")
            }
        }
        .padding(.horizontal, width < 350 ? 8 : 20)
        .padding(.bottom, 4)
    }

    private func header(_ mode: BuddyCalendarMode, width: CGFloat) -> some View {
        let week = mode == .week
        let dateLabel = mode.isMonth ? "\(BuddyDates.number(.year, selected))年" : "\(BuddyDates.number(.month, selected))月"
        return HStack(spacing: 8) {
            if standalone {
                Text("日历").font(week ? .title.bold() : .largeTitle.bold()).lineLimit(1).minimumScaleFactor(0.6)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("calendar.heading")
                if week {
                    BuddyCircle("rectangle.portrait.rotate", "切换竖屏") { rotate(toWeek: false) }
                        .accessibilityIdentifier("calendar.weekBack")
                } else if mode != .year {
                    Button { switchMode(mode.isMonth ? .year : monthMode) } label: {
                        HStack(spacing: 4) {
                            Text(dateLabel)
                            Image(systemName: "chevron.down").font(.caption.bold())
                        }
                        .font(.subheadline.weight(.semibold)).foregroundStyle(BuddyCalendarColor.muted)
                        .lineLimit(1).minimumScaleFactor(0.7)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(.rect)
                    }
                    .accessibilityHint(mode.isMonth ? "查看全年" : "查看整月")
                    .accessibilityIdentifier("calendar.back")
                }
            } else if week {
                backButton("竖屏", id: "calendar.weekBack") { rotate(toWeek: false) }
            } else if mode == .year {
                Button(action: store.home) {
                    HStack(spacing: 5) {
                        Image(systemName: "waveform")
                        Text("Rhythm").tracking(-0.8)
                    }
                    .font(.system(size: 20, weight: .bold))
                    .frame(minHeight: 44)
                }
            } else {
                backButton(dateLabel) {
                    switchMode(mode.isMonth ? .year : monthMode)
                }
            }
            Spacer(minLength: 0)
            if week && width >= 640 {
                scopePicker.frame(maxWidth: 235)
            }
            if week && width >= 550 {
                let first = BuddyDates.monday(selected)
                Text(BuddyDates.label(first) + " – " + BuddyDates.label(BuddyDates.adding(.day, 6, to: first)))
                    .font(.system(size: 16, weight: .semibold))
                    .lineLimit(1).minimumScaleFactor(0.7)
                Spacer(minLength: 0)
            }
            if week {
                todayButton
            } else if mode != .year {
                Button { withAnimation(transition) { showMenu.toggle() } } label: {
                    mode.glyph
                        .frame(width: 44, height: 44)
                        .background(.white.opacity(0.64), in: Circle())
                }
                .accessibilityLabel("切换视图，当前为\(mode.label)")
                .accessibilityIdentifier("calendar.views")
            }
            BuddyCircle("magnifyingglass", "搜索日程") { panel = .search }
                .accessibilityIdentifier("calendar.search")
            Button { panel = .editor(nil, BuddyDates.preferredEventTime(on: selected)) } label: {
                Image(systemName: "plus")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(BuddyCalendarColor.ink, in: Circle())
            }
            .accessibilityLabel("新建活动")
            .accessibilityIdentifier("calendar.add")
        }
        .padding(.horizontal, week ? 3 : (width < 350 ? 8 : 20))
        .frame(height: week ? 48 : (standalone ? 67 : 59))
    }

    private func backButton(_ label: String, id: String = "calendar.back", action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 3) {
                Image(systemName: "chevron.left").font(.system(size: 14, weight: .bold))
                Text(label)
            }
            .font(.system(size: 17, weight: .semibold))
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(.rect)
        }
        .accessibilityIdentifier(id)
    }

    private func footer(_ mode: BuddyCalendarMode) -> some View {
        HStack(spacing: 5) {
            Button(action: store.home) {
                HStack(spacing: 3) {
                    Image(systemName: "chevron.left").font(.system(size: 13, weight: .semibold))
                    Text("搭子")
                }
                .frame(minHeight: 44)
            }.accessibilityIdentifier("calendar.home")
            Spacer(minLength: 1)
            todayButton
            Spacer(minLength: 1)
            Button { panel = .filters } label: {
                Label("分类", systemImage: "square.3.layers.3d").frame(minHeight: 44)
            }.accessibilityIdentifier("calendar.filters")
            Spacer(minLength: 1)
            Button {
                if mode == .year { switchMode(monthMode) }
                else { rotate(toWeek: true) }
            } label: {
                Label(mode == .year ? "月视图" : "横屏", systemImage: mode == .year ? "calendar" : "rectangle.landscape.rotate")
                    .frame(minHeight: 44)
            }.accessibilityIdentifier("calendar.orientation")
        }
        .font(.system(size: 15, weight: .medium))
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .padding(.horizontal, 21)
        .padding(.vertical, 10)
    }

    private func modeMenu(_ mode: BuddyCalendarMode) -> some View {
        ZStack(alignment: .topTrailing) {
            Color.black.opacity(0.18)
                .ignoresSafeArea()
                .onTapGesture { withAnimation(transition) { showMenu = false } }
                .accessibilityHidden(true)
            VStack(spacing: 0) {
                ForEach(mode.isMonth ? BuddyCalendarMode.months : BuddyCalendarMode.days) { choice in
                    Button { switchMode(choice) } label: {
                        HStack(spacing: 13) {
                            choice.glyph
                            Text(choice.label)
                            Spacer()
                            if choice == mode {
                                Image(systemName: "checkmark").font(.system(size: 15, weight: .semibold))
                            }
                        }
                        .font(.system(size: 16, weight: choice == mode ? .semibold : .regular))
                        .padding(.horizontal, 12)
                        .frame(height: 48)
                        .background(choice == mode ? BuddyCalendarColor.selection : .white, in: RoundedRectangle(cornerRadius: 15))
                        .contentShape(.rect)
                    }
                    .accessibilityIdentifier("calendar.mode." + choice.rawValue)
                    .accessibilityAddTraits(choice == mode ? .isSelected : [])
                }
            }
            .padding(6)
            .frame(width: 209)
            .background(.white, in: RoundedRectangle(cornerRadius: 21))
            .shadow(color: BuddyCalendarColor.ink.opacity(0.2), radius: 16, y: 8)
            .padding(.top, 55)
            .padding(.trailing, 45)
            .accessibilityAction(.escape) { showMenu = false }
        }
    }

    private func open(_ item: BuddyCalendarItem) {
        if panel?.id == "search" {
            select(item.start)
            focusRevision += 1
        }
        if let taskID = item.taskID, item.itemType == .task {
            if panel != nil {
                pendingTask = taskID
                panel = nil
            } else { store.push(.detail(taskID)) }
        } else {
            panel = .event(item)
        }
    }

    private func presentPendingTask() {
        if let pendingTask {
            self.pendingTask = nil
            store.push(.detail(pendingTask))
        }
    }

    @ViewBuilder private func sheet(_ value: CalendarPanel, _ items: BuddyCalendarIndex) -> some View {
        switch value {
        case .filters:
            BuddyCalendarFilters(filter: $filter, systemEnabled: canRead)
        case .search:
            BuddyCalendarSearch(events: items.events, kindLabel: items.kindLabel, selected: selected,
                                includesSystem: queryKey.enabled, open: open)
        case .event(let item):
            BuddyCalendarDetail(item: item) { current in panel = .editor(current, current.start) }
        case let .editor(item, date):
            BuddyCalendarEditor(item: item, date: date) { date, category in
                filter |= category.bit
                if scope == .task { scope = nil }
                select(date)
                focusRevision += 1
                panel = nil
            }
        }
    }
}
