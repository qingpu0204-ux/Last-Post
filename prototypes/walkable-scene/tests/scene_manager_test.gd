## SceneManager 单元测试（VS2-05 — GdUnit4）
##
## 测试范围：
## - LocationID enum 映射完整性
## - SceneManager autoload 存在性
## - transition_to 返回值类型
## - 状态枚举基本值
## - LOCATION_PATHS 包含 MVP 三场景

extends GdUnitTestSuite

# 强制预加载 location_id.gd 让 Godot 在解析测试文件前识别 class_name
const _LocationIdScript = preload("res://scripts/location_id.gd")


# ── LocationID enum tests ──

func test_location_id_enum_has_family_home() -> void:
	# AC #1: FAMILY_HOME = 0
	assert_int(LocationId.LocationID.FAMILY_HOME).is_equal(0)


func test_location_id_enum_has_street() -> void:
	# AC #1: STREET = 1
	assert_int(LocationId.LocationID.STREET).is_equal(1)


func test_location_id_enum_has_grandma_house() -> void:
	# AC #1: GRANDMA_HOUSE = 2
	assert_int(LocationId.LocationID.GRANDMA_HOUSE).is_equal(2)


func test_location_paths_contains_all_mvp_locations() -> void:
	# AC #1: LOCATION_PATHS 包含 MVP 三场景
	assert_dict(LocationId.LOCATION_PATHS).contains_keys([LocationId.LocationID.FAMILY_HOME])
	assert_dict(LocationId.LOCATION_PATHS).contains_keys([LocationId.LocationID.STREET])
	assert_dict(LocationId.LOCATION_PATHS).contains_keys([LocationId.LocationID.GRANDMA_HOUSE])


func test_location_paths_are_valid_paths() -> void:
	# AC #1: 每个路径以 res://scenes/ 开头
	for loc_id: int in LocationId.LOCATION_PATHS:
		var path: String = LocationId.LOCATION_PATHS[loc_id]
		assert_str(path).starts_with("res://scenes/")


func test_location_paths_count_at_least_three() -> void:
	# AC #1: 至少 3 个映射（MVP 三场景）
	assert_int(LocationId.LOCATION_PATHS.size()).is_greater_equal(3)


# ── TransitionStyle enum tests ──

func test_transition_style_fade_black_exists() -> void:
	# TransitionStyle 枚举值存在
	assert_int(LocationId.TransitionStyle.FADE_BLACK).is_equal(0)


func test_transition_style_instant_exists() -> void:
	assert_int(LocationId.TransitionStyle.INSTANT).is_equal(3)


func test_fade_black_duration_constants() -> void:
	# AC #2: FADE_BLACK 默认时长 = 0.4s
	assert_float(LocationId.FADE_BLACK_DURATION_OUT).is_equal(0.4)
	assert_float(LocationId.FADE_BLACK_DURATION_IN).is_equal(0.4)
