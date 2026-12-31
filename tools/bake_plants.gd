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
	"mire_a": {"make": "cypress", "tall": 9.2, "thick": 0.36, "lean": 0.35, "boughs": 13, "spread": 2.5, "knees": 5},
	"mire_b": {"make": "cypress", "tall": 7.6, "thick": 0.44, "lean": -0.75, "boughs": 11, "spread": 2.9, "knees": 4},
	"mire_c": {"make": "cypress", "tall": 5.6, "thick": 0.48, "lean": 0.5, "boughs": 0, "spread": 1.3, "knees": 3},
	"glow_cap_a": {"make": "glow_caps", "caps": [[0, 0, 2.3, 1.25, 0.62], [0.72, 0.42, 1.15, 0.52, 0.32], [-0.60, 0.50, 0.70, 0.34, 0.24]]},
	"glow_cap_b": {"make": "glow_caps", "caps": [[0, 0, 2.75, 0.82, 1.05], [-0.62, 0.30, 1.75, 0.55, 0.70], [0.50, 0.48, 0.85, 0.32, 0.40]]},
	"glow_cap_c": {"make": "glow_caps", "caps": [[0, 0, 0.52, 0.24, 0.15], [0.24, 0.10, 0.38, 0.19, 0.12], [-0.22, 0.14, 0.42, 0.17, 0.15], [0.06, -0.26, 0.30, 0.16, 0.10], [-0.16, -0.20, 0.20, 0.11, 0.08], [0.30, -0.16, 0.19, 0.10, 0.07]]},
	"herb": {"make": "herb"},
	"lily": {"make": "lily", "bloom": false},
	"lily_bloom": {"make": "lily", "bloom": true},
	"rock_a": {"box": [-0.51, 0.0, -0.35, 1.04, 0.57, 0.71], "make": "rock"},
	"rock_b": {"box": [-0.44, 0.0, -0.37, 0.92, 0.59, 0.89], "make": "rock"},
	"rock_c": {"box": [-0.39, 0.0, -0.43, 0.8, 0.46, 0.94], "make": "rock"},
}

var _random := RandomNumberGenerator.new()
var _into: MeshBuffer
var _leaves: MeshBuffer
var _lit: MeshBuffer ## 自己发光、不受光照的面


func _initialize() -> void:
	var only := OS.get_cmdline_user_args()
	for title in _PLANTS:
		if not only.is_empty() and not title in only:
			continue
		var info := _PLANTS[title]
		_random.seed = hash(title)
		_into = MeshBuffer.new()
		_leaves = MeshBuffer.new()
		_lit = MeshBuffer.new()
		call("_" + info["make"], info)
		if info.has("box"):
			_fit(info["box"])
		var mesh := ArrayMesh.new()
		for look: String in ["solid", "bright", "leaf"]:
			var part: MeshBuffer = {"solid": _into, "bright": _lit, "leaf": _leaves}[look]
			if not part.points.is_empty():
				mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, part.arrays())
				mesh.surface_set_name(mesh.get_surface_count() - 1, look)
		ResourceSaver.save(mesh, Sculpts.FOLDER.path_join(title + ".res"), ResourceSaver.FLAG_COMPRESS)
		print("%s  %d 面" % [title, (_into.indices.size() + _lit.indices.size() + _leaves.indices.size()) / 3])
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


## 一张卷起来的皮：at(绕一圈走到几成, 从下到上走到几成) 给出位置，tone(位置) 给出颜色。
func _skin(into: MeshBuffer, around: int, rows: int, at: Callable, tone: Callable, kind := Shapes.Kind.PLAIN) -> void:
	var first := into.points.size()
	into.begin(Transform3D.IDENTITY, Color.WHITE, kind, 0.0, 1.0, false)
	var slope := func(u: float, v: float) -> Vector3:
		var up: Vector3 = at.call(u, minf(v + 0.01, 1.0)) - at.call(u, maxf(v - 0.01, 0.0))
		var turn: Vector3 = at.call(u + 0.01, clampf(v, 0.01, 0.99)) - at.call(u - 0.01, clampf(v, 0.01, 0.99))
		return up.cross(turn).normalized()
	var wide: float = (at.call(0.0, 0.5) as Vector3).distance_to(at.call(0.5, 0.5)) * PI
	var tall: float = (at.call(0.0, 0.0) as Vector3).distance_to(at.call(0.0, 1.0))
	for k in rows:
		for i in around:
			var spots := [Vector2(i, k), Vector2(i + 1, k), Vector2(i + 1, k + 1), Vector2(i, k + 1)].map(func(p: Vector2) -> Vector2: return p / Vector2(around, rows))
			into.quad(spots.map(func(p: Vector2) -> Vector3: return at.call(p.x, p.y)), spots.map(func(p: Vector2) -> Vector3: return slope.call(p.x, p.y)),
				spots.map(func(p: Vector2) -> Vector2: return p * Vector2(wide, tall)), Vector2(50, 50), 0.0)
	for i in range(first, into.points.size()):
		into.colors[i] = tone.call(into.points[i])


## 一张单片的叶子或花，cell 和 half 是它在贴图里的中心和半个大小。
func _leaf_card(foot: Vector3, way: Vector3, side: Vector3, long: float, wide: float, cell: Vector2, half: Vector2, inner: Color, outer: Color, sag: float, sway := 0.3) -> void:
	var face := side.cross(way).normalized()
	face = face if face.y > 0.0 else -face
	for k in 2:
		var corners: Array = []
		for pick: Array in [[k, -1.0], [k, 1.0], [k + 1, 1.0], [k + 1, -1.0]]:
			var t: float = pick[0] * 0.5
			corners.append([foot + way * long * t + Vector3.DOWN * sag * t * t + side * wide * 0.5 * pick[1], cell + half * Vector2(pick[1], 1.0 - 2.0 * t), Color(inner.lerp(outer, t), sway * t)])
		for i: int in [0, 1, 2, 0, 2, 3]:
			_corner(corners[i][0], face + way * 0.2, corners[i][1], corners[i][2])


## 落羽杉：树根一道道鼓出来，周围冒几个膝根，树冠平而散，枝上挂着长长的苔藓。boughs 为 0 是枯死折断的半截。
func _cypress(info: Dictionary) -> void:
	var tall: float = info["tall"]
	var thick: float = info["thick"]
	var dead: bool = info["boughs"] == 0
	var lean := Vector3(info["lean"], 0, _random.randf_range(-0.3, 0.3))
	var middle := func(t: float) -> Vector3: return Vector3(0, tall * t - 0.35, 0) + lean * (t * t + 0.15 * sin(t * 7.0))
	var spin := _random.randf() * TAU
	var bark := Color("8a7f74") if dead else Color("75695c")
	var skin := func(at: Vector3) -> Color:
		var wet := smoothstep(1.7, 0.2, at.y + 0.35 * sin(at.x * 7.0 + at.z * 5.0))
		return bark.darkened(0.16 * (0.5 + 0.5 * sin(at.y * 2.3))).lerp(Color("4f5a34"), wet * 0.75)
	var trunk := func(u: float, v: float) -> Vector3:
		var t := pow(v, 1.7)
		var turn := u * TAU
		var root := exp(-t * tall * 0.85)
		var ridge := pow(0.5 + 0.5 * cos(turn * 6.0 + spin + sin(turn) * 0.8), 1.5)
		var wide: float = thick * (lerpf(1.0, 0.62 if dead else 0.22, t) + root * (0.55 + 2.0 * ridge))
		var top := Vector3.ZERO
		if dead and v > 0.99:
			top = Vector3.UP * (0.55 * sin(turn * 3.0 + spin) + 0.45 * cos(turn * 2.0))
			wide *= 0.8
		return middle.call(t) + top + Vector3(cos(turn), 0, sin(turn)) * wide
	_skin(_into, 24, 11, trunk, skin, Shapes.Kind.BARK)
	if dead: # 断口里面是空的，看进去发黑
		_skin(_into, 12, 1, func(u: float, v: float) -> Vector3: return (trunk.call(u, 1.0) as Vector3).lerp(middle.call(0.82), v), func(_at: Vector3) -> Color: return Color("3a3029"), Shapes.Kind.BARK)
	for i in info["knees"] as int:
		var turn := i * 2.4 + spin
		var out: float = thick * _random.randf_range(3.6, 5.2)
		var high := _random.randf_range(0.45, 0.95)
		var foot := Vector3(cos(turn) * out, -0.2, sin(turn) * out)
		_skin(_into, 7, 5, func(u: float, v: float) -> Vector3: return foot + Vector3(cos(u * TAU), 0, sin(u * TAU)) * 0.20 * sqrt(1.001 - pow(v, 3.0)) * (0.72 + 0.9 * exp(-v * 4.0)) + Vector3.UP * (high + 0.2) * v + Vector3(cos(turn), 0, sin(turn)) * -0.12 * v, skin, Shapes.Kind.BARK)
	var boughs: int = info["boughs"]
	var spread: float = info["spread"]
	for i in maxi(boughs, 5):
		var t := lerpf(0.52, 0.97, float(i) / (maxi(boughs, 5) - 1)) if not dead else lerpf(0.45, 0.86, i / 4.0)
		var turn := i * 2.4 + spin
		var out := Vector3(cos(turn), 0, sin(turn))
		var foot: Vector3 = middle.call(t)
		var reach := spread * _random.randf_range(0.75, 1.1) * (lerpf(1.0, 0.62, pow(maxf(0.0, t - 0.52) / 0.45, 2.0)) if not dead else _random.randf_range(0.5, 1.0))
		var line := func(v: float) -> Vector3: return foot + out * reach * v + Vector3.UP * (0.55 * sin(v * PI * 0.6) if not dead else 0.35 * v)
		_limb([[line.call(0.0), 0.11], [line.call(0.5), 0.065], [line.call(1.0), 0.015]], 5, bark.darkened(0.12), Shapes.Kind.BARK)
		if not dead:
			for k in 15:
				var v := lerpf(0.22, 1.0, k / 14.0)
				var turn_out := out.rotated(Vector3.UP, k * 2.4)
				if v > 0.8:
					turn_out = (turn_out + out * 1.4).normalized()
				var way: Vector3 = (turn_out + Vector3.UP * [0.75, 0.05, 0.35, -0.25][k % 4]).normalized()
				var light := clampf((t - 0.5) * 0.9 + [0.42, 0.10, 0.28, -0.05][k % 4] + _random.randf_range(-0.1, 0.15), 0.0, 1.0)
				_spray(line.call(v), way, Vector3.UP.rotated(way, _random.randf_range(-0.9, 0.9)), _random.randf_range(0.95, 1.30), 1.25, Vector2(0, 0), foot + out * reach * 0.55 + Vector3.DOWN * 0.9, Color("3b4d2f"), Color("5d7340").lerp(Color("b0ae5e"), light), 0.16)
		for k in 3 if not dead else 2:
			var v := lerpf(0.42, 0.95, (k + _random.randf() * 0.5) / 2.5)
			var long := _random.randf_range(0.9, 2.0) * (0.75 if dead else 1.0)
			for cross in 2:
				var face := Vector3.RIGHT.rotated(Vector3.UP, turn + cross * PI * 0.5 + 0.4)
				_spray(line.call(v) + Vector3.UP * 0.06, Vector3.DOWN, face, long, 0.62, Vector2(0, 0), line.call(v) + Vector3.UP, Color("84906c"), Color("b3bb90"))
	if not dead: # 树顶
		for i in 16:
			var turn := i * 2.4
			var way := Vector3(cos(turn), lerpf(0.0, 1.6, i / 15.0), sin(turn)).normalized()
			_spray(middle.call(0.97), way, Vector3.UP, 1.35, 1.3, Vector2(0, 0), middle.call(0.80), Color("4b5d36"), Color("a9a95a"), 0.2)
	else: # 枯干上长几片发光的层菌
		for i in 4:
			var turn := spin + 0.8 + i * 0.35
			var foot: Vector3 = middle.call(0.30 + i * 0.075) + Vector3(cos(turn), 0, sin(turn)) * thick * 0.95
			_cap_top(foot, 0.30 - i * 0.03, 0.10, 0.0)


## 会发光的伞盖。白天看是淡青色，天黑以后周围暗下来，它就亮了。
func _cap_top(at: Vector3, wide: float, high: float, tilt: float, peak := 0.0) -> void:
	var lay := Basis(Vector3(1, 0, 0.4).normalized(), tilt)
	var top := func(u: float, v: float) -> Vector3:
		var a := (1.0 - v) * PI * 0.5
		var turn := u * TAU
		var edge := 1.0 + 0.05 * sin(turn * 5.0) * (1.0 - v)
		return at + lay * Vector3(cos(turn) * sin(a) * wide * edge, high * (cos(a) + peak * pow(v, 4.0)), sin(turn) * sin(a) * wide * edge)
	var shade := func(p: Vector3) -> Color:
		var from := lay.inverse() * (p - at)
		var out := clampf(Vector2(from.x, from.z).length() / wide, 0.0, 1.0)
		# 顶上深、越往边越亮，最外一圈最亮。
		var tone := Color(0.17, 0.47, 0.46).lerp(Color(0.26, 0.72, 0.62), smoothstep(0.35, 0.95, out)).lerp(Color(0.55, 1.0, 0.84), 0.8 * smoothstep(0.93, 1.0, out))
		return tone.darkened(0.16 * (0.5 - 0.5 * from.normalized().dot(Vector3(0.6, 0.5, 0.6).normalized())))
	var sides := 20 if wide > 0.4 else 11
	_skin(_lit, sides, 6 if wide > 0.4 else 4, top, shade)
	# 伞面上鼓着的亮斑。
	for i in 9 if wide > 0.4 else 4:
		var spot := Vector2(i * 0.382, 1.0 - sqrt((i + 0.6) / 10.5) * 0.98 if wide > 0.4 else 0.72 - 0.13 * i)
		var size := wide * _random.randf_range(0.055, 0.115)
		var middle: Vector3 = top.call(spot.x, spot.y)
		var along: Vector3 = (top.call(spot.x + 0.02, spot.y) - middle).normalized()
		var up: Vector3 = (top.call(spot.x, spot.y + 0.02) - middle).normalized()
		var out := up.cross(along)
		_skin(_lit, 7, 1, func(u: float, v: float) -> Vector3: return middle + (along * cos(u * TAU) + up * sin(u * TAU)) * size * (1.0 - v) + out * size * (0.45 * v - 0.10), func(p: Vector3) -> Color: return Color(0.34, 0.92, 0.76).lerp(Color(0.78, 1.0, 0.92), clampf(1.0 - p.distance_to(middle) / size, 0.0, 1.0)))
	# 伞底：一条条菌褶，比伞面更亮。
	var gills := func(u: float, v: float) -> Vector3:
		var turn := u * TAU
		var edge := 1.0 + 0.05 * sin(turn * 5.0) * v
		return at + lay * Vector3(cos(turn) * wide * edge * lerpf(0.10, 1.0, v), high * 0.30 * (1.0 - v * v), sin(turn) * wide * edge * lerpf(0.10, 1.0, v))
	_skin(_lit, sides * 2, 2, gills, func(p: Vector3) -> Color:
		var from := lay.inverse() * (p - at)
		var stripe := roundi(atan2(from.z, from.x) / TAU * sides * 2.0) % 2 == 0
		var deep := clampf(Vector2(from.x, from.z).length() / wide, 0.0, 1.0)
		return Color(0.50, 1.0, 0.82).lerp(Color(0.22, 0.70, 0.60), deep * 0.7).darkened(0.0 if stripe else 0.32))


func _glow_caps(info: Dictionary) -> void:
	for cap: Array in info["caps"]:
		var foot := Vector3(cap[0], -0.12, cap[1])
		var tall: float = cap[2]
		var wide: float = cap[3]
		var bend := Vector3(cap[0], 0, cap[1]) * 0.22 + Vector3(_random.randf_range(-0.10, 0.10), 0, _random.randf_range(-0.10, 0.10)) * tall
		var stem := wide * 0.13 + 0.02
		var line := func(t: float) -> Vector3: return foot + Vector3.UP * (tall + 0.12) * t + bend * sin(t * PI * 0.5)
		_skin(_into, 10 if tall > 0.6 else 6, 7 if tall > 0.6 else 4, func(u: float, v: float) -> Vector3:
			var turn := u * TAU
			return line.call(v) + Vector3(cos(turn), 0, sin(turn)) * stem * (1.0 + 1.1 * exp(-v * 6.0) + 0.35 * smoothstep(0.8, 1.0, v)),
			func(p: Vector3) -> Color: return Color("77877a").lerp(Color("e6e2cf"), clampf((p.y + 0.1) / tall, 0.0, 1.0)))
		if tall > 0.8: # 菌柄上的裙边
			var ring: Vector3 = line.call(0.70)
			_skin(_lit, 14, 2, func(u: float, v: float) -> Vector3: return ring + Vector3(cos(u * TAU), 0, sin(u * TAU)) * lerpf(stem * 2.5, stem * 0.9, v) + Vector3.UP * (0.16 * wide * v + 0.03 * sin(u * TAU * 7.0) * (1.0 - v)), func(p: Vector3) -> Color: return Color(0.45, 0.96, 0.80).lerp(Color(0.20, 0.55, 0.50), clampf((p.y - ring.y) / (0.16 * wide), 0.0, 1.0)))
		var high: float = cap[4]
		_cap_top(line.call(1.0) - Vector3.UP * high * 0.12, wide, high, _random.randf_range(-0.10, 0.10), 0.30 if high > wide else 0.0)


## 药草：一圈锯齿大叶子，中间几根茎顶着一簇簇紫红的花，沼泽里只有它是这个颜色。
func _herb(_info: Dictionary) -> void:
	for i in 20:
		var turn := i * 2.4 + _random.randf_range(-0.2, 0.2)
		var high := lerpf(0.25, 1.9, i / 19.0)
		var out := Vector3(cos(turn), 0, sin(turn))
		var way := (out + Vector3.UP * high).normalized()
		_leaf_card(out * 0.03 + Vector3.DOWN * 0.03, way, Vector3(-out.z, 0, out.x), _random.randf_range(0.44, 0.58), 0.25, Vector2(0.573, 0.860), Vector2(0.066, 0.134), Color("2f5a3c"), Color("8fc46a"), 0.20)
	for i in 6:
		var turn := i * 1.257 + 0.4
		var out := Vector3(cos(turn), 0, sin(turn)) * (0.20 if i < 5 else 0.0)
		var head := out + Vector3.UP * (_random.randf_range(0.56, 0.70) if i < 5 else 0.80)
		_limb([[out * 0.15, 0.013], [out * 0.7 + Vector3.UP * 0.35, 0.010], [head, 0.007]], 4, Color("6f8f4a"), Shapes.Kind.PLAIN)
		for k in 11:
			var spin := k * 2.4
			var side := Vector3(cos(spin), 0, sin(spin))
			var at := head + side * 0.085 * sqrt(k / 10.0) + Vector3.UP * 0.09 * (1.0 - k / 10.0)
			var across := side.rotated(Vector3.UP, PI * 0.5)
			var way: Vector3 = (side * 0.8 + Vector3.UP * [0.1, 0.9, 0.4][k % 3]).normalized()
			_leaf_card(at - way * 0.065, way, across, 0.13, 0.13, Vector2(0.838, [0.819, 0.887, 0.960][k % 3]), Vector2(0.030, 0.030), Color("e23f9c"), Color("ff8fd0"), 0.0, 0.2)


## 睡莲叶：缺一个口的圆叶，边上翘起来一点，浮在水面上。
func _lily(info: Dictionary) -> void:
	var pads: Array = [[Vector3.ZERO, 0.50, 0.6]] if not info["bloom"] else [[Vector3.ZERO, 0.44, 2.4], [Vector3(0.52, 0.004, 0.30), 0.27, 5.0]]
	for pad: Array in pads:
		var wide: float = pad[1]
		var top := func(u: float, v: float) -> Vector3:
			var turn: float = pad[2] + 0.16 + u * (TAU - 0.32)
			var out := wide * (1.0 - v) * (1.0 + 0.03 * sin(turn * 7.0))
			return pad[0] + Vector3(cos(turn) * out, 0.012 + 0.05 * pow(1.0 - v, 5.0) + 0.010 * v, sin(turn) * out)
		_skin(_into, 26, 4, top, func(p: Vector3) -> Color:
			var from: Vector3 = p - pad[0]
			var out := Vector2(from.x, from.z).length() / wide
			var vein := 0.5 + 0.5 * cos(atan2(from.z, from.x) * 13.0)
			return Color("9cb85c").lerp(Color("4f8a46"), smoothstep(0.0, 0.5, out)).lerp(Color("8a7a3e"), 0.7 * smoothstep(0.88, 1.0, out)).darkened(0.18 * vein))
	if info["bloom"]:
		for i in 20:
			var turn := i * 2.4
			var out := Vector3(cos(turn), 0, sin(turn))
			var way := (out + Vector3.UP * lerpf(0.35, 2.4, i / 19.0)).normalized()
			_leaf_card(Vector3(0.05, 0.03, -0.04), way, Vector3(-out.z, 0, out.x), 0.24, 0.085, Vector2(0.558, 0.618), Vector2(0.034, 0.098), Color("e889ae"), Color("fff2f2"), 0.0, 0.0)
