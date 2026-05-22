## DebugOverlay — 实时显示玩家坐标和状态（调试用）
extends CanvasLayer

var _label: Label


func _ready() -> void:
	layer = 50
	_label = Label.new()
	_label.name = "DebugLabel"
	_label.position = Vector2(10, 10)
	_label.add_theme_font_size_override("font_size", 14)
	_label.add_theme_color_override("font_color", Color(1, 1, 0.8, 0.9))
	_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	_label.add_theme_constant_override("shadow_offset_x", 1)
	_label.add_theme_constant_override("shadow_offset_y", 1)
	add_child(_label)


func _process(_delta: float) -> void:
	var player: Node = get_tree().get_first_node_in_group("player")
	if not player:
		_label.text = "[DEBUG] player group not found"
		return
	# 获取场景名
	var scene_name: String = get_tree().current_scene.name if get_tree().current_scene else "N/A"
	_label.text = "scene: %s | pos: %s | velocity: %s" % [scene_name, str(player.global_position), str(player.velocity)]
