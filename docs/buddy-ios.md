# Rhythm 搭子版 iOS

打开 [Rhythm.xcodeproj](../rhythm-ios/Rhythm.xcodeproj)，选择 Rhythm 和 iOS 26.2 或更高版本的 iPhone。正常启动读取本机 SwiftData。首次可以跳过权限，直接开始文字录入。首页左上角 Rhythm 字标打开「我的记忆」，右侧依次是待安排、偏好设置和日历。待安排右上角的搜索页支持「全部、任务、活动、随记」四个范围。点任务打开任务详情，点活动打开日历详情。

## 在模拟器里查看界面

这些是早期原生页面在独立测试数据下的截图，未覆盖新增的类型、改期权限和出席操作。截图里的面试、周会和随记仅用于演示。

| 使用场景 | 原生截图 |
| --- | --- |
| 初次使用与首页 | [欢迎](../output/Rhythm-iOS/01-welcome.png) · [搭子首页](../output/Rhythm-iOS/04-home.png) · [待安排](../output/Rhythm-iOS/05-inbox.png) |
| 日历 | [月历](../output/Rhythm-iOS/08-month.png) · [单日](../output/Rhythm-iOS/14-day.png) · [双日](../output/Rhythm-iOS/15-multi.png) · [横屏周历](../output/Rhythm-iOS/52-week.png) |
| 录入与任务 | [快速添加](../output/Rhythm-iOS/22-capture.png) · [任务详情](../output/Rhythm-iOS/28-task.png) · [调整预览](../output/Rhythm-iOS/31-schedule.png) · [专注](../output/Rhythm-iOS/37-focus.png) |
| 个人设置 | [我的记忆](../output/Rhythm-iOS/45-memory.png) · [偏好设置](../output/Rhythm-iOS/49-settings.png) |

## 对照 52 个设计状态

编号沿用[搭子完整设计稿](../output/Rhythm-Buddy.html)。以下文件位于 [Rhythm/Views/Buddy](../rhythm-ios/Rhythm/Views/Buddy)，多个状态共用视图及其真实数据。

| 编号 | 页面与操作 | 主要实现 |
| --- | --- | --- |
| 01–03 | 欢迎、权限选择与跳过、空白日程 | BuddySettings |
| 04–06 | 首页、待安排、任务与随记搜索 | BuddyHome、Tasks/BuddyTaskViews、BuddyMemory |
| 07–12 | 点击年份，点月份下钻，右上切换叠放、紧凑、详细信息及列表 | Calendar |
| 13–18 | 单日、多日、日程列表、搜索与筛选，时间轴缩放 | Calendar |
| 19–21 | 新建、编辑、取消、恢复和确认参加本机活动，系统日程只读 | Calendar/BuddyCalendarSheets |
| 22–27 | 键盘与语音、修正类型和改期权限、选择操作对象、录音失败恢复 | Capture |
| 28–30 | 任务详情与编辑、删除确认、撤销 | Tasks/BuddyTaskViews、Tasks/BuddyTaskPlan、BuddyStore |
| 31–36 | 改期预览、冲突与可用时段、确认与撤销、稍后、自定时间、移到明天 | Tasks/BuddyTaskPlan |
| 37–39 | 专注、暂停继续、调整实际用时、完成回顾 | Tasks/BuddyFocusView |
| 40–42 | 结束问候、休息倒计时、暂停主动问候 | BuddyHome、BuddyMemory、Tasks/BuddyFocusView |
| 43–46 | 随记、保存与修改、记忆列表、排程偏好及依据 | BuddyMemory |
| 47–51 | 数据与权限、清空确认、提醒、免打扰、可安排时段 | BuddySettings、BuddyPreferences |
| 52 | 旋转进入周历，竖屏恢复之前的选择，也可手动切换 | Calendar/BuddyCalendarView |

## 业务边界

- 预览「明天下午三点面试，然后五点写周报」，第一项是活动，第二项是任务。每项都能单独核对，含义不明时需选择类型。活动必须有起止时间，支持固定和改期前确认。任务还可在用户授权后自动调整。
- 「作为任务放入待安排」直接保留原文并跳过解析。要自动识别类型，请选择「预览安排」。
- 活动开始后，用户在实际结束时点「已参加并结束」。取消释放本机时段，恢复后重新占用。活动不进入待安排、专注或用时估算。
- 单项和批量共用排程引擎。确认的时段、固定项和主动放入待安排的任务受到保护。可在编辑页为未固定的任务单独开启自动调整，在「可安排时段」撤销最近一次有效的批量改期。语音「开始」沿用专注页，同一时刻只运行一个计时。
- 开启系统日历后，Rhythm 可在本机显示外部活动标题、地点及时间，用活动时间避让冲突。系统活动在 Rhythm 中只读，搜索覆盖选中月前后各一年。写入 Apple 日历另行开启。已导出事件被修改、删除或无法核验时，保留本机安排并停止自动覆盖。删除本地任务或撤销初次导出后的安排会保留 Apple 日历副本。
- 解析服务地址沿用环境变量 `RHYTHM_API_URL`，开发环境默认连接 `http://localhost:8000`。快速添加会发送输入、时区和参考时间。需要指代对象时最多附上 20 项相关事项的摘要。仅在明确要求改期或取消某本机活动时才匹配该活动。核对时可修改预估用时和期限。服务不可用时，录入支持本地常见表达和手动修正。没有上下文的称谓或任务对象需要选择。录音依赖系统权限与语音识别可用性。
- 首页主动话题按硬截止冲突、重要任务完成或重要活动确认参加、反复推迟的顺序判断，遵守静默时间与同日额度。「有点累」可生成一次性休息预览，标记过的面试可单独保存以后沿用的间隔。历史估时默认关闭，开启后只参考手动关联的同系列任务。清空记忆同时清除反馈、偏好与问候记录，保留任务和账号。详见 [Rhythm v1.0](Rhythm%20v1.0.md)。
- 账号与同步入口位于偏好设置。用户开启同步后，App 向 Supabase 上传事项和操作日志。旧表缺少类型或权限列时继续上传任务，活动留在本机待同步。出席和取消记录、随记、聊天与偏好留在本机。

## 验证

2026 年 12 月 17 日在 iOS 26.2 的 iPhone 16e 模拟器上验证 v1.0。133 项单元测试与下列 20 项搭子界面测试分批通过。先跑全部单元测试与 19 项界面流程，增加搜索分栏后重跑单元测试、相关界面流程和新搜索用例。界面测试通过 `-BuddyUITest` 使用离线解析。

此前的前端基线在 iPhone 16e 与 iPhone 17 模拟器上通过 63 项单元测试和 16 项搭子界面测试，另验证过 Release 模拟器构建和 iPhone 17 无测试参数的冷启动。

| 界面用例 | 数量 | 验证内容 |
| --- | ---: | --- |
| BuddyCalendarUITests | 3 | 年月日切换、双日时间定位、横竖屏恢复、新建、搜索、编辑、取消、恢复和出席更正 |
| BuddyCaptureUITests | 7 | 批量识别与修正、分类确认、活动时段校验、写入、冲突、取消和指代确认 |
| BuddyTaskUITests | 6 | 任务活动分栏搜索和详情跳转、编辑、专注与完成、改期冲突、删除与恢复、待安排转日程及撤销 |
| BuddyFlowUITests | 4 | 跳过权限、偏好与安静首页、对话键盘输入、保存与回看随记 |

在 Xcode 用 Product → Test 运行 RhythmTests 与 RhythmUITests。测试覆盖日历切换与编辑、录入与冲突、专注、改期与撤销、初次使用和随记。专用 Debug 参数 `-BuddyUITest` 使用内存数据库，每次启动重置示例。加 `-FirstRun` 从空白欢迎页开始。若要直达页面，追加 `-BuddyPage` 和 `month`、`day`、`inbox`、`memory`、`detail`、`focus`、`plan`、`settings`、`chat` 或 `capture`。正式构建没有示例入口。

上线前需用具备相应权限的设备核验麦克风听写、中断恢复、锁屏通知操作、系统日历双端显示、已配置的解析服务和账号同步。
