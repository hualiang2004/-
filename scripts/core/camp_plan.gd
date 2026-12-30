class_name CampPlan
extends RefCounted
## 车外营地怎么摆：篝火、升降架、炮架、锯木架和钻机各立在哪儿，护栏围多大、门开在哪边。
## 全部用车自己的坐标：车头朝 -Z，车门在 +X。车变大了，它们离车多远不变。不碰画面。

## 顺着护栏那一圈摆的，共用一个圈。
const RING: Array[String] = ["fence", "spikes", "beacon"]
## 单独立着的，底座从中心往两边各伸出多远。
const FEET: Dictionary[String, Vector2] = {
	"campfire": Vector2(0.70, 0.70), "lift": Vector2(1.05, 0.95), "post1": Vector2(0.52, 0.52), "post2": Vector2(0.52, 0.52),
	"sawmill": Vector2(0.80, 0.45), "drill": Vector2(0.50, 0.50),
}
const NAMES: Dictionary[String, String] = {
	"fence": "护栏", "spikes": "地刺", "beacon": "营地灯", "campfire": "篝火", "lift": "升降架", "post1": "一号炮架", "post2": "二号炮架",
	"sawmill": "锯木架", "drill": "钻机",
}
## 护栏离车身多远：左、右、前、后。右边是车门，留出生火的地方。
const MARGINS: Array[float] = [1.9, 3.4, 1.9, 1.9]
const LEAST := 1.0
const MOST := 6.0
## 立着的东西最远离车多远。
const REACH := 7.0
## 离车身至少留这么宽。
const _CAR_GAP := 0.2
## 护栏自己往外让，绕过立着的东西，留多宽的路。升降架要走人上梯子，宽一些。
const _ROOM := 0.2
const _LIFT_ROOM := 1.25


## 一样东西离车身哪条边多远。side 是 -1、0、1：车的左（前）边、车身范围以内、右（后）边。
class Spot:
	var side := Vector2i.ZERO
	var gap := Vector2.ZERO
	var turn := 0.0

	func _init(on := Vector2i.ZERO, away := Vector2.ZERO, degrees := 0.0) -> void:
		side = on
		gap = away
		turn = degrees

	func at(box: AABB) -> Vector3:
		return Vector3(gap.x + [box.position.x, 0.0, box.end.x][side.x + 1], 0, gap.y + [box.position.z, 0.0, box.end.z][side.y + 1])


## 摆出来的一圈一圈的东西。
var ring: Dictionary[String, bool] = {}
var spots: Dictionary[String, Spot] = {}
var margins: Array[float] = MARGINS.duplicate()
## 门开在前后，不写就是开在左右。
var turned := false


## 一项营地改造给出哪几件东西。
static func pieces(track: String, level: int) -> Array[String]:
	var result: Array[String] = []
	if track == "posts":
		for i in level:
			result.append("post%d" % (i + 1))
	elif level > 0:
		result.append(track)
	return result


## 这件东西归哪一项改造管。
static func track_of(id: String) -> String:
	return "posts" if id.begins_with("post") else id


func has(id: String) -> bool:
	return ring.has(id) or spots.has(id)


func is_empty() -> bool:
	return ring.is_empty() and spots.is_empty()


## 原来自动摆的地方，也是拿出来时先停在的地方。
static func usual(id: String) -> Spot:
	match id:
		"campfire":
			return Spot.new(Vector2i(1, 0), Vector2(1.904, 1.2))
		"lift":
			return Spot.new(Vector2i(0, 1), Vector2(0, 1.30))
		"post1":
			return Spot.new(Vector2i(1, -1), Vector2(2.65, -1.15))
		"sawmill":
			return Spot.new(Vector2i(-1, 0), Vector2(-0.95, -0.8), 90.0)
		"drill":
			return Spot.new(Vector2i(-1, 0), Vector2(-0.95, 1.0))
	return Spot.new(Vector2i(-1, 1), Vector2(-1.15, 1.15))


func put_usual(id: String) -> void:
	if id in RING:
		ring[id] = true
	else:
		spots[id] = usual(id)


static func spot_at(at: Vector3, degrees: float, box: AABB) -> Spot:
	var side := Vector2i(int(at.x >= box.end.x) - int(at.x <= box.position.x), int(at.z >= box.end.z) - int(at.z <= box.position.z))
	var spot := Spot.new(side, Vector2.ZERO, fposmod(degrees, 360.0))
	var edge := spot.at(box)
	spot.gap = Vector2(at.x - edge.x, at.z - edge.z)
	return spot


## 这样东西摆在这儿占多大一块。
static func footprint(id: String, spot: Spot, box: AABB) -> Rect2:
	var middle := spot.at(box)
	var angle := deg_to_rad(spot.turn)
	var foot := FEET[id]
	var half := Vector2(absf(cos(angle)) * foot.x + absf(sin(angle)) * foot.y, absf(sin(angle)) * foot.x + absf(cos(angle)) * foot.y)
	return Rect2(Vector2(middle.x, middle.z) - half, half * 2.0)


## 为什么不能立在这儿，可以返回空。
func spot_problem(id: String, spot: Spot, box: AABB) -> String:
	var mine := footprint(id, spot, box)
	var body := Rect2(box.position.x, box.position.z, box.size.x, box.size.z)
	if mine.intersects(body.grow(_CAR_GAP)):
		return "和车撞上了"
	if not body.grow(REACH).encloses(mine):
		return "离车太远，收的时候够不着"
	for other in spots:
		if other != id and mine.intersects(footprint(other, spots[other], box)):
			return "和%s撞上了" % NAMES[other]
	return ""


## 护栏围出的地方，车自己坐标里的 x 和 z。压着立着的东西时，那一边自己往外让。
func area(box: AABB) -> Rect2:
	var space := Rect2(box.position.x - margins[0], box.position.z - margins[2], 0, 0)
	space.end = Vector2(box.end.x + margins[1], box.end.z + margins[3])
	# 让了一次可能又碰到下一件，最多每件让一次。
	for i in spots.size():
		var before := space
		for id in spots:
			var mine := footprint(id, spots[id], box)
			var room := _LIFT_ROOM if id == "lift" else _ROOM
			if space.intersects(mine.grow(_ROOM)) and not space.grow(0.01).encloses(mine.grow(room)):
				space = space.merge(mine.grow(room))
		if space == before:
			break
	return space


## 把一边挪到离车身多远：0 左、1 右、2 前、3 后。
func set_margin(side: int, value: float) -> void:
	margins[side] = clampf(snappedf(value, 0.1), LEAST, MOST)


func copy() -> CampPlan:
	var other := CampPlan.new()
	other.ring = ring.duplicate()
	other.spots = spots.duplicate()
	other.margins = margins.duplicate()
	other.turned = turned
	return other


# ---- 存档 ----

func to_dict() -> Dictionary:
	var saved := {}
	for id in spots:
		var spot := spots[id]
		saved[id] = [spot.side.x, spot.side.y, snappedf(spot.gap.x, 0.001), snappedf(spot.gap.y, 0.001), snappedf(spot.turn, 0.01)]
	return {"ring": ring.keys(), "spots": saved, "margins": margins, "turned": turned}


## 旧存档没有这一项，造好了的都照原来自动摆的样子立着。levels 是各项改造几级。
func load_dict(data: Variant, levels: Dictionary) -> void:
	ring.clear()
	spots.clear()
	margins = MARGINS.duplicate()
	turned = false
	var saved: Dictionary = data if data is Dictionary else {}
	var rings: Variant = saved.get("ring")
	var stood: Variant = saved.get("spots")
	for track: String in ["fence", "spikes", "beacon", "campfire", "lift", "posts", "sawmill", "drill"]:
		for id in pieces(track, levels.get(track, 0)):
			if not data is Dictionary:
				put_usual(id)
			elif id in RING:
				if rings is Array and id in rings:
					ring[id] = true
			elif stood is Dictionary and stood.get(id) is Array and stood[id].size() == 5:
				var at: Array = stood[id]
				spots[id] = Spot.new(Vector2i(clampi(int(at[0]), -1, 1), clampi(int(at[1]), -1, 1)),
					Vector2(float(at[2]), float(at[3])).limit_length(REACH * 3.0), float(at[4]))
	var wide: Variant = saved.get("margins")
	if wide is Array and wide.size() == 4:
		for i in 4:
			set_margin(i, float(wide[i]))
	turned = saved.get("turned", false) == true
