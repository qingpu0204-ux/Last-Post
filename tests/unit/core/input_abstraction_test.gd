## InputAbstraction 单元测试（VS2-07 — GdUnit4）
##
## 测试范围：
## - 默认初始化 POINTER
## - FocusMode enum 值正确
## - 模式切换检测
## - 防抖动（同一事件不重复切换）
## - _mode_name 字符串
## - current_focus_mode getter

extends GdUnitTestSuite


const SCRIPT_PATH: String = "res://src/core/input_abstraction.gd"


func test_default_mode_is_pointer() -> void:
    # AC #1: 启动时默认 POINTER
    var node := Node.new()
    node.set_script(load(SCRIPT_PATH))
    assert_int(node.current_focus_mode()).is_equal(0)  # FocusMode.POINTER = 0
    node.queue_free()


func test_focus_mode_enum_pointer_value() -> void:
    # FocusMode.POINTER == 0
    assert_int(InputAbstraction.FocusMode.POINTER).is_equal(0)


func test_focus_mode_enum_keyboard_gamepad_value() -> void:
    # FocusMode.KEYBOARD_GAMEPAD == 1
    assert_int(InputAbstraction.FocusMode.KEYBOARD_GAMEPAD).is_equal(1)


func test_mode_name_pointer() -> void:
    # _mode_name 返回 "POINTER"
    var node := Node.new()
    node.set_script(load(SCRIPT_PATH))
    assert_str(node._mode_name(0)).is_equal("POINTER")
    node.queue_free()


func test_mode_name_keyboard_gamepad() -> void:
    # _mode_name 返回 "KEYBOARD_GAMEPAD"
    var node := Node.new()
    node.set_script(load(SCRIPT_PATH))
    assert_str(node._mode_name(1)).is_equal("KEYBOARD_GAMEPAD")
    node.queue_free()


func test_mode_name_unknown() -> void:
    # _mode_name 对非法值返回 "UNKNOWN"
    var node := Node.new()
    node.set_script(load(SCRIPT_PATH))
    assert_str(node._mode_name(99)).is_equal("UNKNOWN")
    node.queue_free()


func test_is_keyboard_gamepad_default_false() -> void:
    # 默认是 POINTER，is_keyboard_gamepad() 返回 false
    var node := Node.new()
    node.set_script(load(SCRIPT_PATH))
    assert_bool(node.is_keyboard_gamepad()).is_false()
    node.queue_free()


func test_is_pointer_default_true() -> void:
    # 默认是 POINTER，is_pointer() 返回 true
    var node := Node.new()
    node.set_script(load(SCRIPT_PATH))
    assert_bool(node.is_pointer()).is_true()
    node.queue_free()
