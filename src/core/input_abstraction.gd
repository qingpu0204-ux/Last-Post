## InputAbstraction — Dual-Focus 输入抽象层（ADR-0013 D-1）
##
## Node autoload：extends Node（不可 extends Object，因 _input() 虚方法需要场景树成员）
## FocusMode enum：POINTER（鼠标/触摸为主）/ KEYBOARD_GAMEPAD（键盘/手柄为主）
## 任意 frame 只激活一个模式；模式切换时 emit focus_mode_changed signal
## ConfigFile 持久化 last_focus_mode，跨档继承

class_name InputAbstractionAutoload extends Node


## 输入模式枚举
## POINTER = 鼠标/触摸为主（UI FOCUS_CLICK）
## KEYBOARD_GAMEPAD = 键盘/手柄为主（UI FOCUS_ALL + 焦点环）
enum FocusMode {
    POINTER,
    KEYBOARD_GAMEPAD
}


## 模式变化信号（typed，全 UI 订阅响应 focus 切换）
signal focus_mode_changed(new_mode: FocusMode)


## 当前输入模式（只读，getter 保护）
var _current_mode: FocusMode = FocusMode.POINTER


## 最近一次模式变化的 unix timestamp（防抖动用）
var _last_mode_change_time: int = 0


## 启动时加载持久化配置（ADR-0002 D-1：InputAbstraction index=5，_ready() 在 GameFlow 之前）
func _ready() -> void:
    _load_initial_mode()
    print("[InputAbstraction] initialized: mode=", _mode_name(_current_mode))


## 引擎每帧调用（Node 场景树成员专属虚方法）
func _input(event: InputEvent) -> void:
    if event.is_echo():
        return

    var new_mode := _detect_mode_from_event(event)
    if new_mode == _current_mode:
        return

    _current_mode = new_mode
    _last_mode_change_time = Time.get_ticks_msec()
    _persist_mode()
    focus_mode_changed.emit(_current_mode)
    print("[InputAbstraction] mode changed → ", _mode_name(_current_mode))


## 公开 getter（只读，不允许外部直接写 _current_mode）
func current_focus_mode() -> FocusMode:
    return _current_mode


## 判断当前是否为键鼠/手柄模式（便捷查询）
func is_keyboard_gamepad() -> bool:
    return _current_mode == FocusMode.KEYBOARD_GAMEPAD


## 判断当前是否为鼠标/触摸模式（便捷查询）
func is_pointer() -> bool:
    return _current_mode == FocusMode.POINTER


## 内部：根据输入事件检测目标模式
func _detect_mode_from_event(event: InputEvent) -> FocusMode:
    if event is InputEventMouseMotion or event is InputEventMouseButton:
        return FocusMode.POINTER
    elif event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion:
        return FocusMode.KEYBOARD_GAMEPAD
    return _current_mode


## 内部：加载持久化的 last_focus_mode（首次运行默认 POINTER）
func _load_initial_mode() -> void:
    var config := ConfigFile.new()
    var err := config.load("user://settings.cfg")
    if err != OK:
        return

    var saved_mode: int = config.get_value("input", "last_focus_mode", 0)
    if saved_mode == 0:
        _current_mode = FocusMode.POINTER
    elif saved_mode == 1:
        _current_mode = FocusMode.KEYBOARD_GAMEPAD
    else:
        _current_mode = FocusMode.POINTER


## 内部：持久化当前模式到 settings.cfg（deferred 避免每帧 I/O）
func _persist_mode() -> void:
    call_deferred("_write_settings")


## 内部：实际写入配置（deferred 调用）
func _write_settings() -> void:
    var config := ConfigFile.new()
    config.load("user://settings.cfg")
    config.set_value("input", "last_focus_mode", int(_current_mode))
    config.save("user://settings.cfg")


## 内部：模式名转字符串（调试/测试用）
func _mode_name(mode: FocusMode) -> String:
    match mode:
        FocusMode.POINTER:
            return "POINTER"
        FocusMode.KEYBOARD_GAMEPAD:
            return "KEYBOARD_GAMEPAD"
        _:
            return "UNKNOWN"
