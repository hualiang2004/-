class_name WorkshopPanel
extends Control
## 拼装界面：左边是拆来的部件，右边是武器架，下面是数值和操作。只负责显示和转发点击。

signal closed
signal weapon_chosen(index: int)
signal new_pressed
signal equip_pressed
signal turret_pressed
signal scrap_pressed
signal spin_pressed
signal tilt_pressed
signal attach_pressed
signal detach_pressed
signal cancel_pressed
signal random_pressed
signal undo_pressed
signal gift_pressed

const LEFT := TileGrid.WIDTH
const RIGHT := 430.0

const _BACK := Color(0.06, 0.08, 0.10, 0.88)

var grid: TileGrid

var _ui := TouchUi.new()
var _blocks: Array[Panel] = []
var _done: Label
var _heading: Label
var _empty: Label
var _title: Label
var _summary: Label
var _hint: Label
var _rack := Control.new()
var _weapons: Array[Label] = []
var _car_text: Label
var _buttons: Dictionary[String, Label] = {}
var _carry: TextureRect


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	var left := TouchUi.add_panel(self, Control.PRESET_LEFT_WIDE, Rect2(0, 0, LEFT, 0), _BACK, 0)
	_heading = TouchUi.add_text(left, Control.PRESET_TOP_LEFT, Rect2(24, 14, LEFT, 70), 52)
	var note := TouchUi.add_text(left, Control.PRESET_TOP_LEFT, Rect2(26, 88, LEFT - 40, 40), 26)
	note.text = "按住一件拖到右边，松手就装好。"
	note.modulate = Color(0.75, 0.82, 0.88)
	grid = TileGrid.new(_ui, left, 140)
	_empty = TouchUi.add_text(left, Control.PRESET_TOP_LEFT, Rect2(26, 170, LEFT - 60, 200), 32)
	_empty.text = "还没有部件。\n去外面拆东西，马桶、柜子、汽车都行。"

	var right := TouchUi.add_panel(self, Control.PRESET_RIGHT_WIDE, Rect2(-RIGHT, 0, RIGHT, 0), _BACK, 0)
	_done = _ui.add_button(right, Control.PRESET_TOP_LEFT, Rect2(RIGHT - 190, 16, 170, 84), closed.emit, 38)
	_done.text = "完成"
	right.add_child(_rack)
	_rack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rack_title := TouchUi.add_text(_rack, Control.PRESET_TOP_LEFT, Rect2(24, 34, 200, 50), 36)
	rack_title.text = "武器架"
	for i in GameState.MAX_WEAPONS:
		_weapons.append(_ui.add_button(_rack, Control.PRESET_TOP_LEFT, Rect2(20, 114 + i * 74, RIGHT - 40, 66), weapon_chosen.emit.bind(i), 27))
	_add("new", "新武器", _rack, Control.PRESET_TOP_LEFT, Rect2(20, 712, 185, 76), new_pressed, 30)
	_add("scrap", "拆散", _rack, Control.PRESET_TOP_LEFT, Rect2(RIGHT - 205, 712, 185, 76), scrap_pressed, 30)
	_add("equip", "拿在手上", _rack, Control.PRESET_TOP_LEFT, Rect2(20, 800, RIGHT - 40, 86), equip_pressed, 34)
	_add("turret", "装到炮塔", _rack, Control.PRESET_TOP_LEFT, Rect2(20, 896, RIGHT - 40, 76), turret_pressed, 30)
	_car_text = TouchUi.add_text(right, Control.PRESET_TOP_LEFT, Rect2(24, 130, RIGHT - 48, 500), 30)
	_car_text.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY

	_title = _add_center(30, 50)
	_summary = _add_center(98, 27)
	_summary.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_hint = TouchUi.add_text(self, Control.PRESET_BOTTOM_WIDE, Rect2(), 30)
	_hint.offset_left = LEFT + 20
	_hint.offset_right = -RIGHT - 20
	_hint.offset_top = -240
	_hint.offset_bottom = -150
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_hint.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	TouchUi.outline(_hint)
	# 操作按钮居中排在左右两栏之间。
	var middle := Control.new()
	add_child(middle)
	TouchUi.anchor(middle, Control.PRESET_CENTER_BOTTOM, Rect2((LEFT - RIGHT) * 0.5, -140, 0, 0))
	var row: Array = [["spin", "旋转", spin_pressed], ["tilt", "换角度", tilt_pressed], ["attach", "装上", attach_pressed], ["cancel", "取消", cancel_pressed], ["undo", "撤销", undo_pressed]]
	for i in row.size():
		_add(row[i][0], row[i][1], middle, Control.PRESET_TOP_LEFT, Rect2(-428 + i * 172, 0, 166, 112), row[i][2], 36)
	_add("detach", "拆下来", middle, Control.PRESET_TOP_LEFT, Rect2(-84, 0, 166, 112), detach_pressed, 36)
	_add("random", "随便拼一件", middle, Control.PRESET_TOP_LEFT, Rect2(-150, 0, 300, 112), random_pressed, 36)
	TouchUi.tint(_buttons["attach"].get_parent(), TouchUi.GOOD_COLOR)
	TouchUi.tint(_buttons["equip"].get_parent(), TouchUi.GOOD_COLOR)
	if OS.is_debug_build():
		_add("gift", "测试加料", right, Control.PRESET_BOTTOM_LEFT, Rect2(20, -86, RIGHT - 40, 66), gift_pressed, 26)
	_blocks.assign([left, right])
	_carry = TouchUi.add_icon(self, Rect2(0, 0, 170, 170))
	_carry.visible = false


func press_at(at: Vector2) -> bool:
	if not visible:
		return false
	return _ui.press_at(at) or _blocks.any(func(block: Panel) -> bool: return block.get_global_rect().has_point(at))


## weapon_mode 为 false 时是往车上焊，不显示武器架。
func show_bag(weapon_mode: bool, tiles: Array[TileGrid.Tile], chosen: String) -> void:
	_heading.text = "自由拼装" if weapon_mode else "焊到车上"
	_rack.visible = weapon_mode
	_car_text.visible = not weapon_mode
	_empty.visible = tiles.is_empty()
	grid.show_tiles(tiles, chosen)


func show_weapons(names: Array[String], current: int, can_add: bool, equip_text: String, turret_text: String) -> void:
	for i in _weapons.size():
		TouchUi.set_button(_weapons[i], names[i] if i < names.size() else "")
		TouchUi.highlight(_weapons[i], i == current)
	_buttons["new"].modulate = Color.WHITE if can_add else TouchUi.DIM_TEXT
	TouchUi.set_button(_buttons["equip"], equip_text)
	TouchUi.set_button(_buttons["turret"], turret_text)


func show_car(text: String) -> void:
	_car_text.text = text


func show_result(title: String, summary: String, hint: String) -> void:
	_title.text = title
	_summary.text = summary
	_hint.text = hint


## 三种操作状态：拿着部件、选中了装好的一件、什么都没拿。
func show_tools(holding: bool, picked: bool, can_random: bool, can_undo: bool) -> void:
	for id: String in ["spin", "tilt"]:
		_buttons[id].get_parent().visible = holding or picked
	_buttons["attach"].get_parent().visible = holding
	_buttons["undo"].get_parent().visible = can_undo and not holding
	_buttons["cancel"].get_parent().visible = holding or picked
	_buttons["detach"].get_parent().visible = picked and not holding
	_buttons["random"].get_parent().visible = can_random and not holding and not picked


## 手指还在左栏里时，部件的图标跟着手指走。key 为空时隐藏。
func show_carry(key: String, at: Vector2) -> void:
	_carry.visible = key != ""
	if key != "":
		_carry.texture = Icons.icon(key)
		_carry.position = at - _carry.size * 0.5 + Vector2(0, -60)


func button(id: String) -> Label:
	return _buttons[id]


func _add(id: String, text: String, parent: Control, preset: Control.LayoutPreset, area: Rect2, pressed: Signal, font: int) -> void:
	_buttons[id] = _ui.add_button(parent, preset, area, pressed.emit, font)
	_buttons[id].text = text


func _add_center(y: float, font: int) -> Label:
	var label := TouchUi.add_text(self, Control.PRESET_TOP_WIDE, Rect2(), font)
	label.offset_left = LEFT + 20
	label.offset_right = -RIGHT - 20
	label.offset_top = y
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	TouchUi.outline(label)
	return label
