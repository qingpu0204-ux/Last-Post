extends GdUnitTestSuite

## Unit tests for sub-Resource serialize/deserialize (AC-3).

const LetterDataScript: GDScript = preload("res://src/data/letter_data.gd")
const LetterDataSystemScript: GDScript = preload("res://src/data/letter_data_system.gd")
const LetterDataSaveDataScript: GDScript = preload("res://src/data/letter_data_save_data.gd")
const TimeCalendarSaveDataScript: GDScript = preload("res://src/data/time_calendar_save_data.gd")
const SceneManagerSaveDataScript: GDScript = preload("res://src/data/scene_manager_save_data.gd")
const DayManagerScript: GDScript = preload("res://src/core/day_manager.gd")


func test_letter_data_save_serialize_empty_system() -> void:
	var sub: Resource = LetterDataSaveDataScript.new()
	sub.serialize_from_system(null)
	assert_that(sub.letters.size()).is_equal(0)


func test_letter_data_save_serialize_with_letters() -> void:
	var system: Node = LetterDataSystemScript.new()
	add_child(system)
	var l1: Resource = LetterDataScript.new()
	l1.id = &"letter_001"
	l1.status = 2  # IN_POSTMAN_BAG
	l1.available_day = 1
	l1.expires_day = 5
	system.add_letter(l1)

	var sub: Resource = LetterDataSaveDataScript.new()
	sub.serialize_from_system(system)
	assert_that(sub.letters.size()).is_equal(1)
	assert_that(sub.letters[0]["id"]).is_equal(&"letter_001")
	assert_that(sub.letters[0]["state"]).is_equal(2)
	assert_that(sub.letters[0]["available_day"]).is_equal(1)
	assert_that(sub.letters[0]["expires_day"]).is_equal(5)

	system.queue_free()


func test_letter_data_save_round_trip() -> void:
	var system1: Node = LetterDataSystemScript.new()
	add_child(system1)
	var l1: Resource = LetterDataScript.new()
	l1.id = &"letter_A"
	l1.status = 4  # DELIVERED
	l1.available_day = 2
	l1.expires_day = -1
	system1.add_letter(l1)

	var sub: Resource = LetterDataSaveDataScript.new()
	sub.serialize_from_system(system1)

	var system2: Node = LetterDataSystemScript.new()
	add_child(system2)
	sub.deserialize_to_system(system2)

	assert_that(system2.letter_count()).is_equal(1)
	var restored = system2.get_letter(&"letter_A")
	assert_object(restored).is_not_null()
	assert_that(restored.status).is_equal(4)
	assert_that(restored.available_day).is_equal(2)
	assert_that(restored.expires_day).is_equal(-1)

	system1.queue_free()
	system2.queue_free()


func test_time_calendar_save_serialize_from_null() -> void:
	var sub: Resource = TimeCalendarSaveDataScript.new()
	sub.serialize_from_day_manager(null)
	assert_that(sub.current_day).is_equal(1)
	assert_that(sub.in_game_seconds).is_equal(0)


func test_time_calendar_save_serialize_from_day_manager() -> void:
	var dm: Node = DayManagerScript.new()
	add_child(dm)
	dm._on_player_depart()  # day becomes 2

	var sub: Resource = TimeCalendarSaveDataScript.new()
	sub.serialize_from_day_manager(dm)
	assert_that(sub.current_day).is_equal(2)

	dm.queue_free()


func test_scene_manager_save_default_zero() -> void:
	var sub: Resource = SceneManagerSaveDataScript.new()
	assert_that(sub.current_location_id).is_equal(0)


func test_scene_manager_save_serialize_from_null() -> void:
	var sub: Resource = SceneManagerSaveDataScript.new()
	sub.serialize_from_scene_manager(null)
	assert_that(sub.current_location_id).is_equal(0)
