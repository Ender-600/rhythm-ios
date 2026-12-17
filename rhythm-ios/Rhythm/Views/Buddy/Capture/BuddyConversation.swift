import SwiftUI

/// Transient conversation. Only explicitly confirmed items and notes reach storage.
struct BuddyTurn: Identifiable {
    enum Link {
        case calendar(Date), tasks, inbox, saveNote, memory
        var label: String {
            switch self {
            case .calendar: "查看日历"
            case .tasks: "查看任务"
            case .inbox: "查看待安排"
            case .saveNote: "保存到记忆"
            case .memory: "打开我的记忆"
            }
        }
    }
    let id = UUID()
    let input: String
    var reply: String
    var link: Link?

    /// Answer common read-only questions with local data. Never send the schedule as chat context.
    static func local(_ input: String, tasks: [RhythmTask], now: Date = .now,
                      calendar: Calendar = .current) -> Self? {
        let message = input.trimmingCharacters(in: .punctuationCharacters.union(.whitespacesAndNewlines))
        switch message.lowercased() {
        case "嗨", "你好", "你好呀", "在吗", "早上好", "晚上好", "hello", "hi":
            return Self(input: input, reply: "我在！可以问我今天有什么安排，也可以告诉我想做的事。")
        case "谢谢", "谢谢你", "谢谢搭子", "thanks":
            return Self(input: input, reply: "不客气，想聊的时候我都在。")
        case "看看任务", "我的任务", "有哪些任务", "我有哪些任务", "还有什么要做", "任务清单":
            let pending = tasks.filter { $0.itemType == .task && $0.status != .done }
            let count = pending.filter { $0.buddyInbox || $0.windowStart == nil }.count
            let summary = pending.isEmpty ? "暂时没有未完成的任务。" : "还有 \(pending.count) 项任务，其中 \(count) 项待安排。"
            return Self(input: input, reply: summary, link: .tasks)
        case "看看今天", "今天有什么安排", "今天有什么日程", "今天的安排", "今天的日程",
             "看看明天", "明天有什么安排", "明天有什么日程", "明天的安排", "明天的日程":
            let tomorrow = message.contains("明天")
            let day = calendar.date(byAdding: .day, value: tomorrow ? 1 : 0, to: now) ?? now
            let prefix = tomorrow ? "明天" : "今天"
            let items = tasks.filter {
                guard $0.isActiveItem, !$0.buddyInbox, let start = $0.windowStart else { return false }
                return calendar.isDate(start, inSameDayAs: day)
            }.sorted { ($0.windowStart ?? now) < ($1.windowStart ?? now) }
            let lines = items.prefix(4).map { item in
                let time = item.buddyAllDay ? "全天" : item.windowStart.map { BuddyStyle.time($0, in: calendar) } ?? ""
                return "\(time)  \(item.title)"
            }
            let reply = lines.isEmpty ? "\(prefix)在 Rhythm 还没有安排。" :
                "\(prefix)在 Rhythm 有 \(items.count) 项安排。\n" + lines.joined(separator: "\n")
            return Self(input: input, reply: reply, link: .calendar(day))
        default:
            return nil
        }
    }
}

struct BuddyBubble: View {
    let text: String
    var mine = false
    var body: some View {
        HStack(alignment: .bottom, spacing: 7) {
            if mine {
                Spacer(minLength: 36)
            } else {
                BuddyMascot().frame(width: 43, height: 41)
            }
            Text(text)
                .font(.body).lineSpacing(4)
                .foregroundStyle(mine ? .white : BuddyStyle.ink)
                .padding(.vertical, 12).padding(.horizontal, 16)
                .background(mine ? BuddyStyle.ink : .white, in: UnevenRoundedRectangle(
                    topLeadingRadius: 21, bottomLeadingRadius: mine ? 21 : 5,
                    bottomTrailingRadius: mine ? 5 : 21, topTrailingRadius: 21))
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier(mine ? "chat.user" : "chat.buddy")
            if !mine { Spacer(minLength: 12) }
        }
    }
}

struct BuddyChatActionStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.footnote.weight(.semibold))
            .foregroundStyle(BuddyStyle.ink)
            .padding(.horizontal, 12).frame(minHeight: 34)
            .background(.white.opacity(configuration.isPressed ? 0.45 : 0.85), in: Capsule())
            .frame(minHeight: 44).contentShape(Rectangle())
    }
}

struct BuddyDictationBar: View {
    let speech: SpeechService
    let recording: Bool
    let finishing: Bool
    let finish: () -> Void
    let keyboard: () -> Void
    let cancel: () -> Void

    var body: some View {
        VStack(spacing: 8) {
            if recording, speech.hasTranscript {
                Text(speech.currentTranscript)
                    .font(.body).frame(maxWidth: .infinity, alignment: .leading)
                    .lineLimit(4).truncationMode(.head)
                    .padding(.horizontal, 8)
            }
            HStack(spacing: 8) {
                Button(action: cancel) {
                    Image(systemName: "xmark").frame(width: 44, height: 44)
                }.accessibilityLabel("取消")
                VStack(alignment: .leading, spacing: 2) {
                    Text(finishing ? "正在转写…" : recording ? "正在听 · \(speech.formattedDuration)" : "准备录音…")
                        .lineLimit(1).font(.caption.weight(.medium)).monospacedDigit().foregroundStyle(BuddyStyle.muted)
                    BuddySpeechMeter(speech: speech)
                }
                Button(action: keyboard) {
                    Image(systemName: "keyboard").frame(width: 44, height: 44)
                }.accessibilityLabel("切换键盘").disabled(finishing)
                Button(action: finish) {
                    Image(systemName: "stop.fill").font(.headline)
                        .frame(width: 44, height: 44).foregroundStyle(.white)
                        .background(BuddyStyle.hot, in: Circle())
                }.accessibilityLabel("说好了").accessibilityHint("结束录音，检查文字后再发送")
                    .disabled(!recording || finishing)
            }
        }
        .padding(10).buddyCard(radius: 26)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("chat.dictation")
    }
}
