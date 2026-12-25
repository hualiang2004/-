extends SceneTree
## 树、灌木和石头，全部现捏，存到 assets/models。枝干是实心的，叶子是一张张叶簇画片（tools/art/leaves.py）：
## godot --headless --path . --script res://tools/bake_plants.gd -- [名字…]
## 大小和原来的模型一模一样，摆放、碰撞都不用动。改完要重跑 tools/render_far_trees.gd。

## 每样东西的外框（位置、大小）和做法。tones 从里到外、从下到上。
const _PLANTS: Dictionary[String, Dictionary] = {
	"pine_a": {"box": [-2.45, -0.24, -2.48, 4.94, 7.32, 4.54], "make": "fir", "tiers": 4, "tones": ["3a5846", "54785a", "86a468"], "bark": "5a4a3e"},
	"pine_b": {"box": [-3.04, -0.25, -2.83, 6.01, 7.75, 5.48], "make": "fir", "tiers": 5, "tones": ["385644", "567c58", "8ca868"], "bark": "5a4a3e"},
	"pine_c": {"box": [-2.99, -0.24, -3.78, 6.42, 8.72, 6.22], "make": "fir", "tiers": 5, "tones": ["3c5c48", "5e825c", "96ac6c"], "bark": "5e4e42"},
	"snow_a": {"box": [-2.45, -0.24, -2.48, 4.94, 7.32, 4.54], "make": "fir", "tiers": 4, "tones": ["31586e", "3f7080", "5b8c92"], "bark": "54423e", "cap": "eef4fa"},
	"snow_b": {"box": [-2.99, -0.24, -3.78, 6.42, 8.72, 6.22], "make": "fir", "tiers": 5, "tones": ["2e5268", "3d6c7c", "588890"], "bark": "54423e", "cap": "eef4fa"},
	"tree_a": {"box": [-2.7, -0.21, -2.7, 5.4, 7.6, 5.4], "make": "round", "puffs": 9, "tones": ["2c4628", "4e7034", "86a04a"], "bark": "5a4436"},
	"tree_b": {"box": [-2.5, -0.24, -2.4, 5.0, 6.7, 4.9], "make": "round", "puffs": 8, "tones": ["384c26", "627a34", "a0a44e"], "bark": "5e4838"},
	"birch_a": {"box": [-2.47, -0.06, -2.6, 4.74, 8.34, 5.0], "make": "round", "puffs": 6, "tones": ["8e6628", "c0923a", "dcb858"], "bark": "e8dfd0", "pale": true},
	"birch_b": {"box": [-1.51, -0.11, -2.0, 3.45, 9.76, 3.9], "make": "round", "puffs": 6, "tones": ["8a5c26", "b88434", "d6ac50"], "bark": "e8dfd0", "pale": true},
	"tree_dead": {"box": [-1.6, -0.21, -1.79, 3.78, 5.88, 3.54], "make": "snag", "arms": 7, "bark": "7a5a48"},
	"burnt_a": {"box": [-1.85, -0.24, -2.08, 4.39, 6.83, 4.12], "make": "snag", "arms": 7, "bark": "3c3238"},
	"burnt_b": {"box": [-1.1, -0.1, -1.2, 2.2, 5.95, 2.6], "make": "snag", "arms": 5, "bark": "352c34"},
	"bush_a": {"box": [-0.74, -0.19, -0.78, 1.53, 1.27, 1.57], "make": "bush", "puffs": 4, "tones": ["34502c", "587a3a", "8ea450"]},
	"bush_b": {"box": [-0.65, -0.16, -0.68, 1.34, 1.11, 1.38], "make": "bush", "puffs": 3, "tones": ["4e5a2e", "7e8440", "b0a254"]},
	"bush_snow": {"box": [-0.74, -0.19, -0.78, 1.53, 0.95, 1.57], "make": "bush", "puffs": 4, "tones": ["8fa6b8", "c9d8e2", "f2f6fa"]},
	"bush_burnt": {"box": [-0.65, -0.16, -0.68, 1.34, 0.95, 1.38], "make": "bush", "puffs": 3, "tones": ["453c44", "5e5258", "7a6a62"]},
	"yucca_a": {"make": "yucca", "arms": 4, "tall": 5.4, "lean": 1.1, "thick": 0.42},
	"yucca_b": {"make": "yucca", "arms": 3, "tall": 6.2, "lean": -1.1, "thick": 0.46},
	"yucca_c": {"make": "yucca", "arms": 1, "tall": 1.4, "lean": 0.25, "thick": 0.22},
	"sage_a": {"make": "sage", "sprigs": 30, "size": 1.25, "tones": ["5d6a48", "8f9a68", "b9bd86"]},
	"sage_b": {"make": "sage", "sprigs": 24, "size": 0.95, "tones": ["6b6c46", "a09c62", "c8bc80"]},
	"tumble": {"make": "sage", "sprigs": 22, "size": 0.7, "tones": ["6e5638", "9c7c50", "c2a270"]},
	"rock_a": {"box": [-0.51, 0.0, -0.35, 1.04, 0.57, 0.71], "make": "rock"},
	"rock_b": {"box": [-0.44, 0.0, -0.37, 0.92, 0.59, 0.89], "make": "rock"},
	"rock_c": {"box": [-0.39, 0.0, -0.43, 0.8, 0.46, 0.94], "make": "rock"},
}

var _random := RandomNumberGenerator.new()
var _into: MeshBuffer
var _leaves: MeshBuffer


func _initialize() -> void:
	var only := OS.get_cmdline_user_args()
	for title in _PLANTS:
		if not only.is_empty() and not title in only:
			continue
		var info := _PLANTS[title]
		_random.seed = hash(title)
		_into = MeshBuffer.new()
		_leaves = MeshBuffer.new()
		call("_" + info["make"], info)
		if info.has("box"):
			_fit(info["box"])
		var mesh := ArrayMesh.new()
		for look: String in ["solid", "leaf"]:
			var part := _into if look == "solid" else _leaves
			if not part.points.is_empty():
				mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, part.arrays())
				mesh.surface_set_name(mesh.get_surface_count() - 1, look)
		ResourceSaver.save(mesh, Sculpts.FOLDER.path_join(title + ".res"), ResourceSaver.FLAG_COMPRESS)
		print("%s  %d 面" % [title, (_into.indices.size() + _leaves.indices.size()) / 3])
	quit()


## 拉到规定的外框里。
func _fit(goal: Array) -> void:
	var all := _into.points + _leaves.points
	var box := AABB(all[0], Vector3.ZERO)
	for at in all:
		box = box.expand(at)
	var low := Vector3(goal[0], goal[1], goal[2])
	var high := low + Vector3(goal[3], goal[4], goal[5])
	for part: MeshBuffer in [_into, _leaves]:
		# 原点两边各拉各的，树干才留在原来的地方。
		for i in part.points.size():
			var at := part.points[i]
			for axis: int in [Vector3.AXIS_X, Vector3.AXIS_Z]:
				at[axis] *= high[axis] / box.end[axis] if at[axis] > 0.0 else low[axis] / box.position[axis]
			at.y = lerpf(low.y, high.y, (at.y - box.position.y) / box.size.y)
			part.points[i] = at


## 一根顺着 spine 长的圆柱，法线是圆滑的。spine 是 [位置, 半径]，marks 竖着按米铺。
## crease 是褶子底下那一小截的颜色，给了就每隔一段用一次。
func _limb(spine: Array, sides: int, color: Color, kind: Shapes.Kind, crease := Color.TRANSPARENT) -> void:
	_into.begin(Transform3D.IDENTITY, color, kind, 0.0, 1.0, false)
	var loops: Array[PackedVector3Array] = []
	var outs: Array[PackedVector3Array] = []
	var run := 0.0
	var runs := PackedFloat32Array()
	var tilt := Vector2.ZERO
	for k in spine.size():
		var at: Vector3 = spine[k][0]
		if crease.a > 0.0 and k % 2 == 0:
			# 每道褶子歪一点，歪的方向各不相同。
			tilt = Vector2.from_angle(_random.randf() * TAU) * _random.randf_range(0.0, 0.055)
		var uneven := tilt if k > 0 and k < spine.size() - 1 else Vector2.ZERO
		var way: Vector3 = (spine[mini(k + 1, spine.size() - 1)][0] - spine[maxi(k - 1, 0)][0]).normalized()
		run += at.distance_to(spine[maxi(k - 1, 0)][0])
		runs.append(run)
		var side := way.cross(Vector3.FORWARD if absf(way.z) < 0.9 else Vector3.RIGHT).normalized()
		var other := side.cross(way)
		var slope: float = (spine[maxi(k - 1, 0)][1] - spine[mini(k + 1, spine.size() - 1)][1]) / maxf(0.01, spine[maxi(k - 1, 0)][0].distance_to(spine[mini(k + 1, spine.size() - 1)][0]))
		var loop := PackedVector3Array()
		var out := PackedVector3Array()
		for i in sides:
			var turn := TAU * i / sides
			var push := side * cos(turn) + other * sin(turn)
			loop.append(at + push * spine[k][1] + way * (cos(turn) * uneven.x + sin(turn) * uneven.y + sin(turn * 3.0 + k) * uneven.length() * 0.3))
			out.append((push + way * clampf(slope, -1.2, 1.2)).normalized())
		loops.append(loop)
		outs.append(out)
	for k in spine.size() - 1:
		if crease.a > 0.0:
			_into.begin(Transform3D.IDENTITY, crease if k % 2 == 0 and k > 0 else color.darkened(_random.randf() * 0.12), kind, 0.0, 1.0, false)
		for i in sides:
			var j := (i + 1) % sides
			var round_way := TAU * float(spine[0][1])
			_into.quad([loops[k][i], loops[k][j], loops[k + 1][j], loops[k + 1][i]], [outs[k][i], outs[k][j], outs[k + 1][j], outs[k + 1][i]],
				[Vector2(round_way * i / sides, runs[k]), Vector2(round_way * (i + 1) / sides, runs[k]), Vector2(round_way * (i + 1) / sides, runs[k + 1]), Vector2(round_way * i / sides, runs[k + 1])], Vector2(50, 50), 0.0)


## 一张叶簇画片，从 foot 往 way 伸出去 long 米，中间折一下垂下来。cell 是叶簇在贴图里的哪一格，middle 是整团的中心，法线从那儿往外指，整团才像个球。
func _spray(foot: Vector3, way: Vector3, face: Vector3, long: float, wide: float, cell: Vector2, middle: Vector3, inner: Color, outer: Color, sag := 0.0) -> void:
	var side := way.cross(face).normalized() * wide * 0.5
	var knee := foot + way * long * 0.5 + Vector3.DOWN * sag * 0.3
	var end := foot + way * long + Vector3.DOWN * sag
	var rows := [[foot, 0.97, inner, 0.1], [knee, 0.50, inner.lerp(outer, 0.6), 0.45], [end, 0.03, outer, 1.0]]
	for k in 2:
		var corners: Array = []
		for pick: Array in [[k, -1.0], [k, 1.0], [k + 1, 1.0], [k + 1, -1.0]]:
			var row: Array = rows[pick[0]]
			corners.append([row[0] + side * pick[1], Vector2(cell.x + 0.25 + 0.24 * pick[1], cell.y + 0.5 * row[1]), row[2], row[3]])
		for i: int in [0, 1, 2, 0, 2, 3]:
			_corner(corners[i][0], (corners[i][0] - middle).normalized() + Vector3.UP * 0.25, corners[i][1], Color(corners[i][2], corners[i][3]))


func _corner(at: Vector3, out: Vector3, mark: Vector2, tone: Color) -> void:
	_leaves.indices.append(_leaves.points.size())
	_leaves.points.append(at)
	_leaves.normals.append(out.normalized())
	_leaves.colors.append(tone)
	_leaves.marks.append(mark)
	_leaves.rims.append(Vector2(50, 50))
	_leaves.paint.append_array([255, 0, 128, Shapes.Kind.LEAF * 16 + 8])


## 丝兰：一圈圈皱皮的粗树干，枝头各顶一大蓬剑一样的叶子，下面挂着枯叶。
func _yucca(info: Dictionary) -> void:
	var bark := Color("8d7c6c")
	var tall: float = info["tall"]
	var thick: float = info["thick"]
	var lean := Vector3(info["lean"], 0, _random.randf_range(-0.3, 0.3))
	var middle := func(t: float) -> Vector3: return Vector3(0, tall * t, 0) + lean * (t * t * 1.3 + sin(t * 5.0) * 0.12)
	_folds(middle, thick, thick * 0.50, tall)
	var arms: int = info["arms"]
	_crown(middle.call(1.0), Vector3(lean.x * 0.25, 1, lean.z * 0.25).normalized(), 1.65 if arms > 1 else 1.35)
	for i in arms - 1:
		var from := lerpf(0.55, 0.86, float(i) / maxf(1.0, arms - 2))
		var foot: Vector3 = middle.call(from)
		var turn := i * 2.5 + _random.randf() * 0.7 + 0.6
		var out := Vector3(cos(turn), 0, sin(turn))
		var reach := _random.randf_range(1.3, 1.9)
		var lift := _random.randf_range(1.1, 1.9)
		var arm := func(t: float) -> Vector3: return foot + out * reach * sin(t * PI * 0.5) + Vector3.UP * lift * t * t
		_folds(arm, thick * 0.42, thick * 0.36, reach + lift * 0.7)
		_crown(arm.call(1.0), (out * 0.45 + Vector3.UP).normalized(), _random.randf_range(1.25, 1.5))


## 皱皮的树干：每一圈下面鼓、上面收，像一层层套上去的。
func _folds(line: Callable, foot: float, top: float, long: float) -> void:
	var rings := maxi(5, roundi(long / 0.21))
	var spine: Array = [[line.call(0.0) + Vector3.DOWN * 0.3, foot * 1.35]]
	for k in rings:
		var t := float(k) / rings
		var wide := lerpf(foot, top, pow(t, 0.7)) * (1.0 + 0.35 * exp(-t * long * 2.2)) * _random.randf_range(0.97, 1.03)
		spine.append([line.call(t + 0.10 / rings), wide * 1.08])
		spine.append([line.call(t + 0.90 / rings), wide * 0.94])
	spine.append([line.call(1.0), top * 0.9])
	_limb(spine, 10, Color("8d7c6c"), Shapes.Kind.BARK, Color("5a4c43"))


func _crown(at: Vector3, up: Vector3, size: float) -> void:
	var golden := PI * (3.0 - sqrt(5.0))
	var turn := Quaternion(Vector3.UP, up)
	const BLADES := 74
	for i in BLADES:
		# 从正上方一直铺到斜下方，越往下叶子越旧。
		var height := lerpf(1.0, -0.62, pow((i + 0.5) / BLADES, 0.9))
		var flat := sqrt(1.0 - height * height)
		var spin := golden * i + _random.randf_range(-0.12, 0.12)
		var way: Vector3 = turn * Vector3(cos(spin) * flat, height, sin(spin) * flat)
		var age := smoothstep(0.05, -0.55, height)
		var tip := Color("a9b488").lerp(Color("c4b684"), _random.randf() * 0.4)
		var root := Color("56705f")
		if age > 0.0:
			tip = tip.lerp(Color("a88a5c"), age)
			root = root.lerp(Color("6a543a"), age)
		_blade(at, way, _random.randf_range(0.95, 1.25) * size * lerpf(1.0, 0.8, age), 0.09 * size, root, tip.darkened(_random.randf() * 0.15), 0.05 + age * 0.35)


## 一片剑叶：中间宽两头窄，顺着中线折起一点，左右各一条。
func _blade(at: Vector3, way: Vector3, long: float, wide: float, root: Color, tip: Color, sag: float) -> void:
	var side := way.cross(Vector3.UP if absf(way.y) < 0.95 else Vector3.RIGHT).normalized()
	var face := side.cross(way).normalized()
	var spine: Array = []
	for t: float in [0.08, 0.45, 1.0]:
		spine.append(at + way * long * t + Vector3.DOWN * sag * t * t * long)
	var half: Array[float] = [wide * 0.42, wide * 0.5, 0.0]
	var mark := Vector2(0.56, 0.60)
	for k in 2:
		for edge: float in [-1.0, 1.0]:
			var tones := [root.lerp(tip, [0.0, 0.55, 1.0][k]), root.lerp(tip, [0.0, 0.55, 1.0][k + 1])]
			# 折起来的两半一亮一暗。
			var out := (way * 0.55 + face * 0.4 + side * edge * 0.55 + Vector3.UP * 0.2)
			var a: Vector3 = spine[k] - face * wide * 0.16
			var b: Vector3 = spine[k + 1] - face * wide * 0.16 * (1.0 if k == 0 else 0.0)
			var c: Vector3 = spine[k] + side * edge * half[k]
			var d: Vector3 = spine[k + 1] + side * edge * half[k + 1]
			var sway := [[0.0, 0.1][k], [0.1, 0.35][k]]
			for corner: Array in ([[a, 0], [c, 0], [d, 1], [a, 0], [d, 1], [b, 1]] if k == 0 else [[a, 0], [c, 0], [b, 1]]):
				_corner(corner[0], out, mark, Color(tones[corner[1]], sway[corner[1]]))


## 灌木和干草团：一把从根上散开的叶簇，凑成圆圆的一蓬。
func _sage(info: Dictionary) -> void:
	var tones: Array = info["tones"]
	var size: float = info["size"]
	var sprigs: int = info["sprigs"]
	var middle := Vector3(0, 0.30 * size, 0)
	for i in 5:
		var turn := TAU * i / 5 + _random.randf()
		_limb([[Vector3.DOWN * 0.1, 0.035 * size], [Vector3(cos(turn) * 0.18, 0.22, sin(turn) * 0.18) * size, 0.022 * size], [Vector3(cos(turn) * 0.42, 0.5, sin(turn) * 0.42) * size, 0.006]], 4, Color("6a5644"), Shapes.Kind.PLAIN)
	for i in sprigs:
		var t := (i + 0.5) / sprigs
		var height := lerpf(0.98, 0.10, t)
		var flat := sqrt(1.0 - height * height)
		var turn := i * 2.39996 + _random.randf_range(-0.2, 0.2)
		var way := Vector3(cos(turn) * flat, height, sin(turn) * flat)
		var foot := Vector3(cos(turn), 0, sin(turn)) * 0.10 * size * flat + Vector3.UP * 0.05 * size
		var face := way.cross(Vector3(-sin(turn), 0, cos(turn))).rotated(way, _random.randf_range(-0.9, 0.9))
		var outer := Color(tones[1]).lerp(Color(tones[2]), clampf(height * 0.8 + _random.randf_range(-0.1, 0.3), 0.0, 1.0))
		_spray(foot, way, face, size * _random.randf_range(0.85, 1.05), size * 0.95, Vector2.ZERO, middle, Color(tones[0]), outer, 0.10 * size * flat)


## 一圈一圈连起来的皮。每圈是 [中心, 半径]，radius 每个角再乘一个随机数。
func _tube(rings: Array, sides: int, color: Color, kind: Shapes.Kind, rough := 0.0) -> void:
	_into.begin(Transform3D.IDENTITY, color, kind, 0.0, 1.0, false)
	var loops: Array[PackedVector3Array] = []
	for ring: Array in rings:
		var loop := PackedVector3Array()
		for i in sides:
			var way := Vector2.from_angle(TAU * i / sides)
			loop.append(ring[0] + Vector3(way.x, 0, way.y) * ring[1] * _random.randf_range(1.0 - rough, 1.0 + rough))
		loops.append(loop)
	for k in loops.size() - 1:
		for i in sides:
			var j := (i + 1) % sides
			var out: Vector3 = (loops[k][i] + loops[k][j] - rings[k][0] * 2.0).normalized()
			var high := rings[k][0].y as float
			_into.quad([loops[k][i], loops[k][j], loops[k + 1][j], loops[k + 1][i]], [out, out, out, out],
				[Vector2(high, 0), Vector2(high, 0.3), Vector2(high + 1.0, 0.3), Vector2(high + 1.0, 0)], Vector2(50, 0.15), 0.0)


## 针叶树：一层层往下垂的松枝，每枝一张画片，上短下长。
func _fir(info: Dictionary) -> void:
	_limb([[Vector3.DOWN * 0.3, 0.30], [Vector3(0, 0.5, 0), 0.20], [Vector3(0, 4.0, 0), 0.11], [Vector3(0, 7.5, 0), 0.02]], 7, Color(info["bark"]), Shapes.Kind.BARK)
	var tones: Array = info["tones"]
	var tiers := int(info["tiers"]) * 2 + 3
	for k in tiers:
		var t := float(k) / (tiers - 1)
		var high := lerpf(1.7, 7.3, pow(t, 0.92))
		var reach := lerpf(2.5, 0.55, pow(t, 0.85)) * _random.randf_range(0.93, 1.07)
		var count := roundi(lerpf(13.0, 6.0, t))
		var spin := _random.randf() * TAU
		for i in count:
			var turn := spin + TAU * (i + _random.randf_range(-0.2, 0.2)) / count
			var out := Vector3(cos(turn), 0, sin(turn))
			var way := (out + Vector3.UP * lerpf(0.02, 0.75, t * t)).normalized()
			var face := (Vector3.UP - out * 0.2).rotated(way, _random.randf_range(-0.35, 0.35))
			var inner := Color(tones[0]).darkened(0.12)
			var outer := Color(tones[1]).lerp(Color(tones[2]), clampf(t * 0.6 + _random.randf_range(-0.1, 0.4), 0.0, 1.0))
			if info.has("cap"):
				inner = Color(tones[1])
				outer = Color(info["cap"]).lerp(Color(tones[2]), _random.randf() * 0.35)
			_spray(Vector3(0, high, 0), way, face, reach * _random.randf_range(0.9, 1.1), reach * 0.62, Vector2(0.5, 0), Vector3(0, high - reach * 0.8, 0), inner, outer, reach * lerpf(0.36, 0.05, t))
	# 树尖。
	for turn: float in [0.3, 0.3 + PI * 0.5]:
		_spray(Vector3(0, 6.6, 0), Vector3.UP, Vector3(cos(turn), 0, sin(turn)), 1.6, 0.8, Vector2(0.5, 0), Vector3(0, 6, 0), Color(tones[1]), Color(info.get("cap", tones[2])))


## 阔叶树：树干分两三叉，顶上几团叶子。
func _round(info: Dictionary) -> void:
	var bark := Color(info["bark"])
	var kind := Shapes.Kind.BIRCH if info.has("pale") else Shapes.Kind.BARK
	var thin := 0.62 if info.has("pale") else 1.0
	var bend := Vector3(_random.randf_range(-0.3, 0.3), 0, _random.randf_range(-0.3, 0.3))
	_limb([[Vector3.DOWN * 0.2, 0.40 * thin], [Vector3(0, 0.5, 0), 0.25 * thin], [Vector3(0, 1.5, 0) + bend * 0.4, 0.20 * thin], [Vector3(0, 2.8, 0) + bend, 0.17 * thin], [Vector3(0, 5.0, 0) + bend * 1.6, 0.06]], 8, bark, kind)
	var puffs: int = info["puffs"]
	for i in puffs:
		var t := float(i) / (puffs - 1)
		var turn := i * 2.4 + _random.randf() * 0.5
		var out: float = lerpf(1.0 if info.has("pale") else 1.75, 0.0, t * t)
		var at := Vector3(cos(turn) * out, lerpf(3.1 if info.has("pale") else 3.4, 6.0, t), sin(turn) * out) + bend * 1.3
		_tube([[Vector3(0, at.y - 1.5, 0) + bend, 0.09 * thin], [at, 0.03]], 4, Color("7a6a5c") if info.has("pale") else bark, Shapes.Kind.BARK)
		_clump(at, Vector3(1.25, 1.0, 1.25) * lerpf(1.0, 0.8, t) * _random.randf_range(0.9, 1.1), info["tones"], t, 13)


func _bush(info: Dictionary) -> void:
	var puffs: int = info["puffs"] + 1
	for i in puffs:
		var turn := TAU * i / puffs + _random.randf()
		_clump(Vector3(cos(turn), 0.55 + 0.3 * (i % 2), sin(turn)) * 0.55, Vector3(0.62, 0.55, 0.62) * _random.randf_range(0.85, 1.1), info["tones"], 0.3 + 0.4 * (i % 2), 7)


## 枯树：歪着的树干，几根越来越短的秃枝，枝上再分一小杈。
func _snag(info: Dictionary) -> void:
	var bark := Color(info["bark"])
	var spine: Array = [[Vector3.ZERO, 0.34], [Vector3(0.05, 0.6, 0), 0.23], [Vector3(-0.22, 2.4, 0.12), 0.17], [Vector3(0.1, 4.2, -0.05), 0.10], [Vector3(-0.05, 5.9, 0.1), 0.02]]
	_tube(spine, 6, bark, Shapes.Kind.WOOD, 0.1)
	var arms: int = info["arms"]
	for i in arms:
		var t := float(i) / arms
		var foot := Vector3(-0.1, lerpf(1.7, 4.6, t), 0.05)
		var turn := i * 2.4 + _random.randf() * 0.6
		var way := Vector3(cos(turn), _random.randf_range(0.45, 0.95), sin(turn)).normalized()
		var end := foot + way * lerpf(2.0, 0.9, t)
		_tube([[foot, 0.09], [end, 0.02]], 4, bark, Shapes.Kind.WOOD)
		var mid := foot.lerp(end, 0.6)
		_tube([[mid, 0.045], [mid + Vector3(way.z, 0.8, -way.x) * 0.55, 0.01]], 3, bark, Shapes.Kind.WOOD)


func _rock(_info: Dictionary) -> void:
	# 透明度为 0 的颜色由地图上漆。球面细分以后切掉几刀，再压出一层层的棱，切面平、边角圆。
	var ball := SphereMesh.new()
	ball.radial_segments = 18
	ball.rings = 9
	var source := ball.get_mesh_arrays()
	var spin := Basis(Vector3.UP, _random.randf() * TAU)
	var cuts: Array[Plane] = []
	for i in 9:
		var out := Vector3(_random.randf_range(-1, 1), _random.randf_range(-0.25, 0.9), _random.randf_range(-1, 1)).normalized()
		cuts.append(Plane(out, _random.randf_range(0.30, 0.42)))
	var layer := _random.randf() * TAU
	var points: Array[Vector3] = []
	for point: Vector3 in source[Mesh.ARRAY_VERTEX]:
		var at := spin * point
		for cut in cuts:
			var over := cut.distance_to(at)
			if over > 0.0:
				at -= cut.normal * over * 0.92
		at += Vector3(at.x, 0, at.z) * 0.07 * sin(at.y * 24.0 + layer + at.x * 3.0)
		points.append(at * 2.0 * Vector3(1, 0.9, 1))
	var order: PackedInt32Array = source[Mesh.ARRAY_INDEX]
	var slopes := {}
	for k in range(0, order.size(), 3):
		var cross := (points[order[k + 2]] - points[order[k]]).cross(points[order[k + 1]] - points[order[k]])
		for m in 3:
			var key := points[order[k + m]].snappedf(0.001)
			slopes[key] = slopes.get(key, Vector3.ZERO) + cross
	_into.begin(Transform3D.IDENTITY, Color(1, 1, 1, 0), Shapes.Kind.STONE, 0.0, 1.0, false)
	for k in range(0, order.size(), 3):
		var corner: Array = [points[order[k]], points[order[k + 1]], points[order[k + 2]]]
		var slope: Array = corner.map(func(at: Vector3) -> Vector3: return (slopes[at.snappedf(0.001)] as Vector3).normalized())
		_into.triangle(corner, slope, [Vector2.ZERO, Vector2(1, 0), Vector2(0, 1)], Vector2(50, 50), 0.0)
	for i in _into.points.size():
		_into.points[i].y = maxf(_into.points[i].y, -0.45)


## 一团叶子：十几张阔叶画片围着中心朝外贴。
func _clump(at: Vector3, size: Vector3, tones: Array, height: float, cards: int) -> void:
	for i in cards:
		var up := lerpf(0.95, -0.55, (i + 0.5) / cards)
		var flat := sqrt(1.0 - up * up)
		var turn := i * 2.39996 + _random.randf_range(-0.3, 0.3)
		var out := Vector3(cos(turn) * flat, up, sin(turn) * flat)
		var side := out.cross(Vector3.UP if absf(up) < 0.9 else Vector3.RIGHT).normalized().rotated(out, _random.randf() * TAU)
		var center := at + out * size * 0.55
		var wide := size.x * _random.randf_range(1.35, 1.7)
		var way := out.cross(side).normalized()
		var bright := clampf(up * 0.35 + 0.35 + height * 0.35 + _random.randf_range(-0.12, 0.12), 0.0, 1.0)
		var tone := Color(tones[0]).lerp(Color(tones[1]), minf(1.0, bright * 2.0)).lerp(Color(tones[2]), maxf(0.0, bright * 2.0 - 1.0))
		_spray(center - way * wide * 0.5, way, out, wide, wide, Vector2(0, 0.5), at - Vector3.UP * size.y * 0.4, tone.darkened(0.06), tone)
