class_name ForgePanel
extends Control
## 合成武器的界面：左边是拆来的部件，中间是刚出炉或者正在看的武器，下面一排是炉子，
## 右边是武器架。只负责显示和转发点击。中间空着，手指归 3D 那边转着看。

signal closed
signal weapon_chosen(index: int)
signal slot_pressed(index: int)
signal forge_pressed
signal clear_pressed
signal strengthen_pressed
signal equip_pressed
signal turret_pressed
signal scrap_pressed
signal gift_pressed

const LEFT := 660.0
const RIGHT := 480.0
const BOTTOM := 380.0

const _SLOT_SIZE := 100.0

var grid := TileGrid.new(Vector2(140, 168), true)

var _done: TouchButton
var _empty: Label
var _title := Label.new()
var _perks := Label.new()
var _summary := Label.new()
var _hint := Label.new()
var _crystals := Control.new()
var _hero: Hero
var _weapons: Array[TouchButton] = []
var _slots: Array[TouchButton] = []
var _buttons: Dictionary[String, TouchButton] = {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	var left := side_box(self, SIDE_LEFT, LEFT)
	Page._text(left, 50, UiTheme.TEXT, "合成武器")
	Page._text(left, 27, UiTheme.DIM, "点部件丢进炉子。放得越多，越容易出好品质。")
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(grid)
	_empty = Page._text(grid, 32, UiTheme.DIM, "包里没有部件了。\n去外面拆东西，马桶、柜子、汽车都行。")

	var right := side_box(self, SIDE_RIGHT, RIGHT)
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right.add_child(head)
	Page._text(head, 40, UiTheme.TEXT, "武器架").size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_done = Page._button(head, "完成", Vector2(170, 84), 36)
	_done.pressed.connect(closed.emit)
	for i in GameState.MAX_WEAPONS:
		var row := Page._button(right, "", Vector2(0, 58), 28, TouchButton.Shape.SIDE)
		row.pressed.connect(weapon_chosen.emit.bind(i))
		_weapons.append(row)
	var gap := Control.new()
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(gap)
	_crystals.custom_minimum_size.y = 48
	_crystals.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crystals.draw.connect(_draw_crystals)
	right.add_child(_crystals)
	_add("strengthen", "", right, Vector2(0, 82), strengthen_pressed, 34)
	var pair := HBoxContainer.new()
	pair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pair.add_theme_constant_override("separation", 10)
	right.add_child(pair)
	_add("equip", "拿在手上", pair, Vector2(0, 84), equip_pressed, 34, TouchButton.Look.PRIMARY)
	_add("scrap", "拆掉", pair, Vector2(0, 84), scrap_pressed, 34, TouchButton.Look.DANGER)
	for id: String in ["equip", "scrap"]:
		_buttons[id].size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_add("turret", "装到炮台", right, Vector2(0, 74), turret_pressed, 32)
	if Playtest.is_on():
		_add("gift", "测试加料", right, Vector2(0, 60), gift_pressed, 26)

	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(column)
	column.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	column.offset_left = LEFT + 20
	column.offset_right = -RIGHT - 20
	column.offset_top = 24
	for row: Array in [[_title, 60, UiTheme.TEXT], [_perks, 30, Color("ffe3a0")], [_summary, 28, UiTheme.TEXT]]:
		column.add_child(row[0])
		over_view(row[0], row[1], row[2])
	add_child(_hint)
	over_view(_hint, 32, UiTheme.TEXT)
	_hint.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_hint.offset_left = LEFT + 20
	_hint.offset_right = -RIGHT - 20
	_hint.offset_top = -390
	_hint.offset_bottom = -290
	_hint.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM

	# 炉子居中排在左右两栏之间。
	var middle := VBoxContainer.new()
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	middle.add_theme_constant_override("separation", 16)
	add_child(middle)
	middle.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	middle.grow_horizontal = Control.GROW_DIRECTION_BOTH
	middle.grow_vertical = Control.GROW_DIRECTION_BEGIN
	middle.offset_left = (LEFT - RIGHT) * 0.5
	middle.offset_right = middle.offset_left
	middle.offset_bottom = -30
	var stove := GridContainer.new()
	stove.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stove.columns = Weapon.LIMIT
	stove.add_theme_constant_override("h_separation", 6)
	stove.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	middle.add_child(stove)
	for i in Weapon.LIMIT:
		var slot := Page._button(stove, "", Vector2.ONE * _SLOT_SIZE, 24, TouchButton.Shape.SLOT)
		slot.icon_size = 82
		slot.pressed.connect(slot_pressed.emit.bind(i))
		_slots.append(slot)
	var fire := HBoxContainer.new()
	fire.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fire.alignment = BoxContainer.ALIGNMENT_CENTER
	fire.add_theme_constant_override("separation", 16)
	middle.add_child(fire)
	_add("forge", "随机合成", fire, Vector2(460, 118), forge_pressed, 46, TouchButton.Look.PRIMARY)
	_add("clear", "全拿出来", fire, Vector2(180, 118), clear_pressed, 32)


## 3D 画面两边的整条侧栏，合成和焊接共用。返回往里放东西的那一列。
static func side_box(page: Control, side: Side, wide: float) -> VBoxContainer:
	var box := UiTouchable.new()
	page.add_child(box)
	box.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE if side == SIDE_LEFT else Control.PRESET_RIGHT_WIDE)
	box.offset_left = 0.0 if side == SIDE_LEFT else -wide
	box.offset_right = wide if side == SIDE_LEFT else 0.0
	var plate := CutBox.make(Color(UiTheme.CELL_DARK, 0.94), Color(UiTheme.INK, 0.9)).with_edge(UiTheme.BORDER, SIDE_RIGHT if side == SIDE_LEFT else SIDE_LEFT, 3.0).pad(26, 20)
	box.add_theme_stylebox_override("panel", plate)
	return Page._column(box, 0, 10)


## 直接压在 3D 画面上的一行字。
static func over_view(label: Label, font_size: int, ink: Color) -> void:
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", ink)
	UiTheme.halo(label)


func show_bag(tiles: Array[TileGrid.Tile]) -> void:
	_empty.visible = tiles.is_empty()
	grid.show_tiles(tiles, "")


## 炉子里放了什么。problem 是现在不能合成的原因。
func show_furnace(ids: Array[String], problem: String, owned: int) -> void:
	for i in _slots.size():
		_slots[i].icon = Icons.icon("part:" + ids[i]) if i < ids.size() else null
	_buttons["forge"].text = "随机合成" if not ids.is_empty() else "随便抓几件合成"
	_can_forge(problem == "")
	_buttons["clear"].visible = not ids.is_empty()
	if problem != "":
		show_hint(problem)
	elif ids.is_empty():
		show_hint("包里有 %d 件部件。出什么武器、什么品质，全看运气" % owned)
	else:
		show_hint("放了 %d 件，点格子能拿出来" % ids.size())


## 不能合成时按钮变成普通样子，但还能点，点了说原因。
func _can_forge(on: bool) -> void:
	_buttons["forge"].look = TouchButton.Look.PRIMARY if on else TouchButton.Look.NORMAL


## 转着换样子的时候，名字和按钮先不让看。
func show_rolling(on: bool) -> void:
	if on:
		_title.text = "？？？"
		_title.modulate = Color.WHITE
		_perks.text = ""
		_summary.text = ""
		show_hint("")
	_can_forge(not on)


func show_weapons(names: Array[String], colors: Array[Color], current: int) -> void:
	for i in _weapons.size():
		_weapons[i].visible = i < names.size()
		if i < names.size():
			_weapons[i].text = names[i]
			_weapons[i].active = i == current
			_weapons[i].tint = Color.TRANSPARENT if i == current else colors[i]


func show_weapon(weapon: Weapon, in_hand: bool, turret_text: String, strengthen_text: String, can_strengthen: bool) -> void:
	_title.text = weapon.full_title() if weapon != null else "还没有武器"
	_title.modulate = weapon.color() if weapon != null else Color.WHITE
	_perks.text = weapon.perk_text() if weapon != null else ""
	_perks.visible = _perks.text != ""
	_summary.text = "%s。\n%s" % [weapon.info()["note"], weapon.summary()] if weapon != null else ""
	_rename("equip", "" if weapon == null else ("在手上" if in_hand else "拿在手上"))
	_buttons["equip"].look = TouchButton.Look.NORMAL if in_hand else TouchButton.Look.PRIMARY
	_rename("scrap", "" if weapon == null else "拆掉")
	_rename("turret", turret_text)
	_rename("strengthen", strengthen_text)
	_buttons["strengthen"].tint = Color.TRANSPARENT if can_strengthen else Color(UiTheme.DIM, 0.6)


func show_crystals(hero: Hero) -> void:
	_hero = hero
	_crystals.queue_redraw()


func show_hint(text: String) -> void:
	_hint.text = text


func button(id: String) -> TouchButton:
	return _buttons[id]


func slot_button(index: int) -> TouchButton:
	return _slots[index]


func weapon_button(index: int) -> TouchButton:
	return _weapons[index]


func _rename(id: String, text: String) -> void:
	_buttons[id].text = text
	_buttons[id].visible = text != ""


func _add(id: String, text: String, parent: Control, space: Vector2, pressed: Signal, font: int, look := TouchButton.Look.NORMAL) -> void:
	_buttons[id] = Page._button(parent, text, space, font, TouchButton.Shape.BAR, look)
	_buttons[id].pressed.connect(pressed.emit)


func _draw_crystals() -> void:
	if _hero == null:
		return
	var step := _crystals.size.x / Hero.TIERS.size()
	for i in Hero.TIERS.size():
		_crystals.draw_texture_rect(Icons.icon("crystal:" + Hero.TIERS[i]), Rect2(i * step, 0, 46, 46), false)
		UiTheme.draw_text(_crystals, Vector2(i * step + 48, 34), str(_hero.crystals[Hero.TIERS[i]]), 30, UiTheme.TEXT)
