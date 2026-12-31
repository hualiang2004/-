extends SceneTree
## 画全图地面的底图 assets/world/ground.png：土路、草的疏密、裸土，还有平地的起伏。
## 用法：godot --headless --path . --script res://tools/bake_ground.gd，再跑一次 --import。改了平面图、马路或水岸都要重画。
## 先按全平的地把每一格摆好，看哪些地方必须是平的，再往剩下的地方加起伏、找土路怎么走。

## 每种地貌的平地起伏多高，没写的是平的。
const _SWELL: Dictionary[String, float] = {"F": 4.4, "N": 4.2, "B": 3.6, "D": 3.2, "L": 2.6, "S": 3.8, "M": 2.2, "Q": 2.0, "X": 4.6, "R": 1.4, "J": 3.0, "W": 1.1}
## 草铺开多少，越大越满，中间露出的土越少。
const _LUSH: Dictionary[String, float] = {"C": 0.75, "F": 1.15, "N": 1.2, "B": 1.1, "D": 0.24, "L": 1.25, "S": 0.9, "M": 0.32, "Q": 0.28, "X": 0.12, "R": 0.75, "J": Steppe.LUSH, "W": 0.95}
## 离马路中线这么近的地方是平的，好停车、扎营；再往外多远起伏才长到头，每米最多抬多少。
const _VERGE := 14.0
const _RISE := 26.0
const _STEEP := 0.24
## 第一次守车前后待的那一格整格是平的。
const _FLAT: Array[Vector2i] = [Vector2i(2, 4)]
## 找路时两米一格。
const _GRID := 2
const _FAR := 60.0

var _corner := WorldMap.bounds().position
var _wide := int(WorldMap.bounds().size.x)
var _deep := int(WorldMap.bounds().size.y)
## 离必须平的地方、离房子和踩秃的地方、离土路的边多远。
var _level := PackedFloat32Array()
var _yard := PackedFloat32Array()
var _off := PackedFloat32Array()
var _plans: Array[ZonePlan] = []
var _map := AStarGrid2D.new()


func _initialize() -> void:
	Ground.raw = true
	Landscape.warm_up()
	var began := Time.get_ticks_msec()
	for index in WorldMap.count():
		_plans.append(ZonePlan.new(index))
	for field: PackedFloat32Array in [_level, _yard, _off]:
		field.resize(_wide * _deep)
		field.fill(_FAR)
	_mark_flat()
	_spread(_level)
	_spread(_yard)
	_lay_tracks()
	var ups := _raise()
	var image := Image.create(_wide, _deep, false, Image.FORMAT_RGBA8)
	for y in _deep:
		for x in _wide:
			var key := y * _wide + x
			var at := _corner + Vector2(x + 0.5, y + 0.5)
			var lush := _blend(at, _LUSH, 7.0) - smoothstep(5.0, 0.5, _yard[key]) * 0.9
			if WorldMap.arms(WorldMap.index_at(Vector3(at.x, 0, at.y))) != 0:
				lush -= smoothstep(11.0, 5.5, WorldMap.road_distance(Vector3(at.x, 0, at.y))) * 0.45
			var here := Ground.paint(at, lush, _read(_off, at + Ground.bend(at)))
			image.set_pixel(x, y, Color(here.r, here.g, here.b, ups[key] / Ground.TALL))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Ground.PICTURE.get_base_dir()))
	image.save_png(ProjectSettings.globalize_path(Ground.PICTURE))
	print("底图画好了，%d 秒，起伏最高 %.1f 米" % [(Time.get_ticks_msec() - began) / 1000, Array(ups).max()])
	quit()


# ---- 哪里必须是平的 ----

func _mark_flat() -> void:
	for y in _deep:
		for x in _wide:
			var at := _corner + Vector2(x + 0.5, y + 0.5)
			var index := WorldMap.index_at(Vector3(at.x, 0, at.y))
			if WorldMap.land(index) == "C" or WorldMap.cell(index) in _FLAT or Steppe.rolls(index) or Water.depth(at) > -3.0 \
					or WorldMap.beyond(at) > 0.0 or x < 4 or y < 4 or x >= _wide - 4 or y >= _deep - 4 \
					or WorldMap.arms(index) != 0 and WorldMap.road_distance(Vector3(at.x, 0, at.y)) < _VERGE:
				_level[y * _wide + x] = 0.0
	for id in WorldMap.LANDMARKS:
		_ring(WorldMap.LANDMARKS[id], 6.0)
	for id in WorldMap.LAIRS:
		_ring(WorldMap.LAIRS[id], 22.0)
	for house in Steppe.HOUSES:
		_stamp(_yard, Rect2(house[0] - Vector2(6, 6), Vector2(12, 12)))
	for plan in _plans:
		for wall in plan.walls:
			# 石头跟着地面抬，不用垫平。
			if wall.shape != Shapes.BALL:
				_box(plan, wall.box)
		for block in plan.decor:
			_box(plan, block.box)
		for facade in plan.facades:
			_box(plan, facade.box)
		for part: Array in plan.details:
			var size: Vector3 = part[1]
			var wide := maxf(size.x, size.z) * 0.5
			if size.y < 40.0 and plan.mound(Vector2(part[0].x, part[0].z)) <= 0.0:
				_stamp(_level, Rect2(part[0].x - wide, part[0].z - wide, wide * 2.0, wide * 2.0))
		for roof in plan.roofs:
			_box(plan, roof.pose * roof.box)
		for crop in plan.crops:
			_stamp(_level, crop)
		for cap in plan.caps:
			_stamp(_level, cap)
		for bare in plan.trodden:
			if plan.mound(Vector2(bare.x, bare.y)) <= 0.0:
				_ring(Vector3(bare.x, 0, bare.y), bare.z)
				_stamp(_yard, Rect2(bare.x - bare.z * 0.7, bare.y - bare.z * 0.7, bare.z * 1.4, bare.z * 1.4))
		for reed in plan.reeds:
			_ring(reed.origin, 1.0)
		for mark in plan.marks:
			for point in mark.points:
				_ring(point, 1.0)
		for spot in plan.spots:
			var area := spot.area()
			if not Lands.TREES.has(spot.prop) and maxf(area.size.x, area.size.y) > 3.0 and spot.position.y <= 0.0:
				_stamp(_level, area)
		for hill in plan.hills:
			# 山脊和大山立在平地上。
			if hill.kind == Hill.Kind.RIDGE or hill is Peak or hill is Mire.Pad:
				var reach := hill.reach()
				for y in range(-ceili(reach), ceili(reach), 2):
					for x in range(-ceili(reach), ceili(reach), 2):
						var at := hill.middle + Vector2(x, y)
						if hill.lift(at) > 0.0:
							_stamp(_level, Rect2(at, Vector2.ONE * 2.0))


## 房子一类的：底下是平的，四周踩秃了。山上的不算。
func _box(plan: ZonePlan, box: AABB) -> void:
	var area := Rect2(box.position.x, box.position.z, box.size.x, box.size.z)
	if plan.mound(area.get_center()) <= 0.0:
		_stamp(_level, area)
		_stamp(_yard, area)


func _ring(at: Vector3, radius: float) -> void:
	_stamp(_level, Rect2(at.x - radius, at.z - radius, radius * 2.0, radius * 2.0))


func _stamp(field: PackedFloat32Array, area: Rect2) -> void:
	var local := Rect2(area.position - _corner, area.size)
	for y in range(maxi(0, floori(local.position.y)), mini(_deep, ceili(local.end.y) + 1)):
		for x in range(maxi(0, floori(local.position.x)), mini(_wide, ceili(local.end.x) + 1)):
			field[y * _wide + x] = 0.0


## 从 0 的地方往外量距离，来回扫两遍，差一点点没关系。
func _spread(field: PackedFloat32Array) -> void:
	for back: bool in [false, true]:
		var way := -1 if back else 1
		for j in _deep:
			var y := _deep - 1 - j if back else j
			for i in _wide:
				var x := _wide - 1 - i if back else i
				var key := y * _wide + x
				var best := field[key]
				if best <= 0.0:
					continue
				var side := x - way >= 0 and x - way < _wide
				if side:
					best = minf(best, field[key - way] + 1.0)
				if y - way >= 0 and y - way < _deep:
					var up := key - way * _wide
					best = minf(best, field[up] + 1.0)
					if side:
						best = minf(best, field[up - way] + 1.414)
					if x + way >= 0 and x + way < _wide:
						best = minf(best, field[up + way] + 1.414)
				field[key] = best


func _read(field: PackedFloat32Array, at: Vector2) -> float:
	var local := (at - _corner - Vector2.ONE * 0.5).clamp(Vector2.ZERO, Vector2(_wide - 1.01, _deep - 1.01))
	var x := int(local.x)
	var y := int(local.y)
	var key := y * _wide + x
	return lerpf(lerpf(field[key], field[key + 1], local.x - x), lerpf(field[key + _wide], field[key + _wide + 1], local.x - x), local.y - y)


## 各种地貌的一个数，边界弯弯曲曲，soft 米以内慢慢过渡。
func _blend(at: Vector2, table: Dictionary[String, float], soft: float) -> float:
	at += Ground.bend(at * 0.7) * 3.0
	var grid := (at - _corner) / WorldMap.CELL - Vector2.ONE * 0.5
	var low := grid.floor()
	var share := Vector2(smoothstep(-soft, soft, (grid.x - low.x - 0.5) * WorldMap.CELL.x), smoothstep(-soft, soft, (grid.y - low.y - 0.5) * WorldMap.CELL.y))
	var value := func(x: int, y: int) -> float:
		var cell := Vector2i(low) + Vector2i(x, y) + WorldMap.LOW
		return table.get(WorldMap.land(WorldMap.index_of(cell)), 0.0)
	return lerpf(lerpf(value.call(0, 0), value.call(1, 0), share.x), lerpf(value.call(0, 1), value.call(1, 1), share.x), share.y)


# ---- 起伏 ----

func _raise() -> PackedFloat32Array:
	var broad := FastNoiseLite.new()
	broad.seed = 58
	broad.frequency = 0.0095
	broad.fractal_octaves = 2
	broad.fractal_gain = 0.35
	var ups := PackedFloat32Array()
	ups.resize(_wide * _deep)
	for y in _deep:
		for x in _wide:
			var key := y * _wide + x
			var free := _level[key] - 2.0
			if free <= 0.0:
				continue
			var at := _corner + Vector2(x + 0.5, y + 0.5)
			# 低处和高处都拉平，中间才是坡：平的地方多，好扎营，看着也缓。
			var up := _blend(at, _SWELL, 50.0) * (0.06 + 0.9 * smoothstep(-0.22, 0.34, broad.get_noise_2dv(at)) + broad.get_noise_2dv(at * 4.0) * 0.02)
			ups[key] = minf(up * smoothstep(0.0, _RISE, free), free * _STEEP)
	_bed_hills(ups)
	return ups


## 每座土坡底下垫成一样高，不然坡会更陡，走不上去。坡和坡之间按远近匀开。
func _bed_hills(ups: PackedFloat32Array) -> void:
	const SKIRT := 16.0
	var hills: Array[Hill] = []
	for plan in _plans:
		hills.append_array(plan.hills.filter(func(hill: Hill) -> bool: return hill.kind != Hill.Kind.RIDGE and not hill is Peak and not hill is Steppe.Swell and not hill is Mire.Pad))
	var levels: Array[float] = []
	for hill in hills:
		var level := _read(ups, hill.middle)
		for i in 24:
			level = minf(level, maxf(0.0, _read(_level, hill.middle + Vector2.from_angle(TAU * i / 24.0) * (hill.reach() + 1.0)) - 2.0) * _STEEP)
		levels.append(level)
	# 挨着的两座坡，底不能差太多。
	for again in 6:
		for i in hills.size():
			for j in hills.size():
				if i != j:
					levels[i] = minf(levels[i], levels[j] + maxf(1.0, hills[i].middle.distance_to(hills[j].middle) - hills[i].reach() - hills[j].reach()) * _STEEP)
	var pull := PackedFloat32Array()
	var weight := PackedFloat32Array()
	for field: PackedFloat32Array in [pull, weight]:
		field.resize(ups.size())
	for i in hills.size():
		var reach := hills[i].reach() + 1.0
		var from := hills[i].middle - _corner - Vector2.ONE * (reach + SKIRT)
		var to := from + Vector2.ONE * (reach + SKIRT) * 2.0
		for y in range(maxi(0, floori(from.y)), mini(_deep, ceili(to.y))):
			for x in range(maxi(0, floori(from.x)), mini(_wide, ceili(to.x))):
				var out := maxf(0.0, (_corner + Vector2(x + 0.5, y + 0.5)).distance_to(hills[i].middle) - reach)
				if out < SKIRT:
					var share := pow(1.0 - out / SKIRT, 2.0) / (out + 0.002)
					pull[y * _wide + x] += share * levels[i]
					weight[y * _wide + x] += share
	for key in ups.size():
		if weight[key] > 0.0:
			ups[key] = minf((pull[key] + ups[key] / SKIRT) / (weight[key] + 1.0 / SKIRT), maxf(0.0, _level[key] - 2.0) * _STEEP)


# ---- 土路 ----

## 从马路通到屋门口、小景点、首领地盘和山脚的土路，绕开树、石头、水和陡坡，走过的地方别的路也愿意走。
func _lay_tracks() -> void:
	_map.region = Rect2i(0, 0, _wide / _GRID, _deep / _GRID)
	_map.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_map.update()
	for y in _map.region.size.y:
		for x in _map.region.size.x:
			var at := _corner + Vector2(x + 0.5, y + 0.5) * _GRID
			# 有的地方难走一点，路才会弯。
			_map.set_point_weight_scale(Vector2i(x, y), 1.0 + absf(Ground.patch.get_noise_2dv(at * 1.7)) * 7.0)
			if Water.depth(at) > -3.0:
				_map.set_point_solid(Vector2i(x, y))
	for plan in _plans:
		for wall in plan.walls:
			_block(Rect2(wall.box.position.x, wall.box.position.z, wall.box.size.x, wall.box.size.z).grow(1.2))
		for spot in plan.spots:
			_block(spot.foot().grow(1.4))
		for crop in plan.crops:
			_block(crop.grow(1.0))
		for hill in plan.hills:
			if not hill is Steppe.Swell:
				_climb(hill)
	for plan in _plans:
		if WorldMap.land(plan.index) == "C" or Steppe.rolls(plan.index):
			continue
		for goal in _goals(plan):
			var road := WorldMap.toward_road(goal)
			if road.distance_to(goal) > 8.5:
				_walk(road, goal)
	for line in Steppe._tracks:
		_trace(line[1])


func _goals(plan: ZonePlan) -> Array[Vector2]:
	var result: Array[Vector2] = []
	for roof in plan.roofs:
		var center := roof.box.get_center()
		var door := roof.pose * Vector3(center.x, 0, roof.box.end.z + 2.0)
		if roof.closed and plan.mound(Vector2(door.x, door.z)) <= 0.0:
			result.append(Vector2(door.x, door.z))
	for id in WorldMap.LAIRS:
		if WorldMap.index_at(WorldMap.LAIRS[id]) == plan.index:
			result.append(Vector2(WorldMap.LAIRS[id].x, WorldMap.LAIRS[id].z))
	for site: Array in Sights.WHERE.get(WorldMap.cell(plan.index), []) + ZonePlan.SITES.get(WorldMap.cell(plan.index), []):
		result.append(Vector2(plan.origin.x + site[1], plan.origin.z + site[2]))
	if WorldMap.index_at(Vector3(Yard.FOOT.x, 0, Yard.FOOT.y)) == plan.index:
		result.append(Yard.FOOT)
	for hill in plan.hills:
		if hill is Peak:
			result.append(Vector2(hill.trail[0].x, hill.trail[0].z))
	return result


func _slot(at: Vector2) -> Vector2i:
	return Vector2i(((at - _corner) / _GRID).floor()).clamp(Vector2i.ZERO, _map.region.size - Vector2i.ONE)


func _block(area: Rect2) -> void:
	var a := _slot(area.position)
	var b := _slot(area.end)
	for y in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			_map.set_point_solid(Vector2i(x, y))


func _climb(hill: Hill) -> void:
	var a := _slot(hill.middle - Vector2.ONE * hill.reach())
	var b := _slot(hill.middle + Vector2.ONE * hill.reach())
	for y in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			if hill.lift(_corner + Vector2(x + 0.5, y + 0.5) * _GRID) > 0.3:
				_map.set_point_solid(Vector2i(x, y))


func _walk(from: Vector2, to: Vector2) -> void:
	# 两头常被东西占着，找旁边最近的空地。
	var ends: Array[Vector2i] = []
	for at: Vector2 in [from, to]:
		var best := Vector2i(-1, -1)
		for i in 200:
			var slot := _slot(at + Vector2.from_angle(i * 2.4) * sqrt(i) * 1.0)
			if not _map.is_point_solid(slot):
				best = slot
				break
		if best.x < 0:
			return
		ends.append(best)
	var slots := _map.get_id_path(ends[0], ends[1])
	if slots.size() < 4:
		return
	var points := PackedVector2Array()
	for slot in slots:
		points.append(_corner + (Vector2(slot) + Vector2.ONE * 0.5) * _GRID)
		_map.set_point_weight_scale(slot, 0.6)
	for round_ in 5:
		var smooth := points.duplicate()
		for i in range(1, points.size() - 1):
			smooth[i] = (points[i - 1] + points[i] * 2.0 + points[i + 1]) * 0.25
		points = smooth
	var line := PackedVector3Array()
	for i in points.size():
		line.append(Vector3(points[i].x, points[i].y, 2.7 + Ground.patch.get_noise_2dv(points[i] * 3.0) * 1.6))
	_trace(line)


func _trace(line: PackedVector3Array) -> void:
	const REACH := 8.0
	for i in line.size() - 1:
		var a := Vector2(line[i].x, line[i].y)
		var b := Vector2(line[i + 1].x, line[i + 1].y)
		if a == b:
			continue
		var box := Rect2(a, Vector2.ZERO).expand(b).grow(REACH)
		box.position -= _corner
		for y in range(maxi(0, floori(box.position.y)), mini(_deep, ceili(box.end.y))):
			for x in range(maxi(0, floori(box.position.x)), mini(_wide, ceili(box.end.x))):
				var at := _corner + Vector2(x + 0.5, y + 0.5)
				var t := clampf((at - a).dot(b - a) / a.distance_squared_to(b), 0.0, 1.0)
				var key := y * _wide + x
				_off[key] = minf(_off[key], at.distance_to(a.lerp(b, t)) - lerpf(line[i].z, line[i + 1].z, t) * 0.5)
