## PlayerController — 2D 行走角色（生产版，对接 InputAbstraction）
##
## 依赖 InputAbstraction autoload（ADR-0013 D-1）获取输入抽象
## 支持键鼠 + 手柄左摇杆水平输入
## 实现：horizontal_input → velocity.x → move_and_slide + clamp

extends CharacterBody2D


## 水平移动速度（像素/秒）
@export var move_speed: float = 120.0

## 场景左边界（世界坐标 X）
@export var boundary_left: float = 16.0

## 场景右边界（世界坐标 X）
@export var boundary_right: float = 944.0

## 当前水平输入值（-1.0 ~ 1.0，只读）
var horizontal_input: float = 0.0


func _ready() -> void:
    collision_layer = 0
    set_collision_layer_value(1, true)
    set_collision_layer_value(2, true)
    collision_mask = 0
    set_collision_mask_value(1, true)


func _physics_process(delta: float) -> void:
    _read_input()
    _apply_movement(delta)
    _clamp_position()


## 从 Input map 读取当前帧输入
func _read_input() -> void:
    horizontal_input = Input.get_axis(&"move_left", &"move_right")


## 应用移动速度和重力
func _apply_movement(_delta: float) -> void:
    velocity.x = horizontal_input * move_speed
    velocity.y = 0.0
    move_and_slide()


## 将角色位置限制在场景边界内
func _clamp_position() -> void:
    global_position.x = clampf(global_position.x, boundary_left, boundary_right)


## 返回角色面向方向（-1 左 / 0 中 / 1 右），可用于动画切换
func get_facing() -> int:
    return int(signf(velocity.x)) if velocity.x != 0.0 else 0
