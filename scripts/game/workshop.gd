class_name Workshop
extends Node3D
## 自由拼装：选一件部件，拖到武器或车上的任意位置，转到想要的角度，装上去。
## 武器在一间单独的车间里拼，焊接直接对着外面的车。

signal changed
signal closed

const _STAGE := Vector3(0, 400, 0)
const _SPIN_STEP := 45.0
const _TILTS: Array[float] = [0.0, 45.0, 90.0]
## 目标点在手指上方一点，免得被手指挡住。
const _FINGER_OFFSET := Vector2(0, -90)

@export var car: Car
@export var controls: TouchControls
@export var hud: Hud

var state: GameState

var _panel: WorkshopPanel
var _camera := Camera3D.new()
var _room := Node3D.new()
var _bench := Node3D.new()
var _weapon_mode := true
var _index := 0
var _model: MeshInstance3D
var _ghost: MeshInstance3D
var _yaw := 62.0
var _pitch := -24.0

var _held := ""
var _hit: Assembly.Hit
var _spin := 0.0
var _tilt := 0
## 选中了装好的第几件。
var _picked := -1
var _moving_ghost := false


func _ready() -> void:
	add_child(_camera)
	_camera.fov = 45.0
	_camera.near = 0.05
	_camera.far = 230.0
	add_child(_room)
	_room.position = _STAGE
	_build_room()
	_room.add_child(_bench)
	_room.visible = false
	_panel = hud.workshop_panel
	_panel.closed.connect(closed.emit)
	_panel.weapon_chosen.connect(_on_weapon)
	_panel.new_pressed.connect(_on_new)
	_panel.equip_pressed.connect(_on_equip)
	_panel.turret_pressed.connect(_on_turret)
	_panel.scrap_pressed.connect(_on_scrap)
	_panel.spin_pressed.connect(_on_spin)
	_panel.tilt_pressed.connect(_on_tilt)
	_panel.attach_pressed.connect(_on_attach)
	_panel.detach_pressed.connect(_on_detach)
	_panel.cancel_pressed.connect(_on_cancel)
	_panel.random_pressed.connect(_on_random)
	_panel.gift_pressed.connect(func() -> void:
		state.gift()
		_changed())
	controls.pointed.connect(_on_pointed)
	get_viewport().size_changed.connect(func() -> void:
		if is_open():
			_aim_camera())


func open(weapon_mode: bool) -> void:
	_weapon_mode = weapon_mode
	_panel.visible = true
	_room.visible = weapon_mode
	_index = clampi(state.equipped, 0, maxi(0, state.weapons.size() - 1))
	_yaw = 62.0 if weapon_mode else -145.0
	_pitch = -24.0 if weapon_mode else -16.0
	if weapon_mode and state.weapons.is_empty():
		state.weapons.append(Weapon.new())
	if not weapon_mode:
		car.show_interior(false)
	_camera.make_current()
	_release()


func close() -> void:
	_release()
	state.drop_empty_weapons()
	_panel.visible = false
	_room.visible = false
	for node: Node in [_model, _ghost]:
		if node != null:
			node.queue_free()
	_model = null
	_ghost = null


func is_open() -> bool:
	return _panel.visible


func is_weapon_mode() -> bool:
	return _weapon_mode


func _assembly() -> Assembly:
	return state.weapons[_index] if _weapon_mode else state.build.welded


# ---- 显示 ----

func _refresh() -> void:
	var tiles: Array[TileGrid.Tile] = []
	for id in Components.ALL:
		if state.parts.get(id, 0) > 0:
			var tile := TileGrid.Tile.new()
			tile.key = "part:" + id
			tile.title = Components.ALL[id]["name"]
			tile.badge = "×%d" % state.parts[id]
			tile.on_press = _hold.bind(id)
			tiles.append(tile)
	_panel.show_bag(_weapon_mode, tiles, "part:" + _held)
	_panel.show_tools(_held != "", _picked >= 0, not tiles.is_empty())
	_show_text()
	_show_model()
	_show_ghost()
	_aim_camera()


func _show_text() -> void:
	var hint := "点一件部件开始拼。拖动画面转着看，点武器上的部件可以拆下来。"
	if _held != "":
		hint = "%s：%s" % [Components.ALL[_held]["name"], Components.describe(_held) if _weapon_mode else Components.describe_on_car(_held)]
	elif _picked >= 0:
		hint = "选中了%s。贴在它上面的会一起掉下来。" % Components.ALL[_assembly().pieces[_picked].id]["name"]
	elif _assembly().pieces.is_empty() and _weapon_mode:
		hint = "先选一件当握把，长条的水管、木板、桌腿都合适。"
	if not _weapon_mode:
		var build := state.build
		_panel.show_car("车体耐久 %d\n被撞反伤 %d\n温馨度 %d\n已焊 %d / %d 件\n\n板子和重物加耐久。\n锋利的会扎伤丧尸。\n车灯、鸭子更温馨。" % [
			build.durability(), roundi(build.thorns()), build.comfort(), build.welded.pieces.size(), build.welded.limit])
		_panel.show_result("", "", hint)
		return
	var weapon: Weapon = state.weapons[_index]
	var names: Array[String] = []
	for i in state.weapons.size():
		var marks := ("  手上" if i == state.equipped else "") + ("  炮塔" if i == state.turret_weapon else "")
		names.append(state.weapons[i].title() + marks if not state.weapons[i].is_empty() else "空握把" + marks)
	var turret := ""
	if weapon.is_gun() and not state.build.slots_with("turret").is_empty():
		turret = "从炮塔取下" if _index == state.turret_weapon else "装到炮塔"
	_panel.show_weapons(names, _index, state.weapons.size() < GameState.MAX_WEAPONS,
		"" if weapon.is_empty() else ("已经拿在手上" if _index == state.equipped else "拿在手上"), turret)
	_panel.show_result("" if weapon.is_empty() else weapon.title(), "" if weapon.is_empty() else weapon.summary(), hint)


func _show_model() -> void:
	if not _weapon_mode:
		car.refresh_welds()
		return
	if _model != null:
		_model.queue_free()
	_model = Shapes.assembly(_assembly())
	_bench.add_child(_model)


func _show_ghost() -> void:
	if _ghost != null:
		_ghost.queue_free()
		_ghost = null
	var id := _held
	var pose := Transform3D.IDENTITY
	if _held != "":
		pose = _pose()
	elif _picked >= 0:
		id = _assembly().pieces[_picked].id
		pose = _assembly().pieces[_picked].pose.scaled_local(Vector3.ONE * 1.04)
	else:
		return
	_ghost = Shapes.model(Components.ALL[id]["parts"])
	_ghost.material_overlay = Shapes.hologram()
	(_bench if _weapon_mode else self as Node3D).add_child(_ghost)
	_ghost.transform = pose


func _pose() -> Transform3D:
	return Transform3D.IDENTITY if _hit == null else Assembly.pose_on(_held, _hit, _spin, _TILTS[_tilt])


func _aim_camera() -> void:
	var view := get_viewport().get_visible_rect().size
	if _weapon_mode:
		var box := _assembly().bounds()
		if _held != "" and _hit != null:
			box = box.merge(_pose() * Components.bounds(_held))
		var center := box.get_center() if box.size.length() > 0.01 else Vector3(0, 0, 0.3)
		BuildMode.orbit(_camera, _STAGE + _bench.position + center, _yaw, _pitch,
			clampf(box.size.length() * 1.25, 1.1, 5.0), view, WorkshopPanel.LEFT, WorkshopPanel.RIGHT, 120.0)
	else:
		BuildMode.orbit_car(_camera, state.build.welded.base, _yaw, _pitch, view, 160.0)


# ---- 操作 ----

func _release() -> void:
	_held = ""
	_hit = null
	_picked = -1
	_refresh()


func _hold(id: String) -> void:
	_held = id
	_picked = -1
	_spin = 0.0
	_tilt = 0
	if _hit == null or _weapon_mode:
		_hit = _default_hit()
	_refresh()


## 武器默认接在最前端，车默认焊在车头前面。
func _default_hit() -> Assembly.Hit:
	var assembly := _assembly()
	if _weapon_mode:
		if assembly.pieces.is_empty():
			return null
		var box := assembly.bounds()
		var center := box.get_center()
		for offset: Vector2 in [Vector2.ZERO, Vector2(0.1, 0), Vector2(-0.1, 0), Vector2(0, 0.1), Vector2(0, -0.1)]:
			var hit := assembly.raycast(Vector3(center.x + offset.x, center.y + offset.y, box.end.z + 1.0), Vector3.FORWARD)
			if hit != null:
				return hit
		return assembly.raycast(Vector3(0, 0, box.end.z + 1.0), Vector3.FORWARD)
	return assembly.raycast(Vector3(0.3, 0.8, car.outer_front() - 3.0), Vector3.BACK)


func _on_pointed(at: Vector2, relative: Vector2) -> void:
	if not is_open():
		return
	if relative == Vector2.ZERO:
		_moving_ghost = _held != "" and _ray(at + _FINGER_OFFSET) != null
		if _held == "":
			var hit := _ray(at)
			var piece := hit.piece if hit != null else -1
			if piece != _picked:
				_picked = piece
				_refresh()
	if _moving_ghost:
		var hit := _ray(at + _FINGER_OFFSET)
		if hit != null:
			_hit = hit
			_show_ghost()
	elif relative != Vector2.ZERO:
		_yaw -= relative.x * 0.3
		_pitch = clampf(_pitch - relative.y * 0.2, -80.0, 50.0 if _weapon_mode else -3.0)
		_aim_camera()


func _ray(at: Vector2) -> Assembly.Hit:
	var from := _camera.project_ray_origin(at)
	if _weapon_mode:
		from -= _STAGE + _bench.position
	return _assembly().raycast(from, _camera.project_ray_normal(at))


func _on_spin() -> void:
	_spin = fmod(_spin + _SPIN_STEP, 360.0)
	_refresh()


func _on_tilt() -> void:
	_tilt = (_tilt + 1) % _TILTS.size()
	_refresh()


func _on_attach() -> void:
	_attach(_held, _pose(), _hit.piece if _hit != null else -1)


func _attach(id: String, pose: Transform3D, parent: int) -> void:
	if _assembly().pieces.size() >= _assembly().limit:
		_panel.show_result("", "", "已经装满 %d 件了，先拆掉一些。" % _assembly().limit)
		return
	if not state.use_part(id):
		return
	_assembly().add(id, parent, pose)
	Sounds.play("weld", -6.0)
	Sounds.play("clank", -8.0)
	Sounds.buzz(20)
	_held = ""
	_hit = null
	_changed()


func _on_detach() -> void:
	for id in _assembly().remove(_picked):
		state.gain_part(id)
	Sounds.play("clank", -6.0)
	_picked = -1
	_changed()


func _on_cancel() -> void:
	_release()


## 从包里随便拿一件，随便找个地方装上。
func _on_random() -> void:
	var bag: Array = state.parts.keys()
	if bag.is_empty():
		return
	var id: String = bag.pick_random()
	var assembly := _assembly()
	if _weapon_mode and assembly.pieces.is_empty():
		_attach(id, Transform3D.IDENTITY, -1)
		return
	var box := assembly.bounds() if _weapon_mode else assembly.base.pick_random() as AABB
	for attempt in 30:
		var direction := Vector3(randf_range(-1, 1), randf_range(-0.6, 1), randf_range(-1, 1)).normalized()
		# 武器尽量往前半截装，更像样。
		var target := box.get_center() + Vector3(0, 0, box.size.z * randf_range(0.0, 0.4)) if _weapon_mode \
			else box.position + box.size * Vector3(randf(), randf(), randf())
		var hit := assembly.raycast(target + direction * 8.0, -direction)
		if hit != null:
			_attach(id, Assembly.pose_on(id, hit, randi_range(0, 7) * 45.0, _TILTS.pick_random()), hit.piece)
			return


func _on_weapon(index: int) -> void:
	_index = index
	_release()


func _on_new() -> void:
	if state.weapons.size() >= GameState.MAX_WEAPONS:
		return
	if not state.weapons[-1].is_empty():
		state.weapons.append(Weapon.new())
	_index = state.weapons.size() - 1
	_release()


func _on_equip() -> void:
	state.equipped = _index
	_changed()


func _on_turret() -> void:
	state.turret_weapon = -1 if _index == state.turret_weapon else _index
	car.rebuild(state.build, state.turret_gun())
	_changed()


func _on_scrap() -> void:
	state.scrap_weapon(_index)
	if state.weapons.is_empty():
		state.weapons.append(Weapon.new())
	_index = clampi(_index, 0, state.weapons.size() - 1)
	car.rebuild(state.build, state.turret_gun())
	Sounds.play("break", -6.0)
	_picked = -1
	_held = ""
	_changed()


func _changed() -> void:
	changed.emit()
	_refresh()


# ---- 车间 ----

func _build_room() -> void:
	var parts: Array = [
		[Vector3(0, -1.05, 0), Vector3(14, 0.1, 14), Shapes.CONCRETE.darkened(0.35), Shapes.SLAB],
		[Vector3(0, 2.0, -7), Vector3(14, 6, 0.2), Shapes.CAR_BODY.darkened(0.35), Shapes.SLAB],
		[Vector3(0, 2.0, 7), Vector3(14, 6, 0.2), Shapes.CAR_BODY.darkened(0.35), Shapes.SLAB],
		[Vector3(-7, 2.0, 0), Vector3(0.2, 6, 14), Shapes.CAR_BODY.darkened(0.25), Shapes.SLAB],
		[Vector3(7, 2.0, 0), Vector3(0.2, 6, 14), Shapes.CAR_BODY.darkened(0.25), Shapes.SLAB],
		[Vector3(0, 5.0, 0), Vector3(14, 0.2, 14), Shapes.BLACK, Shapes.SLAB],
		# 工作台在武器下方。
		[Vector3(0, -0.55, 0.4), Vector3(1.5, 0.10, 2.8), Shapes.DARK_WOOD],
		[Vector3(-0.6, -0.8, -0.8), Vector3(0.12, 0.5, 0.12), Shapes.DARK_STEEL],
		[Vector3(0.6, -0.8, -0.8), Vector3(0.12, 0.5, 0.12), Shapes.DARK_STEEL],
		[Vector3(-0.6, -0.8, 1.6), Vector3(0.12, 0.5, 0.12), Shapes.DARK_STEEL],
		[Vector3(0.6, -0.8, 1.6), Vector3(0.12, 0.5, 0.12), Shapes.DARK_STEEL],
	]
	for i in 6:
		var angle := TAU * i / 6.0 + 0.3
		parts.append([Vector3(cos(angle) * 6.0, -0.7, sin(angle) * 6.0), Vector3(1.0, 1.2, 0.9),
			[Shapes.WOOD, Shapes.RED, Shapes.STEEL, Shapes.BLUE, Shapes.RUST, Shapes.ORANGE][i]])
		parts.append([Vector3(cos(angle + 0.25) * 6.7, 1.9, sin(angle + 0.25) * 6.7), Vector3(0.5, 0.5, 0.5), Shapes.WARM_GLOW, Shapes.BALL])
	Shapes.add_mesh(_room, Shapes.merge(parts, false))
