class_name Workshop
extends Node3D
## 自由拼装：把部件从格子里直接拖到武器或车上，松手就装好；装好的也能拖走、原地转、撤销。
## 武器在一间单独的车间里拼，焊接直接对着外面的车。

signal changed
signal closed

const _STAGE := Vector3(0, 400, 0)
const _SPIN_STEP := 45.0
const _TILTS: Array[float] = [0.0, 45.0, 90.0]
## 目标点在手指上方一点，免得被手指挡住。
const _FINGER_OFFSET := Vector2(0, -90)
## 手指移动这么多像素才算拖动，否则算点一下。
const _DRAG_START := 16.0

enum Drag {
	NONE,
	TILE, ## 按在格子上，还没拖出来
	PART, ## 部件跟着手指走
	VIEW, ## 转视角
}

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
var _ghost_key := ""
var _yaw := 62.0
var _pitch := -24.0

var _held := ""
var _hit: Assembly.Hit
var _spin := 0.0
var _tilt := 0.0
## 选中了装好的第几件。
var _picked := -1
## 正被拖着走的是装好的第几件，-1 表示不是。
var _lifted := -1
var _drag := Drag.NONE
## 按下时手指点中的部件，和按下后走过的像素。
var _pressed := -1
var _travel := 0.0
## 手指按在画面上，而不是按钮上。
var _pointing := false
var _offset := Vector2.ZERO
var _history: Array[Dictionary] = []
## 镜头对着哪里、取景多宽。拖动时不动，松手后慢慢对过去。
var _center := Vector3.ZERO
var _wide := 1.5
var _goal_center := Vector3.ZERO
var _goal_wide := 1.5
var _zoom := 1.0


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
	_panel.undo_pressed.connect(_on_undo)
	controls.pointed.connect(_on_pointed)
	controls.carried.connect(_on_carried)
	controls.released.connect(_on_released)
	controls.pinched.connect(_on_pinched)
	get_viewport().size_changed.connect(func() -> void:
		if is_open():
			_place_camera())


func _process(delta: float) -> void:
	if not is_open() or _drag == Drag.PART or _drag == Drag.TILE:
		return
	if _center.is_equal_approx(_goal_center) and is_equal_approx(_wide, _goal_wide):
		return
	var step := minf(1.0, delta * 6.0)
	_center = _center.lerp(_goal_center, step)
	_wide = lerpf(_wide, _goal_wide, step)
	_place_camera()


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
	# 焊接时跟着车的位置和朝向。
	transform = Transform3D.IDENTITY if weapon_mode else car.transform
	_history.clear()
	_zoom = 1.0
	_camera.make_current()
	_release()
	_center = _goal_center
	_wide = _goal_wide
	_place_camera()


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
	_ghost_key = ""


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
	_panel.show_tools(_held != "", _picked >= 0, not tiles.is_empty(), not _history.is_empty())
	_show_text()
	_show_model()
	_show_ghost()
	_aim_camera()


func _show_text() -> void:
	var hint := "从左边把部件拖到%s上，松手就装好。\n装好的也能拖走，拖空白处转着看，两指缩放。" % ("武器" if _weapon_mode else "车")
	if _held != "":
		hint = "%s：%s" % [Components.ALL[_held]["name"], Components.describe(_held) if _weapon_mode else Components.describe_on_car(_held)]
	elif _picked >= 0:
		hint = "选中了%s，可以拖走、旋转、换角度。拖回左边就拆下来。" % Components.ALL[_assembly().pieces[_picked].id]["name"]
	elif _assembly().pieces.is_empty() and _weapon_mode:
		hint = "先拖一件过来当握把，长条的水管、木板、桌腿都合适。"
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
		car.refresh_welds(_without_lifted())
		return
	if _model != null:
		_model.queue_free()
	_model = Shapes.assembly(_without_lifted())
	_bench.add_child(_model)


## 拖着一件走时，原来的位置不再画它和贴在它上面的部件。
func _without_lifted() -> Assembly:
	return _assembly() if _lifted < 0 else _copy(func(i: int) -> bool: return not _assembly().family(_lifted).has(i), Transform3D.IDENTITY)


func _copy(wanted: Callable, change: Transform3D) -> Assembly:
	var result := Assembly.new()
	result.limit = _assembly().limit
	for i in _assembly().pieces.size():
		if wanted.call(i):
			result.add(_assembly().pieces[i].id, -1, change * _assembly().pieces[i].pose)
	return result


func _show_ghost() -> void:
	var pose := Transform3D.IDENTITY
	var key := ""
	if _lifted >= 0:
		key = "lifted:%d" % _lifted
		pose = Assembly.pose_on(_assembly().pieces[_lifted].id, _hit, _spin, _tilt) if _hit != null else _assembly().pieces[_lifted].pose
	elif _held != "":
		key = "held:" + _held
		pose = Transform3D.IDENTITY if _hit == null else Assembly.pose_on(_held, _hit, _spin, _tilt)
	elif _picked >= 0:
		key = "picked:%d" % _picked
		pose = _assembly().pieces[_picked].pose.scaled_local(Vector3.ONE * 1.04)
	if key != _ghost_key and _ghost != null:
		_ghost.queue_free()
		_ghost = null
	_ghost_key = key
	if key == "":
		return
	if _ghost == null:
		# 拖动时每一帧只挪位置，不重新生成网格。
		if _lifted >= 0:
			var members := _assembly().family(_lifted)
			_ghost = Shapes.assembly(_copy(func(i: int) -> bool: return members.has(i), _assembly().pieces[_lifted].pose.affine_inverse()))
		else:
			_ghost = Shapes.model(Components.ALL[_held if _held != "" else _assembly().pieces[_picked].id]["parts"])
		_ghost.material_overlay = Shapes.hologram()
		(_bench if _weapon_mode else self as Node3D).add_child(_ghost)
	_ghost.transform = pose


## 算出镜头该对着哪里，由 _process 慢慢移过去。
func _aim_camera() -> void:
	if _weapon_mode:
		var box := _assembly().bounds()
		_goal_center = box.get_center() if box.size.length() > 0.01 else Vector3(0, 0, 0.3)
		_goal_wide = clampf(box.size.length() * 1.5, 1.4, 5.5)
	_place_camera()


func _place_camera() -> void:
	var view := get_viewport().get_visible_rect().size
	if _weapon_mode:
		BuildMode.orbit(_camera, _STAGE + _bench.position + _center, _yaw, _pitch, _wide * _zoom, view, WorkshopPanel.LEFT, WorkshopPanel.RIGHT, 120.0)
	else:
		BuildMode.orbit_car(_camera, state.build.welded.base, _yaw, _pitch, view, 160.0, _zoom)


# ---- 操作 ----

func _release() -> void:
	_held = ""
	_hit = null
	_picked = -1
	_lifted = -1
	_drag = Drag.NONE
	_refresh()


## 按下格子：先拿在手上。接着往外拖就跟着手指走，直接松开则停在推荐的位置。
func _hold(id: String) -> void:
	_held = id
	_picked = -1
	_spin = 0.0
	_tilt = 0.0
	_hit = _default_hit()
	_drag = Drag.TILE
	_refresh()


## 武器默认接在最前端，车默认焊在车头前面。
func _default_hit() -> Assembly.Hit:
	var assembly := _assembly()
	if _weapon_mode:
		if assembly.pieces.is_empty():
			return null
		var box := assembly.bounds()
		return assembly.snap(Vector3(box.get_center().x, box.get_center().y, box.end.z + 1.0), Vector3.FORWARD)
	return assembly.raycast(Vector3(0.3, 0.8, car.outer_front() - 3.0), Vector3.BACK)


func _on_pointed(at: Vector2, relative: Vector2) -> void:
	if not is_open():
		return
	if relative == Vector2.ZERO:
		_travel = 0.0
		_pointing = true
		var hit := _ray(at)
		_pressed = hit.piece if hit != null else -1
		if _held != "":
			_drag = Drag.PART
			_offset = _FINGER_OFFSET
			_follow(at)
		return
	_travel += relative.length()
	if _drag == Drag.NONE and _travel > _DRAG_START:
		# 按在装好的部件上拖，就是把它挪走；握把不能挪，按着它等于转视角。
		if _pressed > 0 or _pressed == 0 and not _weapon_mode:
			_lift(_pressed, at)
		else:
			_drag = Drag.VIEW
	match _drag:
		Drag.PART:
			_follow(at)
		Drag.VIEW:
			_yaw -= relative.x * 0.3
			_pitch = clampf(_pitch - relative.y * 0.2, -80.0, 50.0 if _weapon_mode else -3.0)
			_place_camera()


## 从格子里拖出来的手指。还在左栏里时只有图标跟着走。
func _on_carried(at: Vector2) -> void:
	if not is_open() or _held == "" or _drag == Drag.NONE:
		return
	var outside := at.x > WorkshopPanel.LEFT
	_panel.show_carry("" if outside else "part:" + _held, at)
	if outside:
		_drag = Drag.PART
		_offset = _FINGER_OFFSET
		_follow(at)


## 松手就装好。拖回左栏松手是放回包里。
func _on_released(at: Vector2) -> void:
	if not is_open():
		return
	_panel.show_carry("", at)
	var pointing := _pointing
	_pointing = false
	var drag := _drag
	_drag = Drag.NONE
	match drag:
		Drag.PART:
			if at.x < WorkshopPanel.LEFT:
				_put_back()
			elif _lifted >= 0:
				_drop_lifted()
			else:
				_attach(_held, _hit, _spin, _tilt)
		Drag.NONE:
			if pointing and _held == "" and _pressed != _picked:
				_picked = _pressed
				_refresh()


func _on_pinched(ratio: float) -> void:
	if is_open():
		_zoom = clampf(_zoom / ratio, 0.45, 1.8)
		_place_camera()


## 把装好的一件连同贴在上面的一起拿起来。
func _lift(index: int, at: Vector2) -> void:
	var piece := _assembly().pieces[index]
	_lifted = index
	_picked = -1
	_drag = Drag.PART
	_spin = piece.spin
	_tilt = piece.tilt
	# 部件离手指多远就保持多远，拿起来的瞬间不会跳。
	_offset = (_camera.unproject_position(_to_world(piece.point)) - at).limit_length(180.0)
	_show_model()
	_follow(at)


func _drop_lifted() -> void:
	_remember()
	_picked = _assembly().move(_lifted, _hit, _spin, _tilt)
	_lifted = -1
	_clank()
	_changed()


func _put_back() -> void:
	if _lifted >= 0:
		_picked = _lifted
		_lifted = -1
		_on_detach()
	else:
		_release()


func _follow(at: Vector2) -> void:
	var from := _camera.project_ray_origin(at + _offset)
	var hit := _assembly().snap(_to_local(from), _local_direction(at + _offset), _assembly().family(_lifted) if _lifted >= 0 else {})
	if hit != null:
		_hit = hit
	_show_ghost()


func _ray(at: Vector2) -> Assembly.Hit:
	return _assembly().raycast(_to_local(_camera.project_ray_origin(at)), _local_direction(at))


func _to_local(point: Vector3) -> Vector3:
	return point - _STAGE - _bench.position if _weapon_mode else to_local(point)


func _to_world(point: Vector3) -> Vector3:
	return point + _STAGE + _bench.position if _weapon_mode else to_global(point)


func _local_direction(at: Vector2) -> Vector3:
	return global_basis.inverse() * _camera.project_ray_normal(at)


func _on_spin() -> void:
	_turn(fmod(_current_spin() + _SPIN_STEP, 360.0), _current_tilt())


func _on_tilt() -> void:
	_turn(_current_spin(), _TILTS[(_TILTS.find(roundf(_current_tilt() / 45.0) * 45.0) + 1) % _TILTS.size()])


func _current_spin() -> float:
	return _assembly().pieces[_picked].spin if _picked >= 0 else _spin


func _current_tilt() -> float:
	return _assembly().pieces[_picked].tilt if _picked >= 0 else _tilt


## 装好的也能原地转；握把转不了。
func _turn(spin: float, tilt: float) -> void:
	if _picked >= 0:
		if _picked == 0 and _weapon_mode:
			return
		_remember()
		var piece := _assembly().pieces[_picked]
		_assembly().adjust(_picked, spin, tilt)
		_picked = _assembly().pieces.find(piece)
		_changed()
		return
	_spin = spin
	_tilt = tilt
	_refresh()


func _on_attach() -> void:
	_attach(_held, _hit, _spin, _tilt)


func _attach(id: String, hit: Assembly.Hit, spin: float, tilt: float) -> void:
	var assembly := _assembly()
	_held = ""
	_hit = null
	if assembly.pieces.size() >= assembly.limit:
		_refresh()
		_panel.show_result("", "", "已经装满 %d 件了，先拆掉一些。" % assembly.limit)
		return
	_remember()
	if not state.use_part(id):
		return
	assembly.place(id, hit, spin, tilt)
	Sounds.play("weld", -6.0)
	_clank()
	_picked = assembly.pieces.size() - 1
	_changed()


func _clank() -> void:
	Sounds.play("clank", -8.0)
	Sounds.buzz(20)


func _on_detach() -> void:
	_remember()
	for id in _assembly().remove(_picked):
		state.gain_part(id)
	Sounds.play("clank", -6.0)
	_picked = -1
	_changed()


func _on_cancel() -> void:
	_release()


## 每次改动前记一笔，按“撤销”就能退回去。
func _remember() -> void:
	_history.append({"pieces": _assembly().to_array(), "parts": state.parts.duplicate()})
	if _history.size() > 40:
		_history.pop_front()


func _on_undo() -> void:
	if _history.is_empty():
		return
	var last: Dictionary = _history.pop_back()
	_assembly().from_array(last["pieces"])
	state.parts = last["parts"]
	Sounds.play("clank", -10.0)
	_held = ""
	_picked = -1
	_changed()


## 从包里随便拿一件，随便找个地方装上。
func _on_random() -> void:
	var bag: Array = state.parts.keys()
	if bag.is_empty():
		return
	var id: String = bag.pick_random()
	var assembly := _assembly()
	if _weapon_mode and assembly.pieces.is_empty():
		_attach(id, null, 0.0, 0.0)
		_release()
		return
	var box := assembly.bounds() if _weapon_mode else assembly.base.pick_random() as AABB
	for attempt in 30:
		var direction := Vector3(randf_range(-1, 1), randf_range(-0.6, 1), randf_range(-1, 1)).normalized()
		# 武器尽量往前半截装，更像样。
		var target := box.get_center() + Vector3(0, 0, box.size.z * randf_range(0.0, 0.4)) if _weapon_mode \
			else box.position + box.size * Vector3(randf(), randf(), randf())
		var hit := assembly.raycast(target + direction * 8.0, -direction)
		if hit != null:
			_attach(id, hit, randi_range(0, 7) * 45.0, _TILTS.pick_random())
			# 不选中刚装的，好接着点“随便拼一件”。
			_release()
			return


func _on_weapon(index: int) -> void:
	_index = index
	_history.clear()
	_release()


func _on_new() -> void:
	if state.weapons.size() >= GameState.MAX_WEAPONS:
		return
	if not state.weapons[-1].is_empty():
		state.weapons.append(Weapon.new())
	_index = state.weapons.size() - 1
	_history.clear()
	_release()


func _on_equip() -> void:
	state.equipped = _index
	_changed()


func _on_turret() -> void:
	state.turret_weapon = -1 if _index == state.turret_weapon else _index
	car.rebuild(state.build, state.turret_gun())
	_changed()


func _on_scrap() -> void:
	_history.clear()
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
