class_name Placer
extends Node3D
## 在屋里屋外摆工作台、炉子、篝火和床：影子跟在人前面，边走边挑地方。
## 绿框能放，红框放不下并说明原因；能转方向、取消、收回背包。车里的摆设和营地在 BuildMode 里摆。

signal finished(id: String, placed: bool)

## 影子离人多远：低头看就近，平视就远。
const _NEAR := 1.7
const _FAR := 4.0
## 正前方放不下时，左右让开一点试试。
const _ASIDE: Array[float] = [0.0, 0.5, -0.5, 1.0, -1.0]
const _SNAP := 0.05
## 离马路中线至少多远，别挡着车。
const _ROAD := 6.5
const _DOOR_ROOM := 1.3
## 底下的地高低差这么多以内都摆得稳，东西跟着地面歪一点。
const _UNEVEN := 0.25
## 有丧尸追到这么近，先顾命。
const _DANGER := 9.0

var hud: Hud
var world: World
var player: Player
var battle: Battle
var shop: Shop
var state: GameState

## 手上拿着哪样，空的就是没在摆。
var id := ""

var _panel: BuildPanel
var _ghost: Node3D
var _frame: MeshInstance3D
var _good := true
## 只记平面位置，高低由 Shop.seat() 现算。
var _at := Vector3.ZERO
var _turn := 0.0
## 玩家自己转过方向，就不再自动朝着人。
var _turned := false
## 原来摆着的位置，取消就放回去；新拿出来的是 null。
var _before: Variant = null
var _problem := ""


func setup(main: Main) -> void:
	hud = main.hud
	world = main.world
	player = main.player
	battle = main.battle
	shop = main.shop
	_panel = hud.build_panel
	_panel.rotate_pressed.connect(turn_by)
	_panel.confirm_pressed.connect(confirm)
	_panel.cancel_pressed.connect(cancel)
	_panel.remove_pressed.connect(pack)


func is_active() -> bool:
	return id != ""


## 现在这个位置为什么放不下，能放就是空的。
func why_not() -> String:
	return _problem


func turn_by(degrees: float) -> void:
	if is_active():
		_turn = fposmod(_turn + degrees, 360.0)
		_turned = true


## 从背包里拿一样出来，或者把摆着的那样搬起来。
func start(item: String) -> void:
	if is_active():
		cancel()
	var home := state.build.homestead
	_before = home.placed.get(item)
	home.take(item)
	shop.refresh()
	id = item
	_turned = false
	_ghost = Shop.station_model(id)
	add_child(_ghost)
	var size: Vector3 = Homestead.ITEMS[id]["size"]
	_frame = Shapes.add_cube(_ghost, Vector3(0, 0.03, 0), Vector3(size.x + 0.16, 0.03, size.z + 0.16), Shapes.GOOD_GLOW)
	_good = true
	_panel.visible = true
	tick()


## 每帧跟着人走。
func tick() -> void:
	if not is_active():
		return
	if battle.foes.any(func(foe: Zombie) -> bool: return foe.alive and foe.hunting and foe.position.distance_to(player.position) < _DANGER):
		cancel()
		hud.show_toast("丧尸追过来了，先别摆了")
		return
	_choose_spot()
	_ghost.transform = shop.seat(id, Transform3D(Basis(Vector3.UP, deg_to_rad(_turn)), _at))
	if _good != (_problem == ""):
		_good = not _good
		_frame.mesh = Shapes.cube_mesh(Shapes.GOOD_GLOW if _good else Shapes.BAD_GLOW)
	_panel.show_view("")
	_panel.show_placing("%s\n%s" % [Homestead.title(id), "走动、转头挑地方，绿框就能放下" if _good else _problem],
		_good, _before != null, true, true)


## 看着哪儿就放哪儿；正前方放不下，就近让一让。
func _choose_spot() -> void:
	var way := player.look_direction()
	var side := way.cross(Vector3.UP)
	# 平视是最远，低头四十度就到脚边。
	var far := lerpf(_FAR, _NEAR, clampf((-player.view_pitch() - 5.0) / 35.0, 0.0, 1.0))
	if not _turned:
		# 正面朝着人，对齐到横平竖直。
		_turn = fposmod(snappedf(rad_to_deg(atan2(way.z, -way.x)), 90.0), 360.0)
	var first := ""
	for back: float in [0.0, 0.6, 1.2]:
		for aside in _ASIDE:
			var spot := player.position + way * maxf(_NEAR, far - back) + side * aside
			_at = Vector3(snappedf(spot.x, _SNAP), 0, snappedf(spot.z, _SNAP))
			_problem = "隔着墙，够不着" if _before_wall(_at) != _at else problem(id, _at, _turn)
			if _problem == "":
				return
			if first == "":
				first = _problem
	var ahead := player.position + way * far
	_at = _before_wall(Vector3(snappedf(ahead.x, _SNAP), 0, snappedf(ahead.z, _SNAP)))
	_problem = first


## 为什么不能摆在这儿，可以返回空。
func problem(item: String, at: Vector3, degrees: float) -> String:
	var size: Vector3 = Homestead.ITEMS[item]["size"]
	var pose := Transform3D(Basis(Vector3.UP, deg_to_rad(degrees)), Vector3(at.x, 0, at.z))
	var points: Array[Vector3] = []
	var across := maxi(2, ceili(size.x / 0.4))
	var along := maxi(2, ceili(size.z / 0.4))
	for i in across + 1:
		for j in along + 1:
			points.append(pose * Vector3((i / float(across) - 0.5) * size.x, 0, (j / float(along) - 0.5) * size.z))
	if item == "straw" and not points.all(Shop.is_inside):
		return "床要放在屋里，外面睡不踏实"
	if item == "fire" and points.any(func(point: Vector3) -> bool: return world.roof_over(point) != null):
		return "火要生在屋外，别把房子点了"
	var heights := points.map(world.height)
	if heights.max() - heights.min() > _UNEVEN:
		return "坡上不平，摆不稳"
	var ground := Rect2(at.x, at.z, 0, 0)
	for point in points:
		ground = ground.expand(Vector2(point.x, point.z))
	var door := Shop.at("door")
	if ground.grow(_DOOR_ROOM).has_point(Vector2(door.x, door.z)):
		return "别堵着门"
	if ground.intersects(_bay()):
		return "这儿要停车"
	if WorldMap.road_distance(at) < _ROAD:
		return "马路上不能摆，会挡着车"
	for other in state.build.homestead.placed:
		if other == "straw" and other != item and _overlaps(pose, size, state.build.homestead.placed[other], Homestead.ITEMS[other]["size"]):
			return "和床撞上了"
	return "有东西挡着，放不下" if _is_blocked(shop.seat(item, pose), size) else ""


## 墙、树、车和别的设施占着这块地方。贴着墙放是可以的。
func _is_blocked(pose: Transform3D, size: Vector3) -> bool:
	var shape := BoxShape3D.new()
	shape.size = Vector3(size.x - 0.04, 0.8, size.z - 0.04)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = 1 | Camp.LAYER
	query.exclude = [player.get_rid()]
	query.transform = pose.translated_local(Vector3.UP * 0.6)
	return not get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


## 人和那个地方之间隔着墙时，退到墙跟前；没隔着就是原地。
func _before_wall(at: Vector3) -> Vector3:
	var chest := player.position + Vector3.UP * 1.1
	var query := PhysicsRayQueryParameters3D.create(chest, Vector3(at.x, world.height(at) + 1.1, at.z), 1, [player.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return at if hit.is_empty() else Vector3(hit["position"].x, 0, hit["position"].z)


## 车棚底下留给车。
static func _bay() -> Rect2:
	var middle := Shop.at("bay")
	return Rect2(middle.x - 3.0, middle.z - 1.8, 6.0, 3.6)


static func _overlaps(a: Transform3D, a_size: Vector3, b: Transform3D, b_size: Vector3) -> bool:
	var one := a * AABB(-a_size * 0.5, a_size)
	var two := b * AABB(-b_size * 0.5, b_size)
	return Rect2(one.position.x, one.position.z, one.size.x, one.size.z).intersects(Rect2(two.position.x, two.position.z, two.size.x, two.size.z))


func confirm() -> void:
	if not is_active() or _problem != "":
		return
	state.build.homestead.place(id, _at, _turn)
	_stop(true)


## 新拿出来的放回背包，搬起来的放回原处。
func cancel() -> void:
	if not is_active():
		return
	if _before != null:
		state.build.homestead.placed[id] = _before
	_stop(_before != null)


## 收回背包。
func pack() -> void:
	if is_active():
		_stop(false)


## 换了一份进度，手上的影子直接扔掉。
func drop() -> void:
	if is_active():
		id = ""
		_ghost.queue_free()
		_ghost = null
		_panel.visible = false


func _stop(placed: bool) -> void:
	var item := id
	drop()
	shop.refresh()
	finished.emit(item, placed)
