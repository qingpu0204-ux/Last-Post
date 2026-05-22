extends GdUnitTestSuite

## Unit tests for SaveData root + compute_fingerprint (AC-1, AC-2, AC-9).

const SaveDataScript: GDScript = preload("res://src/data/save_data.gd")
const LetterDataSaveDataScript: GDScript = preload("res://src/data/letter_data_save_data.gd")
const TimeCalendarSaveDataScript: GDScript = preload("res://src/data/time_calendar_save_data.gd")
const SceneManagerSaveDataScript: GDScript = preload("res://src/data/scene_manager_save_data.gd")


func test_save_data_has_current_version() -> void:
	var root: Resource = SaveDataScript.new()
	assert_that(root.version).is_equal(SaveDataScript.CURRENT_VERSION)


func test_save_data_min_supported_constant() -> void:
	assert_that(SaveDataScript.MIN_SUPPORTED_VERSION).is_equal(1)
	assert_that(SaveDataScript.CURRENT_VERSION).is_equal(1)


func test_save_data_three_slots_exist_as_fields() -> void:
	var root: Resource = SaveDataScript.new()
	# Verify the @export fields exist (set them and verify they hold the values)
	root.letter_data = LetterDataSaveDataScript.new()
	root.time_calendar = TimeCalendarSaveDataScript.new()
	root.scene_manager = SceneManagerSaveDataScript.new()
	assert_object(root.letter_data).is_not_null()
	assert_object(root.time_calendar).is_not_null()
	assert_object(root.scene_manager).is_not_null()


func test_sub_resource_version_constants() -> void:
	assert_that(LetterDataSaveDataScript.CURRENT_VERSION).is_equal(1)
	assert_that(LetterDataSaveDataScript.MIN_SUPPORTED_VERSION).is_equal(1)
	assert_that(TimeCalendarSaveDataScript.CURRENT_VERSION).is_equal(1)
	assert_that(TimeCalendarSaveDataScript.MIN_SUPPORTED_VERSION).is_equal(1)
	assert_that(SceneManagerSaveDataScript.CURRENT_VERSION).is_equal(1)
	assert_that(SceneManagerSaveDataScript.MIN_SUPPORTED_VERSION).is_equal(1)


func test_sub_resource_version_field_matches_constant() -> void:
	var lds: Resource = LetterDataSaveDataScript.new()
	assert_that(lds.version).is_equal(LetterDataSaveDataScript.CURRENT_VERSION)
	var tcs: Resource = TimeCalendarSaveDataScript.new()
	assert_that(tcs.version).is_equal(TimeCalendarSaveDataScript.CURRENT_VERSION)
	var sms: Resource = SceneManagerSaveDataScript.new()
	assert_that(sms.version).is_equal(SceneManagerSaveDataScript.CURRENT_VERSION)


func test_static_slots_has_three_entries() -> void:
	assert_that(SaveDataScript.STATIC_SLOTS.size()).is_equal(3)


func test_static_slots_naming() -> void:
	assert_that(SaveDataScript.STATIC_SLOTS.has(&"letter_data")).is_true()
	assert_that(SaveDataScript.STATIC_SLOTS.has(&"time_calendar")).is_true()
	assert_that(SaveDataScript.STATIC_SLOTS.has(&"scene_manager")).is_true()


func test_fingerprint_deterministic() -> void:
	var root1: Resource = SaveDataScript.new()
	var root2: Resource = SaveDataScript.new()
	var fp1: String = SaveDataScript.compute_fingerprint(root1)
	var fp2: String = SaveDataScript.compute_fingerprint(root2)
	assert_that(fp1).is_equal(fp2)


func test_fingerprint_not_empty() -> void:
	var root: Resource = SaveDataScript.new()
	var fp: String = SaveDataScript.compute_fingerprint(root)
	assert_that(fp.length()).is_greater(0)


func test_fingerprint_is_16_chars() -> void:
	var root: Resource = SaveDataScript.new()
	var fp: String = SaveDataScript.compute_fingerprint(root)
	assert_that(fp.length()).is_equal(16)


func test_fingerprint_valid_after_set() -> void:
	var root: Resource = SaveDataScript.new()
	root.schema_fingerprint = SaveDataScript.compute_fingerprint(root)
	assert_that(root.is_fingerprint_valid()).is_true()


func test_fingerprint_invalid_when_tampered() -> void:
	var root: Resource = SaveDataScript.new()
	root.schema_fingerprint = "wrongfingerprint"
	assert_that(root.is_fingerprint_valid()).is_false()


func test_saved_at_iso_default_empty() -> void:
	var root: Resource = SaveDataScript.new()
	assert_that(root.saved_at_iso).is_equal("")
