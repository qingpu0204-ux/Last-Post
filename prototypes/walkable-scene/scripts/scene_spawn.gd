## SceneSpawn — 场景根脚本，根据 SceneManager.previous_location_id 决定玩家 spawn 位置
##
## 用法：挂在场景根 Node2D 上，配置 spawn_from_left 和 spawn_from_right 两个
## Marker2D 节点。从某个方向"进来"的玩家会出现在对应位置。

extends Node2D


## 从左侧（西边）进来时的 spawn 点（Marker2D 路径）
@export var spawn_from_left: NodePath
## 从右侧（东边）进来时的 spawn 点（Marker2D 路径）
@export var spawn_from_right: NodePath
## 默认 spawn（首次进入或无方向信息时）
@export var spawn_default: NodePath
## Player 节点路径
@export var player_path: NodePath = ^"Player"
## 把"哪些 LocationID 视为来自左侧"列出来；其他视为来自右侧
@export var locations_from_left: Array[int] = []
## 把"哪些 LocationID 视为来自右侧"列出来
@export var locations_from_right: Array[int] = []


func _ready() -> void:
	var player: Node2D = get_node_or_null(player_path)
	if not player:
		push_warning("[SceneSpawn] player_path not found: %s" % player_path)
		return

	var prev: int = SceneManager.previous_location_id
	var spawn_node: Node2D = null

	if prev == -1:
		# 首次进入 — 用 default
		spawn_node = _get_marker(spawn_default)
	elif locations_from_left.has(prev):
		spawn_node = _get_marker(spawn_from_left)
	elif locations_from_right.has(prev):
		spawn_node = _get_marker(spawn_from_right)

	if spawn_node:
		player.global_position = spawn_node.global_position
		print("[SceneSpawn] player spawned at ", player.global_position, " (from prev=", prev, ")")
	else:
		print("[SceneSpawn] no spawn marker matched, keeping authored position. prev=", prev)


func _get_marker(path: NodePath) -> Node2D:
	if path.is_empty():
		return null
	return get_node_or_null(path) as Node2D
