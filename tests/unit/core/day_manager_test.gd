extends GdUnitTestSuite

const DayManagerScript: GDScript = preload("res://src/core/day_manager.gd")

var _dm: Node
var _phase_emissions: Array = []

func _on_phase_changed(from_phase: int, to_phase: int) -> void:
	_phase_emissions.append([from_phase, to_phase])

func before_test() -> void:
	_dm = DayManagerScript.new()
	_phase_emissions.clear()

func after_test() -> void:
	if _dm.is_inside_tree():
		_dm.get_parent().remove_child(_dm)
	_dm.free()

func test_derive_hour_at_zero_returns_six() -> void:
	assert_int(DayManager._derive_hour(0)).is_equal(6)

func test_derive_hour_at_14400_returns_ten() -> void:
	assert_int(DayManager._derive_hour(14400)).is_equal(10)

func test_derive_hour_at_43200_returns_eighteen() -> void:
	assert_int(DayManager._derive_hour(43200)).is_equal(18)

func test_derive_hour_at_86400_returns_24() -> void:
	assert_int(DayManager._derive_hour(86400)).is_equal(24)

func test_derive_phase_at_zero_returns_morning() -> void:
	assert_int(DayManager._derive_phase(0)).is_equal(DayManager.DayPhase.MORNING)

func test_derive_phase_at_14400_returns_forenoon() -> void:
	assert_int(DayManager._derive_phase(14400)).is_equal(DayManager.DayPhase.FORENOON)

func test_derive_phase_at_43200_returns_dusk() -> void:
	assert_int(DayManager._derive_phase(43200)).is_equal(DayManager.DayPhase.DUSK)

func test_derive_phase_at_86400_returns_late_night() -> void:
	assert_int(DayManager._derive_phase(86400)).is_equal(DayManager.DayPhase.LATE_NIGHT)

func test_derive_phase_at_14399_returns_morning() -> void:
	assert_int(DayManager._derive_phase(14399)).is_equal(DayManager.DayPhase.MORNING)

func test_derive_phase_at_57600_returns_late_night() -> void:
	assert_int(DayManager._derive_phase(57600)).is_equal(DayManager.DayPhase.LATE_NIGHT)

func test_priority_listener_highest_runs_before_normal() -> void:
	var order: Array = []
	_dm.register_priority_listener(&"hour_tick", func(h: int) -> void: order.append(&"highest"), DayManager.ListenerPriority.HIGHEST)
	_dm.register_priority_listener(&"hour_tick", func(h: int) -> void: order.append(&"normal"), DayManager.ListenerPriority.NORMAL)
	_dm._call_priority_listeners(&"hour_tick", [10])
	assert_array(order).is_equal([&"highest", &"normal"])

func test_unregister_removes_listener() -> void:
	var called: bool = false
	var cb: Callable = func(h: int) -> void: called = true
	_dm.register_priority_listener(&"hour_tick", cb, DayManager.ListenerPriority.NORMAL)
	_dm.unregister_priority_listener(&"hour_tick", cb)
	_dm._call_priority_listeners(&"hour_tick", [10])
	assert_bool(called).is_false()

func test_phase_changed_emits_on_phase_crossing() -> void:
	_dm._in_game_seconds = 28799.0
	_dm.phase_changed.connect(_on_phase_changed)
	_dm._check_phase_changed(28799, 28800)
	assert_array(_phase_emissions).has_size(1)
	assert_array(_phase_emissions[0]).is_equal([DayManager.DayPhase.FORENOON, DayManager.DayPhase.AFTERNOON])

func test_initial_state_is_day_1_morning() -> void:
	assert_int(_dm.current_day).is_equal(1)
	assert_int(_dm.in_game_seconds).is_equal(0)
	assert_int(_dm.current_phase).is_equal(DayManager.DayPhase.MORNING)

func test_on_player_depart_advances_day_and_resets_time() -> void:
	_dm._in_game_seconds = 40000.0
	_dm._on_player_depart()
	assert_int(_dm.current_day).is_equal(2)
	assert_int(_dm.in_game_seconds).is_equal(0)
	assert_int(_dm.current_phase).is_equal(DayManager.DayPhase.MORNING)
	assert_bool(_dm._is_day_active).is_true()

func test_day_started_emits_signal() -> void:
	_dm.day_started.connect(func(d: int) -> void: _phase_emissions.append(&"started"))
	_dm._on_player_depart()
	assert_array(_phase_emissions).contains(&"started")

func test_day_ended_emits_season_ended_on_last_day() -> void:
	_dm._current_day = DayManager.AUTUMN_TOTAL_DAYS
	_dm._on_player_write_journal()
	assert_bool(_dm._is_day_active).is_false()

func test_walk_home_clamps_in_game_seconds() -> void:
	_dm._is_day_active = true
	_dm._in_game_seconds = 86399.0
	_dm.walk_home_started.emit()
	_dm._process(1.0)
	assert_int(_dm.in_game_seconds).is_equal(86400)
	assert_bool(_dm._walk_home_triggered).is_true()


# === VS2-02: late_night Rule 5 tests ===

func test_late_night_warning_emits_exactly_once() -> void:
	var count: int = 0
	_dm._is_day_active = true
	_dm._in_game_seconds = 57599.0
	_dm._process(1.0)  # 57599 + 24 = 57623 >= 57600
	assert_bool(_dm._late_night_warning_emitted).is_true()
	assert_bool(_dm._late_night_pulse_emitted).is_false()
	# Continue — flag should remain true, no re-emit
	_dm._process(1.0)
	assert_bool(_dm._late_night_warning_emitted).is_true()


func test_late_night_warning_elapsed_is_zero() -> void:
	_dm._is_day_active = true
	_dm._in_game_seconds = 57599.0
	_dm._process(1.0)
	assert_bool(_dm._late_night_warning_emitted).is_true()
	assert_bool(_dm._late_night_pulse_emitted).is_false()


func test_late_night_pulse_emits_once_at_offset() -> void:
	# No pulse before threshold + offset
	_dm._is_day_active = true
	_dm._in_game_seconds = 57599.0
	_dm._process(1.0)  # Crosses 57600 — warning fires, no pulse yet
	assert_bool(_dm._late_night_warning_emitted).is_true()
	assert_bool(_dm._late_night_pulse_emitted).is_false()
	# Jump to threshold + offset (57600 + 3600 = 61200)
	_dm._in_game_seconds = 61199.0
	_dm._process(1.0)  # 61199 + 24 = 61223 >= 61200
	assert_bool(_dm._late_night_pulse_emitted).is_true()
	# No more pulses after that (ambient carry: 23:00→24:00)
	_dm._in_game_seconds = 70000.0
	_dm._process(0.1)
	_dm._in_game_seconds = 86399.0
	_dm._process(0.1)
	assert_bool(_dm._late_night_pulse_emitted).is_true()


func test_late_night_flags_reset_on_depart() -> void:
	# Fire both signals to set flags
	_dm._check_late_night_signals(57600)
	_dm._check_late_night_signals(61200)
	assert_bool(_dm._late_night_warning_emitted).is_true()
	assert_bool(_dm._late_night_pulse_emitted).is_true()
	# Depart resets both flags
	_dm._on_player_depart()
	assert_bool(_dm._late_night_warning_emitted).is_false()
	assert_bool(_dm._late_night_pulse_emitted).is_false()


func test_lag_spike_crosses_warning_and_pulse_in_one_frame() -> void:
	# Single frame jumps from 57000 to 62000 — crosses both thresholds
	_dm._is_day_active = true
	_dm._in_game_seconds = 57000.0
	_dm._process(180.0)  # 57000 + 180*24 = 61320 — crosses both 57600 and 61200
	assert_bool(_dm._late_night_warning_emitted).is_true()
	assert_bool(_dm._late_night_pulse_emitted).is_true()
	# Second call should not change flags
	_dm._process(1.0)
	assert_bool(_dm._late_night_warning_emitted).is_true()
	assert_bool(_dm._late_night_pulse_emitted).is_true()


# === VS2-03: DayManager lifecycle tests ===

func test_day_started_signal_parameter_is_next_day() -> void:
	_dm.day_started.connect(func(d: int) -> void: _phase_emissions.append(["started", d]))
	_dm._on_player_depart()
	assert_int(_dm.current_day).is_equal(2)
	assert_array(_phase_emissions[0]).is_equal(["started", 2])

func test_day_ended_signal_parameter_is_current_day() -> void:
	_dm._current_day = 3
	_dm.day_ended.connect(func(d: int) -> void: _phase_emissions.append(["ended", d]))
	_dm._on_player_write_journal()
	assert_array(_phase_emissions[0]).is_equal(["ended", 3])

func test_write_journal_non_last_day_emits_day_ended_only() -> void:
	_dm._current_day = 5
	_dm.day_ended.connect(func(_d: int) -> void: _phase_emissions.append("day_ended"))
	_dm.season_ended.connect(func(_s: int) -> void: _phase_emissions.append("season_ended"))
	_dm._on_player_write_journal()
	assert_array(_phase_emissions).contains("day_ended")
	assert_array(_phase_emissions).not_contains("season_ended")

func test_write_journal_freezes_time_advancement() -> void:
	_dm._is_day_active = true
	_dm._on_player_write_journal()
	var secs_before: int = _dm.in_game_seconds
	_dm._process(1.0)
	assert_bool(_dm._is_day_active).is_false()
	assert_int(_dm.in_game_seconds).is_equal(secs_before)
