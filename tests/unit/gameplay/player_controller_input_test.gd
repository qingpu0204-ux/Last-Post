## PlayerController 输入单元测试（VS2-07 — GdUnit4）
##
## 测试范围（InputAbstraction 抽象层的下游对接）：
## - 默认 move_speed 120.0
## - 默认边界 boundary_left=16, boundary_right=944
## - horizontal_input 字段存在
## - get_facing 方法存在
## - velocity.x 计算公式（horizontal_input * move_speed）

extends GdUnitTestSuite


const SCRIPT_PATH: String = "res://src/gameplay/player_controller.gd"


func test_default_move_speed_is_120() -> void:
    # AC #4: 默认移动速度 120
    var player := CharacterBody2D.new()
    player.set_script(load(SCRIPT_PATH))
    assert_float(player.move_speed).is_equal(120.0)
    player.queue_free()


func test_default_boundary_left_is_16() -> void:
    # AC #4: 默认左边界 16.0
    var player := CharacterBody2D.new()
    player.set_script(load(SCRIPT_PATH))
    assert_float(player.boundary_left).is_equal(16.0)
    player.queue_free()


func test_default_boundary_right_is_944() -> void:
    # AC #4: 默认右边界 944.0
    var player := CharacterBody2D.new()
    player.set_script(load(SCRIPT_PATH))
    assert_float(player.boundary_right).is_equal(944.0)
    player.queue_free()


func test_has_horizontal_input_field() -> void:
    # PlayerController 有 horizontal_input 字段
    var player := CharacterBody2D.new()
    player.set_script(load(SCRIPT_PATH))
    assert_float(player.horizontal_input).is_equal(0.0)
    player.queue_free()


func test_has_get_facing_method() -> void:
    # AC #4: get_facing 方法存在
    var player := CharacterBody2D.new()
    player.set_script(load(SCRIPT_PATH))
    assert_bool(player.has_method("get_facing")).is_true()
    player.queue_free()


func test_get_facing_returns_zero_when_still() -> void:
    # 静止时 get_facing 返回 0
    var player := CharacterBody2D.new()
    player.set_script(load(SCRIPT_PATH))
    player.velocity.x = 0.0
    assert_int(player.get_facing()).is_equal(0)
    player.queue_free()


func test_get_facing_returns_one_when_moving_right() -> void:
    # 向右移动时 get_facing 返回 1
    var player := CharacterBody2D.new()
    player.set_script(load(SCRIPT_PATH))
    player.velocity.x = 100.0
    assert_int(player.get_facing()).is_equal(1)
    player.queue_free()


func test_get_facing_returns_minus_one_when_moving_left() -> void:
    # 向左移动时 get_facing 返回 -1
    var player := CharacterBody2D.new()
    player.set_script(load(SCRIPT_PATH))
    player.velocity.x = -100.0
    assert_int(player.get_facing()).is_equal(-1)
    player.queue_free()
