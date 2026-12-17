import Foundation

/// Shared by offline input and previous API versions that do not return a type.
/// Resolve each clause on its own. A time tells us when, never what to create.
enum ItemRecognition {
    static func splitLabel(_ title: String) -> (type: ItemType?, title: String) {
        let text = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let labels: [(ItemType, String)] = [
            (.task, #"^(?:(?:添加|新增|新建|创建|安排)?(?:一个|一项)?(?:任务|待办)|(?:please )?(?:add |create )?(?:a )?task\b(?: to)?)[:：\s]*"#),
            (.event, #"^(?:(?:添加|新增|新建|创建|安排)?(?:一个|一场)?(?:活动|事件)|(?:please )?(?:add |create )?(?:an )?event\b)[:：\s]*"#)
        ]
        for (type, pattern) in labels {
            if let match = text.range(of: pattern, options: [.regularExpression, .caseInsensitive]) {
                let name = String(text[match.upperBound...])
                return (type, name.isEmpty ? title : name)
            }
        }
        return (nil, title)
    }

    static func type(of title: String) -> ItemType? {
        let text = title.lowercased()
        func matches(_ pattern: String) -> Bool {
            text.range(of: pattern, options: .regularExpression) != nil
        }

        // Preparing for an appointment is work, even when it mentions the event.
        if matches(#"准备(?!参加)|筹备|记录|跟进|报名|申请|练习|复习|查询|复盘|笔记|纪要|材料|总结|整理|预订|订票|改签|退票|[订买退改查].{0,8}(?:机票|车票|航班|会议室)|订餐厅|买票|^预约.+|拟定|撰写|写|修改|提交|预习|预定|订酒店|安排会议"#)
            || matches(#"\b(prep(?:are|aration)?|practice|review|summari[sz]e|notes?|minutes of|meeting minutes|agenda|write|draft|edit|book|cancel ticket|tickets?|buy|check|reserve|register|apply|materials?|follow[ -]?up|organize)\b"#) {
            return .task
        }
        if matches(#"面试|面谈|会议|开会|例会|周会|晨会|聚餐|聚会|约会|饭局|晚宴|讲座|赴约|见面|航班|坐飞机|飞机起飞|乘机|高铁|火车|看牙|牙医|复诊|预约|体检|就诊|看医生|上课|演出|音乐会|演唱会|婚礼|生日会|参加|出席|活动|日历事件|[和跟与约].{1,18}(?:吃饭|吃[早午晚][饭餐]|喝咖啡|聚一聚)"#)
            || matches(#"\b(interviews?|meet(?:ing|up)?s?|stand[ -]?up|appointments?|flights?|(?:dinner|breakfast|coffee|call|lunch) with|dentist|concert|conference|wedding|webinar|party|attend|events?|class)\b"#) {
            return .event
        }
        if matches(#"任务|待办|读|看书|学习|报告|周报|跑步|锻炼|运动|健身|散步|走路|做|买|打扫|寄|邮件|回信|回复|喝水|提醒|打电话|发消息|作业|练琴|剪辑|修复|完成|处理|设计|开发|检查|编程|背单词|还款|取快递"#)
            || matches(#"\b(tasks?|to-?do|read|walk|draw|run|exercise|study|report|email|reply|send|call|clean|cook|submit|fix|finish|complete|work|remind|pay|check|design)\b"#) {
            return .task
        }
        return nil
    }

    static func isInterview(_ title: String) -> Bool {
        title.range(of: #"面试|\binterviews?\b"#, options: [.regularExpression, .caseInsensitive]) != nil
    }

    static func policy(for type: ItemType, title: String, window: ScheduleWindow?) -> MovePolicy {
        if title.range(of: #"固定时间|时间固定|不(?:要|能|可)(?:调整|移动|改期)|\b(fixed time|do not move)\b"#,
                       options: [.regularExpression, .caseInsensitive]) != nil { return .fixed }
        if title.range(of: #"可(?:以)?(?:协商|调整|改期|移动)|允许改期|时间灵活|\b(flexible|negotiable|can be moved|can be rescheduled)\b"#,
                       options: [.regularExpression, .caseInsensitive]) != nil {
            return .proposeOnly
        }
        if type == .event || (window?.start != nil && window?.isFlexible == false) { return .fixed }
        return .proposeOnly
    }
}
