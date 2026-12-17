import SwiftUI

struct BuddyCalendarAgenda: View {
    let selected: Date
    let index: BuddyCalendarIndex
    let choose: (Date) -> Void
    let browse: (Date) -> Void
    let open: (BuddyCalendarItem) -> Void
    @State private var visible: Date?
    @State private var initialDay: Date

    init(selected: Date, index: BuddyCalendarIndex,
         choose: @escaping (Date) -> Void, browse: @escaping (Date) -> Void,
         open: @escaping (BuddyCalendarItem) -> Void) {
        self.selected = selected
        self.index = index
        self.choose = choose
        self.browse = browse
        self.open = open
        let start = BuddyDates.day(selected)
        _visible = State(initialValue: start)
        _initialDay = State(initialValue: start)
    }

    var body: some View {
        let days = Set(index.byDay.keys).union([initialDay]).sorted()
        ScrollView {
            LazyVStack(spacing: 10) {
                ForEach(days, id: \.self) { day in
                    VStack(spacing: 6) {
                        Button { choose(day) } label: {
                            HStack(spacing: 8) {
                                Text(BuddyDates.long(day, year: BuddyDates.year(day) != BuddyDates.year(.now)))
                                Image(systemName: "chevron.right").font(.caption)
                            }
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(BuddyDates.calendar.isDateInToday(day) ? BuddyCalendarColor.hot : BuddyCalendarColor.ink)
                            .contentShape(.rect)
                        }
                        if index[day].isEmpty {
                            Text("没有\(index.kindLabel)").font(.subheadline).foregroundStyle(BuddyCalendarColor.muted).padding()
                        }
                        ForEach(index[day]) { item in
                            BuddyCalendarRow(item: item, select: open)
                        }
                    }
                }
            }
            .scrollTargetLayout()
            .padding(.horizontal, 20)
        }
        .scrollIndicators(.hidden)
        .scrollPosition(id: $visible, anchor: .top)
        .onScrollPhaseChange { _, phase in
            if phase == .idle, let visible, visible != BuddyDates.day(selected) { browse(visible) }
        }
        .buddyCalendarSwipe { direction in
            let target = BuddyDates.adding(.day, direction, to: BuddyDates.day(selected))
            initialDay = target
            visible = target
            browse(target)
        }
    }
}

struct BuddyCalendarDay: View {
    let mode: BuddyCalendarMode
    let selected: Date
    let index: BuddyCalendarIndex
    @Binding var hourHeight: CGFloat
    @Binding var startHour: CGFloat?
    let choose: (_ day: Date, _ picked: Bool) -> Void
    let open: (BuddyCalendarItem) -> Void
    let create: (Date) -> Void

    private var week: Bool { mode == .week }
    private var days: [Date] {
        let start = week ? BuddyDates.monday(selected) : BuddyDates.day(selected)
        return (0..<(week ? 7 : mode == .multi ? 2 : 1)).map { BuddyDates.adding(.day, $0, to: start) }
    }

    private var gutter: CGFloat { week ? 46 : 48 }

    var body: some View {
        let dates = days
        VStack(spacing: 0) {
            strip
            if !week {
                HStack(spacing: 0) {
                    ForEach(dates, id: \.self) { day in
                        Text(BuddyDates.long(day))
                            .font(.system(size: 14, weight: .semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.72)
                            .frame(maxWidth: .infinity)
                    }
                }
                .frame(height: 44)
                .padding(.leading, mode == .multi ? gutter : 0)
            }
            if dates.contains(where: { index[$0].contains(where: \.inHeader) }) {
                dayHeader(dates)
            }
            CalendarTimeline(dates: dates, selected: selected, gutter: gutter, index: index,
                             hourHeight: $hourHeight, startHour: $startHour, open: open, create: create)
                .background(.white)
                .overlay(alignment: .top) {
                    if index.scope != nil, dates.allSatisfy({ index[$0].isEmpty }) {
                        Text("没有匹配的\(index.kindLabel)")
                            .font(.subheadline).foregroundStyle(BuddyCalendarColor.muted)
                            .padding(.horizontal, 14).padding(.vertical, 6)
                            .background(.white, in: Capsule())
                            .padding(.top, 12)
                            .allowsHitTesting(false)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: week ? 12 : 21))
                .padding(.horizontal, week ? 0 : 3)
                .buddyCalendarSwipe { move($0 * (week ? 7 : 1)) }
        }
    }

    private func move(_ days: Int) {
        choose(BuddyDates.adding(.day, days, to: BuddyDates.day(selected)), false)
    }

    private var strip: some View {
        HStack(spacing: 0) {
            ForEach(0..<7, id: \.self) { i in
                let day = BuddyDates.adding(.day, i, to: BuddyDates.monday(selected))
                let second = mode == .multi && day == BuddyDates.adding(.day, 1, to: BuddyDates.day(selected))
                Button { choose(day, true) } label: {
                    let layout = week ? AnyLayout(HStackLayout(spacing: 4)) : AnyLayout(VStackLayout(spacing: 6))
                    layout {
                        Text(BuddyDates.weekdays[i])
                            .foregroundStyle(BuddyCalendarColor.muted)
                            .font(.system(size: 12, weight: .medium))
                        BuddyDateBadge(date: day, selected: selected, size: week ? 29 : 32, secondary: second, solidToday: false)
                    }
                    .frame(maxWidth: .infinity, minHeight: week ? 44 : 64)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(BuddyDates.long(day))
                .accessibilityAddTraits(day == BuddyDates.day(selected) ? .isSelected : [])
            }
        }
        .padding(.leading, week ? gutter : 12)
        .padding(.trailing, week ? 0 : 12)
        .contentShape(.rect)
        .buddyCalendarSwipe { move($0 * 7) }
    }

    private func dayHeader(_ dates: [Date]) -> some View {
        let count = dates.map { day in index[day].filter(\.inHeader).count }.max() ?? 0
        let hasCancelled = dates.contains { index[$0].contains(where: \.cancelled) }
        return HStack(spacing: 0) {
            Text(hasCancelled ? "其他" : "全天").font(.caption2).frame(width: gutter)
            ScrollView {
                HStack(alignment: .top, spacing: 0) {
                    ForEach(dates, id: \.self) { day in
                        VStack(spacing: 2) {
                            ForEach(index[day].filter(\.inHeader)) { item in
                                Button { open(item) } label: {
                                    Text((item.cancelled ? "已取消 · " : item.kindLabel + " · ") + item.title)
                                        .strikethrough(item.cancelled)
                                        .font(.system(size: 12, weight: .medium))
                                        .foregroundStyle(item.category.text)
                                        .lineLimit(1)
                                        .padding(.horizontal, 5)
                                        .frame(maxWidth: .infinity, minHeight: 22, alignment: .leading)
                                        .background(item.category.tint, in: RoundedRectangle(cornerRadius: 6))
                                }
                                .accessibilityLabel(item.summary)
                            }
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
            }
            .frame(height: CGFloat(min(count, week ? 2 : 3) * 24))
            .scrollBounceBehavior(.basedOnSize)
        }
        .padding(.vertical, 3)
    }
}

private struct CalendarTimeline: View {
    let dates: [Date]
    let selected: Date
    let gutter: CGFloat
    let index: BuddyCalendarIndex
    @Binding var hourHeight: CGFloat
    @Binding var startHour: CGFloat?
    let open: (BuddyCalendarItem) -> Void
    let create: (Date) -> Void
    @State private var position = ScrollPosition()
    @State private var scrollY: CGFloat = 0
    @State private var interacted = false

    private var week: Bool { dates.count == 7 }

    var body: some View {
        GeometryReader { proxy in
            let width = max(0, proxy.size.width - gutter)
            let cellWidth = width / CGFloat(dates.count)
            // NavigationStack may push this screen before its scroll view has a
            // viewport. Let SwiftUI apply the anchor at the first actual layout.
            let travel = max(1, 24 * hourHeight - proxy.size.height)
            let anchorY = min(1, (startHour ?? initialHour) * hourHeight / travel)
            ScrollView(.vertical) {
                ZStack(alignment: .topLeading) {
                    grid
                    ForEach(Array(dates.enumerated()), id: \.element) { i, day in
                        column(day, width: cellWidth)
                            .offset(x: gutter + CGFloat(i) * cellWidth)
                    }
                    currentTime(width: cellWidth)
                }
                .frame(width: proxy.size.width, height: 24 * hourHeight)
            }
            .scrollIndicators(.hidden)
            .defaultScrollAnchor(UnitPoint(x: 0, y: anchorY), for: .initialOffset)
            .scrollPosition($position)
            .task(id: proxy.size.height) {
                // During a transition the outgoing scroll view can briefly publish
                // a zero offset. Reapply the chosen time after layout settles.
                guard proxy.size.height > 0 else { return }
                await Task.yield()
                guard !Task.isCancelled, !interacted else { return }
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) { position.scrollTo(y: anchorY * travel) }
            }
            .onScrollGeometryChange(for: CGFloat.self) { max(0, $0.contentOffset.y) } action: { _, y in
                scrollY = y
            }
            .onScrollPhaseChange { _, phase, context in
                if phase == .interacting { interacted = true }
                if interacted, phase == .idle {
                    startHour = max(0, context.geometry.contentOffset.y) / hourHeight
                }
            }
            .simultaneousGesture(MagnifyGesture().onEnded { value in
                let focus = proxy.size.height * value.startAnchor.y
                let height = min(142, max(50, hourHeight * value.magnification))
                let newY = (scrollY + focus) * height / hourHeight - focus
                let offset = max(0, min(24 * height - proxy.size.height, newY))
                hourHeight = height
                startHour = offset / height
                position.scrollTo(y: offset)
            })
        }
    }

    private var initialHour: CGFloat {
        let now = Date()
        let minute: Int
        if BuddyDates.minute(selected) != 0 {
            minute = BuddyDates.minute(selected)
        } else if dates.contains(BuddyDates.day(now)) {
            minute = BuddyDates.minute(now)
        } else if let first = index[selected].first(where: { !$0.inHeader }) {
            minute = first.start < BuddyDates.day(selected) ? 0 : BuddyDates.minute(first.start)
        } else {
            minute = 9 * 60
        }
        return max(0, CGFloat(minute) / 60 - (week ? 1.8 : 1.7))
    }

    private var grid: some View {
        ZStack(alignment: .topLeading) {
            ForEach(0...24, id: \.self) { hour in
                HStack(spacing: 0) {
                    Text(String(format: "%02d:00", hour))
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(BuddyCalendarColor.muted)
                        .frame(width: gutter - 7, height: 16, alignment: .trailing)
                        .padding(.trailing, 7)
                        .offset(y: hour == 0 ? 8 : hour == 24 ? -8 : 0)
                    BuddyCalendarColor.line.frame(height: 1)
                }
                .offset(y: CGFloat(hour) * hourHeight - 8)
                .accessibilityHidden(true)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 24 * hourHeight, alignment: .topLeading)
    }

    private func column(_ day: Date, width: CGFloat) -> some View {
        let slots = BuddyCalendarSlot.layout(index[day], on: day, hourHeight: hourHeight, compact: week)
        return ZStack(alignment: .topLeading) {
            Rectangle()
                .fill(dates.count > 1 && day == BuddyDates.day(selected) ? BuddyCalendarColor.ink.opacity(0.025) : .clear)
                .contentShape(.rect)
                .onTapGesture(coordinateSpace: .local) { point in
                    let minute = min(23 * 60 + 45, max(0, Int(point.y / hourHeight * 4) * 15))
                    if let date = BuddyDates.calendar.date(bySettingHour: minute / 60, minute: minute % 60, second: 0, of: day) {
                        create(date)
                    }
                }
                .accessibilityHidden(true)
            if day != dates.first {
                BuddyCalendarColor.line.frame(width: 1)
            }
            ForEach(slots) { slot in
                let laneWidth = width / CGFloat(slot.lanes)
                CalendarBlock(item: slot.item, width: max(1, laneWidth - 3), height: slot.bottom - slot.top - 2, open: open)
                    .offset(x: CGFloat(slot.lane) * laneWidth + 1, y: slot.top + 1)
            }
        }
        .frame(width: width, height: 24 * hourHeight)
    }

    private func currentTime(width: CGFloat) -> some View {
        TimelineView(.everyMinute) { clock in
            if let i = dates.firstIndex(of: BuddyDates.day(clock.date)) {
                let y = CGFloat(BuddyDates.minute(clock.date)) * hourHeight / 60
                let x = gutter + width * CGFloat(i)
                ZStack(alignment: .topLeading) {
                    Text(BuddyDates.time(clock.date))
                        .monospacedDigit()
                        .font(.system(size: 13, weight: .semibold))
                        .frame(width: gutter, height: 18)
                        .background(.white)
                        .offset(y: max(0, min(y - 9, hourHeight * 24 - 18)))
                    Rectangle().frame(width: width, height: 1).offset(x: x, y: y)
                    Circle().frame(width: 6, height: 6).offset(x: x - 3, y: y - 3)
                }
                .foregroundStyle(BuddyCalendarColor.hot)
            }
        }
        .allowsHitTesting(false)
    }
}

private struct CalendarBlock: View {
    let item: BuddyCalendarItem
    let width: CGFloat
    let height: CGFloat
    let open: (BuddyCalendarItem) -> Void

    var body: some View {
        Button { open(item) } label: {
            Group {
                if height >= 43 && width >= 78 {
                    VStack(alignment: .leading, spacing: 2) {
                        title
                        HStack(spacing: 8) {
                            Text(item.timeLabel)
                            if width > 215, let place = item.location { Text("·  \(place)") }
                        }
                        .font(.system(size: width < 124 ? 10 : 12))
                        if width <= 215 && height >= 65, let place = item.location {
                            Text(place).font(.system(size: 11))
                        }
                    }
                } else {
                    HStack(spacing: 3) {
                        title
                        if width >= 215 {
                            Spacer(minLength: 0)
                            Text(item.timeLabel).font(.system(size: 12))
                        }
                    }
                }
            }
            .lineLimit(1)
            .padding(.leading, width < 124 ? 5 : 10)
            .padding(.trailing, width < 124 ? 1 : 7)
            .padding(.top, height >= 43 ? 5 : 0)
            .frame(width: width, height: height, alignment: height >= 43 ? .topLeading : .leading)
            .foregroundStyle(item.category.text)
            .background(item.category.tint)
            .overlay(alignment: .leading) {
                Capsule().fill(item.category.tone).frame(width: width < 124 ? 2.5 : 3.5)
            }
            .clipShape(RoundedRectangle(cornerRadius: 6))
        }
        .buttonStyle(.plain)
        .opacity(item.done ? 0.78 : 1)
        .accessibilityLabel(item.summary)
    }

    private var title: some View {
        HStack(spacing: 3) {
            Image(systemName: item.kindIcon)
            Text(item.title).strikethrough(item.done)
        }
        .font(.system(size: width < 124 ? 11 : 14, weight: .semibold))
    }
}
