## DialogueFocusManager 单元测试（VS2-06 — GdUnit4）
##
## 测试范围：
## - enter_dialogue 状态切换 + 信号 emit
## - exit_dialogue 状态恢复 + 信号 emit
## - 重入保护（多次 enter 不重复触发）
## - is_dialogue_active 查询
## - get_saved_focus_mode 记录

extends GdUnitTestSuite


const DFM_SCRIPT_PATH: String = "res://src/ui/dialogue_focus_manager.gd"
const INPUT_SCRIPT_PATH: String = "res://src/core/input_abstraction.gd"

var _dfm: Node
var _input_node: Node
var _entered_count: int = 0
var _exited_count: int = 0

# FocusMode 枚举值（避免直接引用 InputAbstractionAutoload 类型）
const MODE_POINTER: int = 0


func _on_dialogue_entered() -> void:
    _entered_count += 1


func _on_dialogue_exited() -> void:
    _exited_count += 1


func before_test() -> void:
    _input_node = Node.new()
    _input_node.set_script(load(INPUT_SCRIPT_PATH))
    add_child(_input_node)

    _dfm = Node.new()
    _dfm.set_script(load(DFM_SCRIPT_PATH))
    _dfm.dialogue_focus_entered.connect(_on_dialogue_entered)
    _dfm.dialogue_focus_exited.connect(_on_dialogue_exited)
    add_child(_dfm)
    _entered_count = 0
    _exited_count = 0


func after_test() -> void:
    if _dfm.is_inside_tree():
        _dfm.get_parent().remove_child(_dfm)
    _dfm.free()
    if _input_node.is_inside_tree():
        _input_node.get_parent().remove_child(_input_node)
    _input_node.free()


func test_initial_dialogue_not_active() -> void:
    # 初始状态：对话未激活
    assert_bool(_dfm.is_dialogue_active()).is_false()


func test_enter_dialogue_sets_active() -> void:
    # WHEN: 进入对话
    _dfm.enter_dialogue()

    # THEN: _dialogue_active = true
    assert_bool(_dfm.is_dialogue_active()).is_true()


func test_enter_dialogue_emits_signal() -> void:
    # WHEN: 进入对话
    _dfm.enter_dialogue()

    # THEN: emit dialogue_focus_entered
    assert_int(_entered_count).is_equal(1)


func test_exit_dialogue_sets_inactive() -> void:
    # GIVEN: 已进入对话
    _dfm.enter_dialogue()

    # WHEN: 退出对话
    _dfm.exit_dialogue()

    # THEN: _dialogue_active = false
    assert_bool(_dfm.is_dialogue_active()).is_false()


func test_exit_dialogue_emits_signal() -> void:
    # GIVEN: 已进入对话
    _dfm.enter_dialogue()
    _exited_count = 0

    # WHEN: 退出对话
    _dfm.exit_dialogue()

    # THEN: emit dialogue_focus_exited
    assert_int(_exited_count).is_equal(1)


func test_saved_focus_mode_records_pointer_default() -> void:
    # 默认 INPUT 为 POINTER (0)
    assert_int(_dfm.get_saved_focus_mode()).is_equal(MODE_POINTER)


func test_saved_focus_mode_records_before_enter() -> void:
    # GIVEN: InputAbstraction 当前为 POINTER
    # WHEN: 进入对话
    _dfm.enter_dialogue()

    # THEN: saved_focus_mode 记录了进入前的模式
    assert_int(_dfm.get_saved_focus_mode()).is_equal(MODE_POINTER)


func test_reenter_guard_does_not_duplicate() -> void:
    # GIVEN: 已进入对话
    _dfm.enter_dialogue()
    _entered_count = 0

    # WHEN: 再次 enter_dialogue（重入）
    _dfm.enter_dialogue()

    # THEN: 不重复 emit 信号（重入保护）
    assert_int(_entered_count).is_equal(0)
    assert_bool(_dfm.is_dialogue_active()).is_true()


func test_exit_without_enter_is_noop() -> void:
    # GIVEN: 未进入对话
    # WHEN: 直接退出
    _dfm.exit_dialogue()

    # THEN: 不 emit 信号
    assert_int(_exited_count).is_equal(0)
    assert_bool(_dfm.is_dialogue_active()).is_false()
