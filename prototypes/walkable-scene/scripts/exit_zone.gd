## ExitZone — 场景出口触发器（VS2-05 placeholder）
##
## 玩家 CharacterBody2D 进入时调用 SceneManager.transition_to。
## 通过 collision_mask 过滤：只 monitor layer 2（Player 专属）。

extends Area2D


@export var target_location_id: int = LocationId.LocationID.FAMILY_HOME
@export var transition_style: int = LocationId.TransitionStyle.FADE_BLACK


func _ready() -> void:
	# 只 monitor Player 的 collision layer（layer 2）
	collision_mask = 0
	set_collision_mask_value(2, true)
	monitorable = false
	monitoring = true

	body_entered.connect(_on_body_entered)

	# 可视红色矩形
	var visual := ColorRect.new()
	visual.name = "ZoneVisual"
	visual.color = Color(1, 0.3, 0.3, 0.25)
	visual.offset_left = -32
	visual.offset_top = -270
	visual.offset_right = 32
	visual.offset_bottom = 270
	visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(visual)
	print("[ExitZone] _ready @ ", global_position, " target=", target_location_id, " mask=", collision_mask)


func _on_body_entered(body: Node2D) -> void:
	print("[ExitZone] body_entered: ", body.name, " → transition_to(", target_location_id, ")")
	if body is CharacterBody2D:
		SceneManager.transition_to(target_location_id, transition_style)
