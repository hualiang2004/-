class_name UiData
extends RefCounted
## 界面要显示的全部数据。3D 那边只管往这里写，写了不一样的值才会发出 changed，界面收到再刷新。
## 界面从不反过来改这里的游戏数值。

signal changed(field: StringName)

enum ThreatLevel { NONE, ZOMBIE, STORM, RAIDER }
## 路线前方是什么，决定预警图标。
enum Poi { NONE, LOOT, WRECK, ZOMBIE, PLACE }

const THREAT_NAMES: Dictionary[int, String] = {0: "安全", 1: "丧尸逼近", 2: "酸雨将至", 3: "掠夺者"}

# ---- 核心数值 ----

## 燃油或电量，0 到 100。
var fuel := 100.0:
	set(value): fuel = _keep(&"fuel", fuel, clampf(value, 0.0, 100.0))
## 车体耐久，0 到 100。
var hull := 100.0:
	set(value): hull = _keep(&"hull", hull, clampf(value, 0.0, 100.0))
## 玩家生命，0 到 100。
var hp := 100.0:
	set(value): hp = _keep(&"hp", hp, clampf(value, 0.0, 100.0))
## 饱食度，0 到 100。
var hunger := 100.0:
	set(value): hunger = _keep(&"hunger", hunger, clampf(value, 0.0, 100.0))
## 感染，0 到 100，越高越危险。负数表示不显示这一条。
var infection := -1.0:
	set(value): infection = _keep(&"infection", infection, minf(value, 100.0))
var power_used := 0:
	set(value): power_used = _keep(&"power_used", power_used, value)
var power_max := 0:
	set(value): power_max = _keep(&"power_max", power_max, value)
var threat_level := ThreatLevel.NONE:
	set(value): threat_level = _keep(&"threat_level", threat_level, value)

# ---- 等级和手上的东西 ----

## 人物几级，0 是不显示。xp 是这一级攒了多少，xp_need 是升级要多少，满级时是 0。
var level := 0:
	set(value): level = _keep(&"level", level, value)
var xp := 0:
	set(value): xp = _keep(&"xp", xp, value)
var xp_need := 0:
	set(value): xp_need = _keep(&"xp_need", xp_need, value)
## 车叫什么，空的就是还没有车。car_level 是 0 时不画等级。
var car_name := "":
	set(value): car_name = _keep(&"car_name", car_name, value)
var car_level := 0:
	set(value): car_level = _keep(&"car_level", car_level, value)
## 手上的武器。weapon_note 是品质，枪写弹药。
var weapon_name := "":
	set(value): weapon_name = _keep(&"weapon_name", weapon_name, value)
var weapon_note := "":
	set(value): weapon_note = _keep(&"weapon_note", weapon_note, value)
var weapon_color := UiTheme.TEXT:
	set(value): weapon_color = _keep(&"weapon_color", weapon_color, value)
var weapon_icon: Texture2D:
	set(value): weapon_icon = _keep(&"weapon_icon", weapon_icon, value)

# ---- 路线 ----

## 这一趟走了几成，负数表示不在赶路，不显示进度条。
var route_progress := -1.0:
	set(value): route_progress = _keep(&"route_progress", route_progress, value)
var poi := Poi.NONE:
	set(value): poi = _keep(&"poi", poi, value)
var poi_name := "":
	set(value): poi_name = _keep(&"poi_name", poi_name, value)
## 单位米。
var poi_distance := 0:
	set(value): poi_distance = _keep(&"poi_distance", poi_distance, value)
## 车速，公里每小时。
var speed := 0:
	set(value): speed = _keep(&"speed", speed, value)

# ---- 下车以后 ----

## 镜头朝哪边，单位是度：0 是北，90 是东。
var heading := 0.0:
	set(value): heading = _keep(&"heading", heading, value)
## 载具在哪边，单位是度：0 是正前方，90 是右边。
var car_angle := 0.0:
	set(value): car_angle = _keep(&"car_angle", car_angle, value)
## 离载具多少米，负数表示不显示。
var car_distance := -1:
	set(value): car_distance = _keep(&"car_distance", car_distance, value)

## 方位条上另外几个标记：名字 -> 相对正前方的角度。home 是修车铺，goal 是任务，pin 是自己标的，bag 是掉的包。
var bearings := {}:
	set(value): bearings = _keep(&"bearings", bearings, value)

# ---- 文字 ----

var objective := "":
	set(value): objective = _keep(&"objective", objective, value)
## 离目标多少米，负数不显示。
var objective_distance := -1:
	set(value): objective_distance = _keep(&"objective_distance", objective_distance, value)
var side_note := "":
	set(value): side_note = _keep(&"side_note", side_note, value)
## 左上角最下面的小字，试玩包用来写帧率。
var supplies := "":
	set(value): supplies = _keep(&"supplies", supplies, value)
## 正在攒什么，空的就不显示。track_needs 每一项是 [图标, 手上有几个, 要几个]。
var track_title := "":
	set(value): track_title = _keep(&"track_title", track_title, value)
var track_needs: Array = []:
	set(value): track_needs = _keep(&"track_needs", track_needs, value)
var clock := "":
	set(value): clock = _keep(&"clock", clock, value)
## 离天黑、天亮还有多久。
var clock_note := "":
	set(value): clock_note = _keep(&"clock_note", clock_note, value)
var night := false:
	set(value): night = _keep(&"night", night, value)


## 供电不够用。
func is_overloaded() -> bool:
	return power_used > power_max


## 值变了才通知。先发信号时字段还是旧值，所以推迟到赋值之后。
func _keep(field: StringName, before: Variant, after: Variant) -> Variant:
	if before != after:
		_tell.call_deferred(field)
	return after


func _tell(field: StringName) -> void:
	changed.emit(field)
