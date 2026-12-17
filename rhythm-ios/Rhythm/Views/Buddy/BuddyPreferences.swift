import SwiftUI
import SwiftData

private struct MinuteField: View {
    let title: String
    @Binding var value: Int
    private var selection: Binding<Date> {
        Binding(get: {
            Calendar.current.date(bySettingHour: value / 60, minute: value % 60, second: 0, of: .now) ?? Date()
        }, set: { date in
            let components = Calendar.current.dateComponents([.hour, .minute], from: date)
            value = (components.hour ?? 0) * 60 + (components.minute ?? 0)
        })
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.footnote).foregroundStyle(BuddyStyle.muted)
            DatePicker(title, selection: selection, displayedComponents: .hourAndMinute)
                .labelsHidden().environment(\.locale, Locale(identifier: "zh_CN"))
        }.frame(maxWidth: .infinity, alignment: .leading).padding(14).buddyCard()
    }
}

struct BuddyReminders: View {
    @Environment(BuddyStore.self) private var store
    var body: some View {
        @Bindable var store = store
        BuddySheet(title: "提醒与免打扰") {
            BuddyHint("按你的节奏来\n可以只暂停问候，保留任务提醒。")
            BuddyToggle(icon: "bell", title: "任务提醒", isOn: Binding(get: {
                store.notificationsEnabled && store.notificationScheduler.isAuthorized
            }, set: { on in
                if on && !store.notificationScheduler.isAuthorized { store.push(.permissions) }
                else { store.notificationsEnabled = on; store.updateNotifications() }
            }))
            HStack {
                ForEach([5, 10, 15], id: \.self) { n in
                    Button {
                        store.leadMinutes = n
                        store.updateNotifications()
                    } label: {
                        Text("提前 \(n) 分钟").font(.subheadline).frame(maxWidth: .infinity, minHeight: 44)
                            .foregroundStyle(n == store.leadMinutes ? Color.white : BuddyStyle.ink)
                            .background(n == store.leadMinutes ? BuddyStyle.ink : .white, in: Capsule())
                    }
                }
            }
            BuddyToggle(icon: "message", title: "主动问候", caption: "每天最多在首页发起一个新话题，帮你回顾重要任务或调整安排。", isOn: $store.checkIn)
            BuddyToggle(icon: "moon", title: "今天先别问我", caption: "明天自动恢复", isOn: $store.quietToday)
            Text("免打扰时段").font(.subheadline.weight(.medium))
            HStack {
                MinuteField(title: "从", value: $store.muteStart)
                MinuteField(title: "到", value: $store.muteEnd)
            }
            Text(store.muteStart == store.muteEnd ? "开始与结束相同，全天允许提醒。" : "这段时间不发送提醒和问候。")
                .font(.footnote).foregroundStyle(BuddyStyle.muted)
            BuddyToggle(icon: "sunrise", title: "早间预览", isOn: $store.morningEnabled)
            if store.morningEnabled { MinuteField(title: "每天提醒时间", value: $store.morningMinute) }
            BuddyToggle(icon: "speaker.wave.2", title: "提醒声音", isOn: $store.sounds)
        } actions: {
            BuddyPrimary("完成", icon: "checkmark") { store.back() }
        }.onDisappear { store.updateNotifications() }
    }
}

struct BuddyHours: View {
    @Environment(BuddyStore.self) private var store
    @State private var open = 540
    @State private var close = 1260
    @State private var lunch = true
    @State private var flexible = true
    @State private var undoing = false
    var body: some View {
        BuddySheet(title: "可安排时段") {
            BuddyHint("给日程划个范围\n自动找时间时，只用你允许的时段。")
            HStack {
                Image(systemName: "sunrise")
                Spacer()
                Text(String(format: "%02d:%02d – %02d:%02d", open / 60, open % 60, close / 60, close % 60))
                    .font(.title2.bold()).monospacedDigit()
                Spacer()
                Image(systemName: "sunset")
            }.padding(21).buddyCard(BuddyStyle.lemon)
            HStack {
                MinuteField(title: "最早开始", value: $open)
                MinuteField(title: "最晚结束", value: $close)
            }
            if open >= close { Text("结束时间要晚于开始时间。").foregroundStyle(.red) }
            BuddyToggle(icon: "cup.and.saucer", title: "保留午休", caption: "12:00 – 13:00", isOn: $lunch)
            BuddyToggle(icon: "calendar", title: "灵活排程", caption: "预览可用空档，自动调整你已授权的任务", isOn: $flexible)
            Label("已确认的时间和主动放入待安排的任务不会自动改变。可在任务编辑页允许自动调整。", systemImage: "lock")
                .font(.footnote).foregroundStyle(BuddyStyle.muted)
            if let last = store.autoPlanService.lastAppliedProposal, store.autoPlanService.enabled {
                Button {
                    undoing = true
                    Task {
                        let restored = await store.autoPlanService.undo(last)
                        undoing = false
                        store.toast(restored ? "已撤销最近一次自动排程" : "排程条件已变化，无法安全撤销。")
                    }
                } label: {
                    Label("撤销最近一次自动排程", systemImage: "arrow.uturn.backward")
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .disabled(undoing).buddyPaper().accessibilityIdentifier("hours.undoAutoPlan")
            }
        } actions: {
            BuddyPrimary("保存时段", icon: "checkmark") {
                store.openMinute = open
                store.closeMinute = close
                store.protectLunch = lunch
                store.flexible = flexible
                store.configurePlanner()
                store.back()
                store.toast("已保存可安排时段")
            }.disabled(open >= close)
        }.onAppear {
            open = store.openMinute
            close = store.closeMinute
            lunch = store.protectLunch
            flexible = store.flexible
        }
    }
}

struct BuddyAccount: View {
    @Environment(BuddyStore.self) private var store
    @State private var email = ""
    @State private var password = ""
    @State private var register = false
    @State private var feedback = ""
    private var auth: AuthService { store.authService }
    private var sync: SyncService { store.syncService }
    var body: some View {
        BuddySheet(title: "账号与同步") {
            BuddyHint("随记留在这台设备上。\n你可以单独开启本机任务、活动和操作日志的云同步。")
            if auth.isAuthenticated {
                Label(auth.userEmail ?? "已登录", systemImage: "person.crop.circle").padding(.vertical, 8)
                BuddyToggle(icon: "icloud", title: "云同步", caption: "上传任务、活动与日志。出席确认和估时记录保留在本机。", isOn: Binding(
                    get: { sync.isCloudSyncEnabled }, set: sync.setCloudSyncEnabled))
                if sync.isCloudSyncEnabled {
                    BuddyRow(icon: "arrow.triangle.2.circlepath", title: sync.isSyncing ? "同步中…" : "立即同步",
                             detail: "待同步 \(sync.pendingTaskCount) 项日程，\(sync.pendingEventCount) 条记录") {
                        Task { await sync.syncAll() }
                    }.disabled(sync.isSyncing)
                    if sync.legacyItemSchema {
                        Text("云端尚未支持活动与改期权限。任务按旧格式同步，活动保留在本机。")
                            .font(.footnote).foregroundStyle(BuddyStyle.muted)
                    }
                    if let lastSync = sync.lastSyncTime { Text("最近同步 " + BuddyStyle.stamp(lastSync)).font(.footnote) }
                    if let error = sync.lastError { Text(error.localizedDescription).foregroundStyle(.red) }
                }
            } else {
                Picker("方式", selection: $register) {
                    Text("登录").tag(false)
                    Text("注册").tag(true)
                }.pickerStyle(.segmented)
                TextField("邮箱", text: $email).keyboardType(.emailAddress).textContentType(.emailAddress)
                    .textInputAutocapitalization(.never).autocorrectionDisabled().buddyField()
                SecureField("密码", text: $password).textContentType(register ? .newPassword : .password).buddyField()
            }
            if !feedback.isEmpty { Text(feedback).font(.callout).foregroundStyle(BuddyStyle.muted) }
        } actions: {
            if auth.isAuthenticated {
                BuddySecondary("退出登录") {
                    Task {
                        do {
                            try await auth.signOut()
                            sync.setCloudSyncEnabled(false)
                        } catch { feedback = error.localizedDescription }
                    }
                }
            } else {
                BuddyPrimary(register ? "创建账号" : "登录") {
                    Task {
                        do {
                            feedback = ""
                            if register {
                                try await auth.signUp(email: email, password: password)
                                if !auth.isAuthenticated { feedback = "请前往邮箱完成验证，再登录。" }
                            } else { try await auth.signIn(email: email, password: password) }
                            password = ""
                        } catch { feedback = error.localizedDescription }
                    }
                }.disabled(email.isEmpty || password.isEmpty || auth.isLoading)
            }
        }.task { await sync.refreshPendingCounts() }
    }
}

