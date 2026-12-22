class_name Forge
extends Node3D
## 合成武器：把部件点进去，当场变成一把像样的武器。样子由 Weapon 和 WeaponModels 决定，
## 这里只管镜头、手指和武器架。

signal changed
signal closed

const _STAGE := Vector3(0, 400, 0)

@export var car: Car
@export var controls: TouchControls
@export var hud: Hud

var state: GameState

var _panel: ForgePanel
var _camera := Camera3D.new()
var _room := Node3D.new()
var _bench := Node3D.new()
var _index := 0
var _model: MeshInstance3D
var _yaw := 80.0
var _pitch := -14.0
var _zoom := 1.0
## 按住的部件，松手才放进去；按着时先告诉玩家会变成什么。
var _held := ""
var _touching := false
var _history: Array[Dictionary] = []
## 刚变了样子，弹一下。
var _pop := 0.0


func _ready() -> void:
	add_child(_camera)
	_camera.near = 0.05
	_camera.fov = 45.0
	add_child(_room)
	_room.position = _STAGE
	_build_room()
	_room.add_child(_bench)
	_room.visible = false
	_panel = hud.forge_panel
	_panel.closed.connect(closed.emit)
	_panel.weapon_chosen.connect(_on_weapon)
	_panel.slot_pressed.connect(_on_slot)
	_panel.new_pressed.connect(_on_new)
	_panel.equip_pressed.connect(_on_equip)
	_panel.turret_pressed.connect(_on_turret)
	_panel.scrap_pressed.connect(_on_scrap)
	_panel.style_pressed.connect(_on_style)
	_panel.random_pressed.connect(_on_random)
	_panel.undo_pressed.connect(_on_undo)
	_panel.gift_pressed.connect(func() -> void:
		state.gift()
		_changed())
	controls.pointed.connect(_on_pointed)
	controls.carried.connect(func(at: Vector2) -> void:
		if is_open() and _held != "":
			_panel.show_carry("part:" + _held, at))
	controls.released.connect(_on_released)
	controls.pinched.connect(func(ratio: float) -> void:
		if is_open():
			_zoom = clampf(_zoom / ratio, 0.5, 1.6))


func _process(delta: float) -> void:
	if not is_open():
		return
	# 没人碰的时候自己慢慢转，看清每一面。
	if not _touching:
		_yaw += delta * 14.0
	_pop = move_toward(_pop, 0.0, delta * 3.5)
	if _model != null:
		_model.scale = Vector3.ONE * (1.0 + sin(_pop * PI) * 0.16)
	var box := _model.get_aabb() if _model != null and _model.mesh != null else AABB(Vector3(-0.1, -0.1, 0), Vector3(0.2, 0.2, 1.0))
	_bench.position = -box.get_center()
	BuildMode.orbit(_camera, _STAGE + Vector3(0, 0.05, 0), _yaw, _pitch, clampf(box.size.length() * 1.25, 0.9, 3.0) * _zoom,
		get_viewport().get_visible_rect().size, ForgePanel.LEFT, ForgePanel.RIGHT, ForgePanel.BOTTOM * 0.4)


func open() -> void:
	_panel.visible = true
	_room.visible = true
	_index = clampi(state.equipped, 0, maxi(0, state.weapons.size() - 1))
	if state.weapons.is_empty():
		state.weapons.append(Weapon.new())
	_yaw = 80.0
	_zoom = 1.0
	_history.clear()
	_camera.make_current()
	_refresh()
	_process(0.0)


func close() -> void:
	_held = ""
	_panel.show_carry("", Vector2.ZERO)
	state.drop_empty_weapons()
	_panel.visible = false
	_room.visible = false
	if _model != null:
		_model.queue_free()
		_model = null


func is_open() -> bool:
	return _panel.visible


func weapon() -> Weapon:
	return state.weapons[_index]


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
	_panel.show_bag(tiles, "part:" + _held)
	_panel.show_tools(not tiles.is_empty() and not weapon().is_full(), not _history.is_empty())
	var names: Array[String] = []
	for i in state.weapons.size():
		var marks := ("  手上" if i == state.equipped else "") + ("  炮塔" if i == state.turret_weapon else "")
		names.append(("还没放东西" if state.weapons[i].is_empty() else state.weapons[i].title()) + marks)
	var turret := ""
	if weapon().is_gun() and not state.build.slots_with("turret").is_empty():
		turret = "从炮塔取下" if _index == state.turret_weapon else "装到炮塔"
	_panel.show_weapons(names, _index, state.weapons.size() < GameState.MAX_WEAPONS,
		"" if weapon().is_empty() else ("已经拿在手上" if _index == state.equipped else "拿在手上"), turret)
	_panel.show_weapon(weapon(), _hint())
	if _model != null:
		_model.queue_free()
	_model = WeaponModels.build(weapon())
	_bench.add_child(_model)


## 按着一件时，先说放进去会变成什么、伤害差多少。
func _hint() -> String:
	if _held == "":
		return weapon().advice()
	var about := "%s：%s" % [Components.ALL[_held]["name"], Components.describe(_held)]
	var trial := weapon().copy()
	if not trial.add(_held):
		return about + "\n已经放满了，先点下面的格子取出一件。"
	var change := roundi(trial.gun_dps() - weapon().gun_dps()) if trial.is_gun() else roundi(trial.melee_damage() - weapon().melee_damage())
	return "%s\n放进去变成：%s（伤害 %+d）" % [about, trial.title(), change]


# ---- 操作 ----

func _hold(id: String) -> void:
	_held = id
	_refresh()


func _on_pointed(_at: Vector2, relative: Vector2) -> void:
	if not is_open():
		return
	_touching = true
	_yaw -= relative.x * 0.3
	_pitch = clampf(_pitch - relative.y * 0.2, -80.0, 50.0)


func _on_released(at: Vector2) -> void:
	_touching = false
	if not is_open() or _held == "":
		return
	var id := _held
	_held = ""
	_panel.show_carry("", at)
	if weapon().is_full():
		_refresh()
		return
	_remember()
	if state.use_part(id):
		_transform_weapon(func() -> void: weapon().add(id))


## 做一次改动；样子变了就弹一下。
func _transform_weapon(change: Callable) -> void:
	var before := weapon().kind()
	change.call()
	_pop = 1.0
	Sounds.play("weld" if weapon().kind() != before else "clank", -6.0)
	Sounds.buzz(30 if weapon().kind() != before else 15)
	_changed()


## 点下面的格子，把那一件取出来。
func _on_slot(index: int) -> void:
	if index >= weapon().ids.size():
		return
	_remember()
	_transform_weapon(func() -> void: state.gain_part(weapon().remove(index)))


func _on_style() -> void:
	_remember()
	_transform_weapon(weapon().next_style)


## 从包里随便抓三件放进去。
func _on_random() -> void:
	_remember()
	_transform_weapon(func() -> void:
		for i in 3:
			if state.parts.is_empty() or weapon().is_full():
				return
			var id: String = state.parts.keys().pick_random()
			state.use_part(id)
			weapon().add(id))


## 每次改动前记一笔，按“撤销”就能退回去。
func _remember() -> void:
	_history.append({"weapon": weapon().copy(), "parts": state.parts.duplicate()})
	if _history.size() > 40:
		_history.pop_front()


func _on_undo() -> void:
	if _history.is_empty():
		return
	var last: Dictionary = _history.pop_back()
	_transform_weapon(func() -> void:
		weapon().ids = last["weapon"].ids
		weapon().style = last["weapon"].style
		state.parts = last["parts"])


func _on_weapon(index: int) -> void:
	if index >= state.weapons.size():
		return
	_index = index
	_history.clear()
	_refresh()


func _on_new() -> void:
	if state.weapons.size() >= GameState.MAX_WEAPONS:
		return
	if not state.weapons[-1].is_empty():
		state.weapons.append(Weapon.new())
	_on_weapon(state.weapons.size() - 1)


func _on_equip() -> void:
	state.equipped = _index
	Sounds.play("pickup", -6.0)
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
