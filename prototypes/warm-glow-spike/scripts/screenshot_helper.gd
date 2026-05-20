# VS1-02 spike — 截图助手 + 场景切换器
#
# 按键：
#   F1  → 切到 window_glow.tscn（窗户透光）
#   F2  → 切到 streetlight.tscn（路灯）
#   F3  → 切到 interior_lamp.tscn（家内油灯）
#   S   → 截图存到 screenshots/[场景名]_[时间戳].png
#   ESC → 退出
#
# 通过 project.godot Autoload 注册为 "ScreenshotHelper"，全局可用。
extends Node


const SCREENSHOT_DIR := "res://screenshots"

const SCENES := {
	KEY_F1: "res://scenes/window_glow.tscn",
	KEY_F2: "res://scenes/streetlight.tscn",
	KEY_F3: "res://scenes/interior_lamp.tscn",
}


func _ready() -> void:
	if not DirAccess.dir_exists_absolute(SCREENSHOT_DIR):
		DirAccess.make_dir_absolute(SCREENSHOT_DIR)


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed:
		return
	var key_event: InputEventKey = event
	if key_event.keycode == KEY_S:
		_save_screenshot()
	elif key_event.keycode == KEY_ESCAPE:
		get_tree().quit()
	elif SCENES.has(key_event.keycode):
		var path: String = SCENES[key_event.keycode]
		print("[scene-switch] loading: ", path)
		get_tree().change_scene_to_file(path)


func _save_screenshot() -> void:
	var image: Image = get_viewport().get_texture().get_image()
	var scene_name: String = get_tree().current_scene.name if get_tree().current_scene else "unknown"
	var stamp: String = Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	var path: String = "%s/%s_%s.png" % [SCREENSHOT_DIR, scene_name, stamp]
	var err: int = image.save_png(path)
	if err == OK:
		print("[screenshot] saved: ", path)
	else:
		push_error("[screenshot] save failed (err=%d): %s" % [err, path])
