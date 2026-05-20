# Letter Data — VS Sprint 1 骨架 (VS1-05)
# Sprint 1 仅实现 GDD letter-data-system.md § States and Transitions 的 4 状态子集：
# LOCKED → IN_POSTMAN_BAG → DELIVERED → ARCHIVED。严格线性、不可逆、不可跳级。
# Sprint 2+ 扩到 GDD 全量 9 状态 + 18 转移（available_at_office / delivered_unread /
# returned_to_office / expired / unreachable）。状态名直接对齐 GDD canonical，未来扩
# 状态不需要 rename。
class_name LetterData
extends Resource

signal status_changed(old_status: Status, new_status: Status)

enum Status {
	LOCKED,            ## 初始；日历未到 / 解锁条件未满足
	IN_POSTMAN_BAG,    ## 玩家在邮局拾取后，邮差包里
	DELIVERED,         ## 对话场景完成，已交付
	ARCHIVED,          ## 秋末归档，终态，只读
}

## VS Sprint 1 骨架的合法线性路径：4 状态各只能向后走一格。
const _LEGAL_NEXT: Dictionary = {
	Status.LOCKED: Status.IN_POSTMAN_BAG,
	Status.IN_POSTMAN_BAG: Status.DELIVERED,
	Status.DELIVERED: Status.ARCHIVED,
	Status.ARCHIVED: null,  # 终态，无后继
}

@export var id: StringName = &""
@export var content: String = ""
## 运行时状态。非 @export —— 不入资源文件，由 LetterDataSystem 在运行期管理
## （VS Sprint 1 暂未实现 LetterDataSystem；通过 transition_to() 直接驱动）
var status: Status = Status.LOCKED


## 请求状态转移。合法 → 改 status + 触发 status_changed signal + 返回 true。
## 非法（反向 / 跳级 / 同状态 / 从 ARCHIVED 出） → 返回 false，不触发 signal、不改 status。
func transition_to(new_status: Status) -> bool:
	if new_status == status:
		return false
	var expected_next: Variant = _LEGAL_NEXT[status]
	if expected_next == null:
		return false
	if new_status != expected_next:
		return false
	var old_status: Status = status
	status = new_status
	status_changed.emit(old_status, new_status)
	return true
