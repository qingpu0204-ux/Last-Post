# LetterDataSaveData — sub-Resource for LetterDataSystem persistence.
# Shape per ADR-0004 D-1/D-2 + letter-data-system.md § Save/Load Serialization.
class_name LetterDataSaveData
extends Resource

const MIN_SUPPORTED_VERSION: int = 1
const CURRENT_VERSION: int = 1

# Preload LetterData script (avoid class_name lookup races in test ctx).
const _LetterDataScript: GDScript = preload("res://src/data/letter_data.gd")

@export var version: int = CURRENT_VERSION

## Per-letter snapshots, keyed by letter id (StringName).
## Each entry is a Dictionary with keys matching the schema below.
## Schema per letter:
##   id: StringName
##   state: int (LetterData.Status enum value)
##   available_day: int
##   expires_day: int
##   requires_letter_ids: Array[StringName]
##   delivered_on_day: int (-1 = not yet delivered)
@export var letters: Array[Dictionary] = []


## Serialize from a LetterDataSystem instance.
func serialize_from_system(system: Node) -> void:
	letters.clear()
	if system == null:
		return
	if not system.has_method(&"get_all_letters"):
		return
	var all_letters: Array = system.call(&"get_all_letters")
	for letter in all_letters:
		var ids_copy: Array[StringName] = []
		for id: StringName in letter.requires_letter_ids:
			ids_copy.append(id)
		var snapshot: Dictionary = {
			"id": letter.id,
			"state": letter.status,
			"available_day": letter.available_day,
			"expires_day": letter.expires_day,
			"requires_letter_ids": ids_copy,
			"delivered_on_day": -1,
		}
		letters.append(snapshot)


## Deserialize into a LetterDataSystem instance — rebuild letter set from snapshots.
func deserialize_to_system(system: Node) -> void:
	if system == null:
		return
	if not system.has_method(&"add_letter"):
		return
	if system.has_method(&"clear_letters"):
		system.call(&"clear_letters")
	for snapshot: Dictionary in letters:
		var letter: Resource = _LetterDataScript.new()
		letter.id = snapshot.get("id", &"") as StringName
		letter.status = snapshot.get("state", 0) as int
		letter.available_day = snapshot.get("available_day", 1) as int
		letter.expires_day = snapshot.get("expires_day", -1) as int
		# Convert untyped Array → Array[StringName] for typed assignment
		var raw_ids: Array = snapshot.get("requires_letter_ids", [])
		var typed_ids: Array[StringName] = []
		for id in raw_ids:
			typed_ids.append(id as StringName)
		letter.requires_letter_ids = typed_ids
		system.call(&"add_letter", letter)
