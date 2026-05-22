## PlayerController — 最小 2D 行走角色（VS2-05 placeholder）

extends CharacterBody2D


@export var move_speed: float = 120.0
@export var boundary_left: float = 16.0
@export var boundary_right: float = 944.0

var _glow_rect: ColorRect = null


func _ready() -> void:
	if has_node("WarmGlow"):
		_glow_rect = $WarmGlow
	# Player 同时占 layer 1（碰撞 walls/ground）+ layer 2（被 ExitZone 检测）
	collision_layer = 0
	set_collision_layer_value(1, true)
	set_collision_layer_value(2, true)
	# Player 与 walls/ground 碰撞用 mask 1
	collision_mask = 0
	set_collision_mask_value(1, true)
	print("[Player] _ready @ ", global_position, " layer=", collision_layer, " mask=", collision_mask)


func _physics_process(delta: float) -> void:
	var direction: float = Input.get_axis(&"move_left", &"move_right")
	if direction != 0.0:
		velocity.x = direction * move_speed
	else:
		velocity.x = 0.0

	if not is_on_floor():
		velocity.y += 980.0 * delta
	else:
		velocity.y = 0.0

	move_and_slide()
	_clamp_position()


func _clamp_position() -> void:
	global_position.x = clampf(global_position.x, boundary_left, boundary_right)


func get_facing() -> int:
	return int(signf(velocity.x)) if velocity.x != 0.0 else 0
