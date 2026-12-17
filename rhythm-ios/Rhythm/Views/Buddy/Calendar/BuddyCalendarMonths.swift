import SwiftUI

private struct CalendarMasthead: View {
    let date: Date
    var yearly = false
    var compact = false

    var body: some View {
        HStack(alignment: .center) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(String(BuddyDates.number(yearly ? .year : .month, date)))
                    .font(.system(size: compact ? 32 : 38, weight: .bold))
                    .tracking(-1.6)
                Text(yearly ? "年" : "月").font(.system(size: 27, weight: .bold))
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            Spacer()
            BuddyMascot()
                .frame(width: compact ? 63 : 74, height: compact ? 55 : 65)
                .rotationEffect(.degrees(5))
                .accessibilityHidden(true)
        }
        .padding(.horizontal, 22)
        .frame(height: compact ? 59 : 73)
    }
}

private struct CalendarWeekdays: View {
    var compact = false
    var body: some View {
        HStack(spacing: 0) {
            ForEach(BuddyDates.weekdays, id: \.self) { name in
                Text(name).frame(maxWidth: .infinity)
            }
        }
        .padding(.horizontal, 15)
        .frame(height: compact ? 30 : 35)
        .font(.system(size: 13, weight: .medium))
        .foregroundStyle(BuddyCalendarColor.muted)
    }
}

/// A year contains up to 366 labels. Draw each miniature as one accessible month button.
private struct YearTile: View {
    let month: Date
    let selected: Date

    var body: some View {
        let chosen = BuddyDates.month(selected) == month
        let lead = BuddyDates.weekday(month)
        let count = BuddyDates.monthLength(month)
        let highlighted = chosen ? BuddyDates.number(.day, selected) : 0
        let today = BuddyDates.month(.now) == month ? BuddyDates.number(.day, .now) : 0
        VStack(alignment: .leading, spacing: 5) {
            Text("\(BuddyDates.number(.month, month))月")
                .font(.system(size: 15, weight: .semibold))
                .padding(.leading, 4)
                .foregroundStyle(chosen ? BuddyCalendarColor.hot : BuddyCalendarColor.ink)
            Canvas { context, size in
                let dx = size.width / 7, dy = size.height / 6
                let badge = min(dx, dy)
                for i in 0..<count {
                    let n = i + 1
                    let x = (CGFloat((i + lead) % 7) + 0.5) * dx
                    let y = (CGFloat((i + lead) / 7) + 0.5) * dy
                    let active = n == highlighted || n == today
                    if active {
                        let rect = CGRect(x: x - badge/2, y: y - badge/2, width: badge, height: badge)
                        context.fill(Path(ellipseIn: rect), with: .color(n == today ? BuddyCalendarColor.hot : BuddyCalendarColor.ink))
                    }
                    let text = Text(String(n))
                        .font(.system(size: min(10.6, dx * 0.72), weight: active ? .semibold : .regular))
                        .foregroundColor(active ? .white : BuddyCalendarColor.ink)
                    context.draw(text, at: CGPoint(x: x, y: y))
                }
            }
            .frame(height: 90)
        }
        .padding(.horizontal, 2)
        .frame(height: 129)
        .background(.white.opacity(chosen ? 1 : 0.69), in: RoundedRectangle(cornerRadius: 12))
    }
}

private struct YearSection: View {
    let year: Date
    let selected: Date
    let choose: (Date) -> Void

    var body: some View {
        VStack(spacing: 0) {
            CalendarMasthead(date: year, yearly: true)
            VStack(spacing: 8) {
                ForEach(0..<4, id: \.self) { row in
                    HStack(spacing: 6) {
                        ForEach(0..<3, id: \.self) { col in
                            tile(row * 3 + col)
                        }
                    }
                }
            }
            .padding(.horizontal, 12)
        }
    }

    private func tile(_ i: Int) -> some View {
        let month = BuddyDates.adding(.month, i, to: year)
        return Button { choose(BuddyDates.select(BuddyDates.number(.day, selected), in: month)) } label: {
            YearTile(month: month, selected: selected)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(String(BuddyDates.number(.year, month)))年\(i+1)月")
        .accessibilityIdentifier(BuddyDates.year(selected) == year
            ? "calendar.month.\(i+1)" : "calendar.month.\(BuddyDates.number(.year, year)).\(i+1)")
    }
}

private struct DayMarkers: View {
    let items: [BuddyCalendarItem]
    let mode: BuddyCalendarMode

    @ViewBuilder var body: some View {
        if mode == .compact || mode == .monthList {
            HStack(spacing: 0) {
                ForEach(items) { $0.category.tone }
            }
            .frame(width: mode == .monthList ? 23 : 30, height: mode == .monthList ? 4 : 6)
            .clipShape(.capsule)
        } else if mode == .details {
            VStack(spacing: items.count > 4 ? 1.5 : 2) {
                ForEach(items.prefix(4)) { event in
                    Text("\(Image(systemName: event.kindIcon)) \(event.title)")
                        .strikethrough(event.cancelled || event.done)
                        .lineLimit(1)
                        .font(.system(size: 10.5, weight: .medium))
                        .tracking(-0.3)
                        .foregroundStyle(event.category.text)
                        .padding(.horizontal, 2)
                        .frame(maxWidth: .infinity, minHeight: items.count > 4 ? 15 : 17, alignment: .leading)
                        .background(event.category.tint, in: RoundedRectangle(cornerRadius: 4))
                }
                if items.count > 4 { remaining(items.count - 4) }
            }
        } else {
            VStack(spacing: items.count > 5 ? 1.5 : 3) {
                ForEach(items.prefix(5)) { event in
                    Capsule().fill(event.category.tone).frame(width: 31, height: items.count > 5 ? 4 : 5)
                }
                if items.count > 5 { remaining(items.count - 5) }
            }
        }
    }

    private func remaining(_ count: Int) -> some View {
        Text("+\(count)").font(.system(size: 9)).foregroundStyle(BuddyCalendarColor.muted)
    }
}

private struct MonthGrid: View {
    let month: Date
    let selected: Date
    let mode: BuddyCalendarMode
    let index: BuddyCalendarIndex
    let choose: (Date) -> Void

    private var short: Bool { mode == .monthList }
    static func rowHeight(_ mode: BuddyCalendarMode) -> CGFloat {
        switch mode {
        case .monthList: 47
        case .compact: 59
        case .details: 124
        default: 85
        }
    }

    var body: some View {
        let lead = BuddyDates.weekday(month)
        let count = BuddyDates.monthLength(month)
        VStack(spacing: 0) {
            ForEach(0..<((lead + count + 6) / 7), id: \.self) { row in
                if row > 0 { BuddyCalendarColor.line.frame(height: 1) }
                HStack(spacing: 0) {
                    ForEach(0..<7, id: \.self) { column in
                        let number = row * 7 + column - lead
                        if number >= 0 && number < count {
                            cell(BuddyDates.adding(.day, number, to: month))
                        } else {
                            Color.clear.frame(maxWidth: .infinity)
                        }
                    }
                }
                .frame(height: Self.rowHeight(mode) - 1)
            }
        }
        .padding(.vertical, short ? 3 : 7)
        .padding(.horizontal, 3)
        .background {
            RoundedRectangle(cornerRadius: 23)
                .fill(.white)
                .shadow(color: BuddyCalendarColor.shadow, radius: 0, y: 3)
        }
        .padding(.horizontal, 12)
    }

    private func cell(_ day: Date) -> some View {
        let list = index[day]
        return Button { choose(day) } label: {
            VStack(spacing: short ? 1 : 5) {
                BuddyDateBadge(date: day, selected: selected, size: short ? 31 : 32, solidToday: !short)
                if !list.isEmpty {
                    DayMarkers(items: list, mode: mode)
                }
            }
            .padding(.top, short ? 2 : 6)
            .padding(.horizontal, 2)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(BuddyDates.long(day))，\(list.isEmpty ? "没有" : "\(list.count) 项")\(index.kindLabel)")
        .accessibilityAddTraits(day == BuddyDates.day(selected) ? .isSelected : [])
        .accessibilityIdentifier(BuddyDates.month(selected) == month
            ? "calendar.date.\(BuddyDates.number(.day, day))" : "calendar.date.\(BuddyDates.label(day, year: true))")
    }
}

/// Stable section IDs keep vertical motion continuous across month and year boundaries.
struct BuddyCalendarPeriods: View {
    let mode: BuddyCalendarMode
    let selected: Date
    let index: BuddyCalendarIndex
    let choose: (Date) -> Void
    let browse: (Date) -> Void
    let zoom: (BuddyCalendarMode) -> Void

    @State private var anchor: Date?
    @State private var origin: Date
    @State private var before = 18
    @State private var after = 18
    private var year: Bool { mode == .year }
    private var unit: Calendar.Component { year ? .year : .month }

    private func periodHeight(_ period: Date) -> CGFloat {
        // Use exact heights above the selected page. A lazy stack estimates the
        // heights of unvisited 4/5/6-week months and lands on the wrong month.
        if year { return 73 + 4 * 129 + 3 * 8 }
        let rows = (BuddyDates.weekday(period) + BuddyDates.monthLength(period) + 6) / 7
        return 73 + 14 + CGFloat(rows) * MonthGrid.rowHeight(mode) - 1
    }

    private func initialAnchor(_ periods: [Date], height: CGFloat) -> UnitPoint {
        let sizes = periods.map { periodHeight($0) + 8 }
        let prior = sizes.prefix(before).reduce(0, +)
        let travel = max(1, sizes.reduce(0, +) - 8 - height)
        return UnitPoint(x: 0, y: min(1, prior / travel))
    }

    init(mode: BuddyCalendarMode, selected: Date, index: BuddyCalendarIndex,
         choose: @escaping (Date) -> Void, browse: @escaping (Date) -> Void, zoom: @escaping (BuddyCalendarMode) -> Void) {
        self.mode = mode
        self.selected = selected
        self.index = index
        self.choose = choose
        self.browse = browse
        self.zoom = zoom
        let start = mode == .year ? BuddyDates.year(selected) : BuddyDates.month(selected)
        _origin = State(initialValue: start)
        _anchor = State(initialValue: start)
    }

    var body: some View {
        VStack(spacing: 0) {
            if !year { CalendarWeekdays() }
            GeometryReader { bounds in
                let periods = ((-before)...after).map { BuddyDates.adding(unit, $0, to: origin) }
                roll(periods: periods, height: bounds.size.height)
            }
        }
    }

    private func roll(periods: [Date], height: CGFloat) -> some View {
        ScrollView {
            let active = anchor ?? origin
            let lower = BuddyDates.adding(unit, -2, to: active)
            let upper = BuddyDates.adding(unit, 2, to: active)
            VStack(spacing: 8) {
                ForEach(periods, id: \.self) { period in
                    Color.clear.frame(height: periodHeight(period))
                        .overlay {
                            if (lower...upper).contains(period) {
                                if year {
                                    YearSection(year: period, selected: selected, choose: choose)
                                } else {
                                    VStack(spacing: 0) {
                                        CalendarMasthead(date: period)
                                        MonthGrid(month: period, selected: selected, mode: mode, index: index, choose: choose)
                                    }
                                }
                            }
                        }
                        .id(period)
                }
            }
            .scrollTargetLayout()
        }
        .scrollIndicators(.hidden)
        .defaultScrollAnchor(initialAnchor(periods, height: height), for: .initialOffset)
        .scrollPosition(id: $anchor, anchor: .top)
        .buddyCalendarSwipe { direction in
            anchor = BuddyDates.adding(unit, direction, to: anchor ?? origin)
        }
        .onChange(of: anchor) { _, period in
            guard let period else { return }
            let delta = BuddyDates.calendar.dateComponents([unit], from: origin, to: period).value(for: unit) ?? 0
            if delta <= 2 - before { before += 18 }
            if delta >= after - 2 { after += 18 }
            let base = year ? BuddyDates.adding(.month, BuddyDates.number(.month, selected) - 1, to: period) : period
            let newDay = BuddyDates.select(BuddyDates.number(.day, selected), in: base)
            if newDay != BuddyDates.day(selected) { browse(newDay) }
        }
        .simultaneousGesture(MagnifyGesture().onEnded { value in
            let scale = value.magnification
            let choices = BuddyCalendarMode.density
            guard let i = choices.firstIndex(of: mode), abs(scale - 1) > 0.1 else { return }
            let next = choices[min(max(i + (scale > 1 ? 1 : -1), 0), 2)]
            if mode != next { zoom(next) }
        })
    }
}

struct BuddyCalendarMonthList: View {
    let selected: Date
    let index: BuddyCalendarIndex
    let choose: (Date) -> Void
    let open: (BuddyCalendarItem) -> Void

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 0) {
                CalendarMasthead(date: selected, compact: true)
                CalendarWeekdays(compact: true)
                MonthGrid(month: BuddyDates.month(selected), selected: selected, mode: .monthList, index: index, choose: choose)
            }
            .simultaneousGesture(DragGesture(minimumDistance: 28).onEnded { value in
                let d = value.translation
                let move = abs(d.width) > abs(d.height) ? d.width : d.height
                if abs(move) > 36 { choose(BuddyDates.adding(.month, move < 0 ? 1 : -1, to: selected)) }
            })
            Text(BuddyDates.long(selected))
                .font(.system(size: 14, weight: .semibold))
                .frame(maxWidth: .infinity, minHeight: 38, alignment: .leading)
                .padding(.top, 6)
                .padding(.horizontal, 20)
            ScrollView {
                LazyVStack(spacing: 4) {
                    if index[selected].isEmpty {
                        Text("没有\(index.kindLabel)").font(.subheadline).foregroundStyle(BuddyCalendarColor.muted).padding()
                    }
                    ForEach(index[selected]) { item in
                        BuddyCalendarRow(item: item, select: open, compact: true)
                    }
                }
                .padding(.horizontal, 20)
            }
            .scrollIndicators(.hidden)
            .id(selected)
        }
    }
}
