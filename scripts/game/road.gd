class_name Road
extends Node3D
## 循环滚动的道路。没有任何碰撞体，碰没碰到由 Roadside 判断。

const _VARIANTS := 6
const _GROUND_WIDTH := 340.0
const _SIDES: Array[float] = [-1.0, 1.0]

var loop := RoadLoop.new()

var _chunks: Array[Node3D] = []
var _props: Array[Array] = []
var _roadside: Roadside
## 和 Roadside.things 一一对应，撞飞的变成 null。
var _things: Array[Node3D] = []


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


## 开始新的一趟，摆好沿途的废品、报废车和丧尸。
func start_trip(roadside: Roadside) -> void:
	for node in _things:
		if is_instance_valid(node):
			node.free()
	_things.clear()
	_roadside = roadside
	for thing in roadside.things:
		var node: Node3D
		if thing.kind == Roadside.Kind.FOE:
			var foe := ActorModel.new(thing.prop)
			foe.pose = ActorModel.Pose.REACH
			# 面朝开过来的车。
			foe.rotation.y = PI
			node = foe
			add_child(foe)
			foe.animate(0.1, 0.0)
		else:
			var model := Shapes.model(Props.ALL[thing.prop]["parts"])
			if thing.kind == Roadside.Kind.WRECK:
				model.rotation.y = randf_range(-0.7, 0.7)
			else:
				# 能捡的罩着蓝光，远远就能看见。
				model.material_overlay = Shapes.hologram()
				model.rotation.y = -PI * 0.5 * signf(thing.x)
				model.scale = Vector3.ONE * 1.25
			node = model
			add_child(model)
		node.position.x = thing.x
		_things.append(node)
	_refresh()


func thing_position(index: int) -> Vector3:
	return _things[index].position if is_instance_valid(_things[index]) else Vector3.ZERO


## 被车撞飞，翻着跟头落到路边。
func knock(index: int, speed: float) -> void:
	var node := _things[index]
	_things[index] = null
	var side := 1.0 if node.position.x >= 0.0 else -1.0
	var far := clampf(speed * 0.35, 2.0, 9.0)
	var tween := node.create_tween()
	tween.tween_property(node, "position", node.position + Vector3(side * far * 0.5, far * 0.4, -far * 0.5), 0.3).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(node, "rotation", Vector3(randf_range(-3, 3), randf_range(-3, 3), side * -3.0), 0.75)
	tween.tween_property(node, "position", node.position + Vector3(side * far, 0.3, 3.0), 0.45).set_ease(Tween.EASE_IN)
	tween.tween_property(node, "position", node.position + Vector3(side * far, 0.3, 45.0), 1.6)
	tween.tween_callback(node.queue_free)


func advance(meters: float) -> void:
	loop.advance(meters)
	if _roadside != null:
		_roadside.travelled += meters
	_refresh()


func _refresh() -> void:
	for i in _things.size():
		if not is_instance_valid(_things[i]):
			continue
		var z := _roadside.offset(i)
		_things[i].position.z = z
		_things[i].visible = not _roadside.things[i].taken and z > -160.0 and z < RoadLoop.CHUNK_LENGTH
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
