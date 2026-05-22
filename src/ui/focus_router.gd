## FocusRouter — Dual-Focus UI 基类（ADR-0013 D-2）
##
## 所有 UI screen 的基类。自动响应 InputAbstraction 的 FocusMode 切换：
## - POINTER 模式：所有子 Control → FOCUS_CLICK（鼠标点击获焦）
## - KEYBOARD_GAMEPAD 模式：所有子 Control → FOCUS_ALL + 第一个可聚焦节点 grab_focus()
##
## 用法：UI screen 继承 FocusRouter 并 override _apply_focus_mode() 以自定义行为
## 注意：class_name 不与 autoload 同名（VS2-07 踩坑规则）

class_name FocusRouter extends Control


## 当前激活的 focus mode（子类可读取）
var _active_mode: int = 0  # FocusMode.POINTER = 0

## FocusMode 枚举值缓存（避免在类型注解中引用 InputAbstractionAutoload）
const _MODE_POINTER: int = 0
const _MODE_KEYBOARD_GAMEPAD: int = 1


func _ready() -> void:
    if Engine.is_editor_hint():
        return
    _connect_focus_mode_signal()
    _apply_focus_mode(_get_current_mode())


## 连接 InputAbstraction.focus_mode_changed 信号（延迟获取 autoload 避免解析期引用）
func _connect_focus_mode_signal() -> void:
    var input_abs := _get_input_abstraction()
    if input_abs:
        input_abs.focus_mode_changed.connect(_on_focus_mode_changed)


func _on_focus_mode_changed(new_mode: int) -> void:
    _apply_focus_mode(new_mode)


## 核心方法：子类可 override 以自定义 focus 切换逻辑
## 默认实现：POINTER → FOCUS_CLICK / KEYBOARD_GAMEPAD → FOCUS_ALL + grab_focus
func _apply_focus_mode(mode: int) -> void:
    _active_mode = mode
    match mode:
        _MODE_POINTER:
            _set_all_focus_mode(Control.FOCUS_CLICK)
        _MODE_KEYBOARD_GAMEPAD:
            _set_all_focus_mode(Control.FOCUS_ALL)
            var first := _find_first_focusable()
            if first:
                first.grab_focus()


## 递归设置所有子 Control 的 focus_mode
func _set_all_focus_mode(mode: Control.FocusMode) -> void:
    _set_focus_recursive(self, mode)


func _set_focus_recursive(node: Node, mode: Control.FocusMode) -> void:
    if node is Control and node != self:
        (node as Control).focus_mode = mode
    for child in node.get_children():
        _set_focus_recursive(child, mode)


## 查找第一个可聚焦的 Control（按钮优先，然后是其他 Focusable）
func _find_first_focusable() -> Control:
    return _find_focusable_recursive(self)


func _find_focusable_recursive(node: Node) -> Control:
    if node is Button and node.visible:
        return node
    for child in node.get_children():
        var found := _find_focusable_recursive(child)
        if found:
            return found
    # 二次扫描：非 Button 的可聚焦节点
    return _find_non_button_focusable(self)


func _find_non_button_focusable(node: Node) -> Control:
    if node is Control and node != self and node.focus_mode != Control.FOCUS_NONE and node.visible and not (node is Button):
        return node
    for child in node.get_children():
        var found := _find_non_button_focusable(child)
        if found:
            return found
    return null


## 获取 InputAbstraction autoload 实例（运行时延迟获取，避免编辑器解析期错误）
func _get_input_abstraction() -> Node:
    if has_node("/root/InputAbstraction"):
        return get_node("/root/InputAbstraction")
    return null


## 获取当前 FocusMode（从 InputAbstraction 查询）
func _get_current_mode() -> int:
    var input_abs := _get_input_abstraction()
    if input_abs and input_abs.has_method("current_focus_mode"):
        return input_abs.current_focus_mode()
    return _MODE_POINTER
