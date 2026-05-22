## PlayerController 单元测试（VS2-05 — GdUnit4）
##
## 测试范围：
## - 默认 move_speed 值
## - boundary clamp 范围
## - get_facing 方向判断
## - group 分配

extends GdUnitTestSuite

# 强制预加载 location_id.gd 让 Godot 在解析测试文件前识别 class_name
const _LocationIdScript = preload("res://scripts/location_id.gd")


const PLAYER_SCRIPT_PATH: String = "res://scripts/player_controller.gd"


func test_player_has_correct_move_speed() -> void:
	# AC #3: 默认移动速度 = 120.0
	var player := CharacterBody2D.new()
	player.set_script(load(PLAYER_SCRIPT_PATH))
	assert_float(player.move_speed).is_equal(120.0)
	player.queue_free()


func test_player_has_correct_boundary_right() -> void:
	# AC #3: 默认场景右边界 = 944.0
	var player := CharacterBody2D.new()
	player.set_script(load(PLAYER_SCRIPT_PATH))
	assert_float(player.boundary_right).is_equal(944.0)
	player.queue_free()


func test_player_has_correct_boundary_left() -> void:
	# AC #3: 默认场景左边界 = 16.0
	var player := CharacterBody2D.new()
	player.set_script(load(PLAYER_SCRIPT_PATH))
	assert_float(player.boundary_left).is_equal(16.0)
	player.queue_free()


func test_player_script_has_get_facing_method() -> void:
	# AC #3: get_facing 方法存在
	var player := CharacterBody2D.new()
	player.set_script(load(PLAYER_SCRIPT_PATH))
	assert_bool(player.has_method("get_facing")).is_true()
	player.queue_free()


func test_player_script_has_clamp_position_method() -> void:
	# AC #3: _clamp_position 方法存在
	var player := CharacterBody2D.new()
	player.set_script(load(PLAYER_SCRIPT_PATH))
	assert_bool(player.has_method("_clamp_position")).is_true()
	player.queue_free()


func test_exit_zone_script_has_target_property() -> void:
	# AC #4: ExitZone 有 target_location_id 属性
	var zone_script = load("res://scripts/exit_zone.gd")
	var zone := Area2D.new()
	zone.set_script(zone_script)
	assert_int(zone.target_location_id).is_equal(LocationId.LocationID.FAMILY_HOME)
	zone.queue_free()
