# SaveData — typed Resource root for the save/load system (VS2-09).
# Aggregates all stateful sub-systems into a single .res file.
# Shape locked by ADR-0004 D-1.
class_name SaveData
extends Resource

const MIN_SUPPORTED_VERSION: int = 1
const CURRENT_VERSION: int = 1

# Avoid typed @export referencing class_name (Godot 4.6 + GdUnit4 test ctx
# has unreliable global_script_class_cache). Use plain Resource for slots
# + preload + manual instantiation in fields' default; runtime/serialization
# uses the actual sub-Resource scripts.
const _LetterDataSaveDataScript: GDScript = preload("res://src/data/letter_data_save_data.gd")
const _TimeCalendarSaveDataScript: GDScript = preload("res://src/data/time_calendar_save_data.gd")
const _SceneManagerSaveDataScript: GDScript = preload("res://src/data/scene_manager_save_data.gd")

## Static slots — each stateful system owns one typed sub-Resource.
const STATIC_SLOTS: Array[StringName] = [
	&"letter_data",
	&"time_calendar",
	&"scene_manager",
]

@export var version: int = CURRENT_VERSION
@export var schema_fingerprint: String = ""
@export var saved_at_iso: String = ""
## 3 sub-Resource slots — Resource type to avoid class_name lookup races.
@export var letter_data: Resource = null
@export var time_calendar: Resource = null
@export var scene_manager: Resource = null


func _init() -> void:
	if letter_data == null:
		letter_data = _LetterDataSaveDataScript.new()
	if time_calendar == null:
		time_calendar = _TimeCalendarSaveDataScript.new()
	if scene_manager == null:
		scene_manager = _SceneManagerSaveDataScript.new()


## Compute schema fingerprint from all @export field names.
## Algorithm per ADR-0004 D-5.
static func compute_fingerprint(root: Resource) -> String:
	var keys: Array[String] = []
	# Collect root-level keys (excluding fingerprint itself)
	for prop in root.get_property_list():
		if prop.usage & PROPERTY_USAGE_STORAGE and prop.name != "schema_fingerprint":
			keys.append("root::" + String(prop.name))
	# Collect sub-Resource keys for each slot
	for slot: StringName in STATIC_SLOTS:
		var sub: Resource = root.get(slot) as Resource
		if sub != null:
			for prop in sub.get_property_list():
				if prop.usage & PROPERTY_USAGE_STORAGE:
					keys.append(String(slot) + "::" + String(prop.name))
	keys.sort()
	return "|".join(keys).sha256_text().substr(0, 16)


## Check if fingerprint matches the expected value.
func is_fingerprint_valid() -> bool:
	return schema_fingerprint == compute_fingerprint(self)
