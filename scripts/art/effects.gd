class_name Effects
extends Node3D
## 一闪而过的画面效果：飞散的零件、弹道、火苗、伤害数字。都用几个小方块做，到时间自动消失。

const _LIMIT := 90

var _random := RandomNumberGenerator.new()


## 碎块四散落地。
func burst(at: Vector3, color: Color, count: int, size := 0.10) -> void:
	for i in count:
		var chunk := _spawn(color, at, Vector3.ONE * _random.randf_range(0.5, 1.2) * size)
		if chunk == null:
			return
		var away := Vector3(_random.randf_range(-1, 1), 0, _random.randf_range(-1, 1)) * _random.randf_range(0.5, 1.4)
		var tween := chunk.create_tween().set_parallel()
		tween.tween_property(chunk, "position:x", at.x + away.x, 0.5)
		tween.tween_property(chunk, "position:z", at.z + away.z, 0.5)
		tween.tween_property(chunk, "rotation", Vector3(away.z, 0, away.x) * 5.0, 0.5)
		var drop := chunk.create_tween()
		drop.tween_property(chunk, "position:y", at.y + _random.randf_range(0.2, 0.7), 0.18).set_ease(Tween.EASE_OUT)
		drop.tween_property(chunk, "position:y", 0.05, 0.32).set_ease(Tween.EASE_IN)
		drop.tween_property(chunk, "scale", Vector3.ONE * 0.01, 0.2)
		drop.tween_callback(chunk.queue_free)


## 拆下来的部件弹起来，再飞进玩家怀里。
func collect(mesh: Mesh, from: Vector3, target: Node3D, delay: float, size := 1.0) -> void:
	if get_child_count() > _LIMIT:
		return
	var item := Shapes.add_mesh(self, mesh)
	item.position = from
	item.scale = Vector3.ONE * size
	var top := from + Vector3(_random.randf_range(-0.9, 0.9), _random.randf_range(0.9, 1.6), _random.randf_range(-0.9, 0.9))
	var tween := item.create_tween()
	tween.tween_property(item, "position", top, 0.28).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tween.parallel().tween_property(item, "rotation", Vector3(1, 2, 1) * _random.randf_range(1.0, 2.5), 0.28 + delay)
	tween.tween_interval(delay)
	# 拿东西的人可能先不在了，直接记着他引擎会报错。
	var goal: WeakRef = weakref(target)
	tween.tween_method(func(t: float) -> void:
		var to: Node3D = goal.get_ref()
		if to != null:
			item.position = top.lerp(to.global_position + Vector3.UP, t * t)
			item.scale = Vector3.ONE * size * (1.0 - t * 0.7), 0.0, 1.0, 0.32)
	tween.tween_callback(item.queue_free)


## 晶体的样子：上下两个尖。
static func crystal_mesh(tier: String) -> Mesh:
	var color: Color = Hero.CRYSTALS[tier]["color"]
	return Shapes.model_mesh([
		[Vector3(0, 0.10, 0), Vector3(0.17, 0.24, 0.17), color, Shapes.CONE],
		[Vector3(0, -0.07, 0), Vector3(0.17, 0.12, 0.17), color.darkened(0.25), Shapes.CONE, Vector3(180, 0, 0)]])


## 地上扩散的一圈，表示范围。
func ring(at: Vector3, reach: float, color: Color) -> void:
	for i in 16:
		var direction := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 16.0)
		var spark := _spawn(color, at + direction * 0.4 + Vector3.UP * 0.15, Vector3(0.16, 0.10, 0.34))
		if spark == null:
			return
		spark.rotation.y = TAU * i / 16.0
		var tween := spark.create_tween()
		tween.tween_property(spark, "position", at + direction * reach + Vector3.UP * 0.1, 0.32).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tween.tween_property(spark, "scale", Vector3.ONE * 0.01, 0.14)
		tween.tween_callback(spark.queue_free)


## 抛出去一团东西，飞到 to 时调用 landed。落点先亮一圈。
func lob(from: Vector3, to: Vector3, color: Color, seconds: float, landed: Callable) -> void:
	var blob := _spawn(color, from, Vector3.ONE * 0.26)
	if blob == null:
		return
	ring(to, 1.3, color)
	var tween := blob.create_tween()
	tween.tween_method(func(t: float) -> void:
		blob.position = from.lerp(to, t) + Vector3.UP * sin(t * PI) * 1.6, 0.0, 1.0, seconds)
	tween.tween_callback(landed)
	tween.tween_callback(blob.queue_free)


## 枪口一闪。
func flash(at: Vector3, size: float) -> void:
	var spark := _spawn(Shapes.WARM_GLOW, at, Vector3.ONE * size)
	if spark == null:
		return
	spark.rotation = Vector3(_random.randf(), _random.randf(), _random.randf()) * TAU
	var tween := spark.create_tween()
	tween.tween_property(spark, "scale", Vector3.ONE * 0.01, 0.07)
	tween.tween_callback(spark.queue_free)


func tracer(from: Vector3, to: Vector3, color: Color, width := 0.035) -> void:
	var length := from.distance_to(to)
	if length < 0.1:
		return
	var line := _spawn(color, (from + to) * 0.5, Vector3(width, width, length))
	if line == null:
		return
	line.look_at(to, Vector3.UP if absf((to - from).normalized().y) < 0.98 else Vector3.RIGHT)
	line.scale = Vector3(width, width, length)
	var tween := line.create_tween()
	tween.tween_property(line, "scale", Vector3(0.002, 0.002, length), 0.11)
	tween.tween_callback(line.queue_free)


## 折线电弧。
func arc(from: Vector3, to: Vector3) -> void:
	var before := from
	for i in range(1, 6):
		var at := from.lerp(to, i / 5.0)
		if i < 5:
			at += Vector3(_random.randf_range(-1, 1), _random.randf_range(-1, 1), _random.randf_range(-1, 1)) * 0.25
		tracer(before, at, Shapes.BLUE_GLOW, 0.05)
		before = at


func flame(from: Vector3, to: Vector3) -> void:
	for i in 2:
		var puff := _spawn(Shapes.FIRE_GLOW if _random.randf() < 0.7 else Shapes.WARM_GLOW, from, Vector3.ONE * 0.12)
		if puff == null:
			return
		var end := to + Vector3(_random.randf_range(-1, 1), _random.randf_range(-0.5, 0.8), _random.randf_range(-1, 1)) * 0.5
		var tween := puff.create_tween()
		tween.tween_property(puff, "position", end, 0.32)
		tween.parallel().tween_property(puff, "scale", Vector3.ONE * _random.randf_range(0.35, 0.6), 0.24)
		tween.parallel().tween_property(puff, "rotation", Vector3(3, 2, 1), 0.32)
		tween.tween_property(puff, "scale", Vector3.ONE * 0.01, 0.08)
		tween.tween_callback(puff.queue_free)


## 身上着火时冒的小火苗。
func ember(at: Vector3) -> void:
	var spark := _spawn(Shapes.FIRE_GLOW, at + Vector3(_random.randf_range(-0.3, 0.3), 0, _random.randf_range(-0.3, 0.3)), Vector3.ONE * 0.14)
	if spark == null:
		return
	var tween := spark.create_tween()
	tween.tween_property(spark, "position:y", at.y + 0.9, 0.4)
	tween.parallel().tween_property(spark, "scale", Vector3.ONE * 0.01, 0.4)
	tween.tween_callback(spark.queue_free)


func number(at: Vector3, text: String, color: Color) -> void:
	if get_child_count() > _LIMIT:
		return
	var label := Label3D.new()
	label.text = text
	label.modulate = color
	label.font_size = 64
	label.outline_size = 18
	label.pixel_size = 0.005
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	add_child(label)
	label.position = at + Vector3(_random.randf_range(-0.25, 0.25), 0, 0)
	var tween := label.create_tween()
	tween.tween_property(label, "position:y", at.y + 0.9, 0.6).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.parallel().tween_property(label, "modulate:a", 0.0, 0.25).set_delay(0.35)
	tween.tween_callback(label.queue_free)


func clear() -> void:
	for child in get_children():
		child.queue_free()


func _spawn(color: Color, at: Vector3, size: Vector3) -> MeshInstance3D:
	if get_child_count() > _LIMIT:
		return null
	var part := Shapes.add_cube(self, at, size, color)
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return part
