## DialogueFocusManager — 对话态焦点管理器
##
## 管理对话进入/退出时的焦点流状态机（§5.1.6）
## 功能：
## - 对话进入：标记 _dialogue_active = true，保存当前 FocusMode
## - 对话退出：恢复到进入前的 FocusMode，标记 _dialogue_active = false
## - 对 PlayerController 的移动输入屏蔽查询
##
## 组合方式：由对话场景的根节点持有（@onready），非 autoload
## 注意：class_name 不与 autoload 同名（VS2-07 踩坑规则）

class_name DialogueFocusManager extends Node


## 对话已激活（PlayerController 查询此字段屏蔽移动输入）
var _dialogue_active: bool = false

## 进入对话前保存的 FocusMode（退出时恢复）
var _saved_focus_mode: int = 0  # FocusMode.POINTER = 0

## FocusMode 枚举值缓存
const _MODE_POINTER: int = 0
const _MODE_KEYBOARD_GAMEPAD: int = 1

## 对话激活信号
signal dialogue_focus_entered

## 对话退出信号
signal dialogue_focus_exited


## 进入对话态（由 dialogue_started 触发）
func enter_dialogue() -> void:
    if _dialogue_active:
        return  # 重入保护

    _saved_focus_mode = _get_current_mode()
    _dialogue_active = true
    dialogue_focus_entered.emit()


## 退出对话态（由 dialogue_finished / dialogue_paused 触发）
func exit_dialogue() -> void:
    if not _dialogue_active:
        return  # 已退出或未进入

    _dialogue_active = false
    _restore_mode(_saved_focus_mode)
    dialogue_focus_exited.emit()


## 查询当前是否处于对话态（PlayerController 调用）
func is_dialogue_active() -> bool:
    return _dialogue_active


## 获取进入对话前保存的 FocusMode（调试用）
func get_saved_focus_mode() -> int:
    return _saved_focus_mode


## 获取当前 FocusMode（从 InputAbstraction 查询）
func _get_current_mode() -> int:
    var input_abs := _get_input_abstraction()
    if input_abs and input_abs.has_method("current_focus_mode"):
        return input_abs.current_focus_mode()
    return _MODE_POINTER


## 切换 FocusMode（通过 InputAbstraction 的信号机制）
func _restore_mode(mode: int) -> void:
    # 实际模式切换由 InputAbstraction 管理
    # 此处仅做状态记录——真实恢复由 FocusRouter 在场景焦点返回时自动触发
    pass


## 获取 InputAbstraction autoload 实例
func _get_input_abstraction() -> Node:
    if has_node("/root/InputAbstraction"):
        return get_node("/root/InputAbstraction")
    return null
