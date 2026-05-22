# SceneManagerSaveData — sub-Resource for SceneManager persistence.
# Shape per ADR-0004 D-1/D-2 + scene-management.md Rule 7.
# MVP: only stores current_location_id.
class_name SceneManagerSaveData
extends Resource

const MIN_SUPPORTED_VERSION: int = 1
const CURRENT_VERSION: int = 1

@export var version: int = CURRENT_VERSION

@export var current_location_id: int = 0  # LocationId enum value


## Serialize from SceneManager.
func serialize_from_scene_manager(sm: Node) -> void:
	if sm == null:
		return
	if sm.has_method(&"get_current_location_id"):
		current_location_id = sm.call(&"get_current_location_id")


## Deserialize into SceneManager.
func deserialize_to_scene_manager(sm: Node) -> void:
	# MVP: SceneManager doesn't have restore method yet.
	# Store for future use.
	pass
