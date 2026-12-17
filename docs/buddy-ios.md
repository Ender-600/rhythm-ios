# Rhythm 搭子版 iOS

打开 [Rhythm.xcodeproj](../rhythm-ios/Rhythm.xcodeproj)，选择 Rhythm 和 iOS 26.2 或更高版本的 iPhone。正常启动读取本机 SwiftData。首次可以跳过权限，直接开始文字录入。首页左上角 Rhythm 字标打开「我的记忆」，右侧依次是待安排、偏好设置和日历。待安排右上角可搜索任务与随记。

## 在模拟器里查看界面

这些是原生页面在独立测试数据下的截图。截图里的面试、周会和随记仅用于演示。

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
| 19–21 | 新建、查看、编辑日程，区分本地与系统日历 | Calendar/BuddyCalendarSheets |
| 22–27 | 键盘与语音、逐项核对、修正、选择操作对象、录音失败恢复 | Capture |
| 28–30 | 任务详情与编辑、删除确认、撤销 | Tasks/BuddyTaskViews、Tasks/BuddyTaskPlan、BuddyStore |
| 31–36 | 改期预览、冲突与可用时段、确认与撤销、稍后、自定时间、移到明天 | Tasks/BuddyTaskPlan |
| 37–39 | 专注、暂停继续、调整实际用时、完成回顾 | Tasks/BuddyFocusView |
| 40–42 | 结束问候、休息倒计时、暂停主动问候 | BuddyHome、BuddyMemory、Tasks/BuddyFocusView |
| 43–46 | 随记、保存与修改、记忆列表、排程偏好及依据 | BuddyMemory |
| 47–51 | 数据与权限、清空确认、提醒、免打扰、可安排时段 | BuddySettings、BuddyPreferences |
| 52 | 旋转进入周历，竖屏恢复之前的选择，也可手动切换 | Calendar/BuddyCalendarView |

## 业务边界

- 原有排程器继续处理未锁定的自动任务。明确确认过的时段、手动固定项和主动放入待安排的任务不会被后台挪动。改期建议由用户决定是否采纳。语音「开始」沿用专注页，同一时刻只运行一个计时。
- 开启系统日历后，Rhythm 可在本机显示外部活动标题、地点及时间，用活动时间避让冲突。系统活动在 Rhythm 中只读，搜索覆盖选中月前后各一年。写入 Apple 日历另行开启。删除本地任务或撤销初次导出后的安排会保留 Apple 日历副本。
- 解析服务地址沿用环境变量 `RHYTHM_API_URL`，开发环境默认连接 `http://localhost:8000`。快速添加会把输入及最多 20 条未完成任务的相关信息交给解析服务。服务不可用时，录入支持本地常见表达和手动修正。没有上下文的称谓或任务对象需要选择。录音依赖系统权限与语音识别可用性。
- 事后问候由本机任务、时间和用户选择触发。「有点累」可使用选择的休息时长生成预览。现有接口没有提供持续的生成式多轮聊天或长期记忆推断。随记与偏好保存在本机，清空时保留任务和账号。
- 账号与同步入口位于偏好设置。现有云服务按用户选择上传任务及操作日志，未增加跨设备随记、聊天或偏好同步。

## 验证

2026 年 12 月 17 日在 iOS 26.2 的 iPhone 16e 与 iPhone 17 模拟器上分组验证。63 项单元测试和 16 项搭子界面测试通过。Release 模拟器构建通过，并在 iPhone 17 上验证了无测试参数的冷启动。

| 界面用例 | 数量 | 验证内容 |
| --- | ---: | --- |
| BuddyCalendarUITests | 2 | 年月日切换、双日时间定位、横竖屏恢复、新建、搜索和编辑 |
| BuddyCaptureUITests | 5 | 取消、批量识别与修正、写入、冲突、指代确认 |
| BuddyTaskUITests | 5 | 编辑、专注与完成、改期冲突、删除与恢复、待安排转日程及撤销 |
| BuddyFlowUITests | 4 | 跳过权限、偏好与安静首页、对话键盘输入、保存与回看随记 |

在 Xcode 用 Product → Test 运行 RhythmTests 与 RhythmUITests。测试覆盖日历切换与编辑、录入与冲突、专注、改期与撤销、初次使用和随记。专用 Debug 参数 `-BuddyUITest` 使用内存数据库，每次启动重置示例。加 `-FirstRun` 从空白欢迎页开始。若要直达页面，追加 `-BuddyPage` 和 `month`、`day`、`inbox`、`memory`、`detail`、`focus`、`plan`、`settings`、`chat` 或 `capture`。正式构建没有示例入口。

上线前需用具备相应权限的设备核验麦克风听写、中断恢复、锁屏通知操作、系统日历双端显示、已配置的解析服务和账号同步。
