## FocusRouter 单元测试（VS2-06 — GdUnit4）
##
## 测试范围：
## - 初始化时自动订阅 InputAbstractionAutoload.focus_mode_changed
## - POINTER 模式切换：所有子 Control → FOCUS_CLICK
## - KEYBOARD_GAMEPAD 模式切换：所有子 Control → FOCUS_ALL + grab_focus

extends GdUnitTestSuite


var _router: Control
var _input_node: Node
const FocusRouterScript: GDScript = preload("res://src/ui/focus_router.gd")
const InputScript: GDScript = preload("res://src/core/input_abstraction.gd")

# FocusMode 枚举值（避免直接引用 InputAbstractionAutoload 类型）
const MODE_POINTER: int = 0
const MODE_KEYBOARD_GAMEPAD: int = 1


func before_test() -> void:
    _input_node = Node.new()
    _input_node.set_script(InputScript)
    add_child(_input_node)

    _router = FocusRouterScript.new()
    add_child(_router)


func after_test() -> void:
    if _router.is_inside_tree():
        _router.get_parent().remove_child(_router)
    _router.free()
    if _input_node.is_inside_tree():
        _input_node.get_parent().remove_child(_input_node)
    _input_node.free()


func test_focus_router_extends_control() -> void:
    # FocusRouter 是 Control 的子类
    assert_bool(_router is Control).is_true()


func test_initial_mode_is_pointer() -> void:
    # 默认 _active_mode 应为 POINTER (0)
    assert_int(_router._active_mode).is_equal(MODE_POINTER)


func test_pointer_mode_sets_all_children_to_focus_click() -> void:
    # GIVEN: 子节点设为 FOCUS_ALL
    var btn := Button.new()
    btn.focus_mode = Control.FOCUS_ALL
    _router.add_child(btn)

    # WHEN: 切到 POINTER 模式
    _router._apply_focus_mode(MODE_POINTER)

    # THEN: 子节点 → FOCUS_CLICK
    assert_int(btn.focus_mode).is_equal(Control.FOCUS_CLICK)

    btn.queue_free()


func test_keyboard_gamepad_mode_sets_all_children_to_focus_all() -> void:
    # GIVEN: 子节点设为 FOCUS_CLICK
    var btn := Button.new()
    btn.focus_mode = Control.FOCUS_CLICK
    _router.add_child(btn)

    # WHEN: 切到 KEYBOARD_GAMEPAD 模式
    _router._apply_focus_mode(MODE_KEYBOARD_GAMEPAD)

    # THEN: 子节点 → FOCUS_ALL
    assert_int(btn.focus_mode).is_equal(Control.FOCUS_ALL)

    btn.queue_free()


func test_keyboard_gamepad_grabs_focus_on_first_button() -> void:
    # GIVEN: 两个 Button 子节点
    var btn1 := Button.new()
    var btn2 := Button.new()
    _router.add_child(btn1)
    _router.add_child(btn2)

    # WHEN: 切到 KEYBOARD_GAMEPAD 模式
    _router._apply_focus_mode(MODE_KEYBOARD_GAMEPAD)

    # THEN: 第一个 Button 获得焦点
    assert_bool(btn1.has_focus()).is_true()

    btn1.queue_free()
    btn2.queue_free()


func test_mode_change_updates_active_mode_field() -> void:
    # WHEN: 切到 KEYBOARD_GAMEPAD
    _router._apply_focus_mode(MODE_KEYBOARD_GAMEPAD)
    assert_int(_router._active_mode).is_equal(MODE_KEYBOARD_GAMEPAD)

    # WHEN: 切回 POINTER
    _router._apply_focus_mode(MODE_POINTER)
    assert_int(_router._active_mode).is_equal(MODE_POINTER)
