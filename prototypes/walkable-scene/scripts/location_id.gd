## LocationID — walking 场景逻辑命名空间
##
## 对齐 scene-management GDD D2：enum LocationID + LOCATION_PATHS 字典。
## enum int 值锁定后永不复用（删除地点 → DEPRECATED_* 标记）。
## 新增地点只在 enum 末尾追加。

class_name LocationId
extends RefCounted


## walking 场景 ID
## MVP 三场景（VS2-05）+ 扩展预留
enum LocationID {
	FAMILY_HOME = 0,      ## 家 — 起点，玩家卧室/客厅
	STREET = 1,           ## 雾港街道 — 家到各居民门口之间的路径
	GRANDMA_HOUSE = 2,    ## 老奶奶家门口 — MVCS 第 3 位居民
	POST_OFFICE = 3,      ## 邮局（预留 — MVP 后扩展）
	MOUNTAIN_TOP = 4,     ## 山顶（预留）
	RIVER_BANK = 5,       ## 河边（预留）
}


## LocationID → .tscn 路径映射（受控字典，进 entities.yaml registry）
## 本 prototype 仅实现 3 个 walking 场景
const LOCATION_PATHS: Dictionary = {
	LocationID.FAMILY_HOME: "res://scenes/family_home.tscn",
	LocationID.STREET: "res://scenes/street.tscn",
	LocationID.GRANDMA_HOUSE: "res://scenes/grandma_house.tscn",
	# 预留 — 取消注释并创建 .tscn 后可用
	# LocationID.POST_OFFICE: "res://scenes/post_office.tscn",
	# LocationID.MOUNTAIN_TOP: "res://scenes/mountain_top.tscn",
	# LocationID.RIVER_BANK: "res://scenes/river_bank.tscn",
}


## TransitionStyle 过渡样式枚举
## 对齐 scene-management GDD D3（5 种语义化过渡）
enum TransitionStyle {
	FADE_BLACK,        ## 0.4s out + 0.4s in — 镇内角落切换（默认）
	FADE_DISSOLVE,     ## 0.6s cross-fade — dialogue 进/出（VS2-05 不实现）
	FADE_HOLD_BLACK,   ## 黑场 + 持续 + 起 — between_days（VS2-05 不实现）
	INSTANT,           ## 0s 直切 — dev/debug
	CINEMATIC,         ## 3 段式 — walk-home（VS2-05 不实现）
}


## FADE_BLACK 默认时长（秒）
const FADE_BLACK_DURATION_OUT: float = 0.4
const FADE_BLACK_DURATION_IN: float = 0.4
