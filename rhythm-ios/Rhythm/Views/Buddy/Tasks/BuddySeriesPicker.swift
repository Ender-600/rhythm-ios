import SwiftUI
import SwiftData

/// The user links tasks explicitly. A title match never links a series.
struct BuddySeriesPicker: View {
    @Binding var selection: UUID?
    @Query(sort: \RhythmTask.createdAt, order: .reverse) private var tasks: [RhythmTask]

    private var choices: [RhythmTask] {
        var seen = Set<UUID>()
        return tasks.filter { task in
            guard task.itemType == .task, let id = task.seriesID else { return false }
            return seen.insert(id).inserted
        }
    }

    var body: some View {
        let chosen = choices.first { $0.seriesID == selection }
        Menu {
            Button("不归入系列") { selection = nil }
            Button("以此任务新建系列") { selection = UUID() }
            ForEach(choices) { item in
                Button(item.title + " · " + BuddyStyle.stamp(item.createdAt)) { selection = item.seriesID }
            }
        } label: {
            HStack {
                Label("用时参考系列", systemImage: "clock.arrow.circlepath")
                Spacer()
                Text(chosen?.title ?? (selection == nil ? "未选择" : "新系列")).lineLimit(1)
                Image(systemName: "chevron.up.chevron.down")
            }.font(.subheadline).padding(14).buddyPaper()
        }.accessibilityIdentifier("task.series")
    }
}
