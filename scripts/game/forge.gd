class_name Forge
extends Node3D
## 合成武器：把部件丢进炉子，点一下随机出一把。种类、品质、词条都由 Weapon.roll 决定，玩家不能挑；
## 出来以后能用晶体强化，或者拆掉收回一半部件。这里只管镜头、手指和武器架。

signal changed
signal closed

const _STAGE := Vector3(0, 400, 0)
## 出结果之前飞快换样子的时长。
const _ROLL_SECONDS := 1.0
const _ROLL_STEP := 0.08

@export var car: Car
@export var controls: TouchControls
@export var hud: Hud

var state: GameState

var _panel: ForgePanel
var _camera := Camera3D.new()
var _room := Node3D.new()
var _bench := Node3D.new()
var _index := 0
## 丢进炉子、还没开始合成的部件，这时还算在包里。
var _loaded: Array[String] = []
var _model: MeshInstance3D
var _yaw := 80.0
var _pitch := -14.0
var _zoom := 1.0
var _touching := false
var _roll_left := 0.0
var _step_left := 0.0
var _sparks := Node3D.new()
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
	_room.add_child(_sparks)
	_room.visible = false
	_panel = hud.forge_panel
	_panel.closed.connect(closed.emit)
	_panel.weapon_chosen.connect(_on_weapon)
	_panel.slot_pressed.connect(_on_slot)
	_panel.forge_pressed.connect(_on_forge)
	_panel.clear_pressed.connect(func() -> void:
		_loaded.clear()
		_refresh())
	_panel.strengthen_pressed.connect(_on_strengthen)
	_panel.equip_pressed.connect(_on_equip)
	_panel.turret_pressed.connect(_on_turret)
	_panel.scrap_pressed.connect(_on_scrap)
	_panel.gift_pressed.connect(func() -> void:
		state.gift()
		_changed())
	controls.pointed.connect(_on_pointed)
	controls.released.connect(func(_at: Vector2) -> void: _touching = false)
	controls.pinched.connect(func(ratio: float) -> void:
		if is_open():
			_zoom = clampf(_zoom / ratio, 0.5, 1.6))


func _process(delta: float) -> void:
	if not is_open():
		return
	_run_roll(delta)
	# 没人碰的时候自己慢慢转，看清每一面。
	if not _touching:
		_yaw += delta * (14.0 if _roll_left <= 0.0 else 260.0)
	_pop = move_toward(_pop, 0.0, delta * 2.5)
	if _model != null:
		_model.scale = Vector3.ONE * (1.0 + sin(_pop * PI) * 0.25)
	var box := _model.get_aabb() if _model != null and _model.mesh != null else AABB(Vector3(-0.1, -0.1, 0), Vector3(0.2, 0.2, 1.0))
	_bench.position = -box.get_center()
	BuildMode.orbit(_camera, _STAGE + Vector3(0, 0.05, 0), _yaw, _pitch, clampf(box.size.length() * 1.25, 0.9, 3.0) * _zoom,
		get_viewport().get_visible_rect().size, ForgePanel.LEFT, ForgePanel.RIGHT, ForgePanel.BOTTOM * 0.4)


func open() -> void:
	_panel.visible = true
	_room.visible = true
	_index = clampi(state.equipped, 0, maxi(0, state.weapons.size() - 1))
	_loaded.clear()
	_roll_left = 0.0
	_yaw = 80.0
	_zoom = 1.0
	_camera.make_current()
	_refresh()
	_process(0.0)


func close() -> void:
	_loaded.clear()
	_panel.visible = false
	_room.visible = false
	if _model != null:
		_model.queue_free()
		_model = null


func is_open() -> bool:
	return _panel.visible


## 正在看的那一把，一把都没有时是空的。
func weapon() -> Weapon:
	return state.weapons[_index] if _index < state.weapons.size() else null


func is_rolling() -> bool:
	return _roll_left > 0.0


# ---- 显示 ----

func _refresh() -> void:
	var tiles: Array[TileGrid.Tile] = []
	for id in Components.ALL:
		var left: int = state.parts.get(id, 0) - _loaded.count(id)
		if left > 0:
			var tile := TileGrid.Tile.new()
			tile.key = "part:" + id
			tile.title = Components.ALL[id]["name"]
			tile.badge = "×%d" % left
			tile.on_press = _load_part.bind(id)
			tiles.append(tile)
	_panel.show_bag(tiles)
	var problem := state.synthesize_problem(_loaded)
	_panel.show_furnace(_loaded, problem, state.part_count())
	var names: Array[String] = []
	var colors: Array[Color] = []
	for i in state.weapons.size():
		var marks := ("  手上" if i == state.equipped else "") + ("  炮台" if i == state.turret_weapon else "")
		names.append(state.weapons[i].full_title() + marks)
		colors.append(state.weapons[i].color())
	_panel.show_weapons(names, colors, _index)
	var turret := ""
	if weapon() != null and weapon().is_gun() and not state.build.slots_with("turret").is_empty():
		turret = "从炮台取下" if _index == state.turret_weapon else "装到炮台"
	_panel.show_weapon(weapon(), _index == state.equipped, turret, _strengthen_text(), weapon() != null and state.strengthen_problem(_index) == "")
	_panel.show_crystals(state.hero)
	_show_model(weapon())


func _strengthen_text() -> String:
	if weapon() == null:
		return ""
	var price := weapon().upgrade_cost()
	if price.is_empty():
		return "已强化到顶"
	return "强化  %s %d" % [Hero.CRYSTALS[price[0]]["name"], price[1]]


func _show_model(shown: Weapon) -> void:
	if _model != null:
		_model.queue_free()
		_model = null
	if shown != null:
		_model = WeaponModels.build(shown)
		_bench.add_child(_model)


# ---- 操作 ----

func _load_part(id: String) -> void:
	if is_rolling():
		return
	if _loaded.size() >= Weapon.LIMIT:
		_panel.show_hint("炉子满了，最多放 %d 件" % Weapon.LIMIT)
		return
	_loaded.append(id)
	Sounds.play("clank", -8.0)
	_refresh()
	var warning := Gear.forge_warning(state, Weapon.of(_loaded))
	_panel.show_hint(warning if warning != "" else "%s：%s" % [Components.ALL[id]["name"], Components.describe(id)])


## 点炉子里的一件，拿出来。
func _on_slot(index: int) -> void:
	if index < _loaded.size() and not is_rolling():
		_loaded.remove_at(index)
		Sounds.play("tap")
		_refresh()


func _on_forge() -> void:
	if is_rolling():
		return
	var made := state.synthesize(_loaded)
	if made == null:
		_panel.show_hint(state.synthesize_problem(_loaded))
		Sounds.play("tap")
		return
	_loaded.clear()
	_index = state.weapons.size() - 1
	_roll_left = _ROLL_SECONDS
	_step_left = 0.0
	Sounds.play("weld", -2.0)
	_panel.show_rolling(true)
	changed.emit()


## 结果早就定了，先飞快地换几个样子吊一下胃口。
func _run_roll(delta: float) -> void:
	if _roll_left <= 0.0:
		return
	_roll_left -= delta
	_step_left -= delta
	if _roll_left <= 0.0:
		_reveal()
	elif _step_left <= 0.0:
		_step_left = _ROLL_STEP
		var fake := Weapon.new()
		for i in randi_range(2, 5):
			fake.add(Components.ALL.keys().pick_random())
		fake.style = fake.options().pick_random()
		_show_model(fake)
		Sounds.play("tap", -10.0, 0.3)


func _reveal() -> void:
	_roll_left = 0.0
	_panel.show_rolling(false)
	_refresh()
	_panel.show_hint("出了一把%s！" % weapon().full_title())
	_celebrate(weapon().quality)


## 品质越高动静越大。
func _celebrate(quality: int) -> void:
	_pop = 1.0
	Sounds.play("win" if quality >= 2 else "pickup", -4.0)
	Sounds.buzz(30 + quality * 40)
	for i in 8 + quality * 10:
		var spark := Shapes.add_mesh(_sparks, Shapes.model_mesh([[Vector3.ZERO, Vector3.ONE * 0.035, Shapes.WARM_GLOW, Shapes.BALL]]))
		var tint := StandardMaterial3D.new()
		tint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		tint.albedo_color = Weapon.QUALITIES[quality]["color"]
		spark.material_override = tint
		var away := Vector3(randf_range(-1, 1), randf_range(-0.6, 1), randf_range(-1, 1)).normalized() * randf_range(0.4, 0.9)
		var tween := spark.create_tween()
		tween.tween_property(spark, "position", away, 0.7).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		tween.parallel().tween_property(spark, "scale", Vector3.ONE * 0.05, 0.7).set_ease(Tween.EASE_IN)
		tween.tween_callback(spark.queue_free)


func _on_strengthen() -> void:
	if weapon() == null or is_rolling():
		return
	var problem := state.strengthen_problem(_index)
	if problem != "":
		_panel.show_hint(problem)
		return
	var better := state.strengthen(_index)
	_changed()
	_panel.show_hint("运气爆了，品质升到%s！" % Weapon.QUALITIES[weapon().quality]["name"] if better else "强化成功，伤害更高了")
	_celebrate(weapon().quality if better else 0)
	Sounds.play("weld", -6.0)


func _on_pointed(_at: Vector2, relative: Vector2) -> void:
	if not is_open():
		return
	_touching = true
	_yaw -= relative.x * 0.3
	_pitch = clampf(_pitch - relative.y * 0.2, -80.0, 50.0)


func _on_weapon(index: int) -> void:
	if index < state.weapons.size() and not is_rolling():
		_index = index
		_refresh()


func _on_equip() -> void:
	if weapon() == null or is_rolling():
		return
	var fits := state.take_up(_index)
	Sounds.play("pickup", -6.0)
	_changed()
	if not fits:
		_panel.show_hint("快捷栏满了，去背包里挑一格换")


func _on_turret() -> void:
	if is_rolling():
		return
	state.turret_weapon = -1 if _index == state.turret_weapon else _index
	car.rebuild(state.build, state.turret_gun())
	_changed()


func _on_scrap() -> void:
	if weapon() == null or is_rolling():
		return
	var names: Array[String] = []
	for id in state.scrap_weapon(_index):
		names.append(Components.ALL[id]["name"])
	_index = clampi(_index, 0, maxi(0, state.weapons.size() - 1))
	car.rebuild(state.build, state.turret_gun())
	Sounds.play("break", -6.0)
	_changed()
	_panel.show_hint("拆掉了，收回：" + "、".join(names))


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
