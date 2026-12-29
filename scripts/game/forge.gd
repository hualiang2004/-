class_name Forge
extends Node
## 合成武器：把部件丢进炉子，点一下随机出一把。种类、品质、词条都由 Weapon.roll 决定，玩家不能挑；
## 出来以后能用晶体强化，或者拆掉收回一半部件。画面和手指归 ForgePanel，这里只管规则和先后。

signal changed
signal closed

## 出结果之前飞快换样子的时长。
const _ROLL_SECONDS := 1.0
const _ROLL_STEP := 0.08

@export var car: Car
@export var hud: Hud

var state: GameState

var _panel: ForgePanel
var _index := 0
## 丢进炉子、还没开始合成的部件，这时还算在包里。
var _loaded: Array[String] = []
var _roll_left := 0.0
var _step_left := 0.0


func _ready() -> void:
	_panel = hud.forge_panel
	_panel.closed.connect(closed.emit)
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


func _process(delta: float) -> void:
	if not is_open():
		return
	_run_roll(delta)


func open() -> void:
	_panel.open(state)
	_index = clampi(state.equipped, 0, maxi(0, state.weapons.size() - 1))
	_loaded.clear()
	_roll_left = 0.0
	_refresh()


func close() -> void:
	_loaded.clear()
	_panel.close()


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
	var problem := state.synthesize_problem(_loaded)
	_panel.show_furnace(_loaded, problem, state.part_count())
	var weapons: Array[TileGrid.Tile] = []
	for i in state.weapons.size():
		var own := state.weapons[i]
		var tile := TileGrid.Tile.new()
		tile.key = "weapon:%d" % i
		tile.title = own.info()["name"]
		tile.badge = str(roundi(own.gun_dps() if own.is_gun() else own.melee_damage()))
		tile.held = i == state.equipped and state.tool == ""
		tile.tag = "炮台" if i == state.turret_weapon else ""
		tile.picture = Portraits.of(own)
		tile.color = own.color()
		tile.on_press = _on_weapon.bind(i)
		weapons.append(tile)
	_panel.show_tiles(tiles, weapons, _index)
	var turret := ""
	if weapon() != null and weapon().is_gun() and not state.build.slots_with("turret").is_empty():
		turret = "从炮台取下" if _index == state.turret_weapon else "装到炮台"
	_panel.show_weapon(state, _index, turret)
	_show_model(weapon())


func _show_model(shown: Weapon) -> void:
	_panel.view.show_model("" if shown == null else "%s|%s|%s" % [shown.kind(), shown.plan, ",".join(shown.ids)], WeaponModels.build.bind(shown))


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
	Sounds.play("win" if quality >= 2 else "pickup", -4.0)
	Sounds.buzz(30 + quality * 40)
	_panel.view.burst(Weapon.QUALITIES[quality]["color"], 8 + quality * 10)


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
