extends GdUnitTestSuite

## Unit tests for SaveSystem autoload (AC-4 ~ AC-8).

const SaveSystemScript: GDScript = preload("res://src/core/save_system.gd")
const SaveDataScript: GDScript = preload("res://src/data/save_data.gd")
const DayManagerScript: GDScript = preload("res://src/core/day_manager.gd")
const LetterDataSystemScript: GDScript = preload("res://src/data/letter_data_system.gd")
const LetterDataScript: GDScript = preload("res://src/data/letter_data.gd")

const SAVE_PATH: String = "user://save/main.res"

var _save_system: Node
var _day_manager: Node
var _letter_data_system: Node


func before_test() -> void:
	_day_manager = DayManagerScript.new()
	add_child(_day_manager)
	_letter_data_system = LetterDataSystemScript.new()
	add_child(_letter_data_system)
	_save_system = SaveSystemScript.new()
	add_child(_save_system)
	_save_system.set_system_refs(_day_manager, _letter_data_system, null)


func after_test() -> void:
	_save_system.queue_free()
	_letter_data_system.queue_free()
	_day_manager.queue_free()
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(SAVE_PATH)


func test_save_now_returns_true() -> void:
	var result: bool = _save_system.save_now()
	assert_that(result).is_true()


func test_save_now_creates_file() -> void:
	_save_system.save_now()
	assert_that(FileAccess.file_exists(SAVE_PATH)).is_true()


func test_load_latest_after_save() -> void:
	_save_system.save_now()
	var loaded: bool = _save_system.load_latest()
	assert_that(loaded).is_true()


func test_load_latest_returns_false_when_no_save() -> void:
	# Ensure no save exists
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(SAVE_PATH)
	var loaded: bool = _save_system.load_latest()
	assert_that(loaded).is_false()


func test_save_round_trip_day_manager_state() -> void:
	_day_manager._on_player_depart()  # day 2
	_day_manager._on_player_depart()  # day 3

	_save_system.save_now()

	# Reset day manager
	_day_manager.restore_state(1, 0, 0)
	assert_that(_day_manager.current_day).is_equal(1)

	_save_system.load_latest()
	assert_that(_day_manager.current_day).is_equal(3)


func test_save_round_trip_letter_data() -> void:
	var letter: Resource = LetterDataScript.new()
	letter.id = &"test_letter"
	letter.status = 2  # IN_POSTMAN_BAG
	letter.available_day = 2
	_letter_data_system.add_letter(letter)

	_save_system.save_now()

	_letter_data_system.clear_letters()
	assert_that(_letter_data_system.letter_count()).is_equal(0)

	_save_system.load_latest()
	assert_that(_letter_data_system.letter_count()).is_equal(1)
	var restored = _letter_data_system.get_letter(&"test_letter")
	assert_object(restored).is_not_null()
	assert_that(restored.status).is_equal(2)
	assert_that(restored.available_day).is_equal(2)


func test_save_now_reentrant_protection() -> void:
	_save_system._async_in_flight = true
	var result: bool = _save_system.save_now()
	assert_that(result).is_false()
	_save_system._async_in_flight = false


func test_save_system_registers_day_listener() -> void:
	var has_listener: bool = false
	if _day_manager._priority_listeners.has(&"day_ended"):
		for entry in _day_manager._priority_listeners[&"day_ended"]:
			if entry[1] == Callable(_save_system, &"_on_day_ended"):
				has_listener = true
				break
	assert_that(has_listener).is_true()


func test_save_system_fingerprint_in_saved_file() -> void:
	_save_system.save_now()
	var loaded: Resource = ResourceLoader.load(SAVE_PATH, "", ResourceLoader.CACHE_MODE_REPLACE)
	assert_object(loaded).is_not_null()
	assert_that(loaded.schema_fingerprint.length()).is_equal(16)


func test_save_now_writes_current_version() -> void:
	_save_system.save_now()
	var loaded: Resource = ResourceLoader.load(SAVE_PATH, "", ResourceLoader.CACHE_MODE_REPLACE)
	assert_object(loaded).is_not_null()
	assert_that(loaded.version).is_equal(SaveDataScript.CURRENT_VERSION)


func test_save_now_writes_saved_at_iso() -> void:
	_save_system.save_now()
	var loaded: Resource = ResourceLoader.load(SAVE_PATH, "", ResourceLoader.CACHE_MODE_REPLACE)
	assert_object(loaded).is_not_null()
	assert_that(loaded.saved_at_iso.length()).is_greater(0)


func test_load_rejects_future_version() -> void:
	_save_system.save_now()
	var saved: Resource = ResourceLoader.load(SAVE_PATH, "", ResourceLoader.CACHE_MODE_REPLACE)
	saved.version = SaveDataScript.CURRENT_VERSION + 99
	ResourceSaver.save(saved, SAVE_PATH)

	var loaded: bool = _save_system.load_latest()
	assert_that(loaded).is_false()
