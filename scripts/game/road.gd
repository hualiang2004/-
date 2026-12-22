class_name Road
extends Node3D
## 循环滚动的道路。没有任何碰撞体，速度只是视觉效果。

const _VARIANTS := 6
const _GROUND_WIDTH := 340.0
const _SIDES: Array[float] = [-1.0, 1.0]

var loop := RoadLoop.new()

var _chunks: Array[Node3D] = []
var _props: Array[Array] = []
var _roadside: Roadside
var _piles: Array[Node3D] = []


func _ready() -> void:
	var ground := _ground_mesh()
	var scenery: Array[Mesh] = []
	for variant in _VARIANTS:
		scenery.append(_scenery_mesh(100 + variant))
	for slot in RoadLoop.COUNT:
		var chunk := Node3D.new()
		add_child(chunk)
		_chunks.append(chunk)
		Shapes.add_mesh(chunk, ground)
		_props.append(scenery.map(func(mesh: Mesh) -> MeshInstance3D: return Shapes.add_mesh(chunk, mesh)))
	_refresh()


## 开始新的一趟，沿途放好可以捡的物资。
func start_trip(roadside: Roadside) -> void:
	for pile in _piles:
		pile.free()
	_piles.clear()
	_roadside = roadside
	for i in roadside.spots.size():
		# 左右交替，紧挨路边，从车窗里看得清。罩着蓝光，远远就能看见。
		var side := 1.0 if i % 2 == 0 else -1.0
		var pile := Shapes.model(Props.ALL[roadside.props[i]]["parts"])
		pile.material_overlay = Shapes.hologram()
		pile.position.x = side * 4.2
		pile.rotation.y = -PI * 0.5 * side
		pile.scale = Vector3.ONE * 1.25
		add_child(pile)
		_piles.append(pile)
	_refresh()


func pile_position(index: int) -> Vector3:
	return _piles[index].position


func advance(meters: float) -> void:
	loop.advance(meters)
	if _roadside != null:
		_roadside.travelled += meters
	_refresh()


func _refresh() -> void:
	for i in _piles.size():
		var z := _roadside.offset(i)
		_piles[i].position.z = z
		_piles[i].visible = not _roadside.taken[i] and z > -160.0 and z < RoadLoop.CHUNK_LENGTH
	for slot in RoadLoop.COUNT:
		_chunks[slot].position.z = loop.center_z(slot)
		# 编号乘 5 再取余，让相邻几块不总按同一顺序出现。
		var shown := loop.logical_index(slot) * 5 % _VARIANTS
		for variant in _VARIANTS:
			_props[slot][variant].visible = variant == shown


static func _ground_mesh() -> Mesh:
	var parts: Array = [
		[Vector3(0, -0.1, 0), Vector3(_GROUND_WIDTH, 0.1, RoadLoop.CHUNK_LENGTH), Shapes.SAND, Shapes.SLAB],
		[Vector3(0, -0.04, 0), Vector3(9, 0.06, RoadLoop.CHUNK_LENGTH), Shapes.ASPHALT, Shapes.SLAB],
	]
	for i in 4:
		parts.append([Vector3(-2.2, 0, -15 + i * 10), Vector3(0.18, 0.02, 4), Shapes.LINE, Shapes.SLAB])
	for side in _SIDES:
		parts.append([Vector3(side * 4.9, -0.03, 0), Vector3(0.9, 0.06, RoadLoop.CHUNK_LENGTH), Shapes.SAND.darkened(0.2), Shapes.SLAB])
	return Shapes.merge(parts, false)


static func _scenery_mesh(scenery_seed: int) -> Mesh:
	var random := RandomNumberGenerator.new()
	random.seed = scenery_seed
	var parts: Array = []
	for side in _SIDES:
		var lean := random.randf_range(-12, 12)
		var pole_z := random.randf_range(-12, 12)
		parts.append([Vector3(side * 7, 3, pole_z), Vector3(0.2, 6, 0.2), Shapes.DARK_WOOD, Shapes.ROD, Vector3(0, 0, lean)])
		parts.append([Vector3(side * 7 - sin(deg_to_rad(lean)) * 2.6, 5.4, pole_z), Vector3(1.8, 0.14, 0.14), Shapes.DARK_WOOD, Shapes.BOX, Vector3(0, 0, lean)])
		for i in 4:
			var size := random.randf_range(0.8, 3)
			parts.append([Vector3(side * random.randf_range(9, 45), size * 0.2, random.randf_range(-17, 17)),
				Vector3(size, size * 0.7, size * 1.2), Shapes.ROCK, Shapes.BALL])
		for i in 8:
			parts.append([Vector3(side * random.randf_range(6, 30), 0.15, random.randf_range(-19, 19)),
				Vector3(0.3, 0.5, 0.3), Shapes.GRASS, Shapes.CONE])
		if random.randf() < 0.6:
			var at := Vector3(side * random.randf_range(10, 22), 0, random.randf_range(-14, 14))
			parts.append([at + Vector3.UP * 1.2, Vector3(0.34, 2.4, 0.34), Shapes.DARK_WOOD, Shapes.ROD])
			parts.append([at + Vector3.UP * 3.0, Vector3(2.6, 2.0, 2.4), Shapes.DARK_LEAF, Shapes.BALL])
		if random.randf() < 0.55:
			var tall := random.randf_range(3, 9)
			var at := Vector3(side * random.randf_range(20, 40), tall * 0.5, random.randf_range(-10, 10))
			var size := Vector3(random.randf_range(6, 12), tall, random.randf_range(6, 12))
			parts.append([at, size, [Shapes.PLASTER, Shapes.BRICK, Shapes.CONCRETE][random.randi_range(0, 2)], Shapes.SLAB])
			for i in 3:
				parts.append([at + Vector3(-side * size.x * 0.5, 0, (i - 1) * size.z * 0.3), Vector3(0.1, 1.3, 1.0), Shapes.GLASS, Shapes.SLAB])
	return Shapes.merge(parts, false)
