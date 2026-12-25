class_name RideModels
extends RefCounted
## 自己的车长什么样。车身有长有短、楼层有多有少，所以模型拆成车头、一节节车身和车尾，在这里按长度拼起来；
## 模型由 tools/art/rides.py 生成。尺寸都以 Catalog.body_boxes 为准，这里只管外形，不管碰撞。

const _SIDES: Array[float] = [-1.0, 1.0]
## 车头接到哪儿为止、一节车身大约多长、轮子多大、前后轮轴离车头车尾多远。
const _BODIES: Dictionary[String, Dictionary] = {
	"taxi": {"name": "hut", "seam": -2.2, "bay": 1.25, "tail": 0.14, "wheel": 0.50, "wide": 0.42, "front": 0.42, "back": 0.80},
	"van": {"name": "van", "seam": -1.0, "bay": 0.95, "tail": 0.40, "wheel": 0.60, "wide": 0.46, "front": 0.85, "back": 0.80},
	"fire": {"name": "fire", "seam": -1.34, "bay": 0.95, "tail": 0.40, "wheel": 0.72, "wide": 0.54, "front": 0.95, "back": 0.90},
}
## 战旗的颜色。
const _BANNER := Color(0.46, 0.11, 0.08)
## 楼层的模型按这个半宽和高度做的，别的车照比例拉。
const _LOFT := Vector2(1.23, 2.16)


## 能住人的车，从车头到车尾的全部零件。
static func shell(build: CarBuild) -> Array:
	var boxes := Catalog.body_boxes(build.body, build.rows(), build.storeys())
	var low := boxes[0]
	var high := boxes[1]
	var info := _BODIES[build.body]
	var paint: Color = Catalog.PAINTS[build.paint]["color"]
	var half: float = Catalog.BODIES[build.body]["half"]
	var seam: float = info["seam"]
	var back := low.end.z
	var tail: float = info["tail"]
	var title: String = "cab_" + info["name"]
	var parts: Array = []
	_add(parts, title, Vector3.ZERO, paint)
	var bays := _bays(parts, title + "_bay", seam, back - tail, info["bay"], 0.0, paint)
	_add(parts, title + "_tail", Vector3(0, 0, back - tail), paint)
	if build.body == "taxi" and build.car_level >= 3:
		for z in bays:
			_add(parts, "cab_hut_plate", Vector3(0, 0, z), paint, Vector3(1, 1, bays[1] - bays[0] if bays.size() > 1 else 1.0))
	parts.append([Vector3(0, low.position.y + 0.02, (low.position.z + back) * 0.5 + 0.2), Vector3(half * 2 - 0.4, 0.20, back - low.position.z - 0.9), Shapes.DARK_STEEL, Shapes.SLAB])
	_wheels(parts, build, low, half, paint)
	_loft(parts, boxes, half, paint)
	_dress(parts, build, boxes, half, paint)
	_punk(parts, build, boxes, half, bays, info)
	return parts


## 几节车身，返回每节从哪里开始。
static func _bays(parts: Array, title: String, from: float, to: float, long: float, up: float, paint: Color, grow := Vector3.ONE) -> Array[float]:
	var count := maxi(1, roundi((to - from) / long))
	var step := (to - from) / count
	var starts: Array[float] = []
	for i in count:
		starts.append(from + step * i)
		_add(parts, title, Vector3(0, up, starts[i]), paint, Vector3(grow.x, grow.y, step))
	return starts


static func _wheels(parts: Array, build: CarBuild, low: AABB, half: float, paint: Color) -> void:
	var info := _BODIES[build.body]
	var radius: float = info["wheel"] + (0.06 if build.levels["suspension"] > 0 else 0.0)
	var wide: float = info["wide"]
	var axles: Array[float] = [low.position.z + info["front"], low.end.z - info["back"]]
	if build.body == "fire":
		axles.append(axles[1] - radius * 2.0 - 0.12)
	for z in axles:
		for side in _SIDES:
			var x := side * (half + 0.02) if build.body != "taxi" or z > 0.0 else side * (half - 0.10)
			parts.append([Vector3(x, radius, z), Vector3(wide, radius * 2, radius * 2), paint, "rig_wheel", Vector3(0, 0.0 if side > 0.0 else 180.0, 0)])
			# 小屋的前轮在车头自带的翼子板底下。
			if build.body != "taxi" or z > 0.0:
				var arch := Sculpts.mesh("rig_flare").get_aabb()
				var turn := Basis(Vector3.UP, 0.0 if side > 0.0 else PI)
				var grow := Vector3(wide / 0.40, radius * 1.02, radius * 1.02)
				parts.append([Vector3(x + side * 0.02, radius, z) + turn * (arch.get_center() * grow), arch.size * grow, paint, "rig_flare", turn])


## 加盖的楼层，一层一层往上。
static func _loft(parts: Array, boxes: Array[AABB], half: float, paint: Color) -> void:
	for i in range(2, boxes.size()):
		var box := boxes[i]
		var grow := Vector3(half / _LOFT.x, box.size.y / _LOFT.y, 1.0)
		_add(parts, "cab_loft_nose", Vector3(0, box.position.y, box.position.z), paint, grow)
		_bays(parts, "cab_loft_bay", box.position.z + 0.9, box.end.z - 0.4, 1.05, box.position.y, paint, grow)
		_add(parts, "cab_loft_tail", Vector3(0, box.position.y, box.end.z - 0.4), paint, grow)


## 让车拉风的那些：顶灯、排气管、防撞杠、行李架和小旗子。
static func _dress(parts: Array, build: CarBuild, boxes: Array[AABB], half: float, paint: Color) -> void:
	var low := boxes[0]
	var roof := boxes[-1]
	var top := roof.end.y
	var front := low.position.z
	_add(parts, "cab_lamps", Vector3(0, top + (0.06 if build.body == "taxi" else 0.0), roof.position.z + (0.12 if boxes.size() == 2 else 0.42)), paint, Vector3(half * 0.84, 1.1, 1.1))
	if not build.mounted.has("nose"):
		match build.body:
			"fire":
				_add(parts, "cab_plough", Vector3(0, 0.16, front - 0.42), paint)
			"van":
				_add(parts, "cab_bull", Vector3(0, 0.42, front - 0.36), paint, Vector3(1.10, 0.92, 1.0))
	# 排气管从车头后面一直顶到车顶上面。
	if build.body != "taxi":
		var at := front + 3.0
		for side in _SIDES:
			var foot := 0.72
			_add(parts, "cab_stack", Vector3(side * (half + 0.17), foot, at), paint, Vector3(1.1, (top + 0.20 - foot) / 2.2, 1.1))
	# 行李架贴着车顶两边，中间留给炮台。
	var from := roof.position.z + (1.5 if boxes.size() == 2 and build.body != "taxi" else 1.1)
	var count := floori(roof.end.z - 0.25 - from)
	var edge := half - (0.06 if build.body == "taxi" else 0.36)
	for side in _SIDES:
		for i in count:
			var z := from + i + 0.5
			_beside(parts, "rig_rack", Vector3(side * edge, top, z), side, paint)
			if build.body != "taxi" and (i + int(side > 0.0)) % 2 == 0:
				_beside(parts, "rig_load_a" if (i + int(side > 0.0)) % 4 == 0 else "rig_load_b", Vector3(side * (edge - 0.17), top + 0.02, z), side, paint)
	_add(parts, "cab_flag", Vector3(half - 0.16, top, roof.end.z - 0.16), paint)


## 废土朋克的那一层，都焊在原来的车身外面：尖刺、补丁装甲、牛头骨、铁丝网、油桶、破战旗。车越大挂得越多。
static func _punk(parts: Array, build: CarBuild, boxes: Array[AABB], half: float, bays: Array[float], info: Dictionary) -> void:
	var low := boxes[0]
	var roof := boxes[-1]
	var top := roof.end.y
	var front := low.position.z
	var back := low.end.z
	var hut := build.body == "taxi"
	# 车壳比碰撞的方块宽，零件都焊在壳子外面。
	var skin := Sculpts.mesh("cab_" + info["name"] + "_bay").get_aabb().end.x
	# 前后轮之间，裙边上一排尖刺。
	var radius: float = info["wheel"]
	var from: float = (low.position.z + info["front"] + radius + 0.12) if not hut else -1.9
	var to: float = back - info["back"] - radius - 0.12 - (radius * 2.0 + 0.12 if build.body == "fire" else 0.0)
	var count := maxi(1, roundi(to - from))
	for side in _SIDES:
		for i in count:
			_along(parts, "cab_punk_spikes", side, Vector3(skin - 0.02, low.position.y + 0.20, from + (to - from) / count * i), (to - from) / count)
	# 每隔一两节车身焊一块补丁，左右错开，留出漆面。
	var step := bays[1] - bays[0] if bays.size() > 1 else 1.0
	for i in bays.size():
		for side in _SIDES:
			var pick := (i * 2 + int(side > 0.0) * 3) % 5
			if pick == 0:
				_along(parts, "cab_punk_plate_a", side, Vector3(skin + 0.01, low.position.y + 0.74, bays[i]), step * 0.96)
			elif pick == 3:
				_along(parts, "cab_punk_plate_b", side, Vector3(skin + 0.01, low.position.y + (1.62 if not hut else 1.40), bays[i]), step * 0.96)
	# 车头：牛头骨和一根带獠牙的破拆梁。
	if not build.mounted.has("nose"):
		match build.body:
			"taxi":
				_add(parts, "cab_punk_ram", Vector3(0, 0.56, front - 0.22), Color.WHITE, Vector3(0.86, 1, 0.9))
				_add(parts, "cab_punk_skull", Vector3(0, 1.10, front - 0.10), Color.WHITE, Vector3.ONE * 0.95)
			"van":
				_add(parts, "cab_punk_ram", Vector3(0, 0.52, front - 0.52), Color.WHITE, Vector3(1.10, 1.15, 1.0))
				_add(parts, "cab_punk_skull", Vector3(0, 1.42, front - 0.16), Color.WHITE, Vector3.ONE * 1.15)
			"fire":
				_add(parts, "cab_punk_chain", Vector3(0, 1.30, front - 0.62), Color.WHITE, Vector3.ONE * 1.35)
	if build.body == "fire":
		_add(parts, "cab_punk_skull", Vector3(0, 1.72, front - 0.14), Color.WHITE, Vector3.ONE * 1.45)
	# 车顶边上滚着铁丝网。
	var start := roof.position.z + (1.5 if boxes.size() == 2 and not hut else 1.1)
	var runs := maxi(1, floori(roof.end.z - 0.5 - start))
	for side in _SIDES:
		for i in runs:
			_along(parts, "cab_punk_wire", side, Vector3(half - 0.02, top + (0.02 if hut else 0.0), start + i), 1.0)
	# 加盖的楼层，墙根垂着一圈破布，有几扇窗焊死了。
	var loft := Sculpts.mesh("cab_loft_bay").get_aabb().end.x * half / _LOFT.x
	for i in range(2, boxes.size()):
		var box := boxes[i]
		var strips := maxi(1, floori(box.size.z - 1.2))
		for side in _SIDES:
			for j in strips:
				if (j + int(side > 0.0)) % 2 == 0:
					_along(parts, "cab_punk_rags", side, Vector3(half + 0.04, box.position.y + 0.12, box.position.z + 0.9 + j), 1.0)
				if (j * 2 + i + int(side > 0.0) * 3) % 7 == 1:
					_along(parts, ["cab_punk_plate_a", "cab_punk_plate_b"][(j + i) % 2], side, Vector3(loft, box.position.y + box.size.y * 0.52, box.position.z + 0.9 + j), 1.05)
	# 车尾两边：备胎和油桶，挂了侧面的武器就让开。
	var rear := back - 1.12
	if not hut:
		if not build.mounted.has("right"):
			_along(parts, "cab_punk_tire", 1.0, Vector3(skin, low.position.y + 1.35, rear), 1.0)
		if not build.mounted.has("left"):
			_along(parts, "cab_punk_barrel", -1.0, Vector3(skin, low.position.y + 1.30, rear), 1.0)
	else:
		_along(parts, "cab_punk_barrel", -1.0, Vector3(skin, low.position.y + 0.75, rear), 1.0)
	_add(parts, "cab_punk_banner", Vector3(-half + 0.20, top, roof.end.z - 0.75), _BANNER, Vector3.ONE * (1.0 if hut else 1.2))


## 骨架车上的：车头牛头骨、两边尖刺和破布、车尾战旗。
static func buggy_punk() -> Array:
	var parts: Array = []
	_add(parts, "cab_punk_skull", Vector3(0, 0.92, -2.42), Color.WHITE, Vector3.ONE * 0.85)
	for side in _SIDES:
		_along(parts, "cab_punk_spikes", side, Vector3(0.80, 0.42, -1.15), 1.0)
		_along(parts, "cab_punk_spikes", side, Vector3(0.80, 0.42, -0.10), 1.0)
	_add(parts, "cab_punk_banner", Vector3(-0.45, 1.55, 1.10), _BANNER, Vector3.ONE * 0.8)
	return parts


## 贴在车身两侧的东西，at 按右边写：x 是离中线多远，z 是前端；左边的转个身。
static func _along(parts: Array, title: String, side: float, at: Vector3, long: float) -> void:
	var box := Sculpts.mesh(title).get_aabb()
	# cab_ 开头的模型烘的时候左右翻过，所以模型朝外的是 -X。
	var turn := Basis(Vector3.UP, PI if side > 0.0 else 0.0)
	var root := Vector3(at.x * side, at.y, at.z + (long if side > 0.0 else 0.0))
	parts.append([root + turn * (box.get_center() * Vector3(1, 1, long)), box.size * Vector3(1, 1, long), Color.WHITE, title, turn])


## 放在车顶边上的东西，side 是哪一边，朝里的那面转过来。
static func _beside(parts: Array, title: String, at: Vector3, side: float, paint: Color) -> void:
	var box := Sculpts.mesh(title).get_aabb()
	var center := Vector3(0, box.get_center().y, 0)
	parts.append([at + center, box.size, paint, title, Basis(Vector3.UP, 0.0 if side > 0.0 else PI)])


## 把一件模型放进列表，at 是模型原点的位置，grow 是拉伸几倍。
static func _add(parts: Array, title: String, at: Vector3, paint: Color, grow := Vector3.ONE) -> void:
	var box := Sculpts.mesh(title).get_aabb()
	parts.append([at + box.get_center() * grow, box.size * grow, paint, title])
