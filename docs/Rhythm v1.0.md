# Rhythm v1.0 · 产品定位与 Agent 系统设计

> **Rhythm 是一个以语音为主的日程搭子。** 用户说一句话，它帮忙把事情安排好。遇到值得回顾的时刻，它会挑合适的时间问一句，再把用户愿意留下的经验用到下一次安排里。

**版本说明**　2026-12-17。第 2 节记录当前工作区的 iOS 搭子版与 Python 服务。第 3–9 节描述 v1.0 设计、已落地的第一版和验收方式。五个模块已在本机串联。锁屏主动邀请、更多偏好类型及线上效果评估仍是后续设计。

[产品定位](#1-产品定位) · [当前系统](#2-当前系统) · [目标架构](#3-目标架构) · [Memory](#4-memory) · [Context Builder](#5-context-builder) · [AutoPlan](#6-autoplan) · [Proactive Policy](#7-proactive-policy) · [Feedback Loop](#8-feedback-loop) · [实施与验收](#9-实施与验收)

## 1 产品定位

用户已经把「要做什么」放进了日历。真正影响下一次安排的，往往是日历里没有的事。面试之后需要多久恢复？这份周报实际要写多久？今天哪一步突然想通了，下次还想沿用？

Rhythm 有两个自然的入口。用户想安排事情时，可以说「今晚看书半小时」。一件重要的事确实结束后，搭子也可以在合适的空档问「刚才的面试，有没有一句想给下次的自己留着？」两条路径最终都要让用户少做一次重复的决定。

底部导航把「搭子」「任务」「日历」分开。搭子用连续的消息气泡展示对话、核对卡和操作结果。语音和打字共用底部输入框，听写时仍能看见前面的消息。任务页回答「还有什么要做」，日历页回答「什么时候有安排」。

### 任务和活动

**Task 是要完成的工作，Event 是要参加或经历的活动。** 两者都能出现在日历上。「明天下午三点写周报」是固定时间的任务，「明天下午三点面试」是活动，「准备面试」仍是任务。用户指定的时刻、工作量和允许移动的范围分别保存。

### 用两次面试看懂产品

假设两次面试都在 15:40 结束，后面原本要写笔记。第一次用户自己说「有点累，想先歇半小时」。最重要的产品选择是**这次的回答能影响多久**。

| 用户的选择 | 这次写笔记 | 下次同类面试后 | 系统保留什么 |
| --- | --- | --- | --- |
| 照原计划 | 15:40 | 15:40 | 不新增偏好 |
| 只改这一次 | 确认后改到 16:10 | 15:40 | 本次调整记录 |
| 以后面试后也留半小时 | 确认后改到 16:10 | 优先建议 16:10 | 可查看和停用的面试后休息偏好 |
| 已保存偏好，但下次手动固定 15:40 | 同上 | 仍为 15:40 | 偏好保留，本次让位于明确安排 |

这里假设没有其他冲突和额外缓冲。**答应改一次日程、保存一句随记、授权以后使用一条偏好，是三个独立决定。**

### 产品原则

- **第一天就能用。** 没有历史、未登录或没有日历权限时，仍可用文字录入、核对草稿、手动安排和撤销改期。
- **先预览，再邀请。** 把「哪一项、从几点到几点、为什么」放在一起。保留原计划、自选时间和跳过都应容易操作。
- **只在有理由时开口。** 突破、困难、失落都可能值得记录。允许一句话结束，也允许完全不回答。
- **用户能控制记忆。** 说明来源、用途和生效范围。优先展示它帮用户做了什么，避免给用户贴人格或效率标签。

## 2 当前系统

**当前 Agent 的工作由三部分完成。** 解析服务理解一句指令，iOS 核对并执行操作，本机规则决定怎么找空档、何时显示问候。搭子在本机回答部分问候、任务数量和今明两天的安排。后端提供单轮意图解析，无法根据聊天历史理解「上一个」等指代。

本机使用同一张 [RhythmTask](../rhythm-ios/Rhythm/Models/RhythmTask.swift) 表，分别存储 [ItemType、MovePolicy 和 EventOutcome](../rhythm-ios/Rhythm/Models/Enums/ItemType.swift)。任务可开始、暂停、完成或跳过。活动有自己的已安排、已参加、已取消状态。[BuddyStore](../rhythm-ios/Rhythm/Views/Buddy/BuddyStore.swift) 保存前验证活动起止。开始后用户才可确认参加，撤回确认可恢复原安排。活动不会进入任务专注、跳过或完成流程。取消活动会撤销本机提醒，外部 Apple 日历条目和已导出副本保留。见[生命周期测试](../rhythm-ios/RhythmTests/EventLifecycleTests.swift)。

### 2.1 从一句话到日历

```mermaid
flowchart TD
    Shortcut["Siri、快捷指令、已绑定的操作按钮"] --> Intent["语音记录 · QuickAddIntent"]
    Intent --> Ready["前台聊天就绪后取一次请求"]
    Ready -->|可开始且已授权| Voice["语音 → Apple Speech 转写"]
    Ready -->|录音中或正在核对| Keep["保留当前会话或预览"]
    Ready -->|语音关闭或权限不足| Text["键盘输入"]
    Home["聊天输入栏点语音"] --> Voice
    Voice -->|停止后可编辑| Input["同一个输入框中的文字草稿"]
    Title["添加任务 · 带标题的快捷指令"] -->|预填草稿| Text
    Text --> Input
    Input -->|发送| Route{"当前会话与消息内容"}
    Route -->|回顾| Reflect["本机回应 · 另点保存才写随记"]
    Route -->|已支持的问候和查询| Answer["本机回复气泡"]
    Route -->|其他日程输入| API["FastAPI · /api/v1/parse"]
    API -->|已配置模型| Model["模型返回事项类型和时间意图"]
    API -->|未配置模型| Rules["Python 规则"]
    API -->|请求失败| Local["iOS 本地解析"]
    Rules -->|旧版规则缺少分类和时间约束| Local
    Rules -->|结构化结果| Draft["本机草稿 · 分类、时间和权限"]
    Local --> Draft
    Model --> Draft
    Draft --> Kind{"类型清晰且活动有起止？"}
    Kind -->|否| Correct["用户选任务或活动，补全时段"]
    Correct --> Kind
    Kind -->|是| Review["聊天中的核对卡 · 灵活时段调用 AutoPlan"]
    Review -->|确认并复查约束| Save["BuddyStore · 保存到 SwiftData"]
    Review --> Decision["本机反馈 · 记录方案与实际选择"]
    Save -->|改期、完成、跳过、重新打开| Decision
    Decision -->|已开启且同系列有三条有效用时| Review
    Input -->|存为任务| Save
    Save --> Receipt["聊天回执 · 可打开任务、待安排或日历"]
    Save --> Plan["符合条件的任务进入 AutoPlan"]
    Calendar["获准读取的 Apple 日历忙时"] --> Plan
    Save --> Effects["更新界面、提醒和可选日历导出"]
    Plan -->|时段有变化| Effects
    Save -.->|登录且开启云同步| Cloud["Supabase · 事项和操作日志"]
```

1. [RhythmApp](../rhythm-ios/Rhythm/RhythmApp.swift) 创建 SwiftData 容器与 [BuddyStore](../rhythm-ios/Rhythm/Views/Buddy/BuddyStore.swift)。[MainTabView](../rhythm-ios/Rhythm/Views/MainTabView.swift) 用同一个会话连接首页、录入、日历、专注、随记和设置。[系统快捷指令](../rhythm-ios/Rhythm/Intents/QuickAddIntent.swift)提供「语音记录」和「添加任务」两个前台入口，包含[简体中文、繁体中文和英文口令](../rhythm-ios/Rhythm/Resources/AppShortcuts.xcstrings)。对 Siri 说「用 Rhythm 记一件事」或把操作按钮绑定到「语音记录」，都可以在 App 进入前台后开始普通话听写。「添加任务」只预填文字。
2. [BuddyCaptureView](../rhythm-ios/Rhythm/Views/Buddy/Capture/BuddyCaptureView.swift) 先区分活动回顾和日程对话。[BuddyTurn](../rhythm-ios/Rhythm/Views/Buddy/Capture/BuddyConversation.swift) 在本机回答已支持的简短问候和查询。其余日程输入通过 [LLMService](../rhythm-ios/Rhythm/Services/LLMService.swift) 发送输入文本、时区与参考时间。[Context Builder](../rhythm-ios/Rhythm/Services/ContextBuilder.swift) 对普通新建请求不附带任务。「明天下午五点前完成周报」即使匹配到已有标题，也只发送新目标本身。操作已有事项时，先筛选标题、动作和时间相关候选，最多发送 20 条摘要，包含标题、类型、权限、任务状态、优先级和起止时间。只有明确指向本机活动标题的改期或取消操作才会附带对应活动。不提供本机 ID、外部日历条目、地点、出席结果或随记。语音转写依赖系统权限和识别可用性。「存为任务」跳过解析，直接把原文保存为一条 Task。
3. [FastAPI](../rhythm-backend/app/main.py) 提供 `GET /health` 和 `POST /api/v1/parse`。[解析器](../rhythm-backend/app/llm_client.py) 默认调用 OpenAI `gpt-6-luna`（[模型说明](https://developers.openai.com/api/docs/models/gpt-6-luna)），可用 `LLM_MODEL` 覆盖。Luna 通过 Chat Completions 使用 JSON 格式、`reasoning_effort=none` 和 `max_completion_tokens`，旧模型保留原采样参数。未配置密钥时使用后端规则，按[响应结构](../rhythm-backend/app/models.py)返回 `create_tasks`、`update_tasks`、`confidence` 和 `source`。为兼容旧客户端，两个数组保留原名，数组元素可表示任务或活动。服务验证类型、权限、时区、参考时刻、允许窗口和时长，限制最多 20 条摘要。服务未配置模型时使用[时间规则](../rhythm-backend/app/time_intent.py)。模型响应无效时返回 502，客户端可优先采用 [BuddyLocalParser](../rhythm-ios/Rhythm/Views/Buddy/Capture/BuddyLocalParser.swift)。
4. [VoiceIntentResult](../rhythm-ios/Rhythm/Models/VoiceIntent.swift) 在内存中标记实际生成结果的解析器。模型返回 `llm`，Python 规则返回 `backend_fallback`，iOS 本机规则标记 `ios_fallback`。服务未提供来源或值未知时留空。旧版后端结果被本机规则替换时，以最终采用的本机结果为准。来源不写入日历或同步日志。见[来源测试](../rhythm-ios/RhythmTests/IntentSourceTests.swift)。
5. [BuddyCaptureDraft](../rhythm-ios/Rhythm/Views/Buddy/Capture/BuddyCaptureDraft.swift) 保存可编辑副本。指代不清时请用户选对象，提交前复查目标状态、时段、截止、时长及同批任务冲突。核对卡展示期限，在修正页可以设置、取消或切换硬截止。删除逐项确认，开始和继续走专注页。模型输出没有直接写入日历的权限。[录入排程](../rhythm-ios/Rhythm/Views/Buddy/Capture/BuddyCapturePlanning.swift) 先按允许范围和已授权偏好生成预览，确认时重新计算。若时段或采纳依据变化，需再次核对。没有可用空档时，新任务可留待安排，改期保留原安排。

[聊天核对卡](../rhythm-ios/Rhythm/Views/Buddy/Capture/BuddyCapturePages.swift)显示事项类型和移动权限。可逐项更正，类型不清或活动缺时间时要先补齐。活动没有空档时保留草稿，不能落入任务收件箱。明确指向活动的改期先核对原事项、权限与冲突，再由用户确认。取消活动的指令打开活动详情，不自动删除记录。旧版 Quick Add 视图仅处理明确的任务。系统里名为 Quick Add 的快捷指令唤起搭子对话里的听写。

[任务清单](../rhythm-ios/Rhythm/Views/Buddy/Tasks/BuddyTaskList.swift)只列 Task，支持按标题搜索和查看已安排、待安排、已完成与已跳过的任务。点标题进入详情，点圆圈完成。待安排仍有单独的收件箱入口。

[日历](../rhythm-ios/Rhythm/Views/Buddy/Calendar/BuddyCalendarView.swift)区分已排任务、本机活动和只读 Apple 日程。「全部 / 活动 / 任务」筛选同时作用于日历各视图和日历搜索，并与原分类筛选取交集。「活动」包含有权读取的 Apple 日程。未排期任务只在任务清单中显示。[新建日程](../rhythm-ios/Rhythm/Views/Buddy/Calendar/BuddyCalendarSheets.swift)创建活动，用户可标记面试、重要程度及改期权限。活动详情可确认参加、取消和恢复。已取消的活动保留恢复入口，不挤占时间列。休息页的下一项和改期页的当天安排只列出仍有效的事项。确认参加或取消后，先恢复才可改时间。

待安排仅收任务。右上角的[搜索](../rhythm-ios/Rhythm/Views/Buddy/BuddyMemory.swift)提供全部、任务、活动和随记四个范围。搜索只查设备中的标题或随记正文，选择活动进入对应日历详情。日程提醒可覆盖任务和活动，主动问候独立开关。

### 2.2 当前的两条排程路径

| | 单项调整 | 批量自动排程 |
| --- | --- | --- |
| 入口 | 改期、稍后、从待安排选时间、「有点累」 | 启动、任务保存或排程设置变化后请求重排 |
| 计算 | [BuddyAvailability](../rhythm-ios/Rhythm/Views/Buddy/Tasks/BuddyAvailability.swift) 把未完成的已排任务和已安排的活动视为占用，搜索遇到冲突时尝试从对方结束 5 分钟后继续 | [AutoPlanService](../rhythm-ios/Rhythm/Services/AutoPlanService.swift) 合并 300 毫秒内的请求，收集可动任务和障碍，调用纯函数 [AutoPlanEngine](../rhythm-ios/Rhythm/Services/AutoPlanEngine.swift) |
| 生效 | [BuddyTaskPlan](../rhythm-ios/Rhythm/Views/Buddy/Tasks/BuddyTaskPlan.swift) 支持预览、复查、确认和单次撤销 | 自动模式仅提交获准自动移动的任务。`preview` 返回整批差异与版本，`apply` 复查后写回，`undo` 可恢复最近一次仍有效的批量调整。按设置重设提醒与更新已有日历导出 |

搭子默认在 09:00–21:00 中安排，保护 12:00–13:00 午休，向前看 7 天。批量排程只接收 `itemType == .task`、`movePolicy == .automatic`、未开始且不在待安排中的非全天任务。单项和批量都避开已安排活动，已取消和已确认结束的本机活动释放时段。进行中事项、有开始时间的手动固定项、已确认时段、本机日历条目以及获准读取的外部非全天事件占用时间。单项、批量和问候的忙时计算均只对能核验来源、未被改动且时段仍一致的导出副本去重。无法核实的 Apple 事件继续占用时间。

引擎优先处理有手动排序值的任务，按排序值升序，再比较优先级、截止、创建时间和稳定 ID。单项与批量共用约束引擎，先取允许时段交集，保护忙时与午休，再考虑完整时长、原时段及偏好。无估值时默认 30 分钟。硬截止无解返回 `deadlineConflict`，期望截止溢出标记 `late`。超出或跨过搜索终点的原有安排不重排，仍占用范围内的时间。若求解会清空任一尚未结束的安排，整批保留原状。进行中任务同时保护原时段与当前专注的预计剩余时间。见[排程验证](../rhythm-ios/RhythmTests/AutoPlanV1Tests.swift)。

**「今晚看书」为什么需要重新设计？** 早期 Quick Add 把「今晚」交给可移动的自动任务，引擎拿不到原始允许范围，可能改排到上午。当前 Buddy 已加保护。以「今晚看书半小时」为例，中文本地规则会生成 19:00–19:30 的草稿，默认确认后标为 `task + proposeOnly`，后台不会把它挪到上午。明确指定的时间默认是 `fixed`。未给时间的任务进入 `buddyInbox`，未给时间的活动要先补齐时段。

**新引擎支持只在今晚的范围内灵活移动。** 新版 [意图模型](../rhythm-ios/Rhythm/Models/VoiceIntent.swift) 分开接收 `time_kind`、`allowed_windows`、`duration_minutes` 和硬截止标志。SwiftData 保存允许范围和时长来源，旧任务保留原估时及软截止。中文本地规则也保留早、午、晚等范围。旧服务返回的宽泛灵活区间按可选范围处理，避免把 19:00–22:00 算成 180 分钟的工作量。见[兼容性测试](../rhythm-ios/RhythmTests/TimeIntentTests.swift)。见[录入与排程集成测试](../rhythm-ios/RhythmTests/CapturePlanningTests.swift)。[第 6 节](#6-autoplan)把允许范围、所需时长、实际时段和改动权限分开。

### 2.3 搭子已经记得什么

| 现有能力 | 已经能做 | 范围与限制 |
| --- | --- | --- |
| [首页问候](../rhythm-ios/Rhythm/Views/Buddy/BuddyHome.swift) | [主动策略](../rhythm-ios/Rhythm/Services/ProactivePolicy.swift) 根据硬截止冲突、重要事项的完成或出席确认、多次主动推迟选一个话题。检查忙闲、免打扰、同日额度与用户响应 | 首版只在前台首页发起，晚点聊仅在有效期内重新评估 |
| [本地通知](../rhythm-ios/Rhythm/Services/NotificationScheduler.swift) | 已撤下计划结束问候并清理旧通知。保留用户请求的提醒。活动的开始提醒只打开活动日历详情，旧版通知上的任务操作也会转到该详情。[延后提醒](../rhythm-ios/Rhythm/Services/BuddyNotificationRouter.swift)不改变任务时间 | 锁屏主动话题尚未开启 |
| [随记和偏好](../rhythm-ios/Rhythm/Views/Buddy/BuddyMemory.swift) | [BuddyNote](../rhythm-ios/Rhythm/Models/BuddyNote.swift) 存本机。[场景偏好](../rhythm-ios/Rhythm/Services/PlanningMemory.swift) 独立记录明确同意的面试后间隔。新录入时仅活动可标记为面试，旧任务可保留原面试标记。预览时选择只改这次或以后沿用。在「我的记忆 → 排程偏好」可调整、暂停、删除 | 目前支持面试这一种场景。原有通用休息设置仍只影响手动点「有点累」 |
| [专注完成](../rhythm-ios/Rhythm/Views/Buddy/Tasks/BuddyFocusView.swift) | 可修正实际用时、留一句话。[EventLogService](../rhythm-ios/Rhythm/Services/EventLogService.swift) 记录完成、延后、改期等行为 | [FeedbackService](../rhythm-ios/Rhythm/Services/FeedbackService.swift) 在本机关联提案、改期、撤销与完成版本。用户开启历史估时并手动指定系列后才会参考同系列用时 |

### 2.4 数据在哪里

- **本机**保存任务、活动、出席结果、原始输入、标签、变更、操作日志和随记。部分偏好在 `UserDefaults`。系统日历读取与写入分别控制，删除本机任务可能留下已导出的 Apple 日历副本。[CalendarService](../rhythm-ios/Rhythm/Services/CalendarService.swift) 在本机保存导出的修改时间与内容摘要，用于复查版本，不另存外部事件备注。已有导出丢失、被修改、改为重复活动或无法读取核验时，保留本机安排，停止覆盖或重建。
- **解析**与**云同步**相互独立。关闭同步后，在搭子对话中发送日程指令仍可能把输入和相关事项摘要送到解析服务。Apple Speech 也未强制仅在设备上识别。
- **可选云同步**由 iOS [SyncService](../rhythm-ios/Rhythm/Services/SyncService.swift) 直连 Supabase。登录、联网并开启后，向 `tasks` 上传有变化的任务与活动，向 `event_logs` 上传操作日志。当前未实现完整双向同步。新事项可能带 `utterance_text`，日志元数据可能含标题。活动出席或取消结果、随记、偏好和估时历史留在本机。

## 3 目标架构

**v1.0 把两个问题分开处理。** AutoPlan 判断「怎么安排更合适」，Proactive Policy 判断「这件事现在值得开口吗」。两者读取同一组事实，但得到各自需要的上下文。用户的选择和实际结果再分别校准这两个判断。

```mermaid
flowchart TD
    Event["指令、任务或日历变化"] --> Context["Context Builder · 选择相关信息"]
    Memory["Memory · 状态与偏好"] --> Context
    Context -->|安排请求| Planner["AutoPlan · 找出可行方案"]
    Context -->|主动候选| Policy["Proactive Policy · 判断是否开口"]
    Policy -->|时机合适| Ask["首页轻问一次"]
    Policy -->|暂缓或放弃| Quiet["等待新事件或到期结束"]
    Ask -->|用户要求调整，重建排程快照| Planner
    Planner --> Preview["说明变更和原因 · 用户选择"]
    Preview -->|采纳| Apply["复查并提交 · 日程和提醒"]
    Apply --> Outcome["执行结果 · 完成、参加、取消、改期或撤销"]
    Outcome --> Feedback["Feedback Loop · 对照原决策"]
    Preview -->|改选或拒绝| Feedback
    Ask -->|回复、留随记或要求安静| Feedback
    Feedback -->|按授权范围更新| Memory
    Feedback -->|更新触达记录| History["主动交互历史"]
    History --> Policy
```

图中是一次有用户参与的调整。用户主动要求改期时直接进入排程，主动问候关闭也能正常使用。自动重排仅处理用户已授权自动移动的任务。安静结束是正常结果，无需生成一条消息。

| 模块 | 现有基础 | v1.0 的职责与边界 |
| --- | --- | --- |
| 日历 | [日历数据](../rhythm-ios/Rhythm/Views/Buddy/Calendar/BuddyCalendarData.swift)将本机两类事项和外部日程映射到同一个视图 | 仅本机活动提供参加、取消和恢复操作，外部活动保持只读 |
| Memory | 本机随记、会话休息请求和明确授权的面试偏好 | 区分当下状态、原话和已确认偏好，保留来源、用途和失效条件 |
| Context Builder | 解析请求已按意图筛选，见[上下文测试](../rhythm-ios/RhythmTests/ContextBuilderTests.swift) | 依据同一时刻的事实，按解析、排程、问候三种用途生成只读快照 |
| AutoPlan | `AutoPlanEngine` 与 `BuddyAvailability` 读取 `itemType`、`movePolicy` 和活动状态 | 共用约束，返回前后差异、理由和排不下的项，计算过程不写库 |
| Proactive Policy | [本机协调器](../rhythm-ios/Rhythm/Services/ProactiveCoordinator.swift) 与首页策略 | 统一决定静默、稍后再评估、首页展示或有条件通知 |
| Feedback Loop | 本机 `FeedbackService` 记录提案、采纳版本及任务结果。问候响应保存在主动交互记录 | 同系列有效用时影响下次建议。长期偏好仅由用户明确确认 |

SwiftData 是本机事项的来源。可选云端表沿用 `tasks` 名称，用 `item_type` 与 `move_policy` 表示类型和权限。解析服务无需连接这张表。

保留 SwiftUI、SwiftData、EventKit 与 FastAPI。建议由 `BuddyStore` 将入口事件交给本机协调器，协调器负责读取数据、调用纯函数、提交和撤销。LLM 处理自然语言和候选解释。时间冲突、授权、频率和实际写入由本机代码控制。首版可以用结构化字段和规则完成闭环，无需向量数据库、多 Agent 或模型微调。

### 3.1 事项类型和改期权限

| 输入 | ItemType | MovePolicy | 排程行为 |
| --- | --- | --- | --- |
| 明天下午三点写周报 | `task` | `fixed` | 时间固定，仍可专注和完成 |
| 今晚找时间看书 | `task` | `proposeOnly` | 预览后确认，保留整段允许范围 |
| 用户另行允许自动调整的周报 | `task` | `automatic` | 在授权窗口内参与自动重排 |
| 明天下午三点面试 | `event` | `fixed` | 其他事项避开这段时间，可手动改期 |
| 时间可以商量的聚餐 | `event` | `proposeOnly` | 允许预览候选时间，改期需要确认 |

**先判断它是什么，再决定谁能改时间。** 例如「明天下午三点面试，然后五点写周报」。两项都有明确时间，也都默认固定。用户可以单独给写周报开启自动调整。面试会继续占用原时段。

```mermaid
flowchart TD
    Parse["Agent 按分句识别"] --> Check{"类型有把握吗？"}
    Check -->|否| Ask["请用户选任务或活动"]
    Ask --> Type{"ItemType"}
    Check -->|是| Type
    Type -->|task| Work["Task · 可专注、完成、跳过"]
    Type -->|event| Slot{"Event · 起止时间有效吗？"}
    Slot -->|否| Choose["补全时段，保留草稿"]
    Choose --> Slot
    Slot -->|是| Attend["Event · 可确认参加或取消"]
    Work --> TaskPolicy{"MovePolicy 是 automatic 且已授权？"}
    TaskPolicy -->|是| Auto["仅符合条件的任务可参与自动重排"]
    TaskPolicy -->|否| Policy{"MovePolicy"}
    Attend --> Policy
    Policy -->|fixed| Fixed["保留原时间，允许用户手动编辑"]
    Policy -->|proposeOnly| Review["提供候选，确认后改期"]
```

**出席与完成分开记录。** 活动从已安排转为已参加或已取消。更正前先恢复为已安排。「已参加并结束」用确认时刻记录实际结束，不写任务完成时间或用时。活动可能涉及其他参与者，v1.0 只开放固定和改期前确认。模型无权授予自动移动权限，本机遇到带 `automatic` 的活动会按固定处理。

### 3.2 搭子对话与前台听写

[主导航](../rhythm-ios/Rhythm/Views/MainTabView.swift) 在切换底部标签时保留搭子对话。未发送的文字、待核对的草稿和已完成的消息轮次随当前界面保留，不保存完整聊天记录，也不把历史气泡附到解析请求里。点发送后，核对卡和结果留在消息流中。选对象、改字段、处理冲突、确认删除或进入专注沿用专门的交互。保存成功后，可从回执查看对应列表或日历。

从主动邀请点「回顾」或「超顺利」进入与该事项关联的对话。回顾内容绕过日程解析，点「保存到记忆」才会写入本机随记。语音仍使用 Apple Speech，实际识别方式取决于系统。

[CaptureShortcutRouter](../rhythm-ios/Rhythm/Intents/CaptureShortcutRouter.swift) 在 App 进程的主线程保存最新一条待处理请求。冷启动时可以先收到请求，再创建窗口。已完成引导时复用搭子标签，首次使用可单独打开同样的聊天输入界面。只有可见的前台对话取走请求后才尝试录音。等待满 30 秒或 App 再次进入后台，请求失效。待处理请求不写入磁盘、日程或同步日志。

- 已在聊天输入或听写中断状态时，新的语音请求沿用当前草稿。等待授权、录音和收尾期间的重复触发不会重开麦克风，也不会排队到停止后执行。解析、核对、修正、冲突处理期间保留当前内容。随记听写占用麦克风、回顾或编辑尚未结束、录入被其他页面覆盖或日历弹窗打开时，保留原页面和草稿，提示用户完成当前操作后重新触发。
- [SpeechService](../rhythm-ios/Rhythm/Services/SpeechService.swift) 检查麦克风和语音识别权限。Siri 仍在录音或音频优先级暂时不足时，每隔 150 毫秒重试一次，最多重试两次。关闭语音、拒绝权限或识别失败时允许改用键盘。[权限页](../rhythm-ios/Rhythm/Views/Buddy/BuddySettings.swift)显示中文口令示例。重新打开语音开关后仍需主动唤醒。进入后台或系统打断录音时保留已识别的文字，回到前台不自动续录。
- 听写中输入栏显示实时转写、计时和停止按钮。点停止、切换键盘或达到时限后，转写结果附在原草稿后面，用户编辑并发送后才会解析。取消听写恢复原草稿。切离对话时停止听写并尽量保留转写，返回后需手动继续。锁屏时遵循系统解锁要求，不在后台持续监听。

## 4 Memory

**记忆要回答两件事。用户愿意留下什么？下一次允许系统拿它做什么？** 「今天好累」足以让搭子提供一次休息选项。要把休息写进未来每次面试的安排，还需要用户选择适用范围。

### 4.1 三层记忆和一组统计

| 类型 | 示例 | 生命周期 | 谁能使用 |
| --- | --- | --- | --- |
| 临时状态 `SessionState` | 现在有点累，今天想轻一点 | 当前交互或到用户指定的时间，必须有 `expiresAt` | 本次建议和当前问候策略 |
| 经历 `BuddyNote` | 「今天先画图再回答，思路一下就顺了」 | 用户选择保存，支持更正、删除 | 用户回看与搜索。若要用于排程，另行确认用途 |
| 偏好 `PlanningPreference` | 面试结束后优先留 30 分钟 | 确认后生效，可限定日期、停用或删除 | 仅允许匹配场景和用途的决策读取 |
| 观测统计 `DurationStats` | 最近三次同类周报用时的中位数 | 只用有效样本，可重算、重置 | 在用户允许参考历史且没指定时长时提供估值 |

### 4.2 从一句话到一条规则

```mermaid
flowchart TD
    Say["用户说有点累"] --> State["临时状态 · 当前有效"]
    State --> Offer["预览本次休息 30 分钟"]
    Offer -->|照原计划| No["结束 · 不产生新偏好"]
    Offer -->|只改这次| Once["确认本次调整 · 下次恢复默认"]
    Offer -->|以后面试也这样| Consent["核对场景、时长和用途"]
    Consent -->|确认| Rule["保存面试后休息 30 分钟"]
    Rule --> Match{"下一次是面试且偏好仍启用？"}
    Match -->|是| Use["进入排程候选 · 固定安排优先"]
    Match -->|否| Skip["本次不使用"]
    Say -.->|用户另选保存原话| Note["私人随记 · 可独立删除"]
```

当前首条偏好保存 `id`、`scope`、`minutes`、`source`、`confirmedAt`、`enabled`、`expiresAt` 和最近使用时间。私有存储带版本号，停用和清除使旧预览失效。[排程上下文](../rhythm-ios/Rhythm/Services/PlanningContext.swift) 只对标为面试的事项生成休息建议。已安排的面试按计划结束时间预留空档，确认参加后改用用户确认时刻，取消后不再预留。从对话打开的休息预览还会在保存前复查确认时刻，避免沿用已撤回的结果。见[场景测试](../rhythm-ios/RhythmTests/PlanningMemoryTests.swift)。例如用户看到的是「面试后尽量空出 30 分钟」，程序读取的是 `scope = after(interview)` 和 `effect = preferredGap(30m)`。首版用用户确认的活动类型或系列 ID 匹配，无法确定类别就放过，避免一条面试偏好影响所有会议。

- 一次推迟仅是一条事实。反复出现的模式可以产生待确认建议，不能直接升级为长期规则。
- 在「我的记忆」里显示规则从哪里来、上次何时发挥作用，并提供改成 15 分钟、暂停、删除等操作。用户可以只保留偏好而不保留对话原文。
- 更正或删除作为依据的随记时，清除相关引用，让依赖原文推导的规则失效。独立确认的偏好可单独管理。停用后立即使旧预览失效，不擅自回滚已确认日程。

## 5 Context Builder

**Context Builder 负责挑选这一次做决定需要的事实。** 同一次面试，解析「把下一项往后推」需要知道「下一项」是谁，排程需要知道哪里有空，主动问候则需要知道用户是否有空回应。

```mermaid
flowchart TD
    Event["本次事件、当前时间和时区"] --> Build["Context Builder"]
    Tasks["任务、确认状态和日历忙时"] --> Build
    Pref["有效状态、授权偏好和用时统计"] --> Build
    Ledger["问候记录与用户设置"] --> Build
    Build -->|理解指令| Parse["ParseContext · 必要的候选任务或活动摘要"]
    Build -->|排程| Plan["PlanningContext · 约束和偏好"]
    Build -->|问候| Ask["ProactiveContext · 时机和额度"]
    Parse -.->|允许远端解析时| API["FastAPI"]
    Plan --> Engine["本机 AutoPlan"]
    Ask --> Policy["本机 Proactive Policy"]
```

建议接口为 `build(purpose, trigger, now, timeZone, snapshot) → DecisionContext`。把时钟和时区显式传入，便于复现「昨天晚上」或「十分钟后有会」这样的边界。

| 输出 | 选择规则 | 排除项 |
| --- | --- | --- |
| `ParseContext` | 先用动作、关键词、相对时间和当前选中项筛选，优先返回可能的指代对象。沿用最多 20 条的上限，仅有完成期限的目标传空列表。已取消和已参加的活动不进入远端候选，泛指推迟仅匹配任务 | 随记、问候历史、健康或情绪原话、整本日历 |
| `PlanningContext` | 规划范围内的全部相关占用、任务约束、已授权且匹配的偏好、可用的时长估值 | 无关历史、对话原文。排程占用不受解析请求 20 条上限影响 |
| `ProactiveContext` | 触发事件可信度、是否回顾过、专注状态、下次忙时、免打扰、额度和最近的明确反馈 | 无关任务详情、历史随记正文 |

**每次构建都做三项检查。** 先核对读取权限、用途和有效期，再按任务与场景过滤，最后标记数据版本及缺失项。日历读取未授权时标为 `unknown`，仍可依据本机任务给出建议，并提示可见范围有限。缺少忙闲信息时优先等用户回到首页。

例如，下次一场已标记为面试的活动在 15:40 结束。排程快照只需包含「面试结束时间、下一项可否移动、30 分钟偏好、相关忙时和版本」。问候快照另查是否确认参加、是否已回顾、今天问过几次。两者都无需读取上次面试的私人感受。

## 6 AutoPlan

### 6.1 把时间意图、实际安排和改动权限分开

「今晚看书半小时」里，「今晚」限定选择范围，「半小时」描述工作量。排程器再计算开始时间。只有用户选择了改动权限，系统才知道后续能否移动它。

| 字段 | 例子 | 约束含义 |
| --- | --- | --- |
| `itemType` | `task`、`event` | 工作与活动都可以有精确时间。时间本身无法决定类型 |
| `allowedWindows` | 当地今天 19:00–22:00 | 用户确认的可选范围，可有多个区间 |
| `durationMinutes`、`durationSource` | 30，用户指定 | 明确时长优先，其次采用获准的同类估时，最后才用默认值 |
| `scheduledSlot` | 20:05–20:35 | 本次选中的时段，仍可映射到 `windowStart / windowEnd` |
| `movePolicy` | `fixed`、`proposeOnly`、`automatic` | 分别表示手动固定、可预览调整、已授权自动移动。主动放入待安排的任务另行排除 |
| `deadline`、`deadlinePolicy` | 今天 21:00 前必须结束 | 区分硬截止和期望时间。硬截止不自动越过，软截止有风险时明示 |

**分类契约。** [服务端分类规则](../rhythm-backend/app/item_intent.py)和模型提示按每个分句识别。创建项的 `item_type` 是 `task` 或 `event`，`move_policy` 建议 `fixed` 或 `proposeOnly`，`is_interview` 表示面试活动。显式类型优先，规则先识别「准备面试」或「整理会议纪要」这样的工作。无法确定时暂拟任务，设置 `needs_confirmation`。缺少精确时段的活动也要核对。模型提出 `automatic` 时回退为安全建议并要求确认。更新项只用可选 `item_type` 筛选目标，不能改变原有类型和改期权限。

**连续录入。** 后端规则和 iOS 离线规则都把「明天下午三点面试，然后五点写周报」拆成明天 15:00 的活动和 17:00 的任务。后一句给出新日期、时段或 24 小时时钟时，优先按明确表达处理。后一句只有「写周报」时，保留为待安排任务，不沿用上一项的开始时刻。两端都会区分停顿和分句。「明天下午三点，写周报」只创建一项任务，「明天下午三点面试，写周报」创建一场活动和一项待安排任务。「不可以调整」「不允许改期」或 `not flexible` 等限制归入原事项，避免误拆成改期指令或识别成允许移动。

**解析契约。** FastAPI 与 iOS 创建和改期结果共同支持可选的 `allowed_windows`、`duration_minutes` 和 `time_kind`，由 iOS 本地解析器生成同义字段。精确预约才用起止差表示时长。旧响应语义不明时保留原草稿让用户核对，不能从 `is_flexible` 推导出自动改期授权。

本机与服务端的中文规则均区分「明天下午五点前完成周报」和「完成周报」。前者创建带期望时间的草稿，加入「必须」等限制后才变为硬截止。没有其他开始时间时放入待安排。后者需要选定原任务并确认完成。`backend_fallback` 已返回类型、明确时间窗或期限时，保留服务端结构。离线或旧响应缺少类型时由[本机规则](../rhythm-ios/Rhythm/Views/Buddy/Capture/ItemRecognition.swift)按分句识别。见[分类与改期测试](../rhythm-ios/RhythmTests/ItemCaptureTests.swift)。

### 6.2 重新走一遍「今晚看书」

```mermaid
flowchart TD
    Request["今晚看书半小时"] --> Window["允许窗口 19:00–22:00"]
    Request --> Duration["需要完整的 30 分钟"]
    Window --> Bounds["与可安排时段 09:00–21:00 取交集"]
    Bounds --> Busy["扣除 19:00–20:00 的会议"]
    Busy --> Free["例中再留 5 分钟过渡 · 剩余 20:05–21:00"]
    Duration --> Fit{"剩余空档能放下吗？"}
    Free --> Fit
    Fit -->|能| Show["预览 20:05–20:35"]
    Fit -->|不能| None["保留待安排 · 询问是否改天"]
```

即使上午 10:45 有空，也不属于「今晚」。如果用户说的是「今晚七点半」，这个时刻和会议重叠，先让用户选择。例中的 5 分钟是过渡时间示例，和用户选的面试后休息时长分开处理。

### 6.3 单项和批量共用一套约束

在任务编辑页，固定时段不可自动移动。取消固定后默认仍需逐次确认，用户可另外开启「允许自动调整时间」授权该项参与批量重排。全局「灵活排程」关闭时暂停自动调整。

当前纯函数 `AutoPlanEngine.plan` 返回逐项结果，`AutoPlanService.preview` 将结果与版本及决策 ID 组合为 `AutoPlanProposal`。单项模式只开放指定任务，其他已排事项作为占用。批量模式只开放有授权的集合。两种模式共用下面的判断顺序。

1. **确定可动范围。** 固定、进行中、外部日历、未选择的待安排项都不能被自动挪动。已确认的灵活时段只能通过新预览修改。批量 AutoPlan 的候选只含获授权的 Task。用户撤回授权或取消一场占用时间的 Event 后，之前算出的批量方案需要重新核对。
2. **筛掉不可行时间。** 取允许范围与可安排时段的交集，扣除午休、忙时和强制间隔，检查完整时长和硬截止。区间按左闭右开处理，相邻事项可首尾相接。
3. **在可行解中选择。** 先保留用户排序和优先级，再比较期望截止、已确认偏好、对原计划的改动量，最后以较早时段和稳定 ID 打破平局。偏好只在可行解之间起作用。
4. **说明取舍。** 面试 15:40 结束，偏好留 30 分钟，目标是下一项尽量不早于 16:10。已有 15 分钟空档只需再补 15 分钟。若下项被固定，保持原位。只有偏好确实改变了结果，才显示这条理由。
5. **明确无解。** 返回 `noSlotInWindow`、`deadlineConflict` 等原因，保留原有承诺或让新任务待安排。允许用户选择改天、调整时长或放宽范围，未经许可不改变条件。

排未来日程时，以面试的计划结束时间预留空档。当天如果用户在 15:55 才确认实际结束，重新评估的目标就是 16:25。已有确认时段仍需用户同意才能改。计划结束时间可用于预测空档，主动回顾则需要实际完成的证据。

### 6.4 从预览到撤销

`AutoPlanProposal` 包含 `decisionID`、`baseRevision`、逐项前后时段、未排原因和实际生效的 `preferenceIDs`。预览阶段不修改任务、不发提醒。提交时重新核对任务版本、偏好与最新日历。期间若新增会议，重新生成预览，旧方案失效。批量预览的 `blockingIssues` 列出有失去原安排风险的任务和原因，任何一项被阻止都会取消整批提交。见[边界与专注测试](../rhythm-ios/RhythmTests/AutoPlanSafetyTests.swift)。

本机保存成功后才刷新提醒和已授权的日历导出，按决策 ID 去重。外部写入失败时保留本机结果，标明未同步并允许重试。撤销按原差异反向操作，先检查是否有后续编辑，避免覆盖更新的安排。单项改期从结果页撤销。批量调整可在「可安排时段」撤销本次运行中最近一次仍有效的自动排程。停用长期偏好在「我的记忆」里单独操作。

## 7 Proactive Policy

**主动策略先决定要不要问，再决定什么时候、在哪里、问什么。** 用户自己设的任务提醒单独处理。「今天先别问我」暂停搭子的主动对话，仍保留用户要求的提醒。

### 7.1 哪些事值得开口

首版已在首页启用前三类。[问候上下文](../rhythm-ios/Rhythm/Services/ProactiveContextBuilder.swift) 检查未来 24 小时内的硬截止、已完成的重要任务或已确认参加的面试等重要活动，以及每累计 3 次主动推迟后的 24 小时。进入首页、回到前台、任务或日历变化及首页定时刷新时重评。见[策略测试](../rhythm-ios/RhythmTests/ProactivePolicyTests.swift)。分钟数、次数和冷却期仍需结合真实使用验证。

| 优先级 | 候选从何而来 | 一次只给一个有用的选择 |
| --- | --- | --- |
| P0 迫近的冲突 | 发现硬截止前没有完整空档，且用户仍有可选动作 | 「五点前只剩 20 分钟，要调整这项安排吗？」 |
| P1 重要时刻 | 重要任务已完成，或面试、重要活动已确认参加，且尚未回顾 | 「刚才的面试，有没有一句想给下次的自己留着？」 |
| P2 重复遇阻 | 同一未完成任务本轮累计 3 次用户主动推迟，排除系统重排、撤销及仅延后提醒 | 「这件事挪了几次，要不要先挑一个十分钟能做的步骤？」 |
| P3 空档机会、P4 日常问候 | 留作后续实验 | 默认静默 |

主动候选由完成、改期、日历变化等事件产生。用户主动编辑时发现冲突应直接在操作页说明，无需再次发起新对话。多个候选同时合格时按优先级、最早失效时间选一个。优先级不能绕过用户的安静设置。

### 7.2 一次面试回顾如何判断

```mermaid
flowchart TD
    Trigger["面试相关事件"] --> Done{"任务已完成且未跳过，或活动已确认参加？"}
    Done -->|否| Stop["不发起回顾"]
    Done -->|是| Gate{"已回顾、禁问、过期或额度用尽？"}
    Gate -->|是| Stop
    Gate -->|否| Ready{"已等 5 分钟，且此刻方便？"}
    Ready -->|否| Later{"有效期内还有机会？"}
    Later -->|否| Stop
    Later -->|是| Wait["记录最早重试时间 · 等待下次事件"]
    Wait -.->|回到首页或忙时结束后再检查| Done
    Ready -->|是| Claim["检查并占用本次交互名额"]
    Claim -->|成功| Home["首页轻问一次"]
    Claim -->|其他渠道已占用| Stop
```

[RhythmTask](../rhythm-ios/Rhythm/Models/RhythmTask.swift) 的 `confirmedActivityEnd` 按类型取证。任务需要 `.done`、`completedAt` 且没有 `skippedAt`。活动需要 `.attended` 和 `eventOutcomeAt`。仅到计划结束时间、取消活动、撤回出席或跳过任务都不触发回顾。硬截止和反复推迟只检查任务。

**沿用面试回顾的时间轴。** 假设 15:40 确认参加，16:10–16:25 有会，5 分钟后才可问，60 分钟后失效。下表各行均假设此前尚未展示，其他条件满足。

| 用户此时回到首页 | 策略结果 | 原因 |
| --- | --- | --- |
| 15:40–15:44 | 暂缓 | 刚结束，给用户留一点时间 |
| 15:45–15:59 | 可以轻问 | 距离下一场会超过 10 分钟 |
| 16:00–16:09 | 暂缓 | 10 分钟内要开会，16:05 回来时只剩 5 分钟 |
| 16:10–16:24 | 暂缓 | 会议进行中 |
| 16:25–16:39 | 重新判断，可轻问 | 会议结束，回顾仍有时效 |
| 16:40 起 | 结束候选 | 已满 60 分钟，不补发 |

如果用户在 15:50 已经回答，16:25 不会再次被问到。如果用户直到 17:00 才打开 App，这次回顾自然结束。

### 7.3 渠道、去重和退让

当前 `ProactivePolicy.evaluate` 为纯函数，交由 `ProactiveCoordinator` 处理本机记录。用户可选 5、10、20 分钟后再评估。以下接口草案包含将来可能开放的通知渠道，当前仅使用首页。

```swift
enum ProactiveDecision {
    case silence(reason: Reason)
    case deferUntil(Date, expiresAt: Date)
    case showOnHome(topic: Topic)
    case notify(topic: Topic)
}

protocol ProactivePolicy {
    func evaluate(trigger: Trigger, context: ProactiveContext,
                  history: InteractionHistory, preferences: Preferences,
                  now: Date) -> ProactiveDecision
}
```

- **先检查许可。** 关闭问候、今日暂停、已处理、过期或该类处于冷却期时静默。默认 22:00–08:00 免打扰。专注中、处于忙时或未来 10 分钟内要开会时暂缓。下一次机会晚于或等于失效时间就结束。
- **优先首页。** 默认在首页轻量展示，用户点开才进入对话。锁屏只考虑用户另行允许且有时效的动作，文案隐藏敏感标题。首版面试回顾只在首页出现，停用对应的旧版结束问候通知，避免重复。
- **共用一份本机记录。** `ProactiveInteraction` 用「触发类型 + 任务 ID + 本次发生 ID」去重，记录 `eligibleAt`、`expiresAt`、渠道、预留、展示、响应与重试次数。一次完成或一次冲突生成稳定的发生 ID，页面重绘和重启复用同一 ID。
- **一天最多一个新话题。** 按本地自然日跨渠道计数。展示前原子预留，首页实际可见后计入。若将来启用锁屏，待发送通知也占用额度，确认取消或提交失败才释放。通知入队只证明系统接收了请求，无法确认用户看到时就记为未知。
- **尊重回应。** 「晚点聊」按用户选的时间最多再评估一次，沿用原话题和失效时间。「今天先别问」取消当日其余主动邀请。连续两次明确拒绝同类邀请，暂停该类 7 天。未观察到回应记为未知，既不追问也不推断反感。

当任务被删除或改期、用户已写回顾、设置改变时，取消失效的待发邀请。每次回到前台、首页出现或专注结束时重新读取事实。延后时间表示最早可以再次判断的时刻，不保证系统能在后台准点运行代码。

## 8 Feedback Loop

**反馈要能改变下一次具体的决定。** 如果只知道用户完成了周报，却不知道当时预计几分钟、用了哪条偏好、之后有没有改期，就无法判断哪一步值得改进。

### 8.1 把决定和结果接起来

```mermaid
sequenceDiagram
    participant U as 用户
    participant B as 搭子
    participant P as AutoPlan
    participant F as Feedback
    participant M as 本机记忆
    U->>B: 以后面试后也留半小时
    B->>M: 确认用途后保存偏好
    Note over B,M: 下一次匹配的面试
    B->>M: 按场景读取有效偏好
    M-->>B: 优先留 30 分钟
    B->>P: 传入约束和偏好
    P-->>B: 建议写笔记从 15:40 改到 16:10
    B->>F: 记录提案 ID、原安排和依据
    B-->>U: 展示差异和理由
    U->>B: 采纳、调整或保留原计划
    B->>F: 关联选择与最终生效的安排
    U->>B: 后续完成、改期或撤销
    B->>F: 关联实际结果
    F->>M: 更新有效观测，长期偏好变更须确认
```

当前 [FeedbackService](../rhythm-ios/Rhythm/Services/FeedbackService.swift) 使用本机 UserDefaults 的独立二进制记录，分别保留最近 128 条决策和 128 条任务结果，不存标题、原话、随记或日历内容。一个批量提案共用决策 ID，按任务 ID 区分条目。同系列每次执行各建一个任务，任务 ID 同时标识这一次执行。

| 记录 | 关键字段 | 用来回答 |
| --- | --- | --- |
| `PlanDecision` | 决策与任务 ID、原时段、建议时段、估时及来源、偏好 ID、可选的问候 ID、是否自动应用、展示时间 | 当时为什么这样排？ |
| `PlanResponse` | 采纳／修改／拒绝、实际时段与时长、`appliedRevision`、后续替代或撤销 | 用户看到什么，最终选了什么？ |
| `TaskOutcome` | 任务与决策 ID、`appliedRevision`、最后开始和结果时间、完成／跳过／重开、可选的系列、有效分钟与测量来源 | 哪一版计划真正执行了？ |

如果先采纳 A 再改成 B，完成结果归到 B，A 留下「被替换」记录。撤销应关联被撤销的决策。一次事件重复送达只能算一次。问候另用 `interactionID`，从对话发起改期时再关联 `decisionID`。

活动的 `EventOutcome` 与确认时间留在本机。首页与记忆页打开对应的活动详情。出席结果供回顾和面试后休息建议使用，只有任务可加入估时系列、记录完成或跳过。活动时长不计入任务用时统计，参加一次面试也不会自动创建长期偏好。见[活动反馈测试](../rhythm-ios/RhythmTests/EventFeedbackTests.swift)。

### 8.2 分清三种反馈

| 证据 | 可以改变什么 | 不能据此推断什么 |
| --- | --- | --- |
| 明确选择「以后都这样」 | 按确认的场景和范围更新偏好 | 自动推广到其他活动 |
| 对话「今天有点累」 | 当前状态、一次休息建议、用户主动保存的随记 | 以后每天下午都需要休息 |
| 实际耗时、推迟、拒绝或撤销 | 用时统计、是否值得询问、调整问候频率 | 推迟的原因，或用户对某类任务的长期态度 |

### 8.3 用四周周报验证估时

在「隐私与数据」开启历史估时（默认关闭），再在录入修正或未完成任务的编辑页用[系列选择器](../rhythm-ios/Rhythm/Views/Buddy/Tasks/BuddySeriesPicker.swift)新建或指定同一系列。标题相似不会自动归类。关闭后不再采集系列用时或提供新估值，已确认的时段保持原样。清空记忆会删除决策与统计，保留任务本身和用户指定的系列关系。

假设这些任务属于同一周报系列，用户开启了参考历史，本次没有明确指定时长。首版先用最近三次有效耗时的中位数。少于三次沿用已有可靠估时或默认 30 分钟。

```mermaid
flowchart TD
    First["前三周实际用时 · 55、50、60 分钟"] --> Predict["第 4 周建议 · 中位数 55 分钟"]
    Predict --> Actual{"第 4 周实际用了多久？"}
    Actual -->|50 分钟| A["最近三次 50、60、50"]
    Actual -->|70 分钟| B["最近三次 50、60、70"]
    Actual -->|未计时| C["保留 55、50、60"]
    A --> NextA["第 5 周建议 50 分钟"]
    B --> NextB["第 5 周建议 60 分钟"]
    C --> NextC["第 5 周建议 55 分钟"]
```

第 4 周若用了 50 分钟，默认 30 分钟的绝对误差是 20 分钟，历史估值的误差是 5 分钟。若只用了 30 分钟，默认值反而更准。应在同一批样本上持续比较两种结果，保留用户手动修正和关闭历史估时的能力。

有效样本仅来自同系列已完成、实际用时可信的记录，例如可用的专注计时或用户校正。排除跳过、未计时、缺失值、占位的 0 和重复事件。实际耗时采用有效工作分钟，不能用「从日程开始到用户点完成」直接代替。用户更正后重算统计。

## 9 实施与验收

### 9.1 第一条端到端用例

**用两次面试验收。** 第一次通过「有点累」预览调整，用户明确选择「以后面试后也留半小时」。第二次在创建或调整同类日程时，即使用户没有再点「有点累」，也能看到留出 30 分钟的建议和理由。停用后重新预览，同一份日历回到原有结果。这样可以直接证明一条记忆改变了排程。

[录入与排程联测](../rhythm-ios/RhythmTests/CapturePlanningTests.swift)用固定的面试结束时刻对照启用、停用、显式时间三个分支。[记忆测试](../rhythm-ios/RhythmTests/PlanningMemoryTests.swift)检查授权、修改与清空。[主动策略测试](../rhythm-ios/RhythmTests/ProactivePolicyTests.swift)检查触发、去重与免打扰。完整体验仍要在真实设备上验证系统语音、日历权限和提醒投递。

| 顺序 | 工程落点 | 完成标准 |
| --- | --- | --- |
| 1 · 保留时间意图 | 扩展 [RhythmTask](../rhythm-ios/Rhythm/Models/RhythmTask.swift)、[解析模型](../rhythm-backend/app/models.py) 和录入草稿，统一单项与批量的约束计算 | 「今晚看书半小时」在范围内安排 30 分钟，无解时说明原因。已有确认时段、固定项和待安排项不被移动 |
| 2 · 让一条偏好生效 | 新增本机 `PlanningPreference` 和 `ContextBuilder`，让 AutoPlan 返回含依据的提案，落库时关联 `decisionID` | 只改这次、以后也这样、停用、手动固定四个分支与第 1 节一致 |
| 3 · 统一主动入口 | 从首页和通知中抽出 `ProactivePolicy`、`ProactiveCoordinator` 与 `ProactiveInteraction` | 先启用重要任务回顾。用同一事件反复进入首页、重启、切换通知权限，均不重复打扰 |
| 4 · 对照真实结果 | 新增 `FeedbackService`，接入专注、改期、撤销、问候反馈。再启用同系列估时、冲突和重复推迟触发器 | 可重放一条决策的结果，复现第 8 节的三个分支。未计时、单纯延后提醒和系统重排均不污染样本 |

### 9.2 数据迁移与隐私

- **事项兼容。** 新增字段均可空。旧记录按 `buddyCalendarEntry` 区分活动和任务，手动、全天和旧活动仍固定，已确认或待安排的灵活任务仍需确认，原有自动任务保留权限。显式字段优先，未知权限按固定处理。删除撤销保留类型、权限、活动结果和确认时间。见[模型测试](../rhythm-ios/RhythmTests/ItemDomainTests.swift)。另在 macOS 上用改动前的 `818a85b` 模型写入临时 SwiftData 库，再用新模型验证旧活动、固定任务、待安排任务和自动任务。写入新权限和出席结果后重新打开，字段均保留。
- **可选云端迁移。** 已有 Supabase 项目可执行[扩展脚本](../rhythm-backend/migrations/001_item_type_and_move_policy.sql)。两列均可空，旧行在下一次有变更并上传时补齐，不按标题猜测。设备先探测列，明确缺列才按旧格式上传任务，活动保留待同步并在账号页提示。网络、鉴权失败不触发降级。见[同步测试](../rhythm-ios/RhythmTests/ItemSyncTests.swift)。
- **旧任务保守迁移。** 保留原有时段和锁定状态，缺失的允许范围标为未知。保留 `buddyInbox` 语义，不从历史标题猜测用户授权。旧版「有点累」的通用间隔仍只用于该操作，用户另行确认后才建立面试偏好。
- **私密数据默认留在设备。** 新增的记忆、触达记录和决策明细使用独立的本机存储。现有 `EventLog.metadata` 可能同步，不把随记原文、情绪、偏好内容或完整上下文塞入其中。决策只保留复核所需的结构化摘要。
- **清除要覆盖派生数据。** 清空记忆时同时清除相关偏好、派生统计、失效引用和缓存，取消关联待发问候，保留任务与账号。设置重置时间边界，防止旧事件在下次启动时重新生成已删除的统计。
- **旧日历导出兼容。** 旧任务只有日历 ID 和同步时间，需核对导出标记和事件修改时间，可能识别不到同秒修改。新导出同时核对内容摘要，验证逻辑见[日历导出测试](../rhythm-ios/RhythmTests/CalendarExportSafetyTests.swift)。EventKit 真机读写与权限切换仍需单独核验。

### 9.3 用什么判断有用

| 要验证的问题 | 建议的观测方式 |
| --- | --- |
| 偏好真的改变了安排吗？ | 对同一组输入分别开启和关闭偏好，比较候选时段与理由。线上区分偏好被读取、改变提案、被采纳且未撤销三步 |
| 估时更准了吗？ | 对同一批有效完成样本比较历史估值与默认值的平均绝对误差，同时报告有效样本数 |
| 搭子有帮到用户吗？ | 按实际展示的主动邀请统计带来保留随记或采纳计划的比例，另看明确拒绝、暂停和关闭问候的比例。回复率只作参考 |
| 用户的边界守住了吗？ | 自动移动固定项、越过硬时间窗、静默期主动打扰、重复问同一事件均作为需要修复的错误 |

后端在 `rhythm-backend` 运行 `uv run --offline python -m unittest discover -s tests -v`，用[接口测试](../rhythm-backend/tests/test_parse.py)验证中英文事项分类、混合录入、改期权限、时间窗、时区、截止和模型异常处理。

通过[反馈回放](../rhythm-ios/RhythmTests/FeedbackServiceTests.swift)与[反馈集成测试](../rhythm-ios/RhythmTests/FeedbackIntegrationTests.swift)核对采纳、撤销、估时、重启和清空边界。自动写入的记录没有展示时间，不计入用户主动采纳。

使用[日历单元测试](../rhythm-ios/RhythmTests/BuddyCalendarTests.swift)和[日历界面测试](../rhythm-ios/RhythmUITests/BuddyCalendarUITests.swift)检查活动状态与入口。继续使用 [录入测试](../rhythm-ios/RhythmTests/BuddyCaptureTests.swift)、[排程测试](../rhythm-ios/RhythmTests/AutoPlanEngineTests.swift)、[任务测试](../rhythm-ios/RhythmTests/BuddyTaskTests.swift) 和 [搭子流程测试](../rhythm-ios/RhythmTests/BuddyFlowTests.swift)。回归验证时固定决策时钟和时区，覆盖 16:00、16:25、16:40 边界、跨午夜免打扰、跳过、无日历权限、预览后新增冲突、重复事件和撤销后再编辑。

此前分批验证通过 133 项 iOS 单元测试、20 项搭子界面测试和 24 项 FastAPI 测试。另以本机 HTTP 请求核对健康检查和解析，并用 Swift 解码 14 组 FastAPI 规则响应，核对分类、时间、权限与操作目标。常规测试使用模型替身，未执行线上数据库迁移。真机验证范围见[搭子测试记录](buddy-ios.md)。

**可选的模拟器联测。** 按 [iOS 测试说明](../rhythm-ios/README.md#compare-live-gpt-and-device-parsing) 显式开启 [LiveInterviewTests](../rhythm-ios/RhythmTests/LiveInterviewTests.swift)。每次运行通过本机后端向配置的模型发送两句固定文本，可能产生费用。同句再通过拒绝连接的本机端口触发 iOS 回退。分别检查来源、创建或改期、类型、移动权限、日期和持续时间。测试使用空上下文，到草稿即止，不录音、不保存日程。健康检查的 `llm_configured` 只表示有密钥。核对模拟器收到的 `source` 和草稿字段才能分别验证调用与解析结果。

2026-12-17 在上海时区用 `gpt-4o-mini` 实测两轮，四次在线请求均返回 `llm`，四次断连均采用 `ios_fallback`。当时尚未通过以下语义验收。模型的实际输出可能随运行变化。关闭联测开关后，同一版本通过 135 项 iOS 单元测试，跳过 1 项在线联测，24 项后端测试通过。

| 输入 | 期望创建的固定面试 | 模型首轮 / 复测 | iOS 断连回退 |
| --- | --- | --- | --- |
| 明天早上10:00到11:00有一场面试 | 12 月 18 日 10:00–11:00 | 正确创建 / 错判为改期，时间相同 | 12 月 18 日 10:00–10:30 |
| 明晚12点到凌晨1点有一场面试 | 12 月 19 日 00:00–01:00 | 错判为改到 12 月 18 日 00:00–01:00 / 未生成解析草稿 | 12 月 18 日 12:00–12:30 |

切换到 `gpt-6-luna` 后，以同一参考时刻将上表两句合并为一条请求，直接调用 FastAPI 得到 `source=llm`。两场均为新建的固定活动，日期、起止和 60 分钟时长均符合预期。模型配置和兼容参数另有离线单测。

同日 21:45 在独立的 iPhone 16e 模拟器上用 `LiveInterviewTests` 分开发送上述两句。两个请求均收到 HTTP 200，iOS 记录的来源为 `llm`。再让同一客户端连接拒绝请求的本地端口，来源为 `ios_fallback`。以下为上海时区的 iOS 草稿，四份均为新建的固定活动。

| 输入 | GPT-6 Luna 经 iOS 解码 | iOS 断连回退 |
| --- | --- | --- |
| 明天早上10:00到11:00有一场面试 | 12 月 18 日 10:00–11:00 | 12 月 18 日 10:00–10:30 |
| 明晚12点到凌晨1点有一场面试 | 12 月 18 日 00:00–01:00 | 12 月 18 日 12:00–12:30 |

**该对照联测未通过。** 第二句按「明晚结束后的午夜」应落在 12 月 19 日。线上单句草稿比预期早一天，与合并请求表现不同。断连时两份草稿均未识别出明确时长，使用了 30 分钟。日志能确认调用来源和最终草稿，不能据此区分模型原始输出和客户端转换各自的影响。测试未采集音频、未写入日程。

### 9.4 在 App 里核对

**核对主导航。** 任务页按标题搜索，核对活动不会混入清单。进入日历切换「全部 / 活动 / 任务」，检查同一日期和搜索结果的类型一致，已排任务仍能从日历打开。见[导航联测](../rhythm-ios/RhythmUITests/BuddyNavigationUITests.swift)和[任务清单测试](../rhythm-ios/RhythmTests/BuddyTaskListTests.swift)。

**核对聊天。** 输入「你好」后添加一项任务，分别在发送前和核对中切换到其他标签再返回。文字与待确认卡应仍在，确认一次只写入一份。点回顾入口输入感受，不应出现日程卡。主动点保存后才能在记忆里找到它。见[聊天录入测试](../rhythm-ios/RhythmUITests/BuddyCaptureUITests.swift)和[回顾测试](../rhythm-ios/RhythmUITests/BuddyFlowUITests.swift)。[本机回复测试](../rhythm-ios/RhythmTests/BuddyConversationTests.swift)还检查问候后面带日程指令时不能被截断、未完成任务计数，以及跨年时明天的日期和日历链接一致。

**验证语音入口。** 在支持操作按钮的 iPhone 上，打开「设置 → 操作按钮 → 快捷指令」，选择 Rhythm 的「语音记录」。分别在 App 未运行、后台和前台，用按钮、快捷指令及 Siri 口令「用 Rhythm 开始语音记录」唤起。核对首次授权、拒绝权限、锁屏解锁和原位听写。停止后应能修改文字，发送后才出现核对卡。录音中连按应保持同一次录音，切换键盘后再按应保留文字并重新听写。中断后普通返回不续录，显式唤醒可继续。核对页重复唤醒不应写入或丢失草稿。

[路由测试](../rhythm-ios/RhythmTests/CaptureShortcutRouterTests.swift)覆盖冷启动、前台条件、过期和去重。[口令测试](../rhythm-ios/RhythmTests/ShortcutLocalizationTests.swift)验证编译后的三种语言资源。[音频测试](../rhythm-ios/RhythmTests/SpeechServiceTests.swift)模拟占用与取消。[界面测试](../rhythm-ios/RhythmUITests/BuddyShortcutUITests.swift)用测试替身验证录音启动次数和草稿保护。系统实际识别 Siri 口令、物理按钮、解锁及麦克风交接需要真机核验。

1. **录入与保护。** 在当天 19:00 前创建 19:00–20:00 的固定事项。用默认工作时段录入「今晚看书半小时」。没有其他占用时应看到 20:05–20:35。确认前加一个覆盖空档的日历事件，重新核对后不得直接写入重叠时段。
2. **记忆与排程。** 将一项活动标记为面试。在「我的记忆 → 排程偏好」开启面试后休息 30 分钟。用覆盖面试结束后空档的灵活任务比较启用和暂停的预览。只在偏好实际改变结果时显示理由。明确指定固定时间应优先。
3. **主动问候。** 在非静默时段为一场已开始的面试确认参加，确保未来 10 分钟没有其他占用，确认今天尚无新话题且没有写过该活动的回顾。结束 5 分钟后、60 分钟内返回首页，检查问候及「晚点聊」。关闭主动问候后，手动录入和改期仍可用。
4. **观察估时。** 开启「隐私与数据 → 参考同系列历史用时」。在修正或任务编辑页新建系列，关联另外两次任务，用专注完成页记录 55、50、60 分钟。下次未指定时长的新任务选择该系列后，预览应为 55 分钟。明确输入半小时则采用 30 分钟。
5. **分类与权限。** 预览「明天下午三点面试，然后五点写周报」，核对同一天的 15:00 活动和 17:00 任务。前者提供取消和出席操作，后者提供专注和完成。试着只给周报开启自动调整，检查面试仍被保护。再录入「明天下午三点小王」，应先确认类型。无时间的活动需要补齐时段后才能保存。
6. **活动结果。** 取消一场本机活动，检查该时段是否从本机占用中移除，恢复后重新占用。已导出或外部日程仍可能占用同一时段。确认参加后才按实际结束时间计算活动回顾，撤回出席会让旧回顾与尚未提交的休息预览失效。
7. **搜索与跳转。** 从待安排打开搜索。选择「任务」只能看到任务，选择「活动」只能看到活动。点击活动应打开日历详情，显示出席或取消操作。见[任务与搜索界面测试](../rhythm-ios/RhythmUITests/BuddyTaskUITests.swift)。

### 9.5 仓库阅读地图

| 文件 | 适合查什么 |
| --- | --- |
| [产品愿景](product-vision.md) | 为什么从真实生活情境、日程和主动对话切入 |
| [搭子版 iOS](buddy-ios.md) | 当前原生界面、52 个设计状态、业务边界与验证记录 |
| [iOS README](../rhythm-ios/README.md) · [Backend README](../rhythm-backend/README.md) | 工程启动和早期设计背景。现行接口以 FastAPI 路由和请求模型为准 |
| 独立仓库 `rhythm-design-lab` 中的 `DESIGN.md` 和 `lib/rhythm.ts` | 在浏览器里体验偏好、方案对比与撤销。原型独立于原生 App，演示结果不代表 iOS 已实现 |

后续模块上线时，把已验证的行为和测试入口更新到第 2 节，保留尚待验证的假设与产品例子。这样可以沿着同一个用户场景比较当前行为和下一步目标。
