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
	for slot in RoadLoop.COUNT:
		_build_chunk()
	_refresh()


## 开始新的一趟，沿途放好可以捡的物资。
func start_trip(roadside: Roadside) -> void:
	for pile in _piles:
		pile.free()
	_piles.clear()
	_roadside = roadside
	for i in roadside.spots.size():
		var pile := Node3D.new()
		add_child(pile)
		_piles.append(pile)
		# 左右交替，紧挨路边，从车窗里看得清。
		var x := 4.0 if i % 2 == 0 else -4.0
		Greybox.add_cube(pile, Vector3(x, 0.5, 0), Vector3(1.4, 1.0, 1.4), Greybox.LOOT)
		Greybox.add_cube(pile, Vector3(x, 1.3, 0.2), Vector3(0.8, 0.6, 0.8), Greybox.LOOT)
		Greybox.add_cube(pile, Vector3(x, 0.3, 1.3), Vector3(0.9, 0.6, 0.9), Greybox.WOOD)
	_refresh()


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


func _build_chunk() -> void:
	var chunk := Node3D.new()
	add_child(chunk)
	_chunks.append(chunk)

	Greybox.add_cube(chunk, Vector3(0, -0.1, 0),
		Vector3(_GROUND_WIDTH, 0.1, RoadLoop.CHUNK_LENGTH), Greybox.SAND)
	Greybox.add_cube(chunk, Vector3(0, -0.04, 0),
		Vector3(9, 0.06, RoadLoop.CHUNK_LENGTH), Greybox.ASPHALT)
	for i in 4:
		Greybox.add_cube(chunk, Vector3(-2.2, 0, -15 + i * 10), Vector3(0.18, 0.02, 4), Greybox.LINE)

	var variants: Array[Node3D] = []
	for variant in _VARIANTS:
		var props := Node3D.new()
		chunk.add_child(props)
		variants.append(props)
		_build_props(props, 100 + variant)
	_props.append(variants)


func _build_props(props: Node3D, props_seed: int) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = props_seed
	for side in _SIDES:
		var pole := Greybox.add_cube(props, Vector3(side * 7, 3, random.randf_range(-12, 12)),
			Vector3(0.2, 6, 0.2), Greybox.RUST)
		pole.rotation_degrees.z = random.randf_range(-14, 14)

		for i in 3:
			var size := random.randf_range(0.8, 3)
			var center := Vector3(side * random.randf_range(9, 45), size * 0.25, random.randf_range(-17, 17))
			var rock := Greybox.add_cube(props, center, Vector3(size, size * 0.7, size), Greybox.ROCK)
			rock.rotation_degrees.y = random.randf_range(0, 90)

		if random.randf() < 0.5:
			var height := random.randf_range(3, 9)
			Greybox.add_cube(props,
				Vector3(side * random.randf_range(18, 40), height * 0.5, random.randf_range(-10, 10)),
				Vector3(random.randf_range(6, 12), height, random.randf_range(6, 12)), Greybox.CONCRETE)
