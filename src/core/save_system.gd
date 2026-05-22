# SaveSystem — autoload singleton for save/load (VS2-09 MVP skeleton).
# Persists all stateful sub-systems to a single user://save/main.res file.
# Registered as LOWEST=999 priority listener on DayManager.day_ended.
# ADR-0001/0004/0005 shape alignment (no atomic write / backup / quarantine in MVP).
class_name SaveSystem
extends Node

## Emitted after save completes. bool = success.
signal save_completed(success: bool)
## Emitted after load completes. bool = success.
signal load_completed(success: bool)

## Path to the single save slot.
const SAVE_PATH: String = "user://save/main.res"

# Preload sub-Resource scripts (avoid class_name lookup races in test ctx).
const _SaveDataScript: GDScript = preload("res://src/data/save_data.gd")
const _LetterDataSaveDataScript: GDScript = preload("res://src/data/letter_data_save_data.gd")
const _TimeCalendarSaveDataScript: GDScript = preload("res://src/data/time_calendar_save_data.gd")
const _SceneManagerSaveDataScript: GDScript = preload("res://src/data/scene_manager_save_data.gd")

## Reference to DayManager (set via _ready or set_day_manager).
var _day_manager: Node = null
## True while save_now() is in progress — prevents re-entrant saves.
var _async_in_flight: bool = false
## Cached result of startup has_valid_save() probe.
var _has_valid_save: bool = false

## Stateful system node paths — assigned in the editor or via set_system_refs().
@export var day_manager_path: NodePath
@export var letter_data_system_path: NodePath
@export var scene_manager_path: NodePath

var _letter_data_system: Node = null
var _scene_manager: Node = null


func _ready() -> void:
	# Create save directories (ADR-0005 D-7 Step 1)
	_ensure_directories()
	# Probe for valid save (ADR-0005 D-7 Step 4)
	_has_valid_save = _probe_save()
	# Find systems via paths or tree search
	_resolve_system_refs()
	# Register as DayManager day_ended LOWEST=999 listener
	_register_day_listener()


## Set system references manually (for testing or non-autoload setup).
func set_system_refs(dm: Node, lds: Node, sm: Node) -> void:
	_day_manager = dm
	_letter_data_system = lds
	_scene_manager = sm
	_register_day_listener()


## Check if a valid save exists without loading it.
func has_valid_save() -> bool:
	return _has_valid_save


## Synchronous save — serialize all sub-systems, write to main.res.
## MVP: direct ResourceSaver.save (no atomic write / backup).
func save_now() -> bool:
	if _async_in_flight:
		return false
	_async_in_flight = true

	var root: Resource = _SaveDataScript.new()
	root.version = _SaveDataScript.CURRENT_VERSION
	root.saved_at_iso = Time.get_datetime_string_from_system(true, false)

	# Phase A: serialize sub-systems (per ADR-0001 D-1 tiered budget concept)
	root.letter_data = _serialize_letter_data()
	root.time_calendar = _serialize_time_calendar()
	root.scene_manager = _serialize_scene_manager()

	# Phase B: compute fingerprint (per ADR-0004 D-5)
	root.schema_fingerprint = _SaveDataScript.compute_fingerprint(root)

	# Phase C: write to disk
	var err: Error = ResourceSaver.save(root, SAVE_PATH, ResourceSaver.FLAG_COMPRESS)
	_async_in_flight = false

	if err != OK:
		push_error("[SaveSystem] save_now() failed: error code %d" % err)
		save_completed.emit(false)
		return false

	save_completed.emit(true)
	return true


## Load from main.res and restore all sub-systems.
func load_latest() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false

	var loaded: Resource = ResourceLoader.load(SAVE_PATH, "", ResourceLoader.CACHE_MODE_REPLACE)
	if loaded == null or loaded.get_script() != _SaveDataScript:
		push_warning("[SaveSystem] load_latest() failed: invalid or corrupt save file")
		return false

	var root: Resource = loaded

	# Version check (per ADR-0004 D-2)
	if root.version > _SaveDataScript.CURRENT_VERSION:
		push_warning("[SaveSystem] save version %d > current %d — rejecting" % [root.version, _SaveDataScript.CURRENT_VERSION])
		return false
	if root.version < _SaveDataScript.MIN_SUPPORTED_VERSION:
		push_warning("[SaveSystem] save version %d < min %d — rejecting" % [root.version, _SaveDataScript.MIN_SUPPORTED_VERSION])
		return false

	# Fingerprint check (per ADR-0004 D-5 — soft, non-blocking)
	if not root.is_fingerprint_valid():
		push_warning("[SaveSystem] schema fingerprint mismatch — possible field add without version bump")

	# Deserialize sub-systems
	_deserialize_letter_data(root.letter_data)
	_deserialize_time_calendar(root.time_calendar)
	_deserialize_scene_manager(root.scene_manager)

	_has_valid_save = true
	load_completed.emit(true)
	return true


# ── Startup (ADR-0005 D-7) ──────────────────────────────


func _ensure_directories() -> void:
	if not DirAccess.dir_exists_absolute("user://save"):
		DirAccess.make_dir_recursive_absolute("user://save")
	if not DirAccess.dir_exists_absolute("user://save/quarantine"):
		DirAccess.make_dir_recursive_absolute("user://save/quarantine")


func _probe_save() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var probe: Resource = ResourceLoader.load(SAVE_PATH, "", ResourceLoader.CACHE_MODE_REPLACE)
	return probe != null and probe.get_script() == _SaveDataScript


# ── System Resolution ───────────────────────────────────


func _resolve_system_refs() -> void:
	if _day_manager == null and not day_manager_path.is_empty():
		_day_manager = get_node_or_null(day_manager_path)
	if _day_manager == null:
		_day_manager = get_tree().get_first_node_in_group(&"day_manager") if get_tree() else null

	if _letter_data_system == null and not letter_data_system_path.is_empty():
		_letter_data_system = get_node_or_null(letter_data_system_path)
	if _letter_data_system == null:
		_letter_data_system = get_tree().get_first_node_in_group(&"letter_data_system") if get_tree() else null

	if _scene_manager == null and not scene_manager_path.is_empty():
		_scene_manager = get_node_or_null(scene_manager_path)
	if _scene_manager == null:
		_scene_manager = get_tree().get_first_node_in_group(&"scene_manager") if get_tree() else null


func _register_day_listener() -> void:
	if _day_manager == null:
		return
	if _day_manager.has_method(&"register_priority_listener"):
		var callable := Callable(self, &"_on_day_ended")
		_day_manager.call(&"register_priority_listener", &"day_ended", callable, 999)


func _on_day_ended(day: int) -> void:
	save_now()


# ── Serialize helpers ───────────────────────────────────


func _serialize_letter_data() -> Resource:
	var sub: Resource = _LetterDataSaveDataScript.new()
	sub.serialize_from_system(_letter_data_system)
	return sub


func _serialize_time_calendar() -> Resource:
	var sub: Resource = _TimeCalendarSaveDataScript.new()
	sub.serialize_from_day_manager(_day_manager)
	return sub


func _serialize_scene_manager() -> Resource:
	var sub: Resource = _SceneManagerSaveDataScript.new()
	sub.serialize_from_scene_manager(_scene_manager)
	return sub


# ── Deserialize helpers ─────────────────────────────────


func _deserialize_letter_data(sub: Resource) -> void:
	if sub == null or _letter_data_system == null:
		return
	sub.deserialize_to_system(_letter_data_system)


func _deserialize_time_calendar(sub: Resource) -> void:
	if sub == null or _day_manager == null:
		return
	sub.deserialize_to_day_manager(_day_manager)


func _deserialize_scene_manager(_sub: Resource) -> void:
	# MVP: SceneManager doesn't have restore yet.
	pass
