import SwiftUI

enum BuddyCalendarColor {
    static let background = BuddyStyle.paper
    static let ink = BuddyStyle.ink
    static let hot = BuddyStyle.hot
    static let muted = BuddyStyle.muted
    static let line = BuddyStyle.rgb(0xEEEAF7)
    static let shadow = BuddyStyle.rgb(0xCFC1F1)
    static let weekend = BuddyStyle.rgb(0x796C95)
    static let selection = BuddyStyle.rgb(0xFFF1AE)
}

extension BuddyCalendarCategory {
    private var palette: (Int, Int, Int) {
        switch self {
        case .work: (0x8262D5, 0xEDE6FF, 0x503096)
        case .life: (0xF4AA23, 0xFFF2B9, 0x8C4412)
        case .exercise: (0x24AC87, 0xD4F7ED, 0x11644C)
        case .social: (0xFF7650, 0xFFE5DF, 0xA6341D)
        case .system: (0x548ACF, 0xE1EDFF, 0x254D86)
        }
    }
    var tone: Color { BuddyStyle.rgb(palette.0) }
    var tint: Color { BuddyStyle.rgb(palette.1) }
    var text: Color { BuddyStyle.rgb(palette.2) }
}

enum BuddyCalendarMode: String, Identifiable {
    case year, compact, stacked, details, monthList, single, multi, agenda, week
    static let density: [Self] = [.compact, .stacked, .details]
    static let months = density + [.monthList]
    static let days: [Self] = [.single, .multi, .agenda]

    var id: String { rawValue }
    var isMonth: Bool { Self.months.contains(self) }
    var label: String {
        switch self {
        case .year: "年"
        case .compact: "紧凑"
        case .stacked: "叠放"
        case .details: "详细信息"
        case .monthList, .agenda: "列表"
        case .single: "单日"
        case .multi: "多日"
        case .week: "周"
        }
    }

    @ViewBuilder var glyph: some View {
        if self == .monthList || self == .agenda {
            Image(systemName: "list.bullet").font(.system(size: 19, weight: .semibold)).frame(width: 22)
        } else {
            VStack(spacing: isMonth ? 5 : 3) {
                ForEach(0..<(isMonth ? 2 : 4), id: \.self) { row in
                    HStack(spacing: 2) {
                        ForEach(0..<(isMonth ? 3 : self == .multi ? 2 : 1), id: \.self) { _ in
                            VStack(spacing: 1.5) {
                                Capsule().frame(height: self == .details ? 5 : !isMonth && row == 0 ? 4 : 2.5)
                                if self == .stacked { Capsule().frame(height: 1.5) }
                            }
                        }
                    }
                }
            }
            .frame(width: 20, height: 22)
        }
    }
}

struct BuddyDateBadge: View {
    let date: Date
    let selected: Date
    var size: CGFloat = 32
    var secondary = false
    var solidToday = true

    var body: some View {
        let today = BuddyDates.calendar.isDateInToday(date)
        let active = BuddyDates.day(date) == BuddyDates.day(selected)
        let highlighted = today && (active || solidToday)
        let muted = BuddyDates.weekday(date) >= 5
        Text(String(BuddyDates.number(.day, date)))
            .font(.system(size: size * 0.56, weight: .semibold))
            .foregroundStyle(active || highlighted ? .white :
                (today ? BuddyCalendarColor.hot : muted ? BuddyCalendarColor.weekend : BuddyCalendarColor.ink))
            .frame(width: size, height: size)
            .background {
                if highlighted {
                    RoundedRectangle(cornerRadius: size * 0.37).fill(BuddyCalendarColor.hot)
                } else if active || secondary {
                    Circle().fill(active ? BuddyCalendarColor.ink : .white.opacity(0.7))
                }
            }
            .rotationEffect(.degrees(highlighted ? -6 : 0))
    }
}

struct BuddyCalendarRow: View {
    let item: BuddyCalendarItem
    let select: (BuddyCalendarItem) -> Void
    var compact = false

    var body: some View {
        Button { select(item) } label: {
            HStack(spacing: 12) {
                VStack(alignment: .trailing, spacing: 2) {
                    if item.allDay {
                        Text("全天")
                    } else {
                        Text(BuddyDates.time(item.start))
                        Text(BuddyDates.time(item.end))
                            .font(.system(size: 12))
                            .foregroundStyle(BuddyCalendarColor.muted)
                    }
                }
                .font(.system(size: 14, weight: .semibold))
                .frame(width: 46, alignment: .trailing)
                RoundedRectangle(cornerRadius: 3)
                    .fill(item.category.tone)
                    .frame(width: 4, height: 36)
                VStack(alignment: .leading, spacing: 3) {
                    Text(item.title)
                        .strikethrough(item.done || item.cancelled)
                        .font(.system(size: 16, weight: .semibold))
                    HStack(spacing: 5) {
                        Image(systemName: item.kindIcon)
                        Text(item.kindLabel)
                        if let status = item.statusLabel { Text(status) }
                        if let location = item.location ?? item.source, !location.isEmpty {
                            Text("· " + location).layoutPriority(-1)
                        }
                    }
                    .font(.system(size: 12)).foregroundStyle(BuddyCalendarColor.muted)
                }
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right").font(.system(size: 11)).foregroundStyle(BuddyCalendarColor.muted)
            }
            .padding(.horizontal, 14)
            .frame(height: compact ? 55 : 63)
            .background(.white, in: RoundedRectangle(cornerRadius: 17))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(item.summary)
    }
}

extension View {
    func buddyCalendarSwipe(_ action: @escaping (Int) -> Void) -> some View {
        simultaneousGesture(DragGesture(minimumDistance: 22)
            .onEnded { value in
                let move = value.translation
                if abs(move.width) > 36 && abs(move.width) > abs(move.height) * 1.28 {
                    action(move.width < 0 ? 1 : -1)
                }
            })
    }
}
