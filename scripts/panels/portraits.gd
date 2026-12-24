class_name Portraits
extends Node
## 给武器拍照：每把拼出来的都不一样，没法提前画好图标，就在看不见的小画布里照着模型拍一张，存着反复用。
## 挂在 Hud 下面。没有画面的环境里（自动测试）退回主要部件的图标。

## 格子里用方的，武器斜着放；说明卡、主画面上用扁的，放平一点。
const SQUARE := Vector2i(256, 256)
const WIDE := Vector2i(400, 210)
## 最多留几张，多了扔掉最早的。
const _KEEP := 40

static var _booth: Portraits

var _shots: Dictionary[String, SubViewport] = {}


func _enter_tree() -> void:
	_booth = self


func _exit_tree() -> void:
	if _booth == self:
		_booth = null


## 空着手返回 null，用的地方画一只手。
static func of(weapon: Weapon, wide := false) -> Texture2D:
	if weapon == null or weapon.is_empty():
		return null
	if _booth == null or DisplayServer.get_name() == "headless":
		return Icons.icon("part:" + weapon.main_part())
	return _booth._shoot("%s|%s|%s" % [wide, weapon.kind(), ",".join(weapon.ids)], weapon, WIDE if wide else SQUARE)


func _shoot(key: String, weapon: Weapon, space: Vector2i) -> Texture2D:
	if not _shots.has(key):
		if _shots.size() >= _KEEP:
			var oldest: String = _shots.keys()[0]
			_shots[oldest].queue_free()
			_shots.erase(oldest)
		_shots[key] = studio(space)
		add_child(_shots[key])
		_frame(_shots[key], WeaponModels.build(weapon))
	return _shots[key].get_texture()


## 一间小摄影棚：透明底，一盏灯，一台正对着的相机。
static func studio(space: Vector2i) -> SubViewport:
	var room := SubViewport.new()
	room.size = space
	room.transparent_bg = true
	room.own_world_3d = true
	room.msaa_3d = Viewport.MSAA_4X
	room.render_target_update_mode = SubViewport.UPDATE_ONCE
	var air := Environment.new()
	air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.ambient_light_color = Color(0.75, 0.82, 0.92)
	air.ambient_light_energy = 0.85
	var surround := WorldEnvironment.new()
	surround.environment = air
	room.add_child(surround)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 28, 0)
	sun.light_energy = 1.4
	room.add_child(sun)
	return room


## 武器沿 +Z 伸出：从侧面看，头朝左下、柄朝右上，和样张一样斜着放。
static func _frame(room: SubViewport, model: MeshInstance3D) -> void:
	room.add_child(model)
	var turn := Basis.from_euler(Vector3(-0.25, 1.15, 0)) * Basis(Vector3.BACK, -0.72 if room.size.x == room.size.y else -0.34)
	var box := model.get_aabb()
	var low := Vector2.INF
	var high := -Vector2.INF
	for corner in 8:
		var at := turn.inverse() * (box.get_endpoint(corner) - box.get_center())
		low = low.min(Vector2(at.x, at.y))
		high = high.max(Vector2(at.x, at.y))
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	var span := high - low
	camera.size = maxf(span.y, span.x * room.size.y / room.size.x) * 1.04
	camera.transform = Transform3D(turn, box.get_center() + turn.z * 10.0)
	room.add_child(camera)
