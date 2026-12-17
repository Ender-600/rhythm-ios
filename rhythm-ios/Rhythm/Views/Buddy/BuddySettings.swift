import SwiftUI
import SwiftData
import UserNotifications

struct BuddyRow: View {
    let icon: String
    let title: String
    var detail: String?
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: icon).font(.system(size: 18, weight: .medium)).frame(width: 27)
                VStack(alignment: .leading, spacing: 5) {
                    Text(title).font(.body.weight(.medium)).lineLimit(2)
                    if let detail { Text(detail).font(.footnote).foregroundStyle(BuddyStyle.muted) }
                }.multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(BuddyStyle.muted)
            }.padding(.horizontal, 16).padding(.vertical, 12).frame(minHeight: 54).buddyCard()
        }.accessibilityLabel(title)
    }
}

struct BuddyToggle: View {
    let icon: String
    let title: String
    var caption: String?
    @Binding var isOn: Bool
    var body: some View {
        Toggle(isOn: $isOn) {
            HStack(spacing: 11) {
                Image(systemName: icon).font(.system(size: 17, weight: .medium))
                    .frame(width: 36, height: 36).background(BuddyStyle.lemon, in: Circle())
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(.system(size: 16, weight: .semibold))
                    if let caption {
                        Text(caption).font(.system(size: 13)).foregroundStyle(BuddyStyle.muted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }.toggleStyle(.switch).tint(BuddyStyle.ink).padding(.horizontal, 14).padding(.vertical, 13).buddyCard()
    }
}

struct BuddyWelcome: View {
    @Environment(BuddyStore.self) private var store
    var body: some View {
        VStack(spacing: 0) {
            if store.onboarded { BuddyHeader("") }
            ScrollView {
                VStack(spacing: 16) {
                    HStack(spacing: 0) {
                        Text("Rhythm")
                        Text(".").foregroundStyle(BuddyStyle.hot)
                    }.font(.system(size: 49, weight: .heavy)).tracking(-2.8)
                    BuddyMascot().frame(maxWidth: 222)
                        .overlay(alignment: .topLeading) { sticker("heart.fill", -16).offset(x: -34, y: 6) }
                        .overlay(alignment: .topTrailing) { sticker("mic", 13).offset(x: 24, y: -14) }
                        .overlay(alignment: .bottomTrailing) { sticker("calendar", -12).offset(x: 33) }
                        .padding(.vertical, 28)
                    Text("嗨，我是你的日程搭子。").font(.system(size: 24, weight: .bold))
                    Text("说一句，我帮你安排。\n想换个节奏，也可以随时告诉我。")
                        .lineSpacing(6).multilineTextAlignment(.center).foregroundStyle(BuddyStyle.muted)
                }.padding(.horizontal, 24).padding(.top, store.onboarded ? 16 : 48).frame(maxWidth: .infinity)
            }.scrollBounceBehavior(.basedOnSize).scrollIndicators(.hidden)
            Button { store.push(.privacy) } label: {
                Label("只记住你同意留下的事", systemImage: "lock")
                    .font(.subheadline).foregroundStyle(BuddyStyle.muted).frame(minHeight: 48)
            }
            BuddyPrimary("一起开始吧", icon: "arrow.right") { store.push(.permissions) }
                .padding(.horizontal, 22).padding(.bottom, 9).accessibilityIdentifier("buddy.begin")
        }
    }
    private func sticker(_ icon: String, _ angle: Double) -> some View {
        Image(systemName: icon).font(.title2)
            .foregroundStyle(icon.contains("heart") ? BuddyStyle.hot : BuddyStyle.ink)
            .frame(width: 54, height: 54).buddyCard(icon == "mic" ? BuddyStyle.lemon : .white, radius: 15)
            .rotationEffect(.degrees(angle)).shadow(color: BuddyStyle.lilac, radius: 0, y: 3)
    }
}

struct BuddyPermissions: View {
    @Environment(BuddyStore.self) private var store
    @Environment(\.openURL) private var openURL
    @State private var pending = false
    @State private var denied = false
    @Query private var tasks: [RhythmTask]
    var body: some View {
        BuddySheet(title: "权限与连接") {
            BuddyHint("想用哪些功能？\n这些选项随时可以更改。")
            VStack(spacing: 8) {
                BuddyToggle(icon: "calendar", title: "系统日历", caption: "在日历中查看活动的时间、标题和地点，排程时避开忙碌时段。", isOn: Binding(
                    get: { store.calendarEnabled && store.calendarService.accessLevel.canRead },
                    set: { enable in
                        if !enable { store.calendarEnabled = false; return }
                        request {
                            let granted = await store.calendarService.requestFullAccess()
                            store.calendarEnabled = granted
                            return granted
                        }
                    }))
                BuddyToggle(icon: "mic", title: "语音输入", caption: "录入时使用麦克风和语音识别。对 Siri 说「用 Rhythm 记一件事」即可开始。", isOn: Binding(
                    get: { store.voiceEnabled && store.speechService.permissionStatus.canRecord },
                    set: { enable in
                        if !enable { store.voiceEnabled = false; return }
                        request {
                            let granted = await store.speechService.requestPermissions()
                            store.voiceEnabled = granted
                            return granted
                        }
                    }))
                BuddyToggle(icon: "bell", title: "通知", caption: "按你的设置发送日程提醒。主动问候只在首页出现。", isOn: Binding(
                    get: { store.notificationsEnabled && store.notificationScheduler.isAuthorized },
                    set: { enable in
                        if !enable { store.notificationsEnabled = false; store.updateNotifications(); return }
                        request {
                            let granted = await store.notificationScheduler.requestAuthorization()
                            store.notificationsEnabled = granted
                            store.updateNotifications()
                            return granted
                        }
                    }))
            }.disabled(pending)
            if denied {
                Button("到系统设置检查权限") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }.font(.callout.bold()).foregroundStyle(BuddyStyle.purple).frame(minHeight: 44)
            }
            Label("只用文字也能安排任务。关闭这里的开关会停止相关功能，系统授权可在 iPhone 设置中撤回。", systemImage: "lock")
                .font(.footnote).foregroundStyle(BuddyStyle.muted)
            BuddyRow(icon: "shield", title: "隐私与数据", detail: "查看记录的保存方式") { store.push(.privacy) }
            if store.onboarded {
                BuddyToggle(icon: "calendar.badge.plus", title: "同步至 Apple 日历", caption: "将确认的安排写入系统日历。关闭后已导出的活动会保留。", isOn: Binding(
                    get: { store.exportEnabled && store.calendarService.accessLevel.canWrite },
                    set: { enable in
                        if !enable { store.exportEnabled = false; return }
                        request {
                            let granted = await store.calendarService.requestFullAccess()
                            store.exportEnabled = granted
                            return granted
                        }
                    }))
                if store.exportEnabled && store.calendarService.accessLevel.canWrite {
                    BuddyRow(icon: "square.and.arrow.up", title: "导出已有安排", detail: "仅导出尚未同步的未完成日程") {
                        let result = store.calendarService.exportPlannedTasks(tasks.filter { $0.appleCalendarEventIdentifier == nil })
                        do {
                            try store.context.save()
                            store.toast("已导出 \(result.exported) 项，失败 \(result.failed) 项。")
                        } catch { store.toast("导出状态未能保存。") }
                    }
                }
            }
        } actions: {
            BuddyPrimary(store.onboarded ? "完成" : "继续", icon: "arrow.right") {
                if store.onboarded { store.back() } else { finish(skip: false) }
            }.disabled(pending)
            if !store.onboarded {
                BuddySecondary("暂时跳过") { finish(skip: true) }.disabled(pending).accessibilityIdentifier("buddy.skip")
            }
        }
    }

    private func request(_ action: @escaping @MainActor () async -> Bool) {
        pending = true
        Task { denied = !(await action()); pending = false }
    }

    private func finish(skip: Bool) {
        if skip {
            store.notificationsEnabled = false
            store.calendarEnabled = false
            store.exportEnabled = false
            store.voiceEnabled = false
            store.updateNotifications()
        }
        store.onboarded = true
        store.path = skip || !tasks.isEmpty ? [] : [.empty]
    }
}

struct BuddyEmpty: View {
    @Environment(BuddyStore.self) private var store
    var body: some View {
        VStack {
            BuddyHeader(BuddyStyle.date(.now)) {
                BuddyCircle("calendar", "查看月历") { store.showCalendar(.now, mode: "stacked") }
            }
            ScrollView {
                VStack(spacing: 16) {
                    ZStack {
                        VStack(spacing: 0) {
                            Text("\(Calendar.current.component(.month, from: .now)) 月")
                                .foregroundStyle(.white).frame(width: 166, height: 40).background(BuddyStyle.ink)
                            Text("\(Calendar.current.component(.day, from: .now))")
                                .font(.system(size: 80, weight: .bold)).frame(width: 166, height: 123).background(.white)
                        }.clipShape(RoundedRectangle(cornerRadius: 24)).rotationEffect(.degrees(-8)).offset(x: -51)
                        BuddyMascot().frame(width: 150).offset(x: 72, y: 45)
                    }.padding(.top, 75).padding(.bottom, 48)
                    Text("这天还是空白的。").font(.system(size: 26, weight: .bold))
                    Text("想安排一点什么，\n或者就这样留白，都可以。").lineSpacing(6).multilineTextAlignment(.center).foregroundStyle(BuddyStyle.muted)
                }.frame(maxWidth: .infinity)
            }.scrollIndicators(.hidden)
            BuddyPrimary("记一件事", icon: "plus") { store.push(.capture(false)) }.padding(.horizontal, 21)
            BuddySecondary("看看待安排的事") { store.push(.inbox) }
        }
    }
}

struct BuddySettings: View {
    @Environment(BuddyStore.self) private var store
    var body: some View {
        @Bindable var store = store
        BuddySheet(title: "偏好设置") {
            BuddyHint(store.quietToday ? "好，今天就等你来找我。" : "什么时候聊，你说了算。")
            VStack(spacing: 3) {
                BuddyToggle(icon: "moon", title: "今天先别问我", caption: "暂停主动问候，保留日程提醒", isOn: $store.quietToday)
                BuddyRow(icon: "bell", title: "提醒与免打扰") { store.push(.reminders) }
                BuddyRow(icon: "clock", title: "可安排时段") { store.push(.hours) }
                BuddyRow(icon: "calendar", title: "日历与权限") { store.push(.permissions) }
            }
            VStack(spacing: 3) {
                BuddyRow(icon: "book", title: "我的记忆") { store.push(.memory) }
                BuddyRow(icon: "checkmark.shield", title: "隐私与数据") { store.push(.privacy) }
                BuddyRow(icon: "person.crop.circle", title: "账号与同步") { store.push(.account) }
                BuddyRow(icon: "heart", title: "重新认识搭子") { store.push(.welcome) }
            }
        } actions: {
            BuddyPrimary("回到首页") { store.home() }
        }
    }
}

struct BuddyPrivacy: View {
    @Environment(BuddyStore.self) private var store
    @Query private var notes: [BuddyNote]
    @State private var confirm = false
    var body: some View {
        @Bindable var store = store
        BuddySheet(title: "隐私与数据") {
            BuddyHint("由你决定留下什么\n随记只保存在这台设备上。")
            VStack(spacing: 5) {
                BuddyRow(icon: "iphone", title: "设备访问权限", detail: "语音、通知和日历") { store.push(.permissions) }
                BuddyToggle(icon: "clock.arrow.circlepath", title: "记住通用休息时长", caption: "仅在你点「有点累」时使用", isOn: $store.remember)
                BuddyToggle(icon: "timer", title: "参考同系列历史用时", caption: "在编辑任务时指定系列，按最近三次有效用时估算。", isOn: Binding(
                    get: { store.feedback.historyEnabled },
                    set: { store.feedback.historyEnabled = $0; store.autoPlanService.requestReplan() }
                ))
                BuddyRow(icon: "book", title: "随记与记忆", detail: "\(notes.count) 条记录") { store.push(.memory) }
            }
            Text("发送日程指令时，本次文字和匹配所需的事项摘要会发给解析服务。回顾对话和聊天历史不会随请求发送。语音识别由 Apple 提供。开启云同步后，任务、活动和操作日志会上传。出席确认和估时历史保存在本机。系统日历中的原有活动只读展示。")
                .font(.footnote).lineSpacing(3).foregroundStyle(BuddyStyle.muted)
            if confirm {
                VStack(alignment: .leading, spacing: 10) {
                    Text("清空 \(notes.count) 条随记、排程偏好和反馈记录？").font(.headline)
                    Text("同时清除问候历史和用时统计。保留日程和账号。清空后无法撤销。").font(.subheadline)
                    HStack {
                        BuddySecondary("保留") { confirm = false }
                        Button("确定清空", role: .destructive) { store.clearNotes() }
                            .fontWeight(.semibold).foregroundStyle(.white).frame(maxWidth: .infinity, minHeight: 48)
                            .background(Color.red, in: Capsule())
                    }
                }.padding(16).buddyCard()
            } else {
                Button(role: .destructive) { confirm = true } label: {
                    Label("清空个人记录", systemImage: "trash").frame(minHeight: 44).foregroundStyle(.red)
                }
            }
        } actions: {
            BuddyPrimary("完成") { store.back() }
        }
    }
}

