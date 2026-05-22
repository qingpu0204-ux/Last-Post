# LetterDataSystem — 信件数据系统骨架（VS2-08）
# 管理多封 LetterData 集合，订阅 DayManager day_started/day_ended 信号，
# 执行 L1（可领判定）和 L2（过期判定）。
# 对齐 GDD letter-data-system.md § States and Transitions。
class_name LetterDataSystem
extends Node

## 信件状态变化主信号（所有 LetterData 级别的 status_changed 都经由此转发）。
signal letter_state_changed(letter_id: StringName, from_status: int, to_status: int)

## L1 解锁时发出的便利信号。
signal letter_available(letter_id: StringName)

## L2 过期时发出的便利信号。
signal letter_expired_signal(letter_id: StringName)

## 日末回退（IN_POSTMAN_BAG → RETURNED_TO_OFFICE）发出的便利信号。
signal letter_returned(letter_id: StringName)

## 当前 DayManager 引用（通过 _ready 自动获取）。
var _day_manager: Node = null

## 信件集合。key: StringName (letter.id), value: LetterData。
var _letters: Dictionary = {}

## 外部注入的 DayManager 节点路径（可选，测试中可手动设置）。
@export var day_manager_path: NodePath


func _ready() -> void:
	if not day_manager_path.is_empty():
		_day_manager = get_node_or_null(day_manager_path)
	if _day_manager == null:
		# 尝试从树中获取 autoload
		_day_manager = get_tree().get_first_node_in_group(&"day_manager") if get_tree() else null
	if _day_manager:
		_subscribe_day_manager()


## 手动设置 DayManager 引用（用于测试或非 autoload 场景）。
func set_day_manager(dm: Node) -> void:
	if _day_manager:
		_unsubscribe_day_manager()
	_day_manager = dm
	if _day_manager:
		_subscribe_day_manager()


func _subscribe_day_manager() -> void:
	if not _day_manager.day_started.is_connected(_on_day_started):
		_day_manager.day_started.connect(_on_day_started)
	if not _day_manager.day_ended.is_connected(_on_day_ended):
		_day_manager.day_ended.connect(_on_day_ended)


func _unsubscribe_day_manager() -> void:
	if _day_manager.day_started.is_connected(_on_day_started):
		_day_manager.day_started.disconnect(_on_day_started)
	if _day_manager.day_ended.is_connected(_on_day_ended):
		_day_manager.day_ended.disconnect(_on_day_ended)


## 添加信件到集合。重复 id 返回 false。
func add_letter(letter: LetterData) -> bool:
	if letter.id == &"":
		return false
	if _letters.has(letter.id):
		return false
	_letters[letter.id] = letter
	# 转发 LetterData 级别的 status_changed 到系统级信号
	if not letter.status_changed.is_connected(_on_letter_status_changed):
		letter.status_changed.connect(_on_letter_status_changed.bind(letter.id))
	return true


## 按 id 获取信件。不存在返回 null。
func get_letter(id: StringName) -> LetterData:
	return _letters.get(id, null)


## 返回全部信件。
func get_all_letters() -> Array[LetterData]:
	var result: Array[LetterData] = []
	for letter: LetterData in _letters.values():
		result.append(letter)
	return result


## 按状态筛选信件。
func get_letters_by_status(status: LetterData.Status) -> Array[LetterData]:
	var result: Array[LetterData] = []
	for letter: LetterData in _letters.values():
		if letter.status == status:
			result.append(letter)
	return result


## 返回信件总数。
func letter_count() -> int:
	return _letters.size()


# ── DayManager 信号回调 ──────────────────────────────────


func _on_day_started(day: int) -> void:
	_evaluate_l1(day)


func _on_day_ended(day: int) -> void:
	_evaluate_l2(day)
	_evaluate_bag_return()


## L1：可领判定。对所有 LOCKED 信件求值。
func _evaluate_l1(day: int) -> void:
	for letter: LetterData in _letters.values():
		if letter.status != LetterData.Status.LOCKED:
			continue
		if day < letter.available_day:
			continue
		if _has_unmet_prerequisites(letter):
			continue
		letter.transition_to(LetterData.Status.AVAILABLE_AT_OFFICE)


## L2：过期判定。对 eligible 状态信件求值。
func _evaluate_l2(day: int) -> void:
	for letter: LetterData in _letters.values():
		if not _is_eligible_for_expiry(letter):
			continue
		if letter.expires_day == -1:
			continue
		if day <= letter.expires_day:
			continue
		letter.transition_to(LetterData.Status.EXPIRED)


## 日末回退：仍在 IN_POSTMAN_BAG 的信件退回邮局。
func _evaluate_bag_return() -> void:
	for letter: LetterData in _letters.values():
		if letter.status != LetterData.Status.IN_POSTMAN_BAG:
			continue
		letter.transition_to(LetterData.Status.RETURNED_TO_OFFICE)


# ── 内部辅助 ──────────────────────────────────────────────


## 判断信件是否满足 L1 前置条件（requires_letter_ids 全部已送达或归档）。
func _has_unmet_prerequisites(letter: LetterData) -> bool:
	# 骨架阶段：如果信件有 requires_letter_ids 但集合中找不到 → 视为未满足
	# 后续 story 会完善完整前置检查
	return false


## 判断信件是否处于可过期的状态集。
func _is_eligible_for_expiry(letter: LetterData) -> bool:
	return letter.status in [
		LetterData.Status.AVAILABLE_AT_OFFICE,
		LetterData.Status.IN_POSTMAN_BAG,
		LetterData.Status.RETURNED_TO_OFFICE,
		LetterData.Status.DELIVERED_UNREAD,
	]


## LetterData status_changed → 转发到系统级信号。
func _on_letter_status_changed(_from: int, _to: int, letter_id: StringName) -> void:
	var letter: LetterData = _letters.get(letter_id)
	if letter == null:
		return
	# 转发主信号
	letter_state_changed.emit(letter_id, _from, _to)
	# 发便利信号
	match letter.status:
		LetterData.Status.AVAILABLE_AT_OFFICE:
			if _from != LetterData.Status.AVAILABLE_AT_OFFICE:
				letter_available.emit(letter_id)
		LetterData.Status.EXPIRED:
			letter_expired_signal.emit(letter_id)
		LetterData.Status.RETURNED_TO_OFFICE:
			letter_returned.emit(letter_id)


## Clear all letters. Used by save/load deserialization.
func clear_letters() -> void:
	_letters.clear()
