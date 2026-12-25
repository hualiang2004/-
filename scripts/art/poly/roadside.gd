class_name PolyRoadside
extends RefCounted
## 样板公路旁的路标物和远处的方山，只是好看，不挡路。认可以后由地图专员按生态区摆进 ZonePlan。
## 也负责把枯树、灌木、石头换成低面数的。


## start 是公路上的一点，路朝 -Z。所有路标合成一个网格，一次画完。
static func add_to(parent: Node3D, start: Vector3) -> void:
	var parts: Array = []
	for i in 7:
		_pole(parts, Vector3(8.4, 0, -4.0 - i * 24.0), [0.0, 2.5, -1.5, 5.0, -2.0, 1.0, 0.0][i], i < 6)
	_turbine(parts, Vector3(34, 0, -62), 24.0, 0.5)
	_turbine(parts, Vector3(52, 0, -88), 28.0, 1.3)
	_tank(parts, Vector3(21, 0, -30))
	_board(parts, Vector3(-12.5, 0, -34))
	var props := Shapes.add_mesh(parent, Shapes.merge(parts, false))
	props.position = start
	var stone := ArrayMesh.new()
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	# [位置, 半径, 高, 顶上缩到几成]
	for tower: Array in [[Vector3(-46, 0, -86), 15.0, 30.0, 0.62], [Vector3(-72, 0, -112), 20.0, 40.0, 0.55], [Vector3(-34, 0, -124), 8.0, 25.0, 0.7],
			[Vector3(74, 0, -122), 22.0, 34.0, 0.66], [Vector3(38, 0, -136), 9.0, 22.0, 0.75], [Vector3(98, 0, -70), 16.0, 27.0, 0.6]]:
		_tower(tool, start + tower[0], tower[1], tower[2], tower[3])
	tool.commit(stone)
	var rocks := Shapes.add_mesh(parent, stone)
	rocks.material_override = Landscape.ground_paint()


## 电线杆，和下一根之间拉三根电线，中间垂下来。
static func _pole(parts: Array, at: Vector3, tilt: float, wired: bool) -> void:
	var turn := Vector3(0, 0, tilt)
	parts.append([at + Vector3(0, 3.7, 0), Vector3(0.24, 7.6, 0.24), Shapes.DARK_WOOD, Shapes.SLAB, turn])
	parts.append([at + Vector3(0, 6.7, 0), Vector3(2.3, 0.15, 0.17), Shapes.DARK_WOOD, Shapes.SLAB, turn])
	parts.append([at + Vector3(0, 6.0, 0), Vector3(1.6, 0.13, 0.15), Shapes.DARK_WOOD, Shapes.SLAB, turn])
	if not wired:
		return
	for x: float in [-1.0, 0.95]:
		for i in 4:
			var from := Vector3(x, 6.82 - 1.1 * sin(PI * i / 4.0), -6.0 * i)
			var to := Vector3(x, 6.82 - 1.1 * sin(PI * (i + 1) / 4.0), -6.0 * (i + 1))
			parts.append([at + (from + to) * 0.5, Vector3(0.028, 0.028, from.distance_to(to)), Shapes.BLACK, Shapes.SLAB,
				Vector3(rad_to_deg(asin((to.y - from.y) / from.distance_to(to))), 0, 0)])


## 停转的风车，断了半片桨。
static func _turbine(parts: Array, at: Vector3, tall: float, spin: float) -> void:
	parts.append([at + Vector3(0, tall * 0.5, 0), Vector3(1.3, tall, 1.3), Shapes.CREAM, Shapes.CONE])
	parts.append([at + Vector3(0, tall, 0.3), Vector3(0.9, 0.9, 2.2), Shapes.RUST])
	for i in 3:
		var long := tall * (0.24 if i == 1 else 0.44)
		var turn := spin + TAU * i / 3.0
		var way := Vector3(-sin(turn), cos(turn), 0)
		parts.append([at + Vector3(0, tall, 1.6) + way * long * 0.5, Vector3(0.62, long, 0.12), Shapes.CREAM, Shapes.SLAB, Vector3(0, 0, rad_to_deg(turn))])


## 生锈的油罐，一个立着，一个倒了。
static func _tank(parts: Array, at: Vector3) -> void:
	parts.append([at + Vector3(0, 2.8, 0), Vector3(6.4, 5.6, 6.4), Shapes.RUST, Shapes.ROD])
	parts.append([at + Vector3(0, 5.95, 0), Vector3(6.4, 0.8, 6.4), Shapes.RUST.darkened(0.2), Shapes.CONE])
	parts.append([at + Vector3(0, 3.9, 0), Vector3(6.5, 0.7, 6.5), Shapes.CREAM, Shapes.ROD])
	parts.append([at + Vector3(7.6, 1.5, 3.0), Vector3(3.2, 7.0, 3.2), Shapes.CREAM.darkened(0.15), Shapes.ROD, Vector3(90, 34, 0)])
	for i in 6:
		parts.append([at + Vector3(-3.3, 0.6 + i * 0.85, 0), Vector3(0.08, 0.07, 0.7), Shapes.DARK_STEEL, Shapes.SLAB])


## 歪掉的广告牌，板子缺了两块。
static func _board(parts: Array, at: Vector3) -> void:
	for x: float in [-2.6, 2.6]:
		parts.append([at + Vector3(x, 2.6, 0), Vector3(0.26, 5.2, 0.26), Shapes.DARK_STEEL, Shapes.SLAB, Vector3(0, 0, -4)])
	for i in 5:
		for j in 2:
			if i * 2 + j in [3, 8]:
				continue
			var tone: Color = [Shapes.RED, Shapes.CREAM][j] if i % 2 == 0 else [Shapes.CREAM, Shapes.YELLOW][j]
			parts.append([at + Vector3(-3.0 + i * 1.5 + j * 0.12, 4.0 + j * 1.5, 0.2), Vector3(1.46, 1.46, 0.08), tone, Shapes.SLAB, Vector3(0, 0, -4)])


## 一根方山：七八个面的石柱，中间有两级台阶。颜色由地面材质按高度画成岩层。
static func _tower(tool: SurfaceTool, at: Vector3, wide: float, tall: float, shrink: float) -> void:
	const SPOKES := 11
	var random := RandomNumberGenerator.new()
	random.seed = hash(at)
	var rings: Array[PackedVector3Array] = []
	# [多高, 多宽]：下面是碎石坡，上面直壁，收一级再直上去。
	for step: Vector2 in [Vector2(0, 1.7), Vector2(0.22, 1.08), Vector2(0.60, 0.98), Vector2(0.64, 0.82), Vector2(0.97, shrink), Vector2(1.0, shrink * 0.9)]:
		var ring := PackedVector3Array()
		for i in SPOKES:
			random.seed = hash([at, i])
			var out := random.randf_range(0.74, 1.14)
			var way := Vector2.from_angle(TAU * (i + random.randf_range(-0.28, 0.28)) / SPOKES) * wide * out * step.y
			ring.append(at + Vector3(way.x, step.x * tall - 0.1, way.y))
		rings.append(ring)
	for k in rings.size() - 1:
		for i in SPOKES:
			var j := (i + 1) % SPOKES
			for corner: Vector3 in [rings[k][i], rings[k + 1][i], rings[k][j], rings[k][j], rings[k + 1][i], rings[k + 1][j]]:
				tool.add_vertex(corner)
	for i in range(1, SPOKES - 1):
		for corner: Vector3 in [rings[-1][0], rings[-1][i + 1], rings[-1][i]]:
			tool.add_vertex(corner)


## 把草木石头换成低面数的，要在 Landscape.warm_up 以前调用。
static func swap_sculpts() -> void:
	for title: String in ["tree_a", "tree_b"]:
		Sculpts._meshes[title] = _named(Shapes.merge(_snag(hash(title)), false))
	for title: String in ["bush_a", "bush_b"]:
		Sculpts._meshes[title] = _lump(hash(title), 0.62, 0.72, Color("a87f42"), 5)
	for title: String in ["rock_a", "rock_b", "rock_c"]:
		Sculpts._meshes[title] = _lump(hash(title), 1.0, 0.82, Color("a5634280"), 1)


## 枯树：一根歪树干，几根秃枝，顶上两团干叶子。
static func _snag(lot: int) -> Array:
	var random := RandomNumberGenerator.new()
	random.seed = lot
	var bark := Color(0.34, 0.22, 0.17)
	var parts: Array = [[Vector3(0, 1.3, 0), Vector3(0.42, 2.7, 0.42), bark, Shapes.SLAB, Vector3(0, 20, 5)],
		[Vector3(-0.28, 3.3, 0), Vector3(0.28, 1.9, 0.28), bark, Shapes.SLAB, Vector3(0, 35, 14)]]
	for i in 5:
		var turn := TAU * i / 5.0 + random.randf()
		var lean := random.randf_range(38.0, 62.0)
		var long := random.randf_range(1.2, 2.2)
		var basis := Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, deg_to_rad(lean))
		var foot := Vector3(-0.1, 2.2 + i * 0.45, 0)
		parts.append([foot + basis.y * long * 0.5, Vector3(0.13, long, 0.13), bark, Shapes.SLAB, basis])
	return parts


## 一块石头或一丛灌木：二十面体捏歪。clumps 是几团拼在一起。颜色透明度小于一半的可以被重新上漆。
static func _lump(lot: int, wide: float, flat: float, color: Color, clumps: int) -> ArrayMesh:
	var random := RandomNumberGenerator.new()
	random.seed = lot
	var gold := (1.0 + sqrt(5.0)) * 0.5
	var tips: Array[Vector3] = []
	for a: float in [-1.0, 1.0]:
		for b: float in [-gold, gold]:
			tips.append_array([Vector3(0, a, b), Vector3(a, b, 0), Vector3(b, 0, a)])
	var into := MeshBuffer.new()
	for c in clumps:
		var share := 1.0 if clumps == 1 else random.randf_range(0.45, 0.7)
		var at := Vector3.ZERO if clumps == 1 else Vector3(random.randf_range(-1, 1), 0, random.randf_range(-1, 1)) * wide * 0.55
		var points: Array[Vector3] = []
		for tip in tips:
			points.append(at + tip.normalized() * random.randf_range(0.72, 1.12) * wide * share * Vector3(1, flat, 1) + Vector3.UP * wide * share * flat * 0.7)
		into.begin(Transform3D.IDENTITY, color.darkened(random.randf() * 0.2), Shapes.Kind.STONE if clumps == 1 else Shapes.Kind.LEAF, 0.0, 1.0, false)
		for i in 12:
			for j in range(i + 1, 12):
				for k in range(j + 1, 12):
					if tips[i].distance_to(tips[j]) < 2.1 and tips[j].distance_to(tips[k]) < 2.1 and tips[i].distance_to(tips[k]) < 2.1:
						var out := (tips[i] + tips[j] + tips[k]).normalized()
						into.triangle([points[i], points[j], points[k]], [out, out, out], [Vector2.ZERO, Vector2(1, 0), Vector2(0, 1)], Vector2(50, 50), 0.0)
	var mesh := ArrayMesh.new()
	into.commit(mesh, Shapes.material("solid"))
	return _named(mesh)


static func _named(mesh: ArrayMesh) -> ArrayMesh:
	for i in mesh.get_surface_count():
		mesh.surface_set_name(i, "solid")
	return mesh
