class_name ForgePanel
extends Control
## 合成武器的界面：左边是拆来的部件，中间是刚出炉或者正在看的武器，下面一排是炉子，
## 右边是武器架。只负责显示和转发点击。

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

const LEFT := TileGrid.WIDTH
const RIGHT := 430.0
const BOTTOM := 380.0

const _BACK := Color(0.06, 0.08, 0.10, 0.88)
const _SLOT := Color(0.10, 0.13, 0.16, 0.85)
const _SLOT_SIZE := 98.0

var grid: TileGrid

var _ui := TouchUi.new()
var _blocks: Array[Panel] = []
var _done: Label
var _empty: Label
var _title: Label
var _perks: Label
var _summary: Label
var _hint: Label
var _crystals: Label
var _weapons: Array[Label] = []
var _slots: Array[Label] = []
var _icons: Array[TextureRect] = []
var _buttons: Dictionary[String, Label] = {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	var top_left := Control.PRESET_TOP_LEFT
	var left := TouchUi.add_panel(self, Control.PRESET_LEFT_WIDE, Rect2(0, 0, LEFT, 0), _BACK, 0)
	var heading := TouchUi.add_text(left, top_left, Rect2(24, 14, LEFT, 70), 52)
	heading.text = "合成武器"
	var note := TouchUi.add_text(left, top_left, Rect2(26, 88, LEFT - 40, 40), 26)
	note.text = "点部件丢进炉子。放得越多，越容易出好品质。"
	note.modulate = Color(0.75, 0.82, 0.88)
	grid = TileGrid.new(_ui, left, 140)
	_empty = TouchUi.add_text(left, top_left, Rect2(26, 170, LEFT - 60, 200), 32)
	_empty.text = "包里没有部件了。\n去外面拆东西，马桶、柜子、汽车都行。"

	var right := TouchUi.add_panel(self, Control.PRESET_RIGHT_WIDE, Rect2(-RIGHT, 0, RIGHT, 0), _BACK, 0)
	_done = _ui.add_button(right, top_left, Rect2(RIGHT - 190, 16, 170, 84), closed.emit, 38)
	_done.text = "完成"
	var rack := TouchUi.add_text(right, top_left, Rect2(24, 34, 200, 50), 36)
	rack.text = "武器架"
	for i in GameState.MAX_WEAPONS:
		_weapons.append(_ui.add_button(right, top_left, Rect2(20, 114 + i * 70, RIGHT - 40, 62), weapon_chosen.emit.bind(i), 26))
	_crystals = TouchUi.add_text(right, top_left, Rect2(20, 680, RIGHT - 40, 40), 25)
	_crystals.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_add("strengthen", "", right, Rect2(20, 722, RIGHT - 40, 80), strengthen_pressed, 32)
	_add("equip", "拿在手上", right, Rect2(20, 812, 185, 80), equip_pressed, 32)
	_add("scrap", "拆掉", right, Rect2(RIGHT - 205, 812, 185, 80), scrap_pressed, 32)
	_add("turret", "装到炮台", right, Rect2(20, 902, RIGHT - 40, 72), turret_pressed, 30)
	TouchUi.tint(_buttons["equip"].get_parent(), TouchUi.GOOD_COLOR)
	TouchUi.tint(_buttons["strengthen"].get_parent(), Color(0.36, 0.24, 0.60, 0.95))

	_title = _add_center(24, 58)
	_perks = _add_center(104, 30)
	_perks.modulate = Color(1.0, 0.86, 0.50)
	_summary = _add_center(104, 27)
	_summary.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_hint = _add_center(0, 32)
	_hint.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_hint.offset_left = LEFT + 20
	_hint.offset_right = -RIGHT - 20
	_hint.offset_top = -380
	_hint.offset_bottom = -280
	_hint.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_hint.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY

	# 炉子居中排在左右两栏之间。
	var middle := Control.new()
	add_child(middle)
	TouchUi.anchor(middle, Control.PRESET_CENTER_BOTTOM, Rect2((LEFT - RIGHT) * 0.5, 0, 0, 0))
	var step := _SLOT_SIZE + 6.0
	for i in Weapon.LIMIT:
		var area := Rect2((i - Weapon.LIMIT * 0.5) * step + 3.0, -266, _SLOT_SIZE, _SLOT_SIZE)
		var slot := _ui.add_button(middle, top_left, area, slot_pressed.emit.bind(i), 24)
		TouchUi.tint(slot.get_parent(), _SLOT)
		_icons.append(TouchUi.add_icon(slot.get_parent(), Rect2(5, 5, _SLOT_SIZE - 10, _SLOT_SIZE - 10)))
		_slots.append(slot)
	_add("forge", "随机合成", middle, Rect2(-260, -150, 520, 124), forge_pressed, 48)
	_add("clear", "全拿出来", middle, Rect2(276, -130, 140, 84), clear_pressed, 26)
	TouchUi.highlight(_buttons["forge"], true)
	if OS.is_debug_build():
		_add("gift", "测试加料", right, Rect2(20, 984, RIGHT - 40, 66), gift_pressed, 26)
	_blocks.assign([left, right])


func press_at(at: Vector2) -> bool:
	if not visible:
		return false
	return _ui.press_at(at) or _blocks.any(func(block: Panel) -> bool: return block.get_global_rect().has_point(at))


func show_bag(tiles: Array[TileGrid.Tile]) -> void:
	_empty.visible = tiles.is_empty()
	grid.show_tiles(tiles, "")


## 炉子里放了什么。problem 是现在不能合成的原因。
func show_furnace(ids: Array[String], problem: String, owned: int) -> void:
	for i in _slots.size():
		_icons[i].texture = Icons.icon("part:" + ids[i]) if i < ids.size() else null
	_buttons["forge"].text = "随机合成" if not ids.is_empty() else "随便抓几件合成"
	_buttons["forge"].modulate = Color.WHITE if problem == "" else TouchUi.DIM_TEXT
	_buttons["clear"].get_parent().visible = not ids.is_empty()
	if problem != "":
		show_hint(problem)
	elif ids.is_empty():
		show_hint("包里有 %d 件部件。出什么武器、什么品质，全看运气" % owned)
	else:
		show_hint("放了 %d 件，点格子能拿出来" % ids.size())


## 转着换样子的时候，名字和按钮先不让看。
func show_rolling(on: bool) -> void:
	if on:
		_title.text = "？？？"
		_title.modulate = Color.WHITE
		_perks.text = ""
		_summary.text = ""
		show_hint("")
	_buttons["forge"].modulate = TouchUi.DIM_TEXT if on else Color.WHITE


func show_weapons(names: Array[String], colors: Array[Color], current: int) -> void:
	for i in _weapons.size():
		TouchUi.set_button(_weapons[i], names[i] if i < names.size() else "")
		TouchUi.highlight(_weapons[i], i == current)
		_weapons[i].modulate = colors[i] if i < colors.size() else Color.WHITE


func show_weapon(weapon: Weapon, in_hand: bool, turret_text: String, strengthen_text: String, can_strengthen: bool) -> void:
	_title.text = weapon.full_title() if weapon != null else "还没有武器"
	_title.modulate = weapon.color() if weapon != null else Color.WHITE
	_perks.text = weapon.perk_text() if weapon != null else ""
	var lines := 0 if _perks.text == "" else _perks.text.count("\n") + 1
	_summary.offset_top = 106.0 + lines * 42.0
	_summary.text = "%s。\n%s" % [weapon.info()["note"], weapon.summary()] if weapon != null else ""
	TouchUi.set_button(_buttons["equip"], "" if weapon == null else ("在手上" if in_hand else "拿在手上"))
	TouchUi.set_button(_buttons["scrap"], "" if weapon == null else "拆掉")
	TouchUi.set_button(_buttons["turret"], turret_text)
	TouchUi.set_button(_buttons["strengthen"], strengthen_text)
	_buttons["strengthen"].modulate = Color.WHITE if can_strengthen else TouchUi.DIM_TEXT


func show_crystals(hero: Hero) -> void:
	var texts: Array[String] = []
	for tier in Hero.TIERS:
		texts.append("%s %d" % [Hero.CRYSTALS[tier]["name"], hero.crystals[tier]])
	_crystals.text = "  ".join(texts)


func show_hint(text: String) -> void:
	_hint.text = text


func button(id: String) -> Label:
	return _buttons[id]


func slot_button(index: int) -> Label:
	return _slots[index]


func weapon_button(index: int) -> Label:
	return _weapons[index]


func _add(id: String, text: String, parent: Control, area: Rect2, pressed: Signal, font: int) -> void:
	_buttons[id] = _ui.add_button(parent, Control.PRESET_TOP_LEFT, area, pressed.emit, font)
	_buttons[id].text = text


func _add_center(y: float, font: int) -> Label:
	var label := TouchUi.add_text(self, Control.PRESET_TOP_WIDE, Rect2(), font)
	label.offset_left = LEFT + 20
	label.offset_right = -RIGHT - 20
	label.offset_top = y
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	TouchUi.outline(label)
	return label
