class_name Effects
extends Node3D
## 一闪而过的画面效果：飞散的零件、弹道、火苗、伤害数字。都用几个小方块做，到时间自动消失。

const _LIMIT := 90

## 干土的颜色。
const DUST := Color(0.66, 0.55, 0.40)

static var _dusts: Dictionary[Color, ShaderMaterial] = {}
static var _puff_mesh: Mesh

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


## 急闪扬起的一溜土：蹬地那儿一大团，沿路几小团，刹住的地方脚前再推起一堆。at 是起步时脚下，way 是往哪冲（世界里，长短就是冲多远）。
func skid(at: Vector3, way: Vector3, color := DUST) -> void:
	var ahead := way.normalized()
	var side := ahead.cross(Vector3.UP)
	for i in 5:
		_puff(at + side * _random.randf_range(-0.22, 0.22), -ahead * _random.randf_range(0.3, 0.9) + side * _random.randf_range(-0.4, 0.4) + Vector3.UP * _random.randf_range(0.10, 0.35), _random.randf_range(0.30, 0.48), 0.0, color)
	for i in 5:
		var share := 0.22 + 0.13 * i
		# 冲得先快后慢，人经过每一处的时刻照同一条曲线倒推。
		_puff(at + way * share + side * (0.10 if i % 2 == 0 else -0.10), -ahead * 0.15 + side * _random.randf_range(-0.25, 0.25) + Vector3.UP * 0.15, _random.randf_range(0.18, 0.28), (1.0 - sqrt(1.0 - share)) * HeroSkills.DASH_SECONDS, color)
	for i in 6:
		_puff(at + way + ahead * 0.25 + side * _random.randf_range(-0.25, 0.25), ahead * _random.randf_range(0.2, 0.7) + side * _random.randf_range(-0.5, 0.5) + Vector3.UP * _random.randf_range(0.08, 0.30), _random.randf_range(0.20, 0.36), 0.28, color)


## 震开时一脚跺出去的一圈尘土，贴着地推到 reach 米远，脚边溅起几块土。
func shock(at: Vector3, reach: float, color := DUST) -> void:
	_wave(at, reach, color)
	for i in 18:
		var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * (i + _random.randf_range(-0.3, 0.3)) / 18.0)
		_puff(at + way * 0.45, way * reach * _random.randf_range(0.70, 0.86) + Vector3.UP * _random.randf_range(0.05, 0.28), _random.randf_range(0.34, 0.56), 0.0, color)
	burst(at + Vector3.UP * 0.1, color.darkened(0.35), 10, 0.09)


## 一团土：鼓起来，被推着越走越慢，再散成一小点。
func _puff(at: Vector3, drift: Vector3, size: float, wait: float, color: Color) -> void:
	if get_child_count() > _LIMIT:
		return
	if _puff_mesh == null:
		_puff_mesh = Shapes.model_mesh([
			[Vector3.ZERO, Vector3(1.0, 0.78, 1.0), Color.WHITE, Shapes.BALL],
			[Vector3(0.38, -0.08, 0.16), Vector3(0.62, 0.52, 0.62), Color.WHITE, Shapes.BALL],
			[Vector3(-0.32, -0.10, -0.24), Vector3(0.68, 0.50, 0.66), Color.WHITE, Shapes.BALL]])
	var puff := MeshInstance3D.new()
	puff.mesh = _puff_mesh
	puff.material_override = _dust(color)
	puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(puff)
	puff.position = at + Vector3.UP * size * 0.2
	puff.rotation.y = _random.randf() * TAU
	puff.scale = Vector3.ONE * 0.01
	var seconds := _random.randf_range(0.55, 0.85)
	var from := puff.position
	var tween := puff.create_tween()
	tween.tween_interval(wait)
	tween.tween_method(func(t: float) -> void:
		puff.position = from + drift * (1.0 - pow(1.0 - t, 3.0))
		puff.set_instance_shader_parameter("gone", smoothstep(0.30, 1.0, t))
		puff.scale = Vector3.ONE * size * (0.35 + 0.65 * minf(t / 0.18, 1.0) + 0.45 * t), 0.0, 1.0, seconds)
	tween.tween_callback(puff.queue_free)


## 贴着地扩出去的一圈。
func _wave(at: Vector3, reach: float, color: Color) -> void:
	var band := MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.80
	ring.outer_radius = 1.0
	ring.rings = 28
	ring.ring_segments = 5
	band.mesh = ring
	band.material_override = _dust(color)
	band.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(band)
	band.position = at + Vector3.UP * 0.05
	band.scale = Vector3(0.3, 1.0, 0.3)
	var tween := band.create_tween()
	tween.tween_method(func(t: float) -> void:
		var wide := lerpf(0.3, reach, 1.0 - pow(1.0 - t, 2.4))
		band.scale = Vector3(wide, lerpf(1.8, 0.4, t), wide)
		band.set_instance_shader_parameter("gone", smoothstep(0.25, 1.0, t)), 0.0, 1.0, 0.45)
	tween.tween_callback(band.queue_free)


static func _dust(color: Color) -> ShaderMaterial:
	if not _dusts.has(color):
		var paint := ShaderMaterial.new()
		paint.shader = preload("res://scripts/shaders/dust.gdshader")
		paint.set_shader_parameter("tint", color)
		_dusts[color] = paint
	return _dusts[color]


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
