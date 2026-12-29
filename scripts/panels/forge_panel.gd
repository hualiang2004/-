class_name ForgePanel
extends Page
## 合成武器，排法和背包一样：左上两类是部件和武器，大格子左右翻页，最底下和背包快捷栏同一处是炉子和合成键；
## 右边转着正在看的那把武器，脚边是它的说明，强化、装炮台、拆掉都在那里。只负责显示和转发点击。

signal slot_pressed(index: int)
signal forge_pressed
signal clear_pressed
signal strengthen_pressed
signal equip_pressed
signal turret_pressed
signal scrap_pressed
signal gift_pressed

const _KINDS: Array[Array] = [["part", "部件", "part"], ["weapon", "武器", "weapon"]]
## 炉子一格多大，八格和合成键一起和上面的格子一样宽。
const _SLOT := Vector2(84, 96)
const _GAP := 8.0
## 说明的字排多宽。
const _WIDE := 880.0

var grid := PageGrid.new()
var view := BenchView.new()

var _stage_card := CardStage.new(_WIDE)
var _chips: Dictionary[String, TouchButton] = {}
var _empty: Label
var _hint: Label
var _slots: Array[TouchButton] = []
var _buttons: Dictionary[String, TouchButton] = {}
var _parts: Array[TileGrid.Tile] = []
var _weapons: Array[TileGrid.Tile] = []
## 说明卡上每个键是做什么的，和按钮一一对应。
var _offers: Array[String] = []


func _ready() -> void:
	super()
	can_forge = true
	var row := _columns(24)
	var left := _column(row, PageGrid.WIDE + PageGrid.PEEK, 0)
	left.add_child(_kind_row(_KINDS, _chips, func(kind: String) -> void: grid.open_kind(kind), "放得越多，越容易出好品质"))
	left.add_child(_space(18))
	left.add_child(grid)
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.titled = true
	grid.turned.connect(func(_kind: String) -> void: _name_chips())
	_empty = _text(grid, 34, UiTheme.DIM)
	_empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint = _text(left, 27, UiTheme.TEXT)
	_hint.custom_minimum_size = Vector2(PageGrid.WIDE, 42)
	_hint.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_hint.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	left.add_child(_build_stove())

	var right := _column(row, 0, 0, true)
	right.add_child(_stage_card)
	_stage_card.stand(view)
	view.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_stage_card.risen.connect(func(at: float) -> void: view.offset_bottom = maxf(120.0, at - 6.0))
	_stage_card.card.action_pressed.connect(func(index: int) -> void:
		if index < _offers.size():
			{"equip": equip_pressed, "strengthen": strengthen_pressed, "turret": turret_pressed, "scrap": scrap_pressed}[_offers[index]].emit())
	if Playtest.is_on():
		_buttons["gift"] = _button(_stage_card, "测试加料", Vector2(180, 64), 28)
		_buttons["gift"].pressed.connect(gift_pressed.emit)


## 炉子八格，后面是“清空”和合成键。
func _build_stove() -> Control:
	var stove := HBoxContainer.new()
	stove.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stove.add_theme_constant_override("separation", roundi(_GAP))
	stove.custom_minimum_size.x = PageGrid.WIDE
	stove.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	for i in Weapon.LIMIT:
		var slot := _button(stove, "", _SLOT, 24, TouchButton.Shape.SLOT)
		slot.icon_size = 72
		slot.pressed.connect(slot_pressed.emit.bind(i))
		_slots.append(slot)
	_buttons["clear"] = _button(stove, "清空", Vector2(84, _SLOT.y), 30)
	_buttons["clear"].pressed.connect(clear_pressed.emit)
	_buttons["forge"] = _button(stove, "合成", Vector2(0, _SLOT.y), 40, TouchButton.Shape.BAR, TouchButton.Look.PRIMARY)
	_buttons["forge"].size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_buttons["forge"].pressed.connect(forge_pressed.emit)
	return stove


func open(state: GameState) -> void:
	visible = true
	view.reset()
	show_nav("weapon")
	show_life(state)
	set_nav_mark("hero", state.lit.has("train") and state.hero.can_upgrade_any())
	set_nav_mark("tree", TechPanel.has_news(state))
	grid.first_page()


# ---- 显示 ----

## 左边两类格子。chosen 是正在看的第几把。
func show_tiles(parts: Array[TileGrid.Tile], weapons: Array[TileGrid.Tile], chosen: int) -> void:
	_parts = parts
	_weapons = weapons
	grid.show_groups([["part", parts, 0], ["weapon", weapons, GameState.MAX_WEAPONS]], "weapon:%d" % chosen)
	_name_chips()


func _name_chips() -> void:
	for id in _chips:
		_chips[id].active = id == grid.kind()
	_chips["part"].text = "部件" + (grid.page_note() if grid.kind() == "part" else "")
	_chips["weapon"].text = "武器 %d/%d" % [_weapons.size(), GameState.MAX_WEAPONS]
	_empty.visible = grid.kind() == "part" and _parts.is_empty()
	_empty.text = "包里没有部件了。\n去外面拆东西，马桶、柜子、汽车都行。"


## 炉子里放了什么。problem 是现在不能合成的原因。
func show_furnace(ids: Array[String], problem: String, owned: int) -> void:
	for i in _slots.size():
		_slots[i].icon = Icons.icon("part:" + ids[i]) if i < ids.size() else null
		_slots[i].fade = 1.0 if i < ids.size() else 0.7
	_buttons["forge"].text = "合成" if not ids.is_empty() else "随便合一把"
	_buttons["clear"].visible = not ids.is_empty()
	_can_forge(problem == "")
	if problem != "":
		show_hint(problem)
	elif ids.is_empty():
		show_hint("点部件丢进炉子，或者随便抓几件。包里有 %d 件" % owned)
	else:
		show_hint("放了 %d 件，点格子能拿出来" % ids.size())


## 不能合成时按钮变成普通样子，但还能点，点了说原因。
func _can_forge(on: bool) -> void:
	_buttons["forge"].look = TouchButton.Look.PRIMARY if on else TouchButton.Look.NORMAL


## 转着换样子的时候，名字和数值先不让看。
func show_rolling(on: bool) -> void:
	view.rolling = on
	if on:
		var card := _stage_card.card
		card.show_head("", "？？？", "")
		card.show_rows([])
		card.show_needs("", [])
		card.show_text("")
		_stage_card.refit(true)
		show_hint("")
	_can_forge(not on)


## 正在看的那把，数值和手上那把比。turret 是炮台键上写什么，空的就没有这个键。
func show_weapon(state: GameState, index: int, turret: String) -> void:
	var weapon: Weapon = state.weapons[index] if index < state.weapons.size() else null
	var in_hand := index == state.equipped and state.tool == ""
	var card := _stage_card.card
	card.clear()
	_offers.clear()
	if weapon == null:
		card.show_head("", "还没有武器", "丢几件部件进炉子，出什么全看运气。")
		_stage_card.refit(true)
		return
	var price := weapon.upgrade_cost()
	var cost: Array = ["强化", "到顶了"]
	if not price.is_empty():
		var have: int = state.hero.crystals[price[0]]
		cost = ["强化用" + str(Hero.CRYSTALS[price[0]]["name"]), "%d/%d" % [have, price[1]], ["不够", UiTheme.BAD_TEXT] if have < price[1] else ""]
	GearCard.show_weapon(card, weapon, state.own_weapon(), [cost])
	var actions: Array = [["正拿在手上" if in_hand else "拿在手上", TouchButton.Look.PRIMARY, not in_hand]]
	_offers.append("equip")
	if not price.is_empty():
		actions.append(["强化", TouchButton.Look.NORMAL, state.strengthen_problem(index) == ""])
		_offers.append("strengthen")
	if turret != "":
		actions.append([turret, TouchButton.Look.NORMAL, true])
		_offers.append("turret")
	actions.append(["拆成部件", TouchButton.Look.DANGER, true])
	_offers.append("scrap")
	card.set_actions(actions)
	_stage_card.refit(true)


func show_hint(text: String) -> void:
	_hint.text = text


# ---- 按钮，测试也用 ----

## forge、clear、gift，或者说明卡上的 equip、strengthen、turret、scrap。没有这个键返回 null。
func button(id: String) -> TouchButton:
	if _buttons.has(id):
		return _buttons[id]
	return _stage_card.card.action(_offers.find(id)) if id in _offers else null


func slot_button(index: int) -> TouchButton:
	return _slots[index]


## 翻到武器那一类，返回第几把的格子。
func weapon_button(index: int) -> Control:
	return grid.button("weapon:%d" % index)


func title() -> String:
	return _stage_card.card.title()
