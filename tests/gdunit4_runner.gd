# GdUnit4 headless test runner wrapper.
#
# Local usage:
#   godot --headless -s res://addons/gdUnit4/bin/GdUnitCmdTool.gd -a tests/unit -a tests/integration
#
# Or use the official scripts shipped with the addon:
#   addons/gdUnit4/runtest.sh  --godot_binary <path>  -a tests/unit
#   addons/gdUnit4/runtest.cmd                         (Windows)
#
# This file exists as a placeholder/docs anchor; CI invokes GdUnitCmdTool directly
# via MikeSchulze/gdUnit4-action@v1 (see .github/workflows/tests.yml).
extends SceneTree

func _init() -> void:
	push_warning("Use 'godot -s res://addons/gdUnit4/bin/GdUnitCmdTool.gd -a tests/unit -a tests/integration' instead.")
	quit(0)
