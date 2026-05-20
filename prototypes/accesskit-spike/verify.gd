# AccessKit verification spike — VS1-03
# Verifies ADR-0013 D-4 assumptions on real Godot 4.6:
#   1. Control.accessibility_name setter/getter writable from GDScript
#   2. Control.accessibility_role accepts DisplayServer.AccessibilityRole.ROLE_*
#   3. Enumerate available AccessibilityRole values (find ROLE_BUTTON / ROLE_LABEL / ROLE_TEXT_FIELD)
#
# Run modes:
#   Headless (for API verification):
#     godot --headless --path prototypes/accesskit-spike
#     -> prints VERIFY block to stdout, then auto-quits
#   GUI (for Narrator manual test):
#     godot --path prototypes/accesskit-spike
#     -> opens window, leaves running; user enables Narrator and tabs through controls
extends Control

const SEP := "================================================================"

@onready var test_button: Button = %TestButton
@onready var test_label: Label = %TestLabel
@onready var test_line_edit: LineEdit = %TestLineEdit


func _ready() -> void:
	print(SEP)
	print("VS1-03 AccessKit verification spike — Godot %s" % Engine.get_version_info().string)
	print("DisplayServer driver: %s" % DisplayServer.get_name())
	print(SEP)

	_verify_role_enum()
	print("")
	_verify_property_rw(test_button, "Button", "MENU_TEST_BUTTON")
	_verify_property_rw(test_label, "Label", "MENU_TEST_LABEL")
	_verify_property_rw(test_line_edit, "LineEdit", "MENU_TEST_LINEEDIT")
	print("")
	_verify_role_assignment()
	print("")
	_probe_accessibility_properties()
	print(SEP)
	print("END VERIFY BLOCK")
	print(SEP)

	# Auto-quit only in headless mode so GUI run can stay open for Narrator test.
	if DisplayServer.get_name() == "headless":
		await get_tree().process_frame
		get_tree().quit()


func _verify_role_enum() -> void:
	print("[ENUM] DisplayServer.AccessibilityRole — ClassDB enumeration:")
	var roles: PackedStringArray = ClassDB.class_get_enum_constants("DisplayServer", "AccessibilityRole")
	if roles.is_empty():
		print("  FAIL — ClassDB returned 0 constants. Enum path may differ on this build.")
		return
	print("  count=%d" % roles.size())
	for name in roles:
		var v: int = ClassDB.class_get_integer_constant("DisplayServer", name)
		print("    %s = %d" % [name, v])

	# Probe the 3 names ADR-0013 D-4 explicitly assumes
	var probe := ["ROLE_BUTTON", "ROLE_LABEL", "ROLE_TEXT_FIELD", "ROLE_MENU", "ROLE_GROUP"]
	print("  [PROBE] ADR-0013 D-4 assumed values:")
	for n in probe:
		var found := false
		for r in roles:
			if String(r) == n:
				found = true
				break
		print("    %s : %s" % [n, "PRESENT" if found else "ABSENT"])


func _verify_property_rw(node: Control, label: String, a11y_name: String) -> void:
	# accessibility_name
	var write_ok := true
	var name_readback := ""
	node.set("accessibility_name", a11y_name)
	name_readback = String(node.get("accessibility_name"))
	if name_readback != a11y_name:
		write_ok = false

	# accessibility_description (optional, ADR-0013 mentions it)
	node.set("accessibility_description", "%s description" % label)
	var desc_readback := String(node.get("accessibility_description"))

	# accessibility_live (4.5 introduced)
	var live_get = node.get("accessibility_live")

	print("[RW] %s (%s):" % [label, node.get_class()])
	print("    accessibility_name : write='%s' read='%s' MATCH=%s" % [a11y_name, name_readback, str(write_ok)])
	print("    accessibility_description : read='%s'" % desc_readback)
	print("    accessibility_live : read='%s' (type=%s)" % [str(live_get), typeof(live_get)])


func _verify_role_assignment() -> void:
	print("[ROLE-ASSIGN] Try assigning DisplayServer.AccessibilityRole.ROLE_* via GDScript:")
	# Use property string-set so missing enums don't crash parse — values pulled by ClassDB.
	# NOTE: ROLE_LABEL was renamed to ROLE_STATIC_TEXT in real Godot 4.6 (verified 2026-05-20 v1 run).
	var pairs := [
		[test_button, "ROLE_BUTTON"],
		[test_label, "ROLE_STATIC_TEXT"],
		[test_line_edit, "ROLE_TEXT_FIELD"],
	]
	for pair in pairs:
		var node: Control = pair[0]
		var role_name: String = pair[1]
		var role_value: int = ClassDB.class_get_integer_constant("DisplayServer", role_name)
		var before = node.get("accessibility_role")
		node.set("accessibility_role", role_value)
		var after = node.get("accessibility_role")
		var match_ok: bool = str(after) == str(role_value)
		print("    %s.accessibility_role: before=%s -> set=%s(%d) -> after=%s (typeof=%d) MATCH=%s" % [
			node.get_class(), str(before), role_name, role_value, str(after), typeof(after), str(match_ok)
		])


func _probe_accessibility_properties() -> void:
	print("[PROBE-PROPS] Enumerate all accessibility_* properties via get_property_list():")
	for node in [test_button as Control, test_label as Control, test_line_edit as Control]:
		print("  [%s] (class=%s)" % [node.name, node.get_class()])
		var props: Array = node.get_property_list()
		var hits := 0
		for p in props:
			var pname := String(p.get("name", ""))
			if pname.begins_with("accessibility"):
				hits += 1
				print("    name='%s' type=%d hint=%d hint_string='%s' usage=%d" % [
					pname, int(p.get("type", -1)), int(p.get("hint", -1)),
					String(p.get("hint_string", "")), int(p.get("usage", -1))
				])
		if hits == 0:
			print("    (no properties starting with 'accessibility' found)")
	# Also check if Control class itself exposes the property via ClassDB
	print("  [ClassDB] Control class properties matching 'accessibility':")
	var cprops: Array = ClassDB.class_get_property_list("Control")
	var class_hits := 0
	for p in cprops:
		var pname := String(p.get("name", ""))
		if pname.begins_with("accessibility"):
			class_hits += 1
			print("    %s (type=%d)" % [pname, int(p.get("type", -1))])
	if class_hits == 0:
		print("    (none)")
