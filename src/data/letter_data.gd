# Letter Data — 全量 9 状态状态机（VS2-01）
# 对齐 GDD letter-data-system.md § States and Transitions：
# 9 状态 + 18 条合法转移。严格不可逆（ARCHIVED 终态）+ 同状态 idempotent。
# 转移表用 Dictionary[Status, Array[Status]] 表达一对多后继。
class_name LetterData
extends Resource

signal status_changed(old_status: Status, new_status: Status)

enum Status {
	LOCKED,              ## 初始；日历未到 / 解锁条件未满足
	AVAILABLE_AT_OFFICE, ## 可在邮局柜台领取
	IN_POSTMAN_BAG,      ## 玩家拾取后，邮差包里
	DELIVERED_UNREAD,    ## 已交手未演完（对话开始但未完成）
	DELIVERED,           ## 对话场景完成，已送达
	RETURNED_TO_OFFICE,  ## day_ended 时仍在 bag，退回邮局可再领
	EXPIRED,             ## 过期，仍可在档案查看
	ARCHIVED,            ## 秋末归档，终态，只读
	UNREACHABLE,         ## 收信人离开 / 前置失败 / 被链路阻塞，无法送达
}

## GDD § States and Transitions 全部 18 条合法转移。
## key = 源状态，value = 允许的目标状态数组。
const _LEGAL_TRANSITIONS: Dictionary = {
	Status.LOCKED: [Status.AVAILABLE_AT_OFFICE, Status.UNREACHABLE],
	Status.AVAILABLE_AT_OFFICE: [Status.IN_POSTMAN_BAG, Status.EXPIRED, Status.UNREACHABLE],
	Status.IN_POSTMAN_BAG: [Status.DELIVERED_UNREAD, Status.RETURNED_TO_OFFICE, Status.EXPIRED, Status.UNREACHABLE],
	Status.DELIVERED_UNREAD: [Status.DELIVERED, Status.IN_POSTMAN_BAG, Status.EXPIRED, Status.RETURNED_TO_OFFICE],
	Status.DELIVERED: [Status.ARCHIVED],
	Status.RETURNED_TO_OFFICE: [Status.AVAILABLE_AT_OFFICE, Status.EXPIRED, Status.UNREACHABLE],
	Status.EXPIRED: [Status.ARCHIVED],
	Status.ARCHIVED: [],  # 终态，无后继
	Status.UNREACHABLE: [Status.ARCHIVED],
}

@export var id: StringName = &""
@export var content: String = ""
## L1 求值用：信件解锁的最早天数（GDD letter-data-system.md § Schema Scheduling）。
@export var available_day: int = 1
## L2 求值用：过期天数；-1 = 永不过期（GDD letter-data-system.md § Schema Scheduling）。
@export var expires_day: int = -1
## L1 求值用：前置已送达信件 id 列表（VS2-08 骨架阶段不强校验，留接口）。
@export var requires_letter_ids: Array[StringName] = []
## 运行时状态。非 @export —— 不入资源文件，由 LetterDataSystem 在运行期管理。
var status: Status = Status.LOCKED


## 请求状态转移。合法 → 改 status + 触发 status_changed signal + 返回 true。
## 非法（反向 / 跳级 / 同状态 / 终态出 / 不在转移表中） → 返回 false，不触发 signal、不改 status。
func transition_to(new_status: Status) -> bool:
	if new_status == status:
		return false
	var allowed: Array = _LEGAL_TRANSITIONS.get(status, [])
	if not allowed.has(new_status):
		return false
	var old_status: Status = status
	status = new_status
	status_changed.emit(old_status, new_status)
	return true
