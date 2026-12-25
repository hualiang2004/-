class_name Scrap
extends RefCounted
## 房子上的废土痕迹：铁皮补丁、钉死的窗、沙袋、涂鸦、楼顶棚屋、掉了的瓦、炸断的楼板。
## 全都只是好看，不挡路；模型由 tools/art/scrap.py 生成，正面朝 +Z，背面贴在 Z=0。
## 用自己的骰子，不动格子的那一份，免得物件编号跟着变。

const _S := preload("res://scripts/art/shapes.gd")
const _STOREY := 3.0
## 墙中线到外皮，再让开窗框和窗台。
const _OUT := 0.20
const _TARPS: Array[Color] = [Color(0.27, 0.42, 0.50), Color(0.45, 0.46, 0.30), Color(0.62, 0.40, 0.22)]


## 一件雕好的东西，at 是模型的原点。
static func thing(title: String, at: Vector3, turn := Basis.IDENTITY, grow := Vector3.ONE, tint := Color.WHITE) -> Array:
	var box := Sculpts.mesh(title).get_aabb()
	return [at + turn * (box.get_center() * grow), box.size * grow, tint, title, turn]


static func _dice(lot: Variant) -> RandomNumberGenerator:
	var random := RandomNumberGenerator.new()
	random.seed = hash(lot)
	return random


# ---- 能进的房子 ----

## 四面外墙。openings 依次是前、后、左、右墙的门窗，写法和 ZonePlan._wall_line 一样，都从坐标小的那头量起。
static func shell(plan: ZonePlan, area: Rect2, tall: float, openings: Array) -> void:
	var random := _dice([(plan._plot * Vector3(area.position.x, 0, area.position.y)).snappedf(0.1), plan.index])
	var walls := [
		[Vector2(area.position.x, area.end.y), Vector2.RIGHT, area.size.x, Vector2.DOWN],
		[area.position, Vector2.RIGHT, area.size.x, Vector2.UP],
		[area.position, Vector2.DOWN, area.size.y, Vector2.LEFT],
		[Vector2(area.end.x, area.position.y), Vector2.DOWN, area.size.y, Vector2.RIGHT]]
	for i in 4:
		var from: Vector2 = walls[i][0]
		var way: Vector2 = walls[i][1]
		var out: Vector2 = walls[i][3]
		var turn := Basis(Vector3.UP, atan2(out.x, out.y))
		var add := func(title: String, along: float, up: float, off: float, grow: Vector3, tilt := 0.0) -> void:
			var at := from + way * along + out * off
			plan.details.append(thing(title, plan._plot * Vector3(at.x, up, at.y), plan._plot.basis * turn * Basis(Vector3.BACK, tilt), grow))
		var cursor := 0.35
		var ordered: Array = openings[i] + [[walls[i][2] - 0.35, 0.0, "end"]]
		ordered.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		for opening: Array in ordered:
			if opening[2] == "window":
				# 宽的窗一段段钉，每段不一定都有。
				var sheets := maxi(1, roundi(opening[1] / 1.9))
				var each: float = opening[1] / sheets
				for j in sheets:
					if random.randf() < 0.62:
						add.call("scrap_boards", opening[0] + (j + 0.5) * each, 1.55, _OUT + 0.12, Vector3(each / 1.66, 0.92, 1), random.randf_range(-0.05, 0.05))
			var free: float = opening[0] - cursor
			var slots := maxi(1, floori(free / 3.4))
			for j in slots if free > 1.1 else 0:
				var wide := free / slots
				var along := cursor + (j + 0.5) * wide
				var fit := clampf(wide / 2.9, 0.42, 1.0)
				match random.randi_range(0, 6):
					0, 1:
						add.call("scrap_patch_a", along, tall * 0.5, _OUT, Vector3(fit, minf(1.0, fit + 0.25), 1), random.randf_range(-0.05, 0.05))
					2:
						add.call("scrap_patch_b", along, tall * 0.52, _OUT, Vector3(fit, minf(1.0, fit + 0.2), 1), random.randf_range(-0.06, 0.06))
					3:
						add.call("scrap_skull" if random.randf() < 0.6 else "scrap_cross", along, tall * 0.56, _OUT - 0.02, Vector3(fit, fit, 1) * 1.15, random.randf_range(-0.1, 0.1))
						continue
				match random.randi_range(0, 5):
					0, 1:
						add.call("scrap_bags", along, 0.0, _OUT + 0.24, Vector3(minf(1.0, wide / 2.5), 1, 1))
					2:
						if wide > 2.0:
							add.call("scrap_tires", along - 0.2, 0.0, _OUT + 0.5, Vector3.ONE)
			cursor = opening[0] + opening[1]


## 平房加盖的那几层：窗户之间补一两块铁皮。
static func storey(parts: Array, center: Vector2, size: Vector2, y: float, lot: int) -> void:
	var random := _dice(lot)
	for i in 4:
		if random.randf() < 0.3:
			continue
		var axis := i % 2
		var side := -1.0 if i < 2 else 1.0
		var count := floori(size[axis] / 3.0)
		var along := size[axis] * ((random.randi_range(0, count - 1) + 0.5) / count - 0.5)
		var out := side * (size[1 - axis] * 0.5 + 0.18)
		var at := Vector3(center.x + along, y, center.y + out) if axis == 0 else Vector3(center.x + out, y, center.y + along)
		var turn := Basis(Vector3.UP, (0.0 if side > 0.0 else PI) if axis == 0 else side * PI * 0.5)
		parts.append(thing(["scrap_patch_a", "scrap_patch_b", "scrap_boards"][random.randi() % 3], at, turn * Basis(Vector3.BACK, random.randf_range(-0.07, 0.07)), Vector3(0.9, 0.9, 1)))


## 一片屋面上掉了瓦的地方，返回 [左, 右, 第一排, 最后一排]。窟窿里露着黑洞和板条，旁边补着铁皮或者盖着篷布。
static func torn_tiles(parts: Array, random: RandomNumberGenerator, ridge: Vector3, turn: Basis, side: float, long: float, reach: float, rows: int) -> Array:
	var torn: Array = []
	var place := func(x: float, along: float, up: float) -> Vector3:
		return ridge + turn * Vector3(x, up, side * reach * along)
	var half := long * 0.5
	var first := random.randf_range(-0.8, 0.8) * (half - 1.6)
	for i in 2:
		var x: float = first if i == 0 else (first - signf(first) * half * random.randf_range(0.7, 1.0))
		var row := random.randi_range(1, maxi(1, rows - 4))
		var deep := random.randi_range(1, 3)
		var wide := random.randf_range(1.0, 1.9)
		for j in deep + 1:
			# 每排缺口宽窄不一样，边才是犬牙的。
			torn.append([x - wide * random.randf_range(0.6, 1.0), x + wide * random.randf_range(0.6, 1.0), row + j, row + j])
		var middle := (row + (deep + 1) * 0.5) / rows
		var tall := reach * (deep + 0.6) / rows
		parts.append([place.call(x, middle, 0.075), Vector3(wide * 1.05, 0.04, tall * 0.8), _S.BLACK, _S.SLAB, turn])
		for j in 3:
			parts.append([place.call(x + (j - 1) * wide * 0.4, middle, 0.11), Vector3(0.09, 0.05, tall), _S.WOOD, _S.SLAB, turn * Basis(Vector3.UP, random.randf_range(-0.12, 0.12))])
	var cover := -signf(first) * random.randf_range(0.05, 0.35) * half
	if random.randf() < 0.5:
		parts.append(thing("scrap_tarp", place.call(cover, 0.52, 0.20), turn, Vector3(1.1, 1, minf(1.3, reach / 2.9)), _TARPS[random.randi() % 3]))
	else:
		parts.append(thing("scrap_patch_a", place.call(cover, 0.55, 0.20), turn * Basis(Vector3.RIGHT, -PI * 0.5) * Basis(Vector3.BACK, random.randf_range(-0.15, 0.15)), Vector3.ONE * 1.05))
	return torn


## 第 row 排瓦剩下的几段：[左, 右]。
static func runs(torn: Array, row: int, half: float) -> Array[Vector2]:
	var result: Array[Vector2] = []
	var cuts := torn.filter(func(cut: Array) -> bool: return row >= cut[2] and row <= cut[3])
	cuts.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var cursor := -half
	for cut: Array in cuts:
		if cut[0] - cursor > 0.15:
			result.append(Vector2(cursor, cut[0]))
		cursor = maxf(cursor, cut[1])
	if half - cursor > 0.15:
		result.append(Vector2(cursor, half))
	return result


# ---- 楼顶和进不去的楼 ----

## 平顶上有人住过：棚屋、水箱、篷布，沿着边拉一串破布。
static func roof_top(parts: Array, center: Vector2, size: Vector2, y: float, lot: int) -> void:
	var random := _dice(lot)
	var corner := Vector2(-1.0 if random.randf() < 0.5 else 1.0, -1.0 if random.randf() < 0.5 else 1.0)
	var inset := size * 0.5 - Vector2(2.4, 2.1)
	var at := center + corner * inset
	if random.randf() < 0.62:
		parts.append(thing("scrap_hut", Vector3(at.x, y, at.y), Basis(Vector3.UP, 0.0 if corner.y > 0.0 else PI)))
	if random.randf() < 0.45:
		at = center + corner * inset * Vector2(-1, 1)
		parts.append(thing("scrap_tank", Vector3(at.x, y, at.y), Basis(Vector3.UP, random.randf_range(-0.2, 0.2))))
	if random.randf() < 0.55:
		# 两根杆子之间拉的破布条，挨着街的那边。
		var edge := center.y + corner.y * (size.y * 0.5 - 0.1)
		var count := floori(size.x / 4.0)
		for i in count + 1:
			var x := center.x + (i - count * 0.5) * 4.0
			parts.append([Vector3(x, y + 1.0, edge), Vector3(0.09, 2.2, 0.09), _S.DARK_WOOD, _S.SLAB, Vector3(random.randf_range(-5, 5), 0, random.randf_range(-5, 5))])
			if i < count:
				parts.append(thing("scrap_rags", Vector3(x + 2.0, y + 1.95, edge)))


## 所有进不去的楼。放在最后做：打开了底层的那几栋这时候已经抬到二楼。
static func towers(plan: ZonePlan) -> void:
	for facade in plan.facades:
		_tower(plan, facade)


static func _tower(plan: ZonePlan, facade: ZonePlan.Facade) -> void:
	var box := facade.box
	var random := _dice([box.position.snappedf(0.1), plan.index])
	var parts := plan.details
	var corners := Facades.corners_of(facade)
	var holes := Facades.holes(facade)
	var levels := floori(box.size.y / _STOREY + 0.1)
	var grounded := box.position.y < 0.1
	var top := box.end.y + 0.12
	if not facade.broken:
		roof_top(parts, Vector2(box.get_center().x, box.get_center().z), Vector2(box.size.x, box.size.z), top, random.randi())
	else:
		parts.append(thing("scrap_tarp", Vector3(box.get_center().x, top + 1.1, box.get_center().z), Basis(Vector3.UP, random.randf() * TAU) * Basis(Vector3.RIGHT, 0.25), Vector3(1.7, 1.5, 1.7), _TARPS[random.randi() % 3]))
	for i in 4:
		var from := corners[i]
		var way := (corners[(i + 1) % 4] - from).normalized()
		var long := from.distance_to(corners[(i + 1) % 4])
		var turn := Basis(Vector3(way.x, 0, way.y), Vector3.UP, Vector3(-way.y, 0, way.x))
		var columns := maxi(1, floori((long - 1.0) / 2.7))
		var wide := (long - 1.0) / columns
		var hole := holes[i]
		var add := func(title: String, along: float, up: float, off: float, grow := Vector3.ONE, tilt := 0.0, tint := Color.WHITE) -> void:
			var at := from + way * along
			parts.append(thing(title, Vector3(at.x, box.position.y + up, at.y) + turn.z * off, turn * Basis(Vector3.BACK, tilt), grow, tint))
		if hole.z > 0.0:
			var floor_line := floorf(hole.y / _STOREY) * _STOREY + 0.08
			add.call("scrap_slab", hole.x, floor_line, 0.28, Vector3(hole.z * 0.56, 1, 0.9))
			if grounded:
				for j in 4:
					var at := from + way * (hole.x + random.randf_range(-1.6, 1.6))
					var chunk := Vector3(random.randf_range(0.4, 1.1), random.randf_range(0.25, 0.5), random.randf_range(0.4, 0.8))
					parts.append([Vector3(at.x, 0.14, at.y) + turn.z * random.randf_range(0.3, 0.9), chunk, _S.CONCRETE.darkened(random.randf() * 0.3), _S.SLAB, turn * Basis.from_euler(Vector3(random.randf_range(-0.4, 0.4), random.randf() * PI, random.randf_range(-0.4, 0.4)))])
		elif levels >= 3 and random.randf() < 0.24:
			add.call("scrap_scaffold", random.randf_range(0.3, 0.7) * long, _STOREY + 0.25, 0.05, Vector3.ONE, 0.0, _TARPS[random.randi() % 3])
		# 窗户上补的铁皮和木板。
		for j in random.randi_range(1, 2):
			var level := random.randi_range(1 if facade.shops else 0, maxi(1, levels - 1))
			var along := 0.5 + (random.randi_range(0, columns - 1) + 0.5) * wide
			var up := level * _STOREY + 1.6
			if hole.z > 0.0 and Vector2(along - hole.x, up - hole.y).length() < hole.z + 1.4:
				continue
			var title: String = ["scrap_patch_a", "scrap_patch_b", "scrap_boards", "scrap_boards"][random.randi() % 4]
			add.call(title, along, up, 0.27, Vector3(0.95, 0.92, 1), random.randf_range(-0.07, 0.07))
		if grounded and not facade.shops and random.randf() < 0.6:
			add.call(["scrap_bags", "scrap_stakes", "scrap_tires"][random.randi() % 3], random.randf_range(0.2, 0.8) * long, 0.0, 0.5)
		elif grounded and random.randf() < 0.5:
			add.call("scrap_skull" if random.randf() < 0.6 else "scrap_cross", 0.5 + (random.randi_range(0, columns - 1) + 0.5) * wide, 1.35, 0.03, Vector3(1.1, 1.1, 1), random.randf_range(-0.1, 0.1))
