"""Shared classification defaults for rule drafts and older provider responses."""

import re
from typing import Literal

ItemType = Literal["task", "event"]
MovePolicy = Literal["fixed", "proposeOnly", "automatic"]

# Work concerning an event is still work. Test it before matching the event noun.
_RELATED_WORK = re.compile(
    r"准备(?!参加)|筹备|^预约.+|预订|复盘|整理|记录|总结|跟进|申请|报名|练习|查询|购买|"
    r"纪要|笔记|材料|准备工作|复习|订票|改签|退票|[订买查].{0,8}(?:机票|车票|航班|会议室)|"
    r"\b(?:prep(?:are|aration)?|review|draft|organize|summarize|book|buy|reserve|"
    r"check|practice|apply|register|notes?|meeting minutes|materials?|follow[ -]?up)\b", re.I,
)
_INTERVIEW = re.compile(r"面试|\binterviews?\b", re.I)
_EVENT = re.compile(
    r"会议|开会|例会|周会|晨会|聚餐|聚会|约会|饭局|晚宴|婚礼|演出|音乐会|讲座|"
    r"航班|飞机起飞|高铁|看牙|看医生|牙医|复诊|预约|体检|上课|参加|出席|"
    r"(?:和|跟|与|约).{1,18}(?:吃饭|吃[早午晚][饭餐]|喝咖啡|见面|聚餐)|"
    r"\b(?:meetings?|stand[ -]?up|appointments?|flights?|conference|concert|class|"
    r"wedding|party|dentist|attend|meet|(?:call|dinner|lunch|breakfast|coffee) with)\b", re.I,
)
_WORK = re.compile(
    r"写|读|看书|学习|做|提交|交作业|交报告|报告|周报|跑步|运动|健身|打扫|"
    r"发送|回复|发邮件|买|喝水|打电话|完成|作业|阅读|剪辑|修改|设计|开发|还款|取快递|"
    r"\b(?:read|write|report|submit|pay|file|send|reply|email|run|workout|exercise|"
    r"study|finish|clean|cook|pick up|homework|work on)\b", re.I,
)
_LABEL = re.compile(
    r"^(?:(?:帮我|请)?(?:添加|新增|新建|创建|安排)?(?:一个|一项|一场)?"
    r"(?P<zh>任务|待办|事件|活动)[：:\s]*|"
    r"(?:please )?(?:add |create )?(?:a |an )?(?P<en>task|event)\b[：:\s]*(?:to )?)", re.I,
)
_CHANGE = r"\s*(?:自动)?\s*(?:调整(?:时间)?|移动|改期|协商|商量|推迟|延后)"
_FIXED = re.compile(
    rf"固定时间|时间固定|时间不灵活|(?:时间)?(?:不(?:要|能|可以?|允许|得)|禁止){_CHANGE}|"
    r"\b(?:fixed time|(?:do not|don['’]t)\s+(?:move|reschedule)|(?:not\s+|non[- ]?)(?:flexible|negotiable)|"
    r"can(?:not|['’]t)\s+be\s+(?:moved|rescheduled))\b", re.I,
)
_NEGOTIABLE = re.compile(
    rf"(?:时间)?(?:可以?|允许){_CHANGE}|时间灵活|"
    r"\b(?:flexible|negotiable|can be moved|can be rescheduled)\b", re.I,
)
POLICY_PATTERN = rf"(?:{_FIXED.pattern}|{_NEGOTIABLE.pattern})"


def split_label(title: str) -> tuple[ItemType | None, str]:
    """A spoken type label takes precedence over the title, including on updates."""
    label = _LABEL.match(title.strip())
    if not label:
        return None, title
    kind = (label["zh"] or label["en"]).lower()
    remainder = title.strip()[label.end():].strip()
    return ("task" if kind in ("task", "任务", "待办") else "event"), remainder or title


def infer_type(title: str) -> ItemType | None:
    if _RELATED_WORK.search(title):
        return "task"
    if _INTERVIEW.search(title) or _EVENT.search(title):
        return "event"
    if _WORK.search(title):
        return "task"
    return None


def is_interview(title: str) -> bool:
    return bool(_INTERVIEW.search(title) and not _RELATED_WORK.search(title))


def split_policy(title: str) -> tuple[MovePolicy | None, str]:
    for pattern, policy in ((_FIXED, "fixed"), (_NEGOTIABLE, "proposeOnly")):
        match = pattern.search(title)
        if match:
            before = title[:match.start()].rstrip(" ，,")
            after = title[match.end():].removeprefix("的").lstrip(" ，,")
            name = f"{before} {after}".strip()
            return policy, name or title
    return None, title
