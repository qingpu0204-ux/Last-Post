class_name DayManager
extends Node
## Autoload singleton — single time source for the entire game.
## Provides in_game_seconds → hour → phase derivation, priority listener bus,
## and lifecycle signals (day_started / day_ended / season_started / season_ended).

enum DayPhase { NIGHT, MORNING, FORENOON, AFTERNOON, DUSK, LATE_NIGHT }
enum Season { AUTUMN, WINTER, SPRING, SUMMER }
enum ListenerPriority { HIGHEST = 0, NORMAL = 100, LOWEST = 999 }

signal day_started(day: int)
signal day_ended(day: int)
signal season_started(season: Season)
signal season_ended(season: Season)
signal phase_changed(from_phase: DayPhase, to_phase: DayPhase)
signal late_night_warning(elapsed_in_phase: int)
signal late_night_pulse(elapsed_in_phase: int)
signal walk_home_started()
signal walk_home_completed()

const SECONDS_PER_HOUR: int = 3600
const HOUR_OFFSET: int = 6
const AUTUMN_TOTAL_DAYS: int = 25

@export var time_scale: float = 24.0
@export var late_night_warning_threshold: int = 57600
@export var late_night_pulse_offset: int = 3600
@export var walk_home_threshold: int = 86400

var current_day: int:
	get: return _current_day
var _current_day: int = 1

var _in_game_seconds: float = 0.0
var in_game_seconds: int:
	get: return int(floor(_in_game_seconds))

var current_phase: DayPhase:
	get: return _derive_phase(in_game_seconds)
var current_season: Season:
	get: return _current_season
var _current_season: Season = Season.AUTUMN

var _is_day_active: bool = false
var _prev_hour: int = HOUR_OFFSET
var _prev_phase: DayPhase = DayPhase.MORNING
var _late_night_warning_emitted: bool = false
var _late_night_pulse_emitted: bool = false
var _walk_home_triggered: bool = false

var _priority_listeners: Dictionary = {}

func _ready() -> void:
	set_physics_process(false)


func _process(delta: float) -> void:
	if not _is_day_active:
		return
	if _walk_home_triggered:
		return
	var prev_secs: int = in_game_seconds
	_in_game_seconds += delta * time_scale
	if _in_game_seconds > float(walk_home_threshold):
		_in_game_seconds = float(walk_home_threshold)
		_walk_home_triggered = true
		walk_home_started.emit()
		_emit_phase_changed()
		return
	var curr_secs: int = in_game_seconds
	if curr_secs != prev_secs:
		_check_hour_tick(prev_secs, curr_secs)
		_check_phase_changed(prev_secs, curr_secs)
		_check_late_night_signals(curr_secs)

## Derive display hour (6-24) from in_game_seconds (0-86400).
static func _derive_hour(secs: int) -> int:
	return mini(24, HOUR_OFFSET + secs / SECONDS_PER_HOUR)

## Derive DayPhase from in_game_seconds (0-86400).
static func _derive_phase(secs: int) -> DayPhase:
	var hour: int = _derive_hour(secs)
	if hour <= 9:
		return DayPhase.MORNING
	elif hour <= 13:
		return DayPhase.FORENOON
	elif hour <= 17:
		return DayPhase.AFTERNOON
	elif hour <= 21:
		return DayPhase.DUSK
	else:
		return DayPhase.LATE_NIGHT

func _check_hour_tick(prev_secs: int, curr_secs: int) -> void:
	var prev_h: int = _derive_hour(prev_secs)
	var curr_h: int = _derive_hour(curr_secs)
	if prev_h != curr_h:
		_call_priority_listeners(&"hour_tick", [curr_h])

func _check_phase_changed(prev_secs: int, curr_secs: int) -> void:
	var prev_p: DayPhase = _derive_phase(prev_secs)
	var curr_p: DayPhase = _derive_phase(curr_secs)
	if prev_p != curr_p:
		_call_priority_listeners(&"phase_changed", [prev_p, curr_p])
		phase_changed.emit(prev_p, curr_p)
		_prev_phase = curr_p

func _check_late_night_signals(curr_secs: int) -> void:
	if not _late_night_warning_emitted:
		if curr_secs >= late_night_warning_threshold:
			_late_night_warning_emitted = true
			_call_priority_listeners(&"late_night_warning", [0])
			late_night_warning.emit(0)
	if _late_night_warning_emitted and not _late_night_pulse_emitted:
		if curr_secs >= late_night_warning_threshold + late_night_pulse_offset:
			_late_night_pulse_emitted = true
			var elapsed: int = curr_secs - late_night_warning_threshold
			_call_priority_listeners(&"late_night_pulse", [elapsed])
			late_night_pulse.emit(elapsed)

func _emit_phase_changed() -> void:
	var p: DayPhase = current_phase
	if _prev_phase != p:
		_call_priority_listeners(&"phase_changed", [_prev_phase, p])
		phase_changed.emit(_prev_phase, p)
	_prev_phase = p

func register_priority_listener(signal_name: StringName, callable: Callable, priority: int = ListenerPriority.NORMAL) -> void:
	if not _priority_listeners.has(signal_name):
		_priority_listeners[signal_name] = []
	_priority_listeners[signal_name].append([priority, callable])
	_priority_listeners[signal_name].sort_custom(_sort_by_priority)

func unregister_priority_listener(signal_name: StringName, callable: Callable) -> void:
	if not _priority_listeners.has(signal_name):
		return
	var arr: Array = _priority_listeners[signal_name]
	for i in range(arr.size() - 1, -1, -1):
		if arr[i][1] == callable:
			arr.remove_at(i)

static func _sort_by_priority(a: Array, b: Array) -> bool:
	return a[0] < b[0]

func _call_priority_listeners(signal_name: StringName, args: Array) -> void:
	if not _priority_listeners.has(signal_name):
		return
	for entry: Array in _priority_listeners[signal_name]:
		var callable: Callable = entry[1]
		if callable.is_valid():
			callable.callv(args)

func _on_player_depart() -> void:
	_current_day += 1
	_in_game_seconds = 0.0
	_prev_hour = HOUR_OFFSET
	_prev_phase = DayPhase.MORNING
	_is_day_active = true
	_walk_home_triggered = false
	_late_night_warning_emitted = false
	_late_night_pulse_emitted = false
	_call_priority_listeners(&"day_started", [_current_day])
	day_started.emit(_current_day)

func _on_player_write_journal() -> void:
	_is_day_active = false
	_call_priority_listeners(&"day_ended", [_current_day])
	day_ended.emit(_current_day)
	if _current_day == AUTUMN_TOTAL_DAYS:
		_call_priority_listeners(&"season_ended", [_current_season])
		season_ended.emit(_current_season)


## Restore time state from a TimeCalendarSaveData deserialization.
## Used by SaveSystem.load_latest().
func restore_state(day: int, seconds: int, season: int) -> void:
	_current_day = day
	_in_game_seconds = float(seconds)
	_current_season = season as Season
	_prev_hour = _derive_hour(seconds)
	_prev_phase = _derive_phase(seconds)
	_is_day_active = false
	_walk_home_triggered = false
	_late_night_warning_emitted = false
	_late_night_pulse_emitted = false
