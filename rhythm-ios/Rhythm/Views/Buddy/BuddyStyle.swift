import SwiftUI

enum BuddyStyle {
    static let paper = rgb(0xE5DEFB)
    static let ink = rgb(0x211C30)
    static let muted = rgb(0x655C7C)
    static let hot = rgb(0xF94926)
    static let lemon = rgb(0xFFF2B9)
    static let lilac = rgb(0xD1C4F1)
    static let green = rgb(0xD4F7ED)
    static let purple = rgb(0x6442B1)

    static func rgb(_ n: Int) -> Color {
        Color(red: Double((n >> 16) & 255) / 255, green: Double((n >> 8) & 255) / 255, blue: Double(n & 255) / 255)
    }

    nonisolated static func time(_ date: Date) -> String {
        time(date, in: .current)
    }

    nonisolated static func time(_ date: Date, in calendar: Calendar) -> String {
        date.formatted(.verbatim("\(hour: .twoDigits(clock: .twentyFourHour, hourCycle: .zeroBased)):\(minute: .twoDigits)", locale: .current, timeZone: calendar.timeZone, calendar: calendar))
    }

    nonisolated static func date(_ date: Date) -> String {
        let cal = Calendar.current
        return "\(cal.component(.month, from: date)) 月 \(cal.component(.day, from: date)) 日"
    }

    nonisolated static func stamp(_ date: Date) -> String {
        let today = Calendar.current.isDateInToday(date)
        return (today ? "今天" : Self.date(date)) + "  " + time(date)
    }
}

struct BuddyMascot: View {
    enum Mood: String { case happy = "BuddyHappy", sleepy = "BuddySleepy", headphones = "BuddyHeadphones" }
    var mood: Mood = .happy
    var body: some View {
        Image(mood.rawValue).resizable().scaledToFit().accessibilityHidden(true)
    }
}

struct BuddyCircle: View {
    let icon: String
    let label: String
    let action: () -> Void
    init(_ icon: String, _ label: String, action: @escaping () -> Void) {
        self.icon = icon
        self.label = label
        self.action = action
    }
    var body: some View {
        Button(action: action) {
            Image(systemName: icon).font(.system(size: 19, weight: .medium))
                .foregroundStyle(BuddyStyle.ink).frame(width: 44, height: 44)
                .background(.white.opacity(0.69), in: Circle())
        }.accessibilityLabel(label)
    }
}

struct BuddyHeader<Trailing: View>: View {
    @Environment(BuddyStore.self) private var store
    let title: String
    var trailing: Trailing

    init(_ title: String, @ViewBuilder trailing: () -> Trailing) {
        self.title = title
        self.trailing = trailing()
    }

    init(_ title: String) where Trailing == EmptyView {
        self.init(title) { EmptyView() }
    }

    var body: some View {
        Text(title).font(.system(size: 18, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.7)
            .padding(.horizontal, 64).frame(maxWidth: .infinity, minHeight: 46)
            .overlay(alignment: .leading) { BuddyCircle("chevron.left", "返回") { store.back() } }
            .overlay(alignment: .trailing) { trailing }
            .padding(.horizontal, 21).padding(.vertical, 6).accessibilityAddTraits(.isHeader)
    }
}

struct BuddyPrimary: View {
    let text: String
    var icon: String?
    let action: () -> Void
    @Environment(\.isEnabled) private var enabled
    init(_ text: String, icon: String? = nil, action: @escaping () -> Void) {
        self.text = text
        self.icon = icon
        self.action = action
    }
    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                if let icon { Image(systemName: icon).font(.system(size: 19, weight: .medium)) }
                Text(text).font(.system(size: 17, weight: .semibold)).lineLimit(2).minimumScaleFactor(0.8)
            }.foregroundStyle(.white).padding(.horizontal, 14)
                .frame(maxWidth: .infinity, minHeight: 58).background(BuddyStyle.ink, in: Capsule())
        }.accessibilityLabel(text).opacity(enabled ? 1 : 0.5)
    }
}

struct BuddySecondary: View {
    let text: String
    let action: () -> Void
    init(_ text: String, action: @escaping () -> Void) { self.text = text; self.action = action }
    var body: some View {
        Button(action: action) {
            Text(text).font(.system(size: 15, weight: .medium)).foregroundStyle(BuddyStyle.muted)
                .frame(maxWidth: .infinity, minHeight: 48).contentShape(Rectangle())
        }
    }
}

struct BuddyHint: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        HStack(alignment: .bottom, spacing: 8) {
            BuddyMascot().frame(width: 76, height: 69)
            Text(text).font(.system(size: 17, weight: .medium)).lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true).padding(17)
                .background(.white, in: UnevenRoundedRectangle(topLeadingRadius: 24, bottomLeadingRadius: 5, bottomTrailingRadius: 24, topTrailingRadius: 24))
                .shadow(color: BuddyStyle.lilac, radius: 0, y: 3)
            Spacer(minLength: 0)
        }
    }
}

struct BuddyPill: View {
    let title: String
    var symbol: String?
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                if let symbol { Image(systemName: symbol).font(.system(size: 17)) }
                Text(title).font(.system(size: 15, weight: .medium)).lineLimit(1).minimumScaleFactor(0.78)
            }.frame(minHeight: 44).padding(.horizontal, 15)
                .background(.white, in: Capsule()).shadow(color: BuddyStyle.lilac, radius: 0, y: 3)
        }.accessibilityLabel(title)
    }
}

extension View {
    func buddyCard(_ color: Color = .white, radius: CGFloat = 23) -> some View {
        self.background(color, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
    }
    func buddyField() -> some View {
        self.padding(16).buddyCard().font(.body).textFieldStyle(.plain)
    }
    func buddyPage() -> some View {
        self.frame(maxWidth: .infinity, maxHeight: .infinity)
            .foregroundStyle(BuddyStyle.ink)
            .background(BuddyStyle.paper.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
    }
}

struct BuddySheet<Body: View, Actions: View>: View {
    let title: String
    @ViewBuilder var content: () -> Body
    @ViewBuilder var actions: () -> Actions
    var body: some View {
        VStack(spacing: 0) {
            BuddyHeader(title)
            ScrollView {
                VStack(alignment: .leading, spacing: 16) { content() }
                    .padding(.horizontal, 21).padding(.vertical, 14).frame(maxWidth: .infinity)
            }.scrollIndicators(.hidden).scrollDismissesKeyboard(.interactively)
            VStack(spacing: 3) { actions() }.padding(.horizontal, 21).padding(.vertical, 7)
        }
    }
}

