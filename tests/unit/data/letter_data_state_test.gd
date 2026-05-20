# LetterData state machine tests — VS1-05.
# Covers the 4-state Sprint 1 skeleton: LOCKED → IN_POSTMAN_BAG → DELIVERED → ARCHIVED.
# Strict linear, no skip, no reverse, no transition out of ARCHIVED, no self-transition.
extends GdUnitTestSuite

const LetterDataScript: GDScript = preload("res://src/data/letter_data.gd")

var _emissions: Array = []  # records (old, new) tuples per status_changed emit


func _on_status_changed(old_status: int, new_status: int) -> void:
	_emissions.append([old_status, new_status])


func before_test() -> void:
	_emissions.clear()


func _make_letter() -> LetterData:
	var letter: LetterData = LetterDataScript.new()
	letter.id = &"test_letter_01"
	letter.content = "测试正文"
	letter.status_changed.connect(_on_status_changed)
	return letter


func test_initial_status_is_locked() -> void:
	var letter: LetterData = _make_letter()
	assert_int(letter.status).is_equal(LetterData.Status.LOCKED)


func test_full_legal_path_locked_to_archived() -> void:
	var letter: LetterData = _make_letter()
	assert_bool(letter.transition_to(LetterData.Status.IN_POSTMAN_BAG)).is_true()
	assert_bool(letter.transition_to(LetterData.Status.DELIVERED)).is_true()
	assert_bool(letter.transition_to(LetterData.Status.ARCHIVED)).is_true()
	assert_int(letter.status).is_equal(LetterData.Status.ARCHIVED)
	assert_array(_emissions).has_size(3)
	assert_array(_emissions[0]).is_equal([LetterData.Status.LOCKED, LetterData.Status.IN_POSTMAN_BAG])
	assert_array(_emissions[1]).is_equal([LetterData.Status.IN_POSTMAN_BAG, LetterData.Status.DELIVERED])
	assert_array(_emissions[2]).is_equal([LetterData.Status.DELIVERED, LetterData.Status.ARCHIVED])


func test_skip_level_locked_to_delivered_rejected() -> void:
	var letter: LetterData = _make_letter()
	assert_bool(letter.transition_to(LetterData.Status.DELIVERED)).is_false()
	assert_int(letter.status).is_equal(LetterData.Status.LOCKED)
	assert_array(_emissions).is_empty()


func test_skip_level_locked_to_archived_rejected() -> void:
	var letter: LetterData = _make_letter()
	assert_bool(letter.transition_to(LetterData.Status.ARCHIVED)).is_false()
	assert_int(letter.status).is_equal(LetterData.Status.LOCKED)
	assert_array(_emissions).is_empty()


func test_reverse_archived_to_locked_rejected() -> void:
	var letter: LetterData = _make_letter()
	letter.transition_to(LetterData.Status.IN_POSTMAN_BAG)
	letter.transition_to(LetterData.Status.DELIVERED)
	letter.transition_to(LetterData.Status.ARCHIVED)
	_emissions.clear()
	assert_bool(letter.transition_to(LetterData.Status.LOCKED)).is_false()
	assert_int(letter.status).is_equal(LetterData.Status.ARCHIVED)
	assert_array(_emissions).is_empty()


func test_reverse_delivered_to_in_bag_rejected() -> void:
	var letter: LetterData = _make_letter()
	letter.transition_to(LetterData.Status.IN_POSTMAN_BAG)
	letter.transition_to(LetterData.Status.DELIVERED)
	_emissions.clear()
	assert_bool(letter.transition_to(LetterData.Status.IN_POSTMAN_BAG)).is_false()
	assert_int(letter.status).is_equal(LetterData.Status.DELIVERED)
	assert_array(_emissions).is_empty()


func test_same_status_set_does_not_emit() -> void:
	var letter: LetterData = _make_letter()
	assert_bool(letter.transition_to(LetterData.Status.LOCKED)).is_false()
	assert_array(_emissions).is_empty()
	letter.transition_to(LetterData.Status.IN_POSTMAN_BAG)
	_emissions.clear()
	assert_bool(letter.transition_to(LetterData.Status.IN_POSTMAN_BAG)).is_false()
	assert_int(letter.status).is_equal(LetterData.Status.IN_POSTMAN_BAG)
	assert_array(_emissions).is_empty()


func test_archived_is_terminal_no_outgoing_transitions() -> void:
	var letter: LetterData = _make_letter()
	letter.transition_to(LetterData.Status.IN_POSTMAN_BAG)
	letter.transition_to(LetterData.Status.DELIVERED)
	letter.transition_to(LetterData.Status.ARCHIVED)
	_emissions.clear()
	# ARCHIVED 出向所有目标全拒绝
	assert_bool(letter.transition_to(LetterData.Status.LOCKED)).is_false()
	assert_bool(letter.transition_to(LetterData.Status.IN_POSTMAN_BAG)).is_false()
	assert_bool(letter.transition_to(LetterData.Status.DELIVERED)).is_false()
	assert_int(letter.status).is_equal(LetterData.Status.ARCHIVED)
	assert_array(_emissions).is_empty()
