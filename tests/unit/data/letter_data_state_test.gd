# LetterData 9-state machine tests - VS2-01.
# Covers GDD letter-data-system.md States and Transitions:
# 9 states + 18 legal transitions + illegal transitions + terminal state + idempotency.
extends GdUnitTestSuite

const LetterDataScript: GDScript = preload("res://src/data/letter_data.gd")

var _emissions: Array = []


func _on_status_changed(old_status: int, new_status: int) -> void:
	_emissions.append([old_status, new_status])


func before_test() -> void:
	_emissions.clear()


func _make_letter() -> LetterData:
	var letter: LetterData = LetterDataScript.new()
	letter.id = &"test_letter_01"
	letter.content = "test letter"
	letter.status_changed.connect(_on_status_changed)
	return letter


# --- AC #1: 9-state enum completeness ---

func test_enum_has_9_states() -> void:
	assert_int(LetterData.Status.keys().size()).is_equal(9)


func test_initial_status_is_locked() -> void:
	var letter: LetterData = _make_letter()
	assert_int(letter.status).is_equal(LetterData.Status.LOCKED)


# --- AC #2: All 18 legal transitions ---

func test_transition_locked_to_available_at_office() -> void:
	var letter: LetterData = _make_letter()
	_emissions.clear()
	assert_bool(letter.transition_to(LetterData.Status.AVAILABLE_AT_OFFICE)).is_true()
	assert_int(letter.status).is_equal(LetterData.Status.AVAILABLE_AT_OFFICE)
	assert_array(_emissions).has_size(1)
	assert_array(_emissions[0]).is_equal([LetterData.Status.LOCKED, LetterData.Status.AVAILABLE_AT_OFFICE])


func test_transition_available_to_in_postman_bag() -> void:
	var letter: LetterData = _make_letter()
	letter.transition_to(LetterData.Status.AVAILABLE_AT_OFFICE)
	_emissions.clear()
	assert_bool(letter.transition_to(LetterData.Status.IN_POSTMAN_BAG)).is_true()
	assert_int(letter.status).is_equal(LetterData.Status.IN_POSTMAN_BAG)
	assert_array(_emissions).has_size(1)


func test_transition_available_to_expired() -> void:
	var letter: LetterData = _make_letter()
	letter.transition_to(LetterData.Status.AVAILABLE_AT_OFFICE)
	_emissions.clear()
	assert_bool(letter.transition_to(LetterData.Status.EXPIRED)).is_true()
	assert_int(letter.status).is_equal(LetterData.Status.EXPIRED)
	assert_array(_emissions).has_size(1)


func test_transition_in_bag_to_delivered_unread() -> void:
	var letter: LetterData = _make_letter()
	letter.transition_to(LetterData.Status.AVAILABLE_AT_OFFICE)
	letter.transition_to(LetterData.Status.IN_POSTMAN_BAG)
	_emissions.clear()
	assert_bool(letter.transition_to(LetterData.Status.DELIVERED_UNREAD)).is_true()
	assert_int(letter.status).is_equal(LetterData.Status.DELIVERED_UNREAD)
	assert_array(_emissions).has_size(1)


func test_transition_in_bag_to_returned_to_office() -> void:
	var letter: LetterData = _make_letter()
	letter.transition_to(LetterData.Status.AVAILABLE_AT_OFFICE)
	letter.transition_to(LetterData.Status.IN_POSTMAN_BAG)
	_emissions.clear()
	assert_bool(letter.transition_to(LetterData.Status.RETURNED_TO_OFFICE)).is_true()
	assert_int(letter.status).is_equal(LetterData.Status.RETURNED_TO_OFFICE)
	assert_array(_emissions).has_size(1)


func test_transition_in_bag_to_expired() -> void:
	var letter: LetterData = _make_letter()
	letter.transition_to(LetterData.Status.AVAILABLE_AT_OFFICE)
	letter.transition_to(LetterData.Status.IN_POSTMAN_BAG)
	_emissions.clear()
	assert_bool(letter.transition_to(LetterData.Status.EXPIRED)).is_true()
	assert_int(letter.status).is_equal(LetterData.Status.EXPIRED)
	assert_array(_emissions).has_size(1)


func test_transition_in_bag_to_unreachable() -> void:
	var letter: LetterData = _make_letter()
	letter.transition_to(LetterData.Status.AVAILABLE_AT_OFFICE)
	letter.transition_to(LetterData.Status.IN_POSTMAN_BAG)
	_emissions.clear()
	assert_bool(letter.transition_to(LetterData.Status.UNREACHABLE)).is_true()
	assert_int(letter.status).is_equal(LetterData.Status.UNREACHABLE)
	assert_array(_emissions).has_size(1)


func test_transition_delivered_unread_to_delivered() -> void:
	var letter: LetterData = _make_letter()
	letter.transition_to(LetterData.Status.AVAILABLE_AT_OFFICE)
	letter.transition_to(LetterData.Status.IN_POSTMAN_BAG)
	letter.transition_to(LetterData.Status.DELIVERED_UNREAD)
	_emissions.clear()
	assert_bool(letter.transition_to(LetterData.Status.DELIVERED)).is_true()
	assert_int(letter.status).is_equal(LetterData.Status.DELIVERED)
	assert_array(_emissions).has_size(1)


func test_transition_delivered_unread_to_in_postman_bag() -> void:
	var letter: LetterData = _make_letter()
	letter.transition_to(LetterData.Status.AVAILABLE_AT_OFFICE)
	letter.transition_to(LetterData.Status.IN_POSTMAN_BAG)
	letter.transition_to(LetterData.Status.DELIVERED_UNREAD)
	_emissions.clear()
	assert_bool(letter.transition_to(LetterData.Status.IN_POSTMAN_BAG)).is_true()
	assert_int(letter.status).is_equal(LetterData.Status.IN_POSTMAN_BAG)
	assert_array(_emissions).has_size(1)


func test_transition_delivered_unread_to_expired() -> void:
	var letter: LetterData = _make_letter()
	letter.transition_to(LetterData.Status.AVAILABLE_AT_OFFICE)
	letter.transition_to(LetterData.Status.IN_POSTMAN_BAG)
	letter.transition_to(LetterData.Status.DELIVERED_UNREAD)
	_emissions.clear()
	assert_bool(letter.transition_to(LetterData.Status.EXPIRED)).is_true()
	assert_int(letter.status).is_equal(LetterData.Status.EXPIRED)
	assert_array(_emissions).has_size(1)


func test_transition_delivered_unread_to_returned_to_office() -> void:
	var letter: LetterData = _make_letter()
	letter.transition_to(LetterData.Status.AVAILABLE_AT_OFFICE)
	letter.transition_to(LetterData.Status.IN_POSTMAN_BAG)
	letter.transition_to(LetterData.Status.DELIVERED_UNREAD)
	_emissions.clear()
	assert_bool(letter.transition_to(LetterData.Status.RETURNED_TO_OFFICE)).is_true()
	assert_int(letter.status).is_equal(LetterData.Status.RETURNED_TO_OFFICE)
	assert_array(_emissions).has_size(1)


func test_transition_returned_to_office_to_available_at_office() -> void:
	var letter: LetterData = _make_letter()
	letter.transition_to(LetterData.Status.AVAILABLE_AT_OFFICE)
	letter.transition_to(LetterData.Status.IN_POSTMAN_BAG)
	letter.transition_to(LetterData.Status.RETURNED_TO_OFFICE)
	_emissions.clear()
	assert_bool(letter.transition_to(LetterData.Status.AVAILABLE_AT_OFFICE)).is_true()
	assert_int(letter.status).is_equal(LetterData.Status.AVAILABLE_AT_OFFICE)
	assert_array(_emissions).has_size(1)


func test_transition_returned_to_office_to_expired() -> void:
	var letter: LetterData = _make_letter()
	letter.transition_to(LetterData.Status.AVAILABLE_AT_OFFICE)
	letter.transition_to(LetterData.Status.IN_POSTMAN_BAG)
	letter.transition_to(LetterData.Status.RETURNED_TO_OFFICE)
	_emissions.clear()
	assert_bool(letter.transition_to(LetterData.Status.EXPIRED)).is_true()
	assert_int(letter.status).is_equal(LetterData.Status.EXPIRED)
	assert_array(_emissions).has_size(1)


func test_transition_returned_to_office_to_unreachable() -> void:
	var letter: LetterData = _make_letter()
	letter.transition_to(LetterData.Status.AVAILABLE_AT_OFFICE)
	letter.transition_to(LetterData.Status.IN_POSTMAN_BAG)
	letter.transition_to(LetterData.Status.RETURNED_TO_OFFICE)
	_emissions.clear()
	assert_bool(letter.transition_to(LetterData.Status.UNREACHABLE)).is_true()
	assert_int(letter.status).is_equal(LetterData.Status.UNREACHABLE)
	assert_array(_emissions).has_size(1)


func test_transition_delivered_to_archived() -> void:
	var letter: LetterData = _make_letter()
	letter.transition_to(LetterData.Status.AVAILABLE_AT_OFFICE)
	letter.transition_to(LetterData.Status.IN_POSTMAN_BAG)
	letter.transition_to(LetterData.Status.DELIVERED_UNREAD)
	letter.transition_to(LetterData.Status.DELIVERED)
	_emissions.clear()
	assert_bool(letter.transition_to(LetterData.Status.ARCHIVED)).is_true()
	assert_int(letter.status).is_equal(LetterData.Status.ARCHIVED)
	assert_array(_emissions).has_size(1)
	assert_array(_emissions[0]).is_equal([LetterData.Status.DELIVERED, LetterData.Status.ARCHIVED])


func test_transition_expired_to_archived() -> void:
	var letter: LetterData = _make_letter()
	letter.transition_to(LetterData.Status.AVAILABLE_AT_OFFICE)
	letter.transition_to(LetterData.Status.IN_POSTMAN_BAG)
	letter.transition_to(LetterData.Status.EXPIRED)
	_emissions.clear()
	assert_bool(letter.transition_to(LetterData.Status.ARCHIVED)).is_true()
	assert_int(letter.status).is_equal(LetterData.Status.ARCHIVED)
	assert_array(_emissions).has_size(1)


func test_transition_locked_to_unreachable() -> void:
	var letter: LetterData = _make_letter()
	_emissions.clear()
	assert_bool(letter.transition_to(LetterData.Status.UNREACHABLE)).is_true()
	assert_int(letter.status).is_equal(LetterData.Status.UNREACHABLE)
	assert_array(_emissions).has_size(1)
	assert_array(_emissions[0]).is_equal([LetterData.Status.LOCKED, LetterData.Status.UNREACHABLE])


func test_transition_unreachable_to_archived() -> void:
	var letter: LetterData = _make_letter()
	letter.transition_to(LetterData.Status.UNREACHABLE)
	_emissions.clear()
	assert_bool(letter.transition_to(LetterData.Status.ARCHIVED)).is_true()
	assert_int(letter.status).is_equal(LetterData.Status.ARCHIVED)
	assert_array(_emissions).has_size(1)


# --- Full legal path ---

func test_full_happy_path() -> void:
	var letter: LetterData = _make_letter()
	assert_bool(letter.transition_to(LetterData.Status.AVAILABLE_AT_OFFICE)).is_true()
	assert_bool(letter.transition_to(LetterData.Status.IN_POSTMAN_BAG)).is_true()
	assert_bool(letter.transition_to(LetterData.Status.DELIVERED_UNREAD)).is_true()
	assert_bool(letter.transition_to(LetterData.Status.DELIVERED)).is_true()
	assert_bool(letter.transition_to(LetterData.Status.ARCHIVED)).is_true()
	assert_int(letter.status).is_equal(LetterData.Status.ARCHIVED)
	assert_array(_emissions).has_size(5)


func test_full_return_round_trip() -> void:
	var letter: LetterData = _make_letter()
	letter.transition_to(LetterData.Status.AVAILABLE_AT_OFFICE)
	letter.transition_to(LetterData.Status.IN_POSTMAN_BAG)
	letter.transition_to(LetterData.Status.RETURNED_TO_OFFICE)
	assert_bool(letter.transition_to(LetterData.Status.AVAILABLE_AT_OFFICE)).is_true()
	assert_bool(letter.transition_to(LetterData.Status.IN_POSTMAN_BAG)).is_true()
	assert_bool(letter.transition_to(LetterData.Status.DELIVERED_UNREAD)).is_true()
	assert_bool(letter.transition_to(LetterData.Status.IN_POSTMAN_BAG)).is_true()
	assert_bool(letter.transition_to(LetterData.Status.RETURNED_TO_OFFICE)).is_true()
	letter.transition_to(LetterData.Status.AVAILABLE_AT_OFFICE)
	assert_bool(letter.transition_to(LetterData.Status.IN_POSTMAN_BAG)).is_true()
	assert_bool(letter.transition_to(LetterData.Status.DELIVERED_UNREAD)).is_true()
	assert_bool(letter.transition_to(LetterData.Status.DELIVERED)).is_true()
	assert_bool(letter.transition_to(LetterData.Status.ARCHIVED)).is_true()
	assert_int(letter.status).is_equal(LetterData.Status.ARCHIVED)


# --- AC #3: Illegal transitions rejected ---

func test_illegal_reverse_delivered_to_in_bag() -> void:
	var letter: LetterData = _make_letter()
	letter.transition_to(LetterData.Status.AVAILABLE_AT_OFFICE)
	letter.transition_to(LetterData.Status.IN_POSTMAN_BAG)
	letter.transition_to(LetterData.Status.DELIVERED_UNREAD)
	letter.transition_to(LetterData.Status.DELIVERED)
	_emissions.clear()
	assert_bool(letter.transition_to(LetterData.Status.IN_POSTMAN_BAG)).is_false()
	assert_int(letter.status).is_equal(LetterData.Status.DELIVERED)
	assert_array(_emissions).is_empty()


func test_illegal_skip_locked_to_delivered() -> void:
	var letter: LetterData = _make_letter()
	_emissions.clear()
	assert_bool(letter.transition_to(LetterData.Status.DELIVERED)).is_false()
	assert_int(letter.status).is_equal(LetterData.Status.LOCKED)
	assert_array(_emissions).is_empty()


func test_illegal_skip_locked_to_archived() -> void:
	var letter: LetterData = _make_letter()
	_emissions.clear()
	assert_bool(letter.transition_to(LetterData.Status.ARCHIVED)).is_false()
	assert_int(letter.status).is_equal(LetterData.Status.LOCKED)
	assert_array(_emissions).is_empty()


func test_illegal_reverse_archived_to_locked() -> void:
	var letter: LetterData = _make_letter()
	letter.transition_to(LetterData.Status.AVAILABLE_AT_OFFICE)
	letter.transition_to(LetterData.Status.IN_POSTMAN_BAG)
	letter.transition_to(LetterData.Status.DELIVERED_UNREAD)
	letter.transition_to(LetterData.Status.DELIVERED)
	letter.transition_to(LetterData.Status.ARCHIVED)
	_emissions.clear()
	assert_bool(letter.transition_to(LetterData.Status.LOCKED)).is_false()
	assert_int(letter.status).is_equal(LetterData.Status.ARCHIVED)
	assert_array(_emissions).is_empty()


func test_illegal_reverse_archived_to_delivered() -> void:
	var letter: LetterData = _make_letter()
	letter.transition_to(LetterData.Status.AVAILABLE_AT_OFFICE)
	letter.transition_to(LetterData.Status.IN_POSTMAN_BAG)
	letter.transition_to(LetterData.Status.DELIVERED_UNREAD)
	letter.transition_to(LetterData.Status.DELIVERED)
	letter.transition_to(LetterData.Status.ARCHIVED)
	_emissions.clear()
	assert_bool(letter.transition_to(LetterData.Status.DELIVERED)).is_false()
	assert_array(_emissions).is_empty()


func test_illegal_reverse_expired_to_in_bag() -> void:
	var letter: LetterData = _make_letter()
	letter.transition_to(LetterData.Status.AVAILABLE_AT_OFFICE)
	letter.transition_to(LetterData.Status.IN_POSTMAN_BAG)
	letter.transition_to(LetterData.Status.EXPIRED)
	_emissions.clear()
	assert_bool(letter.transition_to(LetterData.Status.IN_POSTMAN_BAG)).is_false()
	assert_int(letter.status).is_equal(LetterData.Status.EXPIRED)
	assert_array(_emissions).is_empty()


# --- AC #4: Signal emit correctness ---

func test_signal_emit_once_per_transition() -> void:
	var letter: LetterData = _make_letter()
	letter.transition_to(LetterData.Status.AVAILABLE_AT_OFFICE)
	assert_array(_emissions).has_size(1)
	assert_array(_emissions[0]).is_equal([LetterData.Status.LOCKED, LetterData.Status.AVAILABLE_AT_OFFICE])


func test_same_status_no_signal() -> void:
	var letter: LetterData = _make_letter()
	_emissions.clear()
	assert_bool(letter.transition_to(LetterData.Status.LOCKED)).is_false()
	assert_array(_emissions).is_empty()
	letter.transition_to(LetterData.Status.AVAILABLE_AT_OFFICE)
	_emissions.clear()
	assert_bool(letter.transition_to(LetterData.Status.AVAILABLE_AT_OFFICE)).is_false()
	assert_int(letter.status).is_equal(LetterData.Status.AVAILABLE_AT_OFFICE)
	assert_array(_emissions).is_empty()


# --- AC #5: ARCHIVED is terminal ---

func test_archived_is_terminal_all_rejected() -> void:
	var letter: LetterData = _make_letter()
	letter.transition_to(LetterData.Status.AVAILABLE_AT_OFFICE)
	letter.transition_to(LetterData.Status.IN_POSTMAN_BAG)
	letter.transition_to(LetterData.Status.DELIVERED_UNREAD)
	letter.transition_to(LetterData.Status.DELIVERED)
	letter.transition_to(LetterData.Status.ARCHIVED)
	_emissions.clear()
	assert_bool(letter.transition_to(LetterData.Status.LOCKED)).is_false()
	assert_bool(letter.transition_to(LetterData.Status.AVAILABLE_AT_OFFICE)).is_false()
	assert_bool(letter.transition_to(LetterData.Status.IN_POSTMAN_BAG)).is_false()
	assert_bool(letter.transition_to(LetterData.Status.DELIVERED_UNREAD)).is_false()
	assert_bool(letter.transition_to(LetterData.Status.DELIVERED)).is_false()
	assert_bool(letter.transition_to(LetterData.Status.RETURNED_TO_OFFICE)).is_false()
	assert_bool(letter.transition_to(LetterData.Status.EXPIRED)).is_false()
	assert_bool(letter.transition_to(LetterData.Status.UNREACHABLE)).is_false()
	assert_int(letter.status).is_equal(LetterData.Status.ARCHIVED)
	assert_array(_emissions).is_empty()


# --- Edge: UNREACHABLE only exits to ARCHIVED ---

func test_unreachable_only_exit_is_archived() -> void:
	var letter: LetterData = _make_letter()
	letter.transition_to(LetterData.Status.UNREACHABLE)
	_emissions.clear()
	assert_bool(letter.transition_to(LetterData.Status.LOCKED)).is_false()
	assert_bool(letter.transition_to(LetterData.Status.DELIVERED)).is_false()
	assert_bool(letter.transition_to(LetterData.Status.IN_POSTMAN_BAG)).is_false()
	assert_int(letter.status).is_equal(LetterData.Status.UNREACHABLE)
	assert_array(_emissions).is_empty()
