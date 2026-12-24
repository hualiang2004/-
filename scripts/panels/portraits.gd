class_name Portraits
extends Node
## 给东西拍照：武器每把拼出来的都不一样，车也各改各的，没法提前画好图标，就在看不见的小画布里照着模型拍一张，存着反复用。
## 要照片的地方马上拿到一张空白的，一帧拍一张，拍好了自己显出来。
## 挂在 Hud 下面。没有画面的环境里（自动测试）退回图标。

## 格子里用方的，武器斜着放；说明卡、主画面上用扁的，放平一点；车用最大的。
const SQUARE := Vector2i(256, 256)
const WIDE := Vector2i(400, 210)
## 首领的头像：从头顶往下拍身高的几成，四条腿的多拍一点。
const _BUST := 0.31
const _BUST_BEAST := 0.46
const _GARAGE := Vector2i(1200, 560)
## 最多留几张，多了扔掉最早的。
const _KEEP := 60


class Shot:
	var film: ImageTexture
	var space := SQUARE
	var turn := Basis.IDENTITY
	var bust := 1.0
	var build := Callable() ## 拍的时候才搭模型，返回 Node3D


static var _booth: Portraits

var _album: Dictionary[String, ImageTexture] = {}
var _queue: Array[Shot] = []
## 正在拍的那张，下一帧就能取。
var _shooting: Shot
var _room: SubViewport
var _model: Node3D
var _camera: Camera3D


func _enter_tree() -> void:
	_booth = self


func _exit_tree() -> void:
	if _booth == self:
		_booth = null


## 空着手返回 null，用的地方画一只手。
static func of(weapon: Weapon, wide := false) -> Texture2D:
	if weapon == null or weapon.is_empty():
		return null
	if not _can_shoot():
		return Icons.icon("part:" + weapon.main_part())
	# 武器沿 +Z 伸出：从侧面看，头朝左下、柄朝右上，和样张一样斜着放。
	var turn := Basis.from_euler(Vector3(-0.25, 1.15, 0)) * Basis(Vector3.BACK, -0.34 if wide else -0.72)
	return _booth._ask("%s|%s|%s|%s" % [wide, weapon.kind(), weapon.plan, ",".join(weapon.ids)], WIDE if wide else SQUARE, turn, WeaponModels.build.bind(weapon))


## 有图标的东西拍一张大的，说明卡上用，免得把小图标拉糊。编号见 Icons。
static func thing(key: String) -> Texture2D:
	if not _can_shoot():
		return Icons.icon(key)
	if key.begins_with("armor:"):
		# 防具不是方块拼的，直接拍穿在身上的那件，正面朝镜头。
		return _booth._ask(key, SQUARE, Basis.from_euler(Vector3(-0.15, PI + 0.5, 0)), ActorModel.gear_mesh.bind(key.get_slice(":", 1)))
	return _booth._ask(key, SQUARE, Basis.from_euler(Vector3(-0.42, 0.62, 0)), func() -> Node3D: return Shapes.add_mesh(null, Shapes.merge(Icons.parts_of(key), false)))


## 首领的头像。还没有专门的模型时拍借来的那个。
static func face(id: String) -> Texture2D:
	if not _can_shoot():
		return null
	var look: String = id if ActorModel.LOOKS.has(id) else Bosses.ALL[id]["look"]
	var beast: bool = ActorModel.LOOKS[look].get("beast", false)
	return _booth._ask("face|" + look, SQUARE, Basis.from_euler(Vector3(-0.08, PI + (0.22 if beast else 0.45), 0)), _person.bind(look), _BUST_BEAST if beast else _BUST)


## 第几级的车。现在这一级拍的是自己改过的那辆，连同挂着的车厢；别的级别拍原样。
static func car(own: CarBuild, level: int) -> Texture2D:
	if not _can_shoot():
		return Icons.icon("car:%d" % level)
	var build := own
	if level != own.car_level:
		build = CarBuild.new()
		build.grow_to(level)
		build.paint = own.paint
	var key := "car|%d|%s" % [level, hash([build.paint, build.levels, build.mounted, build.gun_levels, build.welded.pieces.size(), build.hitched])]
	return _booth._ask(key, _GARAGE, Basis.from_euler(Vector3(-0.30, PI - 0.80, 0)), _build_car.bind(build))


static func _can_shoot() -> bool:
	return _booth != null and DisplayServer.get_name() != "headless"


func _ask(key: String, space: Vector2i, turn: Basis, build: Callable, bust := 1.0) -> Texture2D:
	if not _album.has(key):
		if _album.size() >= _KEEP:
			_album.erase(_album.keys()[0])
		var shot := Shot.new()
		shot.film = ImageTexture.create_from_image(Image.create_empty(space.x, space.y, false, Image.FORMAT_RGBA8))
		shot.space = space
		shot.turn = turn
		shot.build = build
		shot.bust = bust
		_album[key] = shot.film
		_queue.append(shot)
	return _album[key]


func _process(_delta: float) -> void:
	if _shooting != null:
		var picture := _room.get_texture().get_image()
		picture.convert(Image.FORMAT_RGBA8)
		_shooting.film.update(picture)
		_shooting = null
		_model.free()
	if _queue.is_empty():
		return
	if _room == null:
		_room = studio(SQUARE)
		add_child(_room)
		_camera = Camera3D.new()
		_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		_room.add_child(_camera)
	_shooting = _queue.pop_front()
	_room.size = _shooting.space
	_model = _shooting.build.call()
	_room.add_child(_model)
	_aim(_shooting.turn, _shooting.bust)
	_room.render_target_update_mode = SubViewport.UPDATE_ONCE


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


## 相机朝着 turn 的方向，刚好装下整件东西。bust 小于 1 时只拍最上面那几成。
func _aim(turn: Basis, bust: float) -> void:
	var low := Vector3.INF
	var high := -Vector3.INF
	for mesh: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false) + ([_model] if _model is MeshInstance3D else []):
		if mesh.mesh == null or not mesh.is_visible_in_tree():
			continue
		var box := mesh.get_aabb()
		for corner in 8:
			var at := turn.inverse() * (mesh.global_transform * box.get_endpoint(corner))
			low = low.min(at)
			high = high.max(at)
	var span := high - low
	if bust < 1.0:
		low.y = high.y - span.y * bust
		span = high - low
		# 头像框是六角形，四周留一点，下巴才不会被切掉。
		span = Vector3(0.0, span.y * 1.2, span.z)
	_camera.size = maxf(span.y, span.x * _room.size.y / _room.size.x) * 1.04
	_camera.transform = Transform3D(turn, turn * ((low + high) * 0.5 + Vector3.BACK * (span.z * 0.5 + 5.0)))
	_camera.far = span.z + 20.0


## 人的原样，不带骨架：带着骨架会随机停在某个动作上，脸就歪了。
static func _person(look: String) -> Node3D:
	var title: String = ActorModel.LOOKS[look]["models"][0]
	var body := MeshInstance3D.new()
	body.mesh = load("res://assets/people/%s.res" % title)
	body.material_override = ActorModel._paint(title)
	return body


## 只要外壳，车厢里面不要。
static func _build_car(build: CarBuild) -> Node3D:
	var root := Node3D.new()
	if build.car_level <= 1:
		root.add_child(Shapes.add_mesh(null, Shapes.merge(Icons.parts_of("car:1"))))
	else:
		var made := Car.new()
		made.rebuild(build)
		var shell := made.get_node("Exterior")
		made.remove_child(shell)
		shell.visible = true
		root.add_child(shell)
		var back := made.outer_back()
		made.free()
		if build.hitched:
			for id in build.wagons():
				var wagon := Shapes.add_mesh(root, Shapes.merge(Wagons.shell_parts(id, build)))
				wagon.position.z = back + 0.15 + Catalog.WAGONS[id]["hook"]
				back = wagon.position.z + Catalog.WAGONS[id]["tail"]
	return root
