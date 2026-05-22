# LetterDataSystem tests - VS2-08.
# Covers: multi-letter CRUD + status filtering + L1 unlock + L2 expiry + bag return + signals.
extends GdUnitTestSuite

const LetterDataScript: GDScript = preload("res://src/data/letter_data.gd")
const DayManagerScript: GDScript = preload("res://src/core/day_manager.gd")

var _system: Node
var _dm: Node
var _state_changes: Array = []
var _available_emissions: Array = []
var _expired_emissions: Array = []
var _returned_emissions: Array = []


func _on_letter_state_changed(letter_id: StringName, from_status: int, to_status: int) -> void:
	_state_changes.append([letter_id, from_status, to_status])

func _on_letter_available(letter_id: StringName) -> void:
	_available_emissions.append(letter_id)

func _on_letter_expired(letter_id: StringName) -> void:
	_expired_emissions.append(letter_id)

func _on_letter_returned(letter_id: StringName) -> void:
	_returned_emissions.append(letter_id)

func before_test() -> void:
	_system = load("res://src/data/letter_data_system.gd").new()
	_dm = DayManagerScript.new()
	_system.set_day_manager(_dm)
	_state_changes.clear()
	_available_emissions.clear()
	_expired_emissions.clear()
	_returned_emissions.clear()
	_system.letter_state_changed.connect(_on_letter_state_changed)
	_system.letter_available.connect(_on_letter_available)
	_system.letter_expired_signal.connect(_on_letter_expired)
	_system.letter_returned.connect(_on_letter_returned)

func after_test() -> void:
	if _system != null:
		_system.set_day_manager(null)
		if _system.is_inside_tree():
			_system.get_parent().remove_child(_system)
		_system.free()
	if _dm != null:
		if _dm.is_inside_tree():
			_dm.get_parent().remove_child(_dm)
		_dm.free()

func _make_letter(id: StringName) -> LetterData:
	var letter: LetterData = LetterDataScript.new()
	letter.id = id
	letter.content = "test"
	return letter

func _make_letter_with_expiry(id: StringName, exp_day: int) -> LetterData:
	var letter: LetterData = _make_letter(id)
	letter.expires_day = exp_day
	return letter

func _advance_to_day(target_day: int) -> void:
	while _dm._current_day < target_day:
		_dm._on_player_write_journal()
		_dm._on_player_depart()
		_dm._in_game_seconds = 0.0

func test_add_letter_returns_true() -> void:
	var letter: LetterData = _make_letter(&"l1")
	assert_bool(_system.add_letter(letter)).is_true()

func test_add_duplicate_returns_false() -> void:
	var letter: LetterData = _make_letter(&"l1")
	_system.add_letter(letter)
	_state_changes.clear()
	assert_bool(_system.add_letter(letter)).is_false()
	assert_int(_system.letter_count()).is_equal(1)

func test_add_empty_id_returns_false() -> void:
	var letter: LetterData = _make_letter(&"")
	assert_bool(_system.add_letter(letter)).is_false()

func test_get_letter_by_id() -> void:
	var letter: LetterData = _make_letter(&"l1")
	_system.add_letter(letter)
	assert_object(_system.get_letter(&"l1")).is_equal(letter)

func test_get_nonexistent_returns_null() -> void:
	assert_object(_system.get_letter(&"nope")).is_null()

func test_get_all_returns_all() -> void:
	_system.add_letter(_make_letter(&"a"))
	_system.add_letter(_make_letter(&"b"))
	_system.add_letter(_make_letter(&"c"))
	assert_int(_system.get_all_letters().size()).is_equal(3)

func test_filter_by_status_locked() -> void:
	_system.add_letter(_make_letter(&"a"))
	_system.add_letter(_make_letter(&"b"))
	var result: Array[LetterData] = _system.get_letters_by_status(LetterData.Status.LOCKED)
	assert_int(result.size()).is_equal(2)

func test_filter_by_status_empty() -> void:
	_system.add_letter(_make_letter(&"a"))
	var result: Array[LetterData] = _system.get_letters_by_status(LetterData.Status.EXPIRED)
	assert_int(result.size()).is_equal(0)

func test_filter_after_transition() -> void:
	var letter: LetterData = _make_letter(&"a")
	_system.add_letter(letter)
	letter.transition_to(LetterData.Status.AVAILABLE_AT_OFFICE)
	var result: Array[LetterData] = _system.get_letters_by_status(LetterData.Status.AVAILABLE_AT_OFFICE)
	assert_int(result.size()).is_equal(1)
	assert_object(result[0]).is_equal(letter)

func test_l1_unlocks_on_correct_day() -> void:
	var letter: LetterData = _make_letter(&"a")
	letter.available_day = 3
	_system.add_letter(letter)
	_advance_to_day(3)
	assert_int(letter.status).is_equal(LetterData.Status.AVAILABLE_AT_OFFICE)

func test_l1_keeps_locked_when_too_early() -> void:
	var letter: LetterData = _make_letter(&"a")
	letter.available_day = 10
	_system.add_letter(letter)
	_advance_to_day(3)
	assert_int(letter.status).is_equal(LetterData.Status.LOCKED)

func test_l1_skips_non_locked() -> void:
	var letter: LetterData = _make_letter(&"a")
	letter.available_day = 1
	letter.transition_to(LetterData.Status.AVAILABLE_AT_OFFICE)
	_state_changes.clear()
	_advance_to_day(3)
	assert_int(letter.status).is_equal(LetterData.Status.AVAILABLE_AT_OFFICE)
	assert_int(_state_changes.size()).is_equal(0)

func test_l1_unlocks_multiple_same_day() -> void:
	var l1: LetterData = _make_letter(&"a")
	var l2: LetterData = _make_letter(&"b")
	l1.available_day = 2
	l2.available_day = 2
	_system.add_letter(l1)
	_system.add_letter(l2)
	_advance_to_day(2)
	assert_int(l1.status).is_equal(LetterData.Status.AVAILABLE_AT_OFFICE)
	assert_int(l2.status).is_equal(LetterData.Status.AVAILABLE_AT_OFFICE)

func test_l2_expires_overdue() -> void:
	var letter: LetterData = _make_letter_with_expiry(&"a", 3)
	letter.transition_to(LetterData.Status.AVAILABLE_AT_OFFICE)
	letter.transition_to(LetterData.Status.IN_POSTMAN_BAG)
	_system.add_letter(letter)
	_advance_to_day(5)
	_state_changes.clear()
	_dm._on_player_write_journal()
	assert_int(letter.status).is_equal(LetterData.Status.EXPIRED)

func test_l2_never_expire() -> void:
	var letter: LetterData = _make_letter_with_expiry(&"a", -1)
	letter.transition_to(LetterData.Status.AVAILABLE_AT_OFFICE)
	letter.transition_to(LetterData.Status.IN_POSTMAN_BAG)
	_system.add_letter(letter)
	_advance_to_day(5)
	_state_changes.clear()
	_dm._on_player_write_journal()
	assert_bool(letter.status != LetterData.Status.EXPIRED).is_true()

func test_bag_return() -> void:
	var letter: LetterData = _make_letter(&"a")
	letter.transition_to(LetterData.Status.AVAILABLE_AT_OFFICE)
	letter.transition_to(LetterData.Status.IN_POSTMAN_BAG)
	_system.add_letter(letter)
	_advance_to_day(2)
	_state_changes.clear()
	_dm._on_player_write_journal()
	assert_int(letter.status).is_equal(LetterData.Status.RETURNED_TO_OFFICE)

func test_delivered_not_returned() -> void:
	var letter: LetterData = _make_letter(&"a")
	letter.transition_to(LetterData.Status.AVAILABLE_AT_OFFICE)
	letter.transition_to(LetterData.Status.IN_POSTMAN_BAG)
	letter.transition_to(LetterData.Status.DELIVERED_UNREAD)
	letter.transition_to(LetterData.Status.DELIVERED)
	_system.add_letter(letter)
	_advance_to_day(2)
	_state_changes.clear()
	_dm._on_player_write_journal()
	assert_int(letter.status).is_equal(LetterData.Status.DELIVERED)

func test_l1_emits_state_changed() -> void:
	var letter: LetterData = _make_letter(&"a")
	letter.available_day = 1
	_system.add_letter(letter)
	_state_changes.clear()
	_dm._on_player_depart()
	_dm._in_game_seconds = 0.0
	assert_int(_state_changes.size()).is_equal(1)
	assert_array(_state_changes[0]).is_equal([&"a", LetterData.Status.LOCKED, LetterData.Status.AVAILABLE_AT_OFFICE])

func test_l1_emits_letter_available() -> void:
	var letter: LetterData = _make_letter(&"a")
	letter.available_day = 1
	_system.add_letter(letter)
	_available_emissions.clear()
	_dm._on_player_depart()
	_dm._in_game_seconds = 0.0
	assert_array(_available_emissions).contains(&"a")

func test_l2_emits_expired_signal() -> void:
	var letter: LetterData = _make_letter_with_expiry(&"a", 1)
	letter.transition_to(LetterData.Status.AVAILABLE_AT_OFFICE)
	letter.transition_to(LetterData.Status.IN_POSTMAN_BAG)
	_system.add_letter(letter)
	_advance_to_day(2)
	_expired_emissions.clear()
	_dm._on_player_write_journal()
	assert_array(_expired_emissions).contains(&"a")

func test_bag_return_emits_returned() -> void:
	var letter: LetterData = _make_letter(&"a")
	letter.transition_to(LetterData.Status.AVAILABLE_AT_OFFICE)
	letter.transition_to(LetterData.Status.IN_POSTMAN_BAG)
	_system.add_letter(letter)
	_returned_emissions.clear()
	_dm._on_player_write_journal()
	assert_array(_returned_emissions).contains(&"a")

func test_full_multi_letter_day_flow() -> void:
	var a: LetterData = _make_letter_with_expiry(&"a", 10)
	a.available_day = 1
	var b: LetterData = _make_letter_with_expiry(&"b", 10)
	b.available_day = 3
	var c: LetterData = _make_letter(&"c")
	c.available_day = 5
	_system.add_letter(a)
	_system.add_letter(b)
	_system.add_letter(c)
	_advance_to_day(2)
	assert_int(a.status).is_equal(LetterData.Status.AVAILABLE_AT_OFFICE)
	assert_int(b.status).is_equal(LetterData.Status.LOCKED)
	assert_int(c.status).is_equal(LetterData.Status.LOCKED)
	a.transition_to(LetterData.Status.IN_POSTMAN_BAG)
	_dm._on_player_write_journal()
	assert_int(a.status).is_equal(LetterData.Status.RETURNED_TO_OFFICE)
	_advance_to_day(4)
	assert_int(b.status).is_equal(LetterData.Status.AVAILABLE_AT_OFFICE)
	assert_int(c.status).is_equal(LetterData.Status.LOCKED)
	var locked: Array[LetterData] = _system.get_letters_by_status(LetterData.Status.LOCKED)
	assert_int(locked.size()).is_equal(1)
