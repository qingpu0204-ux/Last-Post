# Smoke test — verifies GdUnit4 + CI pipeline is functional.
# Created 2026-05-19 as Pre-Production gate convergence artifact (TD-PHASE-GATE P0).
# Not a real domain test; deletion is OK once richer tests exist in tests/unit/.
extends GdUnitTestSuite


func test_arithmetic_smoke() -> void:
	assert_int(1 + 1).is_equal(2)


func test_string_smoke() -> void:
	assert_str("末班邮差").is_not_empty()
	assert_str("Last Post").contains("Post")


func test_array_smoke() -> void:
	var letters := ["letter_001", "letter_002", "letter_003"]
	assert_array(letters).has_size(3)
	assert_array(letters).contains(["letter_002"])
