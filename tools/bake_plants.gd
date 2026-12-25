extends SceneTree
## 低面数的树、灌木和石头，全部现捏，存到 assets/models：
## godot --headless --path . --script res://tools/bake_plants.gd -- [名字…]
## 大小和原来的模型一模一样，摆放、碰撞都不用动。改完要重跑 tools/render_far_trees.gd。

## 每样东西的外框（位置、大小）和做法。tones 从里到外、从下到上。
const _PLANTS: Dictionary[String, Dictionary] = {
	"pine_a": {"box": [-2.45, -0.24, -2.48, 4.94, 7.32, 4.54], "make": "fir", "tiers": 4, "tones": ["24505a", "2f6a60", "4b8a68"], "bark": "5a3b30"},
	"pine_b": {"box": [-3.04, -0.25, -2.83, 6.01, 7.75, 5.48], "make": "fir", "tiers": 5, "tones": ["234a50", "33705c", "5a9464"], "bark": "5a3b30"},
	"pine_c": {"box": [-2.99, -0.24, -3.78, 6.42, 8.72, 6.22], "make": "fir", "tiers": 5, "tones": ["28545a", "3a785e", "68a066"], "bark": "5f4034"},
	"snow_a": {"box": [-2.45, -0.24, -2.48, 4.94, 7.32, 4.54], "make": "fir", "tiers": 4, "tones": ["31586e", "3f7080", "5b8c92"], "bark": "54423e", "cap": "eef4fa"},
	"snow_b": {"box": [-2.99, -0.24, -3.78, 6.42, 8.72, 6.22], "make": "fir", "tiers": 5, "tones": ["2e5268", "3d6c7c", "588890"], "bark": "54423e", "cap": "eef4fa"},
	"tree_a": {"box": [-1.69, -0.21, -1.75, 3.45, 8.01, 3.6], "make": "round", "puffs": 6, "tones": ["66702e", "93923a", "c6b04c"], "bark": "63402f"},
	"tree_b": {"box": [-1.91, -0.24, -2.16, 3.67, 7.01, 4.22], "make": "round", "puffs": 5, "tones": ["6e7030", "a09a3e", "d2b452"], "bark": "684434"},
	"birch_a": {"box": [-2.47, -0.06, -2.6, 4.74, 8.34, 5.0], "make": "round", "puffs": 6, "tones": ["c67a30", "e8a23c", "f8cc5e"], "bark": "e8dfd0", "pale": true},
	"birch_b": {"box": [-1.51, -0.11, -2.0, 3.45, 9.76, 3.9], "make": "round", "puffs": 6, "tones": ["bc6c2e", "e09638", "f4be52"], "bark": "e8dfd0", "pale": true},
	"tree_dead": {"box": [-1.6, -0.21, -1.79, 3.78, 5.88, 3.54], "make": "snag", "arms": 7, "bark": "7a5a48"},
	"burnt_a": {"box": [-1.85, -0.24, -2.08, 4.39, 6.83, 4.12], "make": "snag", "arms": 7, "bark": "3c3238"},
	"burnt_b": {"box": [-1.1, -0.1, -1.2, 2.2, 5.95, 2.6], "make": "snag", "arms": 5, "bark": "352c34"},
	"bush_a": {"box": [-0.74, -0.19, -0.78, 1.53, 1.27, 1.57], "make": "bush", "puffs": 4, "tones": ["6a7034", "93903e", "bfa84e"]},
	"bush_b": {"box": [-0.65, -0.16, -0.68, 1.34, 1.11, 1.38], "make": "bush", "puffs": 3, "tones": ["8a6a32", "b48a3e", "d6ae54"]},
	"bush_snow": {"box": [-0.74, -0.19, -0.78, 1.53, 0.95, 1.57], "make": "bush", "puffs": 4, "tones": ["8fa6b8", "c9d8e2", "f2f6fa"]},
	"bush_burnt": {"box": [-0.65, -0.16, -0.68, 1.34, 0.95, 1.38], "make": "bush", "puffs": 3, "tones": ["453c44", "5e5258", "7a6a62"]},
	"rock_a": {"box": [-0.51, 0.0, -0.35, 1.04, 0.57, 0.71], "make": "rock"},
	"rock_b": {"box": [-0.44, 0.0, -0.37, 0.92, 0.59, 0.89], "make": "rock"},
	"rock_c": {"box": [-0.39, 0.0, -0.43, 0.8, 0.46, 0.94], "make": "rock"},
}

var _random := RandomNumberGenerator.new()
var _into: MeshBuffer


func _initialize() -> void:
	var only := OS.get_cmdline_user_args()
	for title in _PLANTS:
		if not only.is_empty() and not title in only:
			continue
		var info := _PLANTS[title]
		_random.seed = hash(title)
		_into = MeshBuffer.new()
		call("_" + info["make"], info)
		_fit(info["box"])
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _into.arrays())
		mesh.surface_set_name(0, "solid")
		ResourceSaver.save(mesh, Sculpts.FOLDER.path_join(title + ".res"), ResourceSaver.FLAG_COMPRESS)
		print("%s  %d 面" % [title, _into.indices.size() / 3])
	quit()


## 拉到规定的外框里。
func _fit(goal: Array) -> void:
	var box := AABB(_into.points[0], Vector3.ZERO)
	for at in _into.points:
		box = box.expand(at)
	var low := Vector3(goal[0], goal[1], goal[2])
	var high := low + Vector3(goal[3], goal[4], goal[5])
	# 原点两边各拉各的，树干才留在原来的地方。
	for i in _into.points.size():
		var at := _into.points[i]
		for axis: int in [Vector3.AXIS_X, Vector3.AXIS_Z]:
			at[axis] *= high[axis] / box.end[axis] if at[axis] > 0.0 else low[axis] / box.position[axis]
		at.y = lerpf(low.y, high.y, (at.y - box.position.y) / box.size.y)
		_into.points[i] = at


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


func _face(a: Vector3, b: Vector3, c: Vector3, out: Vector3, color: Color, kind: Shapes.Kind) -> void:
	_into.begin(Transform3D.IDENTITY, color, kind, 0.0, 1.0, false)
	_into.triangle([a, b, c], [out, out, out], [Vector2.ZERO, Vector2(1, 0), Vector2(0, 1)], Vector2(50, 50), 0.0)


## 针叶树：几层带尖角的裙子叠起来，裙边一高一低。
func _fir(info: Dictionary) -> void:
	_tube([[Vector3.ZERO, 0.34], [Vector3(0, 1.0, 0), 0.22], [Vector3(0, 5.0, 0), 0.10]], 6, Color(info["bark"]), Shapes.Kind.WOOD, 0.1)
	var tiers: int = info["tiers"]
	const POINTS := 8
	for k in tiers:
		var t := float(k) / (tiers - 1)
		var foot := lerpf(1.9, 5.7, t)
		var wide := lerpf(2.1, 0.95, t)
		var tip := Vector3(_random.randf_range(-0.12, 0.12), foot + lerpf(2.5, 1.9, t), _random.randf_range(-0.12, 0.12))
		var spin := _random.randf() * TAU
		var hem := PackedVector3Array()
		for i in POINTS * 2:
			var far := wide * (_random.randf_range(0.92, 1.12) if i % 2 == 0 else _random.randf_range(0.60, 0.70))
			var way := Vector2.from_angle(spin + TAU * i / (POINTS * 2)) * far
			hem.append(Vector3(way.x, foot + (-0.18 if i % 2 == 0 else 0.22) + _random.randf_range(-0.07, 0.07), way.y))
		for i in POINTS * 2:
			var a := hem[i]
			var b := hem[(i + 1) % hem.size()]
			var out := (a + b - Vector3(0, foot * 2.0, 0)).normalized() + Vector3.UP * 0.7
			var tones: Array = info["tones"]
			var tone := Color(tones[0]).lerp(Color(tones[1]), minf(1.0, t * 1.4)).lerp(Color(tones[2]), clampf(t * 0.7 + _random.randf_range(-0.2, 0.35), 0.0, 1.0))
			if info.has("cap"):
				# 上面一截是雪，边界每一面高低不同。
				var cut := _random.randf_range(0.30, 0.62)
				var ma := a.lerp(tip, cut)
				var mb := b.lerp(tip, cut)
				_face(ma, mb, tip, out, Color(info["cap"]).darkened(_random.randf() * 0.06), Shapes.Kind.LEAF)
				_face(a, b, mb, out, tone, Shapes.Kind.LEAF)
				_face(a, mb, ma, out, tone, Shapes.Kind.LEAF)
			else:
				_face(a, b, tip, out, tone, Shapes.Kind.LEAF)
			# 底面往里收，仰头看不会透。
			_face(b, a, Vector3(0, foot + 0.55, 0), Vector3.DOWN, Color(tones[0]).darkened(0.25), Shapes.Kind.LEAF)


## 阔叶树：树干分两三叉，顶上几团叶子。
func _round(info: Dictionary) -> void:
	var bark := Color(info["bark"])
	var kind := Shapes.Kind.BIRCH if info.has("pale") else Shapes.Kind.WOOD
	var thin := 0.62 if info.has("pale") else 1.0
	var bend := Vector3(_random.randf_range(-0.3, 0.3), 0, _random.randf_range(-0.3, 0.3))
	_tube([[Vector3.ZERO, 0.36 * thin], [Vector3(0, 0.5, 0), 0.24 * thin], [Vector3(0, 2.4, 0) + bend, 0.19 * thin], [Vector3(0, 5.0, 0) + bend * 1.6, 0.08]], 6, bark, kind, 0.08)
	var puffs: int = info["puffs"]
	for i in puffs:
		var t := float(i) / (puffs - 1)
		var turn := i * 2.4 + _random.randf() * 0.5
		var out := lerpf(0.95, 0.0, t * t)
		var at := Vector3(cos(turn) * out, lerpf(3.1, 6.0, t), sin(turn) * out) + bend * 1.3
		_tube([[Vector3(0, at.y - 1.5, 0) + bend, 0.09], [at, 0.04]], 4, bark, kind)
		_puff(at, Vector3(1.25, 1.0, 1.25) * lerpf(1.0, 0.72, t) * _random.randf_range(0.9, 1.1), info["tones"], t, Shapes.Kind.LEAF)


func _bush(info: Dictionary) -> void:
	var puffs: int = info["puffs"]
	for i in puffs:
		var turn := TAU * i / puffs + _random.randf()
		_puff(Vector3(cos(turn), 0.55 + 0.3 * (i % 2), sin(turn)) * 0.55, Vector3(0.62, 0.55, 0.62) * _random.randf_range(0.85, 1.1), info["tones"], 0.3 + 0.4 * (i % 2), Shapes.Kind.LEAF)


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
	# 透明度为 0 的颜色由地图上漆。
	_puff(Vector3.ZERO, Vector3.ONE, [], 0.0, Shapes.Kind.STONE)
	for i in _into.points.size():
		_into.points[i].y = maxf(_into.points[i].y, -0.45)


## 一团：二十面体捏歪，下面的面暗，上面的面亮。
func _puff(at: Vector3, size: Vector3, tones: Array, height: float, kind: Shapes.Kind) -> void:
	var gold := (1.0 + sqrt(5.0)) * 0.5
	var tips: Array[Vector3] = []
	for a: float in [-1.0, 1.0]:
		for b: float in [-gold, gold]:
			tips.append_array([Vector3(0, a, b), Vector3(a, b, 0), Vector3(b, 0, a)])
	var spin := Basis(Vector3.UP, _random.randf() * TAU) * Basis(Vector3.RIGHT, _random.randf() * TAU)
	var points: Array[Vector3] = []
	for tip in tips:
		points.append(at + spin * tip.normalized() * _random.randf_range(0.80, 1.14) * size)
	for i in 12:
		for j in range(i + 1, 12):
			for k in range(j + 1, 12):
				if tips[i].distance_to(tips[j]) < 2.1 and tips[j].distance_to(tips[k]) < 2.1 and tips[i].distance_to(tips[k]) < 2.1:
					var out: Vector3 = spin * (tips[i] + tips[j] + tips[k]).normalized()
					var tone := Color(1, 1, 1, 0)
					if not tones.is_empty():
						var up := clampf(out.y * 0.35 + 0.35 + height * 0.35 + _random.randf_range(-0.12, 0.12), 0.0, 1.0)
						tone = Color(tones[0]).lerp(Color(tones[1]), minf(1.0, up * 2.0)).lerp(Color(tones[2]), maxf(0.0, up * 2.0 - 1.0))
					_face(points[i], points[j], points[k], out, tone, kind)
