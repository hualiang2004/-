class_name Road
extends Node3D
## 循环滚动的道路。没有任何碰撞体，碰没碰到由 Roadside 判断。

const _VARIANTS := 6
const _GROUND_WIDTH := 340.0
const _SIDES: Array[float] = [-1.0, 1.0]
## 离镜头多远换成只有树片的简单版。
const _DETAIL := 58.0

var loop := RoadLoop.new()

var _chunks: Array[Node3D] = []
var _props: Array[Array] = []
var _roadside: Roadside
## 和 Roadside.things 一一对应，撞飞的变成 null。
var _things: Array[Node3D] = []


func _ready() -> void:
	var near: Array[Mesh] = []
	var far: Array[Mesh] = []
	for variant in _VARIANTS:
		_plant(100 + variant, near, far)
	for slot in RoadLoop.COUNT:
		var chunk := Node3D.new()
		add_child(chunk)
		_chunks.append(chunk)
		Landscape.add_ground(chunk, Landscape.ROAD, Vector2(_GROUND_WIDTH, RoadLoop.CHUNK_LENGTH))
		var random := RandomNumberGenerator.new()
		random.seed = 40 + slot
		for side in _SIDES:
			Landscape.add_grass(chunk, Landscape.ROAD, Rect2(side * 19.0 - 14.0, -RoadLoop.CHUNK_LENGTH * 0.5, 28, RoadLoop.CHUNK_LENGTH), random,
				func(at: Vector2) -> bool: return absf(at.x) > 5.0)
		var shown: Array[Node3D] = []
		for variant in _VARIANTS:
			var scene := Node3D.new()
			chunk.add_child(scene)
			var detail := Shapes.add_mesh(scene, near[variant])
			detail.visibility_range_end = _DETAIL
			var simple := Shapes.add_mesh(scene, far[variant])
			simple.visibility_range_begin = _DETAIL
			simple.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			shown.append(scene)
		_props.append(shown)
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
			var model := Shapes.model(Props.painted(thing.prop, _things.size()))
			if thing.kind == Roadside.Kind.WRECK:
				model.rotation.y = randf_range(-0.7, 0.7)
			else:
				# 能捡的罩着蓝光，远远就能看见。
				model.material_overlay = Shapes.highlight()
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


## 一段路两边的东西，摆成近处和远处两个版本：近处是真的树，远处全是树片。
static func _plant(scenery_seed: int, near: Array[Mesh], far: Array[Mesh]) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = scenery_seed
	var parts: Array = []
	var trees: Array = []
	for side in _SIDES:
		# 电线杆立在同一侧，隔一段一根。
		if side > 0.0:
			parts.append(Sculpts.part("pole", Color.WHITE, Vector3(7.2, 0, 0)))
		elif random.randf() < 0.5:
			for i in 3:
				var rail := Sculpts.part("rail", Color.WHITE)
				parts.append([Vector3(-5.5, rail[0].y, -4.0 + i * 4.0), rail[1], rail[2], rail[3], Vector3(0, 90, 0)])
		for i in 3:
			var size := random.randf_range(0.8, 3.0)
			parts.append([Vector3(side * random.randf_range(8, 30), size * 0.28, random.randf_range(-17, 17)),
				Vector3(size, size * 0.7, size * 1.2), Shapes.ROCK, ["rock_a", "rock_b", "rock_c"][random.randi() % 3], Vector3(0, random.randf() * 360.0, 0)])
		for i in 5:
			var bush := Sculpts.part(["bush_a", "bush_b"][random.randi() % 2])
			var grown := random.randf_range(0.7, 1.3)
			parts.append([Vector3(side * random.randf_range(6.6, 16), bush[0].y * grown, random.randf_range(-18, 18)), bush[1] * grown, bush[2], bush[3], Vector3(0, random.randf() * 360.0, 0)])
		for i in 4:
			var title: String = Landscape.FAR_TREES[[0, 1, 0, 1, 2, 3][random.randi() % 6]]
			trees.append([title, Transform3D(Basis(Vector3.UP, random.randf() * TAU).scaled(Vector3.ONE * random.randf_range(0.9, 1.4)),
				Vector3(side * random.randf_range(9.5, 20), 0, -16.0 + i * 10.0 + random.randf_range(-3, 3)))])
	var back: Array = []
	for i in 26:
		back.append([Landscape.FAR_TREES[[0, 1, 0, 1, 2, 3][random.randi() % 6]], Transform3D(Basis(Vector3.UP, random.randf() * TAU).scaled(Vector3.ONE * random.randf_range(0.9, 1.6)),
			Vector3(_SIDES[i % 2] * random.randf_range(22, 58), 0, random.randf_range(-20, 20)))])
	var close: Array = []
	for tree: Array in trees:
		var part := Sculpts.part(tree[0])
		var pose: Transform3D = tree[1]
		close.append([pose * part[0], part[1] * pose.basis.get_scale(), part[2], part[3], pose.basis.orthonormalized()])
	near.append(_with_cards(Shapes.merge(parts + close, false), back))
	far.append(_with_cards(ArrayMesh.new(), back + trees))


## 给网格加一层树片。
static func _with_cards(mesh: ArrayMesh, trees: Array) -> ArrayMesh:
	var cards := SurfaceTool.new()
	cards.begin(Mesh.PRIMITIVE_TRIANGLES)
	for tree: Array in trees:
		cards.append_from(Landscape.far_tree(tree[0]), 0, tree[1])
	cards.set_material(Landscape.far_tree(Landscape.FAR_TREES[0]).surface_get_material(0))
	return cards.commit(mesh)
