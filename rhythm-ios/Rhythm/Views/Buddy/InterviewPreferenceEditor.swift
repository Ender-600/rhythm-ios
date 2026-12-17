import SwiftUI

struct InterviewPreferenceEditor: View {
    @Environment(BuddyStore.self) private var store

    var body: some View {
        let memory = store.memory
        let preference = memory.preference
        VStack(alignment: .leading, spacing: 10) {
            Toggle("面试后预留休息时间", isOn: Binding(
                get: { memory.active(at: .now) != nil },
                set: { enabled in
                    if enabled { memory.confirm(minutes: preference?.minutes ?? 30, source: .settings) }
                    else { memory.setEnabled(false) }
                }
            )).tint(BuddyStyle.ink).accessibilityIdentifier("memory.interview")
            Text("仅用于你标记为面试的任务。已固定的安排保持不变。")
                .font(.footnote).foregroundStyle(BuddyStyle.muted)
            if let preference {
                Picker("休息时长", selection: Binding(
                    get: { preference.minutes },
                    set: { memory.confirm(minutes: $0, source: .settings) }
                )) {
                    ForEach([15, 30, 45], id: \.self) { Text("\($0) 分钟").tag($0) }
                }.pickerStyle(.segmented).disabled(!preference.enabled)
                Text(preference.source == .restPreview ? "来自面试后的调整预览" : "来自排程偏好设置")
                    .font(.footnote)
                if let used = preference.lastUsedAt {
                    Text("最近采用于 \(used.formatted(date: .abbreviated, time: .shortened))").font(.footnote)
                }
                Button("删除面试偏好", role: .destructive) { memory.remove() }
                    .font(.subheadline).frame(minHeight: 42)
            }
        }.padding(16).buddyCard()
    }
}
