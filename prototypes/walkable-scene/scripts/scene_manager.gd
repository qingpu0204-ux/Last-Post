## SceneManager — 全局场景切换 autoload
##
## 对齐 scene-management GDD D1（autoload 单例）+ D3（transition_to API）。
## 本 prototype 仅实现 FADE_BLACK 过渡 + INSTANT，其他 style 暂用黑场替代。
## priority listener bus / dialogue lifecycle / save-load 不在 VS2-05 scope。

extends Node


## 当前状态机（简化版 — 仅 idle / fading_out / loading / fading_in）
enum State { IDLE, FADING_OUT, LOADING, FADING_IN }

## 过渡完成信号
signal transition_completed()
## 场景切换完成信号（含 from/to/style 信息）
signal scene_changed(from_location: int, to_location: int, style: int)


## 当前 loading 场景路径
var _pending_scene_path: String = ""
## 当前 loading 目标 LocationID（-1 = dialogue 或非法）
var _pending_location_id: int = -1
## 当前 loading 样式
var _pending_style: int = LocationId.TransitionStyle.FADE_BLACK
## 当前状态
var _state: State = State.IDLE
## Fade layer（layer=100，对齐 GDD CanvasLayer 层级契约）
var _fade_layer: CanvasLayer
## 黑场覆盖
var _fade_rect: ColorRect
## 当前场景 LocationID（默认 FAMILY_HOME）
var current_location_id: int = LocationId.LocationID.FAMILY_HOME
## 上一个场景 LocationID（用于决定 spawn 方向 — -1 表示首次进入）
var previous_location_id: int = -1
## 场景切换锁（防止重入）
var _transition_lock: bool = false


func _ready() -> void:
	# 创建 fade CanvasLayer（layer=100，GDD 契约）
	_fade_layer = CanvasLayer.new()
	_fade_layer.layer = 100
	_fade_layer.name = "FadeLayer"
	add_child(_fade_layer)

	_fade_rect = ColorRect.new()
	_fade_rect.name = "FadeRect"
	_fade_rect.color = Color(0, 0, 0, 0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.visible = false
	_fade_layer.add_child(_fade_rect)

	print("[SceneManager] autoload ready. current_location_id = ", current_location_id)


## 唯一切换入口 — 对齐 GDD Rule 3
## location: int (LocationID) for walking
## style: TransitionStyle enum
## 返回 transition_completed signal，调用方 await 拿完成时机
func transition_to(location_id: int, style: int = LocationId.TransitionStyle.FADE_BLACK) -> Signal:
	# 重入保护（GDD Edge Case Group 1: state != idle 时忽略后调）
	if _state != State.IDLE or _transition_lock:
		push_warning("[SceneManager] transition_to rejected — state=%s, pending=%s" % [State.keys()[_state], _pending_scene_path])
		return transition_completed

	# 验证 LocationID 在 LOCATION_PATHS 中（GDD L.1-5）
	if not LocationId.LOCATION_PATHS.has(location_id):
		push_error("[SceneManager] LocationID %d not in LOCATION_PATHS" % location_id)
		return transition_completed

	_pending_scene_path = LocationId.LOCATION_PATHS[location_id]
	_pending_location_id = location_id
	_pending_style = style
	_transition_lock = true

	# 发 transition_started（GDD Rule 8 frame order）
	# _start_fade_out 内部处理

	if style == LocationId.TransitionStyle.INSTANT:
		_do_instant_switch()
	else:
		_start_fade_out()

	return transition_completed


func _start_fade_out() -> void:
	_state = State.FADING_OUT
	_fade_rect.visible = true
	_fade_rect.color = Color(0, 0, 0, 0)

	var tween := create_tween()
	var duration: float = LocationId.FADE_BLACK_DURATION_OUT
	tween.tween_property(_fade_rect, "color:a", 1.0, duration)
	tween.tween_callback(_do_scene_switch)


func _do_scene_switch() -> void:
	_state = State.LOADING
	# 在加载新场景前更新 ID — 新场景 _ready() 才能读到正确的 previous_location_id
	previous_location_id = current_location_id
	current_location_id = _pending_location_id
	var err: int = get_tree().change_scene_to_file(_pending_scene_path)
	if err != OK:
		push_error("[SceneManager] change_scene_to_file failed: %s (err=%d)" % [_pending_scene_path, err])
		_do_fade_in()
		return
	_do_fade_in()


func _do_fade_in() -> void:
	_state = State.FADING_IN
	_fade_rect.color.a = 1.0

	var tween := create_tween()
	var duration: float = LocationId.FADE_BLACK_DURATION_IN
	tween.tween_property(_fade_rect, "color:a", 0.0, duration)
	tween.tween_callback(_finish_transition)


func _finish_transition() -> void:
	_fade_rect.visible = false
	_state = State.IDLE

	# ID 已在 _do_scene_switch 中更新，此处只发信号
	transition_completed.emit()
	scene_changed.emit(previous_location_id, current_location_id, _pending_style)

	print("[SceneManager] transition completed: %s → %s" % [previous_location_id, current_location_id])
	_pending_location_id = -1
	_pending_scene_path = ""
	_transition_lock = false


func _do_instant_switch() -> void:
	_state = State.LOADING
	_fade_rect.visible = false
	_fade_rect.color.a = 0.0

	# 在加载新场景前更新 ID
	previous_location_id = current_location_id
	current_location_id = _pending_location_id
	var err: int = get_tree().change_scene_to_file(_pending_scene_path)
	if err != OK:
		push_error("[SceneManager] instant switch failed: %s (err=%d)" % [_pending_scene_path, err])
		_state = State.IDLE
		_transition_lock = false
		return

	_state = State.FADING_IN
	_do_fade_in()


## 当前状态查询
func get_current_state() -> int:
	return _state


## 是否在过渡中
func is_transitioning() -> bool:
	return _state != State.IDLE
