class_name BenchView
extends UiTouchable
## 整屏页右边转着看的东西：合成页的武器、工坊页的机器。一根手指拖着转，两根手指缩放，没人碰时自己来回慢慢晃。
## 自己有一间小摄影棚，只在看得见时才画。没有显示器时（自动测试）不搭模型，转到几度照样记着。

const _SPACE := Vector2i(1200, 720)
const _FOV := 26.0
## 晃到两边各多少度，一个来回多少秒。
const _SWAY := 26.0
const _SWAY_SECONDS := 9.0

## 从哪边看过去，一开始是侧面。
var yaw := 80.0
var pitch := -14.0
var zoom := 1.0
## 正在合成：飞快地转，停下来时回到侧面。
var rolling := false:
	set(value):
		if rolling and not value:
			reset()
		rolling = value

var _picture := TextureRect.new()
var _room: SubViewport
var _camera: Camera3D
## 转着的东西挂在这里，刚变了样子会弹一下。
var _bench: Node3D
var _model: Node3D
var _box := AABB(Vector3.ONE * -0.5, Vector3.ONE)
var _shown := ""
var _clock := 0.0
var _pop := 0.0
var _fingers: Dictionary[int, Vector2] = {}


func _init() -> void:
	super()
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	add_child(_picture)


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_room = Portraits.studio(_SPACE)
	add_child(_room)
	_bench = Node3D.new()
	_room.add_child(_bench)
	_camera = Camera3D.new()
	_camera.fov = _FOV
	_camera.near = 0.02
	_room.add_child(_camera)
	_picture.texture = _room.get_texture()
	visibility_changed.connect(_wake)
	_wake()


func _wake() -> void:
	_room.render_target_update_mode = SubViewport.UPDATE_ALWAYS if is_visible_in_tree() else SubViewport.UPDATE_DISABLED


## 换一样东西。key 和上次一样就不重搭；build 返回模型，key 为空就清掉。
func show_model(key: String, build := Callable()) -> void:
	if key == _shown or _room == null:
		return
	_shown = key
	if _model != null:
		_model.queue_free()
		_model = null
	if key == "":
		return
	_picture.texture = _room.get_texture()
	_model = build.call()
	_bench.add_child(_model)
	_box = AABB()
	for mesh: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false) + ([_model] if _model is MeshInstance3D else []):
		if mesh.mesh != null:
			var box := _bench.global_transform.affine_inverse() * mesh.global_transform * mesh.get_aabb()
			_box = box if _box.size == Vector3.ZERO else _box.merge(box)
	_model.position -= _box.get_center()


## 没有像样模型的东西（一堆废铁、一桶塑料）直接摆图。
func show_picture(picture: Texture2D) -> void:
	show_model("")
	if _room != null:
		_picture.texture = picture


## 从头看起。
func reset() -> void:
	yaw = 80.0
	pitch = -14.0
	zoom = 1.0
	_clock = 0.0


## 弹一下，再往四面溅火花。
func burst(ink: Color, count: int) -> void:
	_pop = 1.0
	if _room == null:
		return
	var reach := _box.size.length() * 0.5
	for i in count:
		var spark := Shapes.add_mesh(null, Shapes.model_mesh([[Vector3.ZERO, Vector3.ONE * 0.035, Shapes.WARM_GLOW, Shapes.BALL]]))
		_room.add_child(spark)
		var tint := StandardMaterial3D.new()
		tint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		tint.albedo_color = ink
		spark.material_override = tint
		var away := Vector3(randf_range(-1, 1), randf_range(-0.6, 1), randf_range(-1, 1)).normalized() * randf_range(0.6, 1.3) * reach
		var tween := spark.create_tween()
		tween.tween_property(spark, "position", away, 0.7).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		tween.parallel().tween_property(spark, "scale", Vector3.ONE * 0.05, 0.7).set_ease(Tween.EASE_IN)
		tween.tween_callback(spark.queue_free)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if rolling:
		yaw += delta * 260.0
	elif _fingers.is_empty():
		_clock += delta
	_pop = move_toward(_pop, 0.0, delta * 2.5)
	if _room == null:
		return
	_bench.scale = Vector3.ONE * (1.0 + sin(_pop * PI) * 0.25)
	var turn := Basis.from_euler(Vector3(deg_to_rad(pitch), deg_to_rad(yaw + sin(_clock * TAU / _SWAY_SECONDS) * _SWAY), 0))
	# 转到哪一面都装得下：左右看最长的那条，上下看高矮。
	var slope := tan(deg_to_rad(_FOV * 0.5))
	var flat := Vector2(_box.size.x, _box.size.z).length() * 0.5
	var away := maxf(flat / slope * _SPACE.y / _SPACE.x, (_box.size.y * 0.5 + flat * 0.3) / slope) * 1.02 + flat * 0.25
	_camera.transform = Transform3D(turn, turn.z * away * zoom)


func touch_began(finger: int, at: Vector2) -> void:
	_fingers[finger] = at


func touch_moved(finger: int, at: Vector2, _relative: Vector2) -> void:
	if not _fingers.has(finger):
		return
	var before := _fingers[finger]
	_fingers[finger] = at
	if _fingers.size() == 1:
		yaw -= (at.x - before.x) * 0.3
		pitch = clampf(pitch - (at.y - before.y) * 0.2, -80.0, 50.0)
		return
	var other := _fingers[_fingers.keys().filter(func(id: int) -> bool: return id != finger)[0]]
	zoom = clampf(zoom * maxf(1.0, before.distance_to(other)) / maxf(1.0, at.distance_to(other)), 0.5, 1.6)


func touch_ended(finger: int, _cancelled: bool) -> void:
	_fingers.erase(finger)
