## DoorTrigger — 老奶奶家门口的占位敲门触发（VS2-05 placeholder）
##
## 玩家进入 Area2D 时显示提示文字（dialogue 系统在 VS2-08+ 实装）。
## VS2-05 scope 内不切换场景，只做"未来这里是 dialogue 入口"的视觉反馈。

extends Area2D


@export var prompt_label_path: NodePath


func _ready() -> void:
	# 只 monitor Player 的 collision layer（layer 2）
	collision_mask = 0
	set_collision_mask_value(2, true)
	monitorable = false
	monitoring = true

	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

	# 可视紫色矩形
	var visual := ColorRect.new()
	visual.name = "ZoneVisual"
	visual.color = Color(0.6, 0.4, 0.9, 0.25)
	visual.offset_left = -40
	visual.offset_top = -60
	visual.offset_right = 40
	visual.offset_bottom = 60
	visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(visual)

	if prompt_label_path:
		var label: Label = get_node_or_null(prompt_label_path) as Label
		if label:
			label.visible = false


func _on_body_entered(body: Node2D) -> void:
	if body is CharacterBody2D:
		print("[DoorTrigger] entered → 此处未来是 dialogue 入口（VS2-08+）")
		_set_prompt_visible(true)


func _on_body_exited(body: Node2D) -> void:
	if body is CharacterBody2D:
		_set_prompt_visible(false)


func _set_prompt_visible(v: bool) -> void:
	if prompt_label_path:
		var label: Label = get_node_or_null(prompt_label_path) as Label
		if label:
			label.visible = v
