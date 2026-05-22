# TimeCalendarSaveData — sub-Resource for DayManager persistence.
# Shape per ADR-0004 D-1/D-2 + time-calendar.md Rule 7.
class_name TimeCalendarSaveData
extends Resource

const MIN_SUPPORTED_VERSION: int = 1
const CURRENT_VERSION: int = 1

@export var version: int = CURRENT_VERSION

@export var current_day: int = 1
@export var in_game_seconds: int = 0
@export var current_season: int = 0  # DayManager.Season enum value


## Serialize from DayManager.
func serialize_from_day_manager(dm: Node) -> void:
	if dm == null:
		return
	current_day = dm.current_day
	in_game_seconds = dm.in_game_seconds
	current_season = dm.current_season


## Deserialize into DayManager — restore time state.
func deserialize_to_day_manager(dm: Node) -> void:
	if dm == null:
		return
	if not dm.has_method(&"restore_state"):
		return
	dm.call(&"restore_state", current_day, in_game_seconds, current_season)
