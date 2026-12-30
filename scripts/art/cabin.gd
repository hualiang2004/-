class_name Cabin
extends Node3D
## 房车一间屋子的内部：墙板、木肋、圆角车顶、带玻璃的大窗和车里自己的灯光。底层有驾驶台、吊铺和后门，
## 楼上前后都是大窗，挂在后面的车厢有一扇单开门。
## 坐标是车厢坐标，见 Placement。只管样子，碰撞和摆放规则仍在 Car 和 CarBuild。
## 灯不用真的灯：位置和颜色填进 cozy.gdshaderinc，墙、地板和家具按同一套数算光。

const _WALL := 0.08
## 窗台和窗顶离地多高，侧窗多宽。
const WINDOW := Vector2(0.90, 1.66)
const _WIDE := 1.04
## 车顶和墙之间圆角的半径。
const _ROUND := 0.17
const _DADO := 0.82
## 挡风玻璃的下沿和上沿。
const _SCREEN := Vector2(0.80, 1.72)
const _LAMPS := 8
## 车里的东西单独一层，车顶那盏没影子的大灯照不到。
const LAYER := 2
const _SIDES: Array[float] = [-1.0, 1.0]
const _KINDS: Array[String] = ["planks", "stripes", "panels", "dots", "bricks", "checks", "plain", "tin", "quilt"]
const _TRIM := Color(0.42, 0.27, 0.16)
const _FRAME := Color(0.50, 0.33, 0.19)

## 没选花色时，墙和地板跟着内饰和地板的等级变。
const _WALLS: Array[Dictionary] = [
	{"color": Color("8f8c7c"), "second": Color("4b4a44"), "pattern": "tin", "dado": Color("4d6a64")},
	{"color": Color("c08a55"), "second": Color("5a3a22"), "pattern": "planks", "dado": Color("4a736c")},
	{"color": Color("dcc9a3"), "second": Color("b08a4c"), "pattern": "quilt", "dado": Color("4a736c")},
	{"color": Color("dcc9a3"), "second": Color("b08a4c"), "pattern": "quilt", "dado": Color("4a736c")}]
const _FLOORS: Array[Dictionary] = [
	{"color": Color("8a6a4a"), "second": Color("3c2a1c"), "pattern": "planks"},
	{"color": Color("9a6238"), "second": Color("3a2214"), "pattern": "planks"},
	{"color": Color("9a6238"), "second": Color("3a2214"), "pattern": "planks"}]
## 灯的颜色和亮度。
const _WARM := Color(1.0, 0.66, 0.33)
const _FIRE := Color(1.0, 0.42, 0.14)

static var _cozy: ShaderMaterial

## 哪些面要藏起来，名字和 Car 的 _walls 一样。
var walls: Dictionary[String, Node3D] = {}
## 窗外的雨有多大，0 到 1。由 Main 那边的天色给，见 SkyLight。
static var rain := 0.0

var _half := 1.0
var _height := 2.0
var _length := 4.0
var _nose := -1.55
## 第几层，车厢见 CarBuild.WAGON。
var _storey := 0
var _build: CarBuild
var _shells: Array[ShaderMaterial] = []
var _pane := ShaderMaterial.new()
var _lights: Array[Dictionary] = []
var _wipers: Array[Node3D] = []
var _charm: Node3D
var _duck: Node3D
## 灯暗到几成，车被砸时会闪。整间屋子都靠这些灯，所以闪得缓一点，也不全黑。
var dim := 1.0
var _dimmed := 1.0
var _wiped := 0.0
var _time := 0.0
var _groan := 9.0


## nose 是前墙的 z；ladder 是梯子脚下，没有梯子的屋子用不到。
func _init(build: CarBuild, storey: int, nose: float, ladder := Vector3.ZERO) -> void:
	_build = build
	_storey = storey
	_nose = nose
	var space := build.room(storey)
	_half = space.end.x
	_height = space.size.y
	_length = space.size.z
	for wall: String in ["left", "right", "back", "front", "ceiling"]:
		var node := Node3D.new()
		node.name = wall.capitalize()
		add_child(node)
		walls[wall] = node
	_pane.shader = preload("res://scripts/shaders/pane.gdshader")
	_build_floor()
	for side in _SIDES:
		_build_side(side)
	_build_ceiling()
	if storey == 0:
		_build_back()
		_build_front()
	elif storey >= CarBuild.WAGON:
		_build_wagon_door()
		_window_wall(walls["front"], _nose, 1.0)
	else:
		_window_wall(walls["back"], _length, -1.0)
		_window_wall(walls["front"], _nose, 1.0)
		_dress_sill()
	if storey < CarBuild.WAGON and build.storeys() > 1:
		_build_ladder(ladder)
	light_up()


func _ready() -> void:
	_process(0.0)


# ---- 材质和灯 ----

## 车里的零件和家具用的材质，全车共用一份。
static func paint() -> ShaderMaterial:
	if _cozy == null:
		_cozy = ShaderMaterial.new()
		_cozy.shader = preload("res://scripts/shaders/painted_cozy.gdshader")
		_cozy.set_shader_parameter("surfaces", preload("res://assets/paint/surfaces.webp"))
		_cozy.set_shader_parameter("dust_share", 0.0)
	return _cozy


## 把一个模型换成车里的光照。
static func dress(node: Node) -> void:
	for part: MeshInstance3D in ([node] if node is MeshInstance3D else []) + node.find_children("*", "MeshInstance3D", true, false):
		part.layers = LAYER
		if part.mesh == null:
			continue
		for i in part.mesh.get_surface_count():
			if part.mesh.surface_get_material(i) == Shapes.material("solid"):
				part.set_surface_override_material(i, paint())


## 一件家具：做过细模型的用细的，其余还是原来的零件。dark 是灯关着。
static func furniture(id: String, parts: Array, dark: bool) -> MeshInstance3D:
	if not Sculpts.has("home_" + id):
		return Shapes.model(parts)
	var part := MeshInstance3D.new()
	part.mesh = Sculpts.mesh("home_" + id)
	if dark:
		var off := StandardMaterial3D.new()
		off.vertex_color_use_as_albedo = true
		off.vertex_color_is_srgb = true
		off.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		off.albedo_color = Color(0.20, 0.20, 0.22)
		for i in part.mesh.get_surface_count():
			if part.mesh.surface_get_material(i) == Shapes.material("bright"):
				part.set_surface_override_material(i, off)
	return part


func _shell(look: Dictionary, extra := {}) -> ShaderMaterial:
	var result := ShaderMaterial.new()
	result.shader = preload("res://scripts/shaders/cabin.gdshader")
	result.set_shader_parameter("surfaces", preload("res://assets/paint/surfaces.webp"))
	result.set_shader_parameter("tone", look["color"])
	result.set_shader_parameter("second", look["second"])
	result.set_shader_parameter("kind", _KINDS.find(look["pattern"]))
	for key: String in extra:
		result.set_shader_parameter(key, extra[key])
	_shells.append(result)
	return result


## 吸顶灯在哪几处，长的屋子装两盏。
func _ceiling_lamps() -> Array[float]:
	return [_length * 0.62] if _length < 4.6 else [maxf(1.5, _length * 0.26), _length * 0.76]


## 灯摆在哪儿：车自带的吸顶灯、吊铺灯和仪表盘，加上亮着的家具。
func light_up() -> void:
	_lights = []
	for z in _ceiling_lamps():
		_lights.append({"at": Vector3(0, _height - 0.16, z), "color": _WARM, "power": 1.10 if _ceiling_lamps().size() == 1 else 0.85, "far": 4.6})
	if _storey == 0:
		_lights.append({"at": Vector3(0.42, 1.62, _nose + 0.72), "color": _WARM, "power": 0.62, "far": 3.2})
		_lights.append({"at": Vector3(-0.42, 1.02, _nose + 0.50), "color": Color(1.0, 0.55, 0.22), "power": 0.10, "far": 1.3})
	elif _storey < CarBuild.WAGON:
		_lights.append({"at": Vector3(-_half + 0.78, WINDOW.x + 0.26, _nose + 0.22), "color": _WARM, "power": 0.42, "far": 3.0})
	for item in _build.placed:
		if item.storey != _storey or item.off or _lights.size() >= _LAMPS:
			continue
		if Catalog.FACILITIES[item.id].get("use") != "lamp":
			continue
		var glow := PartModels.glow_of(item.id)
		var fire := item.id in ["stove", "candle", "lantern"]
		_lights.append({"at": item.pose() * (glow[0] + Vector3(0.10, 0, 0)), "color": _FIRE if fire else glow[1] as Color,
			"power": 0.42 if fire else 0.30, "far": 2.8, "fire": fire, "stove": item.id == "stove"})
	var spots := PackedVector4Array()
	for light in _lights:
		var at: Vector3 = light["at"]
		spots.append(Vector4(at.x, at.y, at.z, light["far"]))
	for each: ShaderMaterial in _shells + [paint()]:
		each.set_shader_parameter("room_size", Vector3(_half, _height, _length))
		each.set_shader_parameter("room_nose", _nose)
		each.set_shader_parameter("lamps", spots)
		each.set_shader_parameter("lamp_count", _lights.size())


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_time += delta
	var world := get_world_3d()
	var sky := world.environment
	var day := Color(0.5, 0.5, 0.5)
	if sky != null:
		day = sky.ambient_light_color.srgb_to_linear() * sky.ambient_light_energy
	# 外面越暗，灯显得越亮、越暖。
	var dusk := 1.0 - smoothstep(0.05, 0.55, day.get_luminance())
	var gain := lerpf(0.55, 1.25, dusk)
	_dimmed = move_toward(_dimmed, lerpf(0.45, 1.0, dim), delta * 5.0)
	var tints := PackedVector3Array()
	for light in _lights:
		var color := (light["color"] as Color).srgb_to_linear()
		var power: float = light["power"] * gain * _dimmed
		if light.get("fire", false):
			power *= 1.0 + 0.16 * sin(_time * 9.0) * sin(_time * 5.3 + 1.0) + 0.07 * sin(_time * 23.0)
		tints.append(Vector3(color.r, color.g, color.b) * power * 3.2)
	var back := global_transform.affine_inverse()
	var outside := Vector3(day.r, day.g, day.b) * 1.25
	for each: ShaderMaterial in _shells + [paint()]:
		each.set_shader_parameter("lamp_colors", tints)
		each.set_shader_parameter("daylight", outside)
	paint().set_shader_parameter("to_room", back)
	_pane.set_shader_parameter("rain", rain)
	_pane.set_shader_parameter("glow", Vector3(0.9, 0.42, 0.14) * dusk)
	_wiped = move_toward(_wiped, 1.0 if rain > 0.05 else 0.0, delta)
	var sweep := sin(_time * 2.6) * 0.96
	_pane.set_shader_parameter("wiped", _wiped)
	_pane.set_shader_parameter("sweep", sweep)
	for wiper in _wipers:
		wiper.rotation.z = -lerpf(1.35, sweep, _wiped)
	if _charm != null:
		_charm.rotation = Vector3(0.10 * sin(_time * 1.7), 0.5 * sin(_time * 0.6), 0.09 * sin(_time * 2.1 + 0.7))
		_duck.rotation = Vector3(0.05 * sin(_time * 2.9), 0.35, 0.06 * sin(_time * 2.3))
	Sounds.hearth(_lights.any(func(light: Dictionary) -> bool: return light.get("stove", false)))
	_listen(delta, dusk)


## 夜里隔着车壁，远处偶尔传来几声丧尸。只有声音，不代表附近真有。
func _listen(delta: float, dusk: float) -> void:
	_groan -= delta
	if _groan > 0.0:
		return
	_groan = randf_range(11.0, 26.0)
	if dusk > 0.6:
		Sounds.play_at("growl%d" % randi_range(1, 4), global_position + Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU) * randf_range(9.0, 22.0) + Vector3.UP, -13.0)


# ---- 搭车厢 ----

func _slab(parent: Node3D, blocks: Array, look: ShaderMaterial) -> void:
	var part := Shapes.add_mesh(parent, Shapes.merge(blocks.map(func(block: Array) -> Array:
		return [block[0], block[1], Color.WHITE, Shapes.SLAB]), false))
	part.material_override = look
	part.layers = LAYER


func _trim(parent: Node3D, parts: Array) -> void:
	if not parts.is_empty():
		dress(Shapes.add_mesh(parent, Shapes.merge(parts, false)))


func _model(parent: Node3D, title: String, at: Vector3, size := Vector3.ONE, turn := Vector3.ZERO) -> MeshInstance3D:
	var part := Shapes.add_mesh(parent, Sculpts.mesh(title))
	part.transform = Transform3D(Basis.from_euler(turn) * Basis.from_scale(size), at)
	dress(part)
	return part


func _wall_look() -> Dictionary:
	if _build.wallpaper > 0:
		return Catalog.WALLPAPERS[_build.wallpaper]
	return _WALLS[_build.levels["walls"]]


func _wall_shell() -> ShaderMaterial:
	var look := _wall_look()
	return _shell(look, {"dado": look.get("dado", (look["second"] as Color).darkened(0.35)), "dado_top": _DADO, "board": 0.125})


func _build_floor() -> void:
	var look: Dictionary = Catalog.FLOORINGS[_build.flooring] if _build.flooring > 0 else _FLOORS[_build.levels["floor"]]
	var area := Rect2(-_half, _nose, _half * 2.0, _length - _nose)
	var shell := _shell(look, {"board": 0.145, "mat_end": 0.0 if _storey == 0 else -100.0, "contact": _contact(area),
		"contact_area": Vector4(area.position.x, area.position.y, area.size.x, area.size.y)})
	var middle := (_length + _nose) * 0.5
	var ground := Node3D.new()
	ground.name = "Floor"
	add_child(ground)
	_slab(ground, [[Vector3(0, -_WALL * 0.5, middle), Vector3(_half * 2 + _WALL * 2, _WALL, _length - _nose)]], shell)
	# 驾驶位和起居间之间一道黄铜压条。
	if _storey == 0:
		_trim(ground, [[Vector3(0, 0.004, 0), Vector3(_half * 2, 0.010, 0.05), Color(0.62, 0.47, 0.24)]])
	if _build.levels["floor"] >= 2:
		var rug := _model(ground, "home_long_rug", Vector3(0, 0.002, _length * 0.5), Vector3(minf(0.95, _half * 0.95), 1.0, (_length - 0.6) / 1.80))
		rug.name = "Rug"


## 家具压在地上的影子，算成一小张图。
func _contact(area: Rect2) -> ImageTexture:
	var wide := 40
	var long := ceili(area.size.y * 20.0)
	var image := Image.create_empty(wide, long, false, Image.FORMAT_L8)
	image.fill(Color.WHITE)
	var step := Vector2(area.size.x / wide, area.size.y / long)
	for item in _build.placed:
		if item.storey != _storey or item.on() != "floor":
			continue
		var reach := item.extents().grow(0.22)
		var own := Catalog.bounds(item.id)
		var back := item.pose().affine_inverse()
		var from := ((reach.position + Vector2(item.at.x, item.at.z) - area.position) / step).floor()
		var to := ((reach.end + Vector2(item.at.x, item.at.z) - area.position) / step).ceil()
		for y in range(maxi(0, int(from.y)), mini(long, int(to.y))):
			for x in range(maxi(0, int(from.x)), mini(wide, int(to.x))):
				var spot := area.position + (Vector2(x, y) + Vector2.ONE * 0.5) * step
				var local := back * Vector3(spot.x, 0, spot.y)
				var gap := Vector2(maxf(maxf(own.position.x - local.x, local.x - own.end.x), 0.0), maxf(maxf(own.position.z - local.z, local.z - own.end.z), 0.0)).length()
				var shade := 1.0 - 0.62 * exp(-gap * 11.0)
				image.set_pixel(x, y, Color.WHITE * minf(image.get_pixel(x, y).r, shade))
	return ImageTexture.create_from_image(image)


## 侧窗的位置：底层驾驶位一扇，后面每隔一米八左右一扇大的。
func _windows() -> Array[Vector2]:
	var result: Array[Vector2] = []
	if _storey == 0:
		result.append(Vector2(_nose + 0.40, -0.20))
	var count := maxi(1, roundi(_length / 1.9))
	for i in count:
		var z := _length * (i + 0.5) / count
		result.append(Vector2(z - _WIDE * 0.5, z + _WIDE * 0.5))
	return result


func _build_side(side: float) -> void:
	var node := walls["left" if side < 0 else "right"]
	var x := side * (_half + _WALL * 0.5)
	var middle := (WINDOW.x + WINDOW.y) * 0.5
	var tall := WINDOW.y - WINDOW.x
	var top := _height - _ROUND
	var blocks: Array = [
		[Vector3(x, WINDOW.x * 0.5, (_nose + _length) * 0.5), Vector3(_WALL, WINDOW.x, _length - _nose)],
		[Vector3(x, (WINDOW.y + top) * 0.5, (_nose + _length) * 0.5), Vector3(_WALL, top - WINDOW.y, _length - _nose)]]
	var parts: Array = []
	var panes: Array = []
	var start := _nose
	var ribs: Array[float] = []
	for window in _windows():
		blocks.append([Vector3(x, middle, (start + window.x) * 0.5), Vector3(_WALL, tall, window.x - start)])
		if start > _nose:
			ribs.append((start + window.x) * 0.5)
		start = window.y
		_frame_window(parts, side, window)
		panes.append([Vector3(side * (_half + 0.055), middle, (window.x + window.y) * 0.5), Vector2((window.y - window.x) * 0.5, tall * 0.5), Basis(Vector3.UP, -side * PI * 0.5), Color.BLACK])
		if window.x > 0.0 and _build.levels["walls"] >= 2:
			_hang_curtains(node, parts, side, window)
	blocks.append([Vector3(x, middle, (start + _length) * 0.5), Vector3(_WALL, tall, _length - start)])
	_slab(node, blocks, _wall_shell())
	# 踢脚线、墙裙上沿的木条、窗顶上一道细条。
	var inner := side * (_half - 0.010)
	parts.append([Vector3(inner, 0.045, _length * 0.5), Vector3(0.022, 0.09, _length), _TRIM])
	parts.append([Vector3(inner, _DADO + 0.012, (_length + _nose) * 0.5), Vector3(0.030, 0.036, _length - _nose), _FRAME])
	parts.append([Vector3(inner, top - 0.02, (_length + _nose) * 0.5), Vector3(0.020, 0.030, _length - _nose), _FRAME])
	for z in ribs:
		_add_rib(parts, side, z)
	_trim(node, parts)
	_glaze(node, panes)
	if _build.levels["walls"] >= 3:
		_string_lights(node, side)


## 一扇窗的木框：外圈、窗台、中间一根细棂，四角垫成圆的。
func _frame_window(parts: Array, side: float, window: Vector2) -> void:
	var center := (window.x + window.y) * 0.5
	var wide := window.y - window.x
	var middle := (WINDOW.x + WINDOW.y) * 0.5
	var tall := WINDOW.y - WINDOW.x
	var x := side * (_half + 0.030)
	for z: float in [window.x + 0.010, window.y - 0.010]:
		parts.append([Vector3(x, middle, z), Vector3(0.115, tall + 0.05, 0.045), _FRAME])
	parts.append([Vector3(x, WINDOW.y - 0.010, center), Vector3(0.115, 0.045, wide + 0.06), _FRAME])
	parts.append([Vector3(side * (_half + 0.012), WINDOW.x + 0.004, center), Vector3(0.15, 0.030, wide + 0.10), _FRAME.lightened(0.12)])
	parts.append([Vector3(side * (_half + 0.055), WINDOW.x + tall * 0.70, center), Vector3(0.030, 0.026, wide), _FRAME])
	for z: float in [-1.0, 1.0]:
		for y: float in [-1.0, 1.0]:
			parts.append([Vector3(side * (_half + 0.050), middle + y * (tall * 0.5 - 0.035), center + z * (wide * 0.5 - 0.045)), Vector3(0.05, 0.12, 0.05), _FRAME, Shapes.BOX, Vector3(z * y * 45.0, 0, 0)])


## 木肋：贴着墙上去，顺着圆角拐到车顶，像船舱一样。
func _add_rib(parts: Array, side: float, z: float) -> void:
	var top := _height - _ROUND
	parts.append([Vector3(side * (_half - 0.012), top * 0.5, z), Vector3(0.030, top, 0.060), _FRAME])
	for i in 4:
		var angle := (i + 0.5) / 4.0 * PI * 0.5
		var spot := Vector3(side * (_half - _ROUND + cos(angle) * (_ROUND - 0.012)), top + sin(angle) * (_ROUND - 0.012), z)
		parts.append([spot, Vector3(0.030, 0.078, 0.060), _FRAME, Shapes.BOX, Vector3(0, 0, side * rad_to_deg(angle))])
	parts.append([Vector3(side * (_half - _ROUND) * 0.5, _height - 0.012, z), Vector3(_half - _ROUND, 0.030, 0.060), _FRAME])
	for y: float in [0.45, 1.22]:
		parts.append([Vector3(side * (_half - 0.030), y, z), Vector3(0.012, 0.024, 0.024), Color(0.62, 0.47, 0.24), Shapes.ROD, Vector3(0, 0, 90)])


## 窗帘：一根铜杆，两边各收着一幅布。
func _hang_curtains(node: Node3D, parts: Array, side: float, window: Vector2) -> void:
	var rod := WINDOW.y + 0.035
	parts.append([Vector3(side * (_half - 0.040), rod, (window.x + window.y) * 0.5), Vector3(0.018, window.y - window.x + 0.30, 0.018), Color(0.62, 0.47, 0.24), Shapes.ROD, Vector3(90, 0, 0)])
	for end in _SIDES:
		var z := window.x - 0.10 if end < 0 else window.y + 0.10
		if _hung(side, z - end * 0.12):
			continue
		# 模型往 +x 鼓、往 +z 展开；右墙和后面那一幅各翻一次。
		_model(node, "inner_curtain", Vector3(side * (_half - 0.008), rod + 0.005, z), Vector3(-side, 1.0, -end))


## 这面侧墙的 z 处挂着画或钟这类东西，那一幅窗帘就不挂，免得盖住。
func _hung(side: float, z: float) -> bool:
	for item in _build.placed:
		var reach := item.extents().grow(0.10)
		if item.storey == _storey and item.on() == "wall" and item.at.x * side > _half - 0.2 and z > item.at.z + reach.position.y and z < item.at.z + reach.end.y:
			return true
	return false


## 墙和车顶之间的圆角。
func _cove(parent: Node3D, side: float, shell: ShaderMaterial) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var center := Vector2(side * (_half - _ROUND), _height - _ROUND)
	for i in 6:
		var corners: Array[Vector3] = []
		var slopes: Array[Vector3] = []
		for step: int in [i, i + 1]:
			var angle := step / 6.0 * PI * 0.5
			var way := Vector2(side * cos(angle), sin(angle))
			for z: float in [_nose, _length]:
				corners.append(Vector3(center.x + way.x * _ROUND, center.y + way.y * _ROUND, z))
				slopes.append(Vector3(-way.x, -way.y, 0))
		for j: int in ([0, 2, 1, 1, 2, 3] if side > 0 else [0, 1, 2, 1, 3, 2]):
			tool.set_normal(slopes[j])
			tool.add_vertex(corners[j])
	var part := Shapes.add_mesh(parent, tool.commit())
	part.material_override = shell
	part.layers = LAYER


func _build_ceiling() -> void:
	var node := walls["ceiling"]
	var look := _wall_look()
	var pale: Color = (look["color"] as Color).lerp(Color("e4d2ae"), 0.55)
	var shell := _shell({"color": pale, "second": (look["second"] as Color).lerp(pale, 0.25), "pattern": "planks"}, {"board": 0.115})
	var flat := _half - _ROUND
	var middle := (_length + _nose) * 0.5
	var y := _height + _WALL * 0.5
	var hatch := _hatch()
	if hatch.size.x > 0.0:
		var side_wide := flat - hatch.end.x
		for side in _SIDES:
			_slab(node, [[Vector3(side * (hatch.end.x + side_wide * 0.5), y, middle), Vector3(side_wide, _WALL, _length - _nose)]], shell)
		_slab(node, [[Vector3(0, y, (_nose + hatch.position.y) * 0.5), Vector3(hatch.size.x, _WALL, hatch.position.y - _nose)],
			[Vector3(0, y, (hatch.end.y + _length) * 0.5), Vector3(hatch.size.x, _WALL, _length - hatch.end.y)]], shell)
		var center := hatch.get_center()
		var parts: Array = []
		for side in _SIDES:
			parts.append([Vector3(side * hatch.end.x, _height + 0.03, center.y), Vector3(0.05, 0.13, hatch.size.y + 0.09), _FRAME])
			parts.append([Vector3(0, _height + 0.03, center.y + side * hatch.size.y * 0.5), Vector3(hatch.size.x + 0.05, 0.13, 0.05), _FRAME])
		parts.append([Vector3(0, _height + 0.05, center.y), Vector3(0.026, 0.030, hatch.size.y), _FRAME])
		_trim(node, parts)
		_glaze(node, [[Vector3(0, _height + 0.07, center.y), hatch.size * 0.5, Basis(Vector3.RIGHT, PI * 0.5), Color.GREEN]])
	else:
		_slab(node, [[Vector3(0, y, middle), Vector3(flat * 2.0, _WALL, _length - _nose)]], shell)
	for side in _SIDES:
		_cove(node, side, shell)
	for z in _ceiling_lamps():
		_model(node, "inner_lamp", Vector3(0, _height, z))


## 头顶的天窗，只有上面没有楼层时才有。
func _hatch() -> Rect2:
	return Rect2(-0.34, 0.30, 0.68, 0.92) if _storey >= _build.storeys() - 1 else Rect2()


func _build_back() -> void:
	var node := walls["back"]
	var z := _length + _WALL * 0.5
	var low := 1.06
	var high := 1.69
	var shell := _wall_shell()
	# 两扇门上各一个窗洞，和 inner_door 的一样大。出租车窄，门跟着收窄。
	var wide := minf(1.0, _half * 1.12)
	var edge := 0.74 * wide
	_slab(node, [
		[Vector3(0, low * 0.5, z), Vector3(_half * 2 + _WALL * 2, low, _WALL)],
		[Vector3(0, (high + _height) * 0.5, z), Vector3(_half * 2 + _WALL * 2, _height - high, _WALL)],
		[Vector3(0, (low + high) * 0.5, z), Vector3(0.24 * wide, high - low, _WALL)],
		[Vector3(-(_half + edge + _WALL) * 0.5, (low + high) * 0.5, z), Vector3(_half + _WALL - edge, high - low, _WALL)],
		[Vector3((_half + edge + _WALL) * 0.5, (low + high) * 0.5, z), Vector3(_half + _WALL - edge, high - low, _WALL)]], shell)
	_model(node, "inner_door", Vector3(0, 0, _length), Vector3(wide, 1.0, 1.0))
	_glaze(node, _SIDES.map(func(side: float) -> Array:
		return [Vector3(side * 0.43 * wide, (low + high) * 0.5, _length + 0.05), Vector2(0.31 * wide, (high - low) * 0.5), Basis(Vector3.UP, PI), Color.BLACK]))


## 车厢的门在车尾正中，和外面看到的是同一扇。
func _build_wagon_door() -> void:
	var node := walls["back"]
	var z := _length + _WALL * 0.5
	var hole := Rect2(-0.24, 1.06, 0.48, 0.54)
	var beside := _half + _WALL - hole.end.x
	_slab(node, [
		[Vector3(0, hole.position.y * 0.5, z), Vector3(_half * 2 + _WALL * 2, hole.position.y, _WALL)],
		[Vector3(0, (hole.end.y + _height) * 0.5, z), Vector3(_half * 2 + _WALL * 2, _height - hole.end.y, _WALL)],
		[Vector3(-hole.end.x - beside * 0.5, hole.get_center().y, z), Vector3(beside, hole.size.y, _WALL)],
		[Vector3(hole.end.x + beside * 0.5, hole.get_center().y, z), Vector3(beside, hole.size.y, _WALL)]], _wall_shell())
	_model(node, "inner_door_one", Vector3(0, 0, _length))
	_glaze(node, [[Vector3(0, hole.get_center().y, _length + 0.05), hole.size * 0.5, Basis(Vector3.UP, PI), Color.BLACK]])


## 前后墙上的一排大窗，两边收着窗帘。toward 是屋里在墙的哪一边，1 是 +z。
func _window_wall(node: Node3D, z: float, toward: float) -> void:
	var open := _half - 0.30
	var middle := (WINDOW.x + WINDOW.y) * 0.5
	var tall := WINDOW.y - WINDOW.x
	var into := func(depth: float) -> float: return z + toward * depth
	var beside := _half + _WALL - open
	_slab(node, [
		[Vector3(0, WINDOW.x * 0.5, into.call(-_WALL * 0.5)), Vector3(_half * 2 + _WALL * 2, WINDOW.x, _WALL)],
		[Vector3(0, (WINDOW.y + _height) * 0.5, into.call(-_WALL * 0.5)), Vector3(_half * 2 + _WALL * 2, _height - WINDOW.y, _WALL)],
		[Vector3(-open - beside * 0.5, middle, into.call(-_WALL * 0.5)), Vector3(beside, tall, _WALL)],
		[Vector3(open + beside * 0.5, middle, into.call(-_WALL * 0.5)), Vector3(beside, tall, _WALL)]], _wall_shell())
	var parts: Array = [
		[Vector3(0, WINDOW.y - 0.010, into.call(-0.030)), Vector3(open * 2 + 0.06, 0.045, 0.115), _FRAME],
		[Vector3(0, WINDOW.x + 0.004, into.call(-0.012)), Vector3(open * 2 + 0.10, 0.030, 0.15), _FRAME.lightened(0.12)],
		[Vector3(0, WINDOW.x + tall * 0.70, into.call(-0.055)), Vector3(open * 2, 0.026, 0.030), _FRAME],
		[Vector3(0, middle, into.call(-0.050)), Vector3(0.050, tall, 0.050), _FRAME],
		[Vector3(0, 0.045, into.call(0.010)), Vector3(_half * 2, 0.09, 0.022), _TRIM],
		[Vector3(0, _DADO + 0.012, into.call(0.010)), Vector3(_half * 2, 0.036, 0.030), _FRAME]]
	for side in _SIDES:
		parts.append([Vector3(side * (open - 0.010), middle, into.call(-0.030)), Vector3(0.045, tall + 0.05, 0.115), _FRAME])
		for y: float in [-1.0, 1.0]:
			parts.append([Vector3(side * (open - 0.045), middle + y * (tall * 0.5 - 0.035), into.call(-0.050)), Vector3(0.05, 0.12, 0.05), _FRAME, Shapes.BOX, Vector3(0, 0, side * y * 45.0)])
	if _build.levels["walls"] >= 2:
		var rod := WINDOW.y + 0.035
		parts.append([Vector3(0, rod, into.call(0.040)), Vector3(0.018, open * 2 + 0.30, 0.018), Color(0.62, 0.47, 0.24), Shapes.ROD, Vector3(0, 0, 90)])
		for side in _SIDES:
			# 模型的 +x 朝屋里，+z 朝窗户中间。
			var curtain := _model(node, "inner_curtain", Vector3.ZERO)
			curtain.transform = Transform3D(Basis(Vector3(0, 0, toward), Vector3.UP, Vector3(-side, 0, 0)), Vector3(side * (open + 0.10), rod + 0.005, into.call(0.008)))
	_trim(node, parts)
	_glaze(node, [[Vector3(0, middle, into.call(-0.055)), Vector2(open, tall * 0.5), Basis.IDENTITY if toward > 0 else Basis(Vector3.UP, PI), Color.BLACK]])


## 楼上前窗下面的窄台子，摆着花、书和望远镜，站在这儿看路。
func _dress_sill() -> void:
	var node := walls["front"]
	var parts: Array = [[Vector3(0, WINDOW.x - 0.015, _nose + 0.09), Vector3(_half * 2 - 0.36, 0.035, 0.20), _FRAME.lightened(0.18), Shapes.ROUND]]
	for x: float in [-_half + 0.34, _half - 0.34]:
		parts.append([Vector3(x, WINDOW.x - 0.10, _nose + 0.08), Vector3(0.035, 0.15, 0.14), _FRAME])
	# 望远镜：两根筒、中间的转轴和目镜。
	for x: float in [-0.034, 0.034]:
		parts.append([Vector3(0.36 + x, WINDOW.x + 0.036, _nose + 0.09), Vector3(0.058, 0.12, 0.058), Color(0.20, 0.24, 0.20), Shapes.ROD, Vector3(90, 20, 0)])
		parts.append([Vector3(0.385 + x, WINDOW.x + 0.036, _nose + 0.16), Vector3(0.036, 0.05, 0.036), Shapes.BLACK, Shapes.ROD, Vector3(90, 20, 0)])
	parts.append([Vector3(0.365, WINDOW.x + 0.045, _nose + 0.10), Vector3(0.022, 0.06, 0.022), Color(0.62, 0.47, 0.24), Shapes.ROD, Vector3(90, 20, 0)])
	_trim(node, parts)
	_model(node, "home_potted", Vector3(-_half + 0.42, WINDOW.x, _nose + 0.09), Vector3.ONE * 0.62)
	_model(node, "home_desk_lamp", Vector3(-_half + 0.72, WINDOW.x, _nose + 0.09), Vector3.ONE * 0.72, Vector3(0, -PI * 0.5, 0))
	_model(node, "home_books", Vector3(0.0, WINDOW.x, _nose + 0.09), Vector3.ONE * 0.72, Vector3(0, PI * 0.5, 0))


## 靠右墙的木梯，缠着麻绳。能上楼就顶到天花板的洞口，能下楼就在地上开一个盖板。
func _build_ladder(at: Vector3) -> void:
	var goes_up := _storey < _build.storeys() - 1
	var top := _height if goes_up else 0.95
	var brass := Color(0.62, 0.47, 0.24)
	var parts: Array = []
	for z: float in [-0.20, 0.20]:
		parts.append([at + Vector3(0, top * 0.5, z), Vector3(0.052, top, 0.040), _FRAME.lightened(0.10)])
		if not goes_up:
			parts.append([at + Vector3(0, top, z), Vector3.ONE * 0.065, brass, Shapes.BALL])
	for i in floori(top / 0.27):
		var y := 0.18 + i * 0.27
		parts.append([at + Vector3(-0.004, y, 0), Vector3(0.038, 0.42, 0.038), Color(0.72, 0.52, 0.32), Shapes.ROD, Vector3(90, 0, 0)])
		for z: float in [-0.165, 0.165]:
			parts.append([at + Vector3(-0.004, y, z), Vector3(0.050, 0.034, 0.050), Color(0.80, 0.70, 0.50), Shapes.ROD, Vector3(90, 0, 0)])
	if goes_up:
		var hole := at + Vector3(-0.22, _height, 0)
		parts.append([hole - Vector3(0, 0.006, 0), Vector3(0.60, 0.012, 0.60), Color(0.10, 0.07, 0.05), Shapes.SLAB])
		_hole_frame(parts, hole - Vector3(0, 0.014, 0))
	if _storey > 0:
		var lid := at + Vector3(-0.22, 0, 0)
		for i in 4:
			parts.append([lid + Vector3(-0.225 + i * 0.15, 0.012, 0), Vector3(0.144, 0.022, 0.60), Color(0.60, 0.42, 0.26).darkened(0.12 * (i % 2)), Shapes.SLAB])
		_hole_frame(parts, lid + Vector3(0, 0.013, 0))
		parts.append([lid + Vector3(-0.20, 0.034, 0), Vector3(0.035, 0.022, 0.15), brass, Shapes.ROUND])
	_trim(self, parts)


## 上下楼的洞口四边一圈木框。
func _hole_frame(parts: Array, at: Vector3) -> void:
	for side in _SIDES:
		parts.append([at + Vector3(side * 0.31, 0, 0), Vector3(0.045, 0.030, 0.665), _FRAME])
		parts.append([at + Vector3(0, 0, side * 0.31), Vector3(0.62, 0.030, 0.045), _FRAME])


func _build_front() -> void:
	var node := walls["front"]
	var parts: Array = []
	var middle := (_SCREEN.x + _SCREEN.y) * 0.5
	var tall := _SCREEN.y - _SCREEN.x
	var glass := _half - 0.08
	_slab(node, [[Vector3(0, (_SCREEN.y + _height) * 0.5, _nose - 0.04), Vector3(_half * 2 + 0.16, _height - _SCREEN.y, _WALL)],
		[Vector3(0, _SCREEN.x * 0.5, _nose - 0.04), Vector3(_half * 2 + 0.16, _SCREEN.x, _WALL)]], _wall_shell())
	# 挡风玻璃中间一根立柱，两边的柱子往里斜，四角是圆的。
	for side in _SIDES:
		parts.append([Vector3(side * (_half - 0.035), middle, _nose + 0.01), Vector3(0.11, tall + 0.10, 0.12), _FRAME])
		for y: float in [-1.0, 1.0]:
			parts.append([Vector3(side * (glass - 0.035), middle + y * (tall * 0.5 - 0.035), _nose), Vector3(0.05, 0.17, 0.08), _FRAME, Shapes.BOX, Vector3(0, 0, side * y * 45.0)])
	parts.append([Vector3(0, middle, _nose - 0.01), Vector3(0.050, tall, 0.06), _FRAME])
	parts.append([Vector3(0, _SCREEN.y - 0.005, _nose + 0.01), Vector3(_half * 2, 0.05, 0.10), _FRAME])
	# 遮阳板，一边夹着照片，一边夹着地图。
	for side in _SIDES:
		parts.append([Vector3(side * 0.46 * _half, _SCREEN.y - 0.085, _nose + 0.13), Vector3(0.60 * _half, 0.014, 0.17), Color(0.62, 0.47, 0.33), Shapes.ROUND, Vector3(28, 0, 0)])
	parts.append([Vector3(-0.56 * _half, _SCREEN.y - 0.105, _nose + 0.165), Vector3(0.10, 0.005, 0.075), Shapes.CREAM, Shapes.SLAB, Vector3(28, 6, 0)])
	parts.append([Vector3(-0.40 * _half, _SCREEN.y - 0.105, _nose + 0.165), Vector3(0.085, 0.005, 0.065), Color(0.55, 0.70, 0.74), Shapes.SLAB, Vector3(28, -8, 0)])
	parts.append([Vector3(0.50 * _half, _SCREEN.y - 0.105, _nose + 0.165), Vector3(0.22, 0.005, 0.09), Color(0.86, 0.80, 0.62), Shapes.SLAB, Vector3(28, 3, 0)])
	_trim(node, parts)
	var stretch := Vector3(_half, 1.0, 1.0)
	_model(self, "inner_dash", Vector3(0, 0, _nose), stretch)
	_model(node, "inner_loft", Vector3(0, _SCREEN.y + 0.025, _nose), stretch)
	_model(node, "inner_mirror", Vector3(0, _SCREEN.y - 0.02, _nose + 0.05))
	var seat := -_half * 0.52
	_model(self, "inner_wheel", Vector3(seat, 0.86, _nose + 0.52), Vector3.ONE, Vector3(-0.50, 0, 0))
	_model(self, "inner_seat", Vector3(seat, 0, _nose + 0.86))
	_duck = _model(self, "inner_duck", Vector3(0.62 * _half, 0.83, _nose + 0.16))
	_charm = _model(node, "inner_charm", Vector3(0.02, _SCREEN.y - 0.15, _nose + 0.14))
	_glaze(node, [[Vector3(0, middle, _nose - 0.03), Vector2(glass, tall * 0.5), Basis.IDENTITY, Color.RED]])
	_pane.set_shader_parameter("reach", _half)
	for x: float in [-0.62, 0.24]:
		_wipers.append(_model(node, "inner_wiper", Vector3(x * _half, _SCREEN.x - 0.03, _nose - 0.045), Vector3.ONE * _half))
	if _build.body == "taxi":
		# 挡风玻璃外面看得见车头盖。
		_trim(self, [[Vector3(0, 0.48, _nose - 0.55), Vector3(_half * 2.0, 0.14, 0.80), Catalog.PAINTS[_build.paint]["color"], Shapes.ROUND]])


## 车顶两边垂着的彩灯。
func _string_lights(node: Node3D, side: float) -> void:
	var parts: Array = []
	var span := 0.80
	var count := floori((_length - 0.1) / span)
	var from := (_length - count * span) * 0.5
	var hang := func(t: float) -> Vector3:
		return Vector3(side * (_half - 0.055), _height - 0.15 - 0.09 * sin(fposmod(t, 1.0) * PI), from + t * span)
	for i in count * 6:
		var a: Vector3 = hang.call(i / 6.0 + 0.0001)
		var b: Vector3 = hang.call((i + 1) / 6.0 - 0.0001)
		parts.append([(a + b) * 0.5, Vector3(0.008, 0.008, a.distance_to(b) + 0.004), Shapes.BLACK, Shapes.SLAB, Vector3(rad_to_deg(-asin((b.y - a.y) / a.distance_to(b))), 0, 0)])
		if i % 2 == 0:
			parts.append([a - Vector3(0, 0.030, 0), Vector3.ONE * 0.042, [Shapes.WARM_GLOW, Shapes.WARM_GLOW, Shapes.FIRE_GLOW][i / 2 % 3], Shapes.BALL])
	_trim(node, parts)


## 玻璃：每块是 [中心, 半宽半高, 朝向, 种类]，合成一个网格。
func _glaze(parent: Node3D, panes: Array) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for pane: Array in panes:
		var half: Vector2 = pane[1]
		var corners: Array[Vector2] = [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
		for i: int in [0, 1, 2, 0, 2, 3]:
			var on := corners[i] * half
			tool.set_color(pane[3])
			tool.set_uv(on)
			tool.set_uv2(half)
			tool.add_vertex(pane[0] + pane[2] * Vector3(on.x, on.y, 0))
	var glass := Shapes.add_mesh(parent, tool.commit())
	glass.material_override = _pane
	glass.layers = LAYER
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
