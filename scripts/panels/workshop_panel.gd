class_name WorkshopPanel
extends Control
## 焊接界面：左边是拆来的部件，右边是车的数值，下面是操作。只负责显示和转发点击。

signal closed
signal spin_pressed
signal tilt_pressed
signal attach_pressed
signal detach_pressed
signal cancel_pressed
signal random_pressed
signal undo_pressed
signal gift_pressed

const LEFT := 660.0
const RIGHT := 430.0

var grid := TileGrid.new(Vector2(140, 168), true)

var _done: TouchButton
var _empty: Label
var _hint := Label.new()
var _car_text: Label
var _buttons: Dictionary[String, TouchButton] = {}
var _carry := TextureRect.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	var left := _side_box(self, SIDE_LEFT, LEFT)
	Page._text(left, 50, UiTheme.TEXT, "焊到车上")
	Page._text(left, 27, UiTheme.DIM, "按住一件拖到右边，松手就装好。")
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.drags_out = true
	left.add_child(grid)
	_empty = Page._text(grid, 32, UiTheme.DIM, "还没有部件。\n去外面拆东西，马桶、柜子、汽车都行。")

	var right := _side_box(self, SIDE_RIGHT, RIGHT)
	_done = Page._button(right, "完成", Vector2(170, 84), 36)
	_done.size_flags_horizontal = Control.SIZE_SHRINK_END
	_done.pressed.connect(closed.emit)
	_car_text = Page._text(right, 31, UiTheme.TEXT)
	_car_text.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_car_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_car_text.vertical_alignment = VERTICAL_ALIGNMENT_TOP

	add_child(_hint)
	_over_view(_hint, 31, UiTheme.TEXT)
	_hint.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_hint.offset_left = LEFT + 20
	_hint.offset_right = -RIGHT - 20
	_hint.offset_top = -250
	_hint.offset_bottom = -166
	_hint.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	# 操作按钮居中排在左右两栏之间。
	var middle := HBoxContainer.new()
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	middle.add_theme_constant_override("separation", 12)
	add_child(middle)
	middle.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	middle.grow_horizontal = Control.GROW_DIRECTION_BOTH
	middle.grow_vertical = Control.GROW_DIRECTION_BEGIN
	middle.offset_left = (LEFT - RIGHT) * 0.5
	middle.offset_right = middle.offset_left
	middle.offset_bottom = -34
	for row: Array in [["spin", "旋转", spin_pressed], ["tilt", "换角度", tilt_pressed], ["detach", "拆下来", detach_pressed], ["attach", "焊上", attach_pressed],
			["random", "随便焊一件", random_pressed], ["cancel", "取消", cancel_pressed], ["undo", "撤销", undo_pressed]]:
		_add(row[0], row[1], middle, Vector2(290 if row[0] == "random" else 154, 104), row[2], 34)
	_buttons["attach"].look = TouchButton.Look.PRIMARY
	_buttons["random"].look = TouchButton.Look.PRIMARY
	_buttons["detach"].look = TouchButton.Look.DANGER
	if Playtest.is_on():
		_add("gift", "测试加料", right, Vector2(0, 66), gift_pressed, 26)
	_carry.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_carry.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_carry.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_carry.size = Vector2(170, 170)
	_carry.visible = false
	add_child(_carry)


## 3D 画面两边的整条侧栏，返回往里放东西的那一列。
static func _side_box(page: Control, side: Side, wide: float) -> VBoxContainer:
	var box := UiTouchable.new()
	page.add_child(box)
	box.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE if side == SIDE_LEFT else Control.PRESET_RIGHT_WIDE)
	box.offset_left = 0.0 if side == SIDE_LEFT else -wide
	box.offset_right = wide if side == SIDE_LEFT else 0.0
	var plate := Plate.make(Color(UiTheme.INK, 0.72), Color(UiTheme.INK, 0.72)).with_edge(UiTheme.BORDER, SIDE_RIGHT if side == SIDE_LEFT else SIDE_LEFT, 2.0).pad(26, 20)
	box.add_theme_stylebox_override("panel", plate)
	return Page._column(box, 0, 10)


## 直接压在 3D 画面上的一行字。
static func _over_view(label: Label, font_size: int, ink: Color) -> void:
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", ink)
	UiTheme.halo(label)


func show_bag(tiles: Array[TileGrid.Tile], chosen: String) -> void:
	_empty.visible = tiles.is_empty()
	grid.show_tiles(tiles, chosen)


func show_car(text: String) -> void:
	_car_text.text = text


func show_hint(text: String) -> void:
	_hint.text = text


## 三种操作状态：拿着部件、选中了装好的一件、什么都没拿。
func show_tools(holding: bool, picked: bool, can_random: bool, can_undo: bool) -> void:
	for id: String in ["spin", "tilt"]:
		_buttons[id].visible = holding or picked
	_buttons["attach"].visible = holding
	_buttons["undo"].visible = can_undo and not holding
	_buttons["cancel"].visible = holding or picked
	_buttons["detach"].visible = picked and not holding
	_buttons["random"].visible = can_random and not holding and not picked


## 手指还在左栏里时，部件的图标跟着手指走。key 为空时隐藏。
func show_carry(key: String, at: Vector2) -> void:
	_carry.visible = key != ""
	if key != "":
		_carry.texture = Icons.icon(key)
		_carry.global_position = at - _carry.size * 0.5 + Vector2(0, -60)


func button(id: String) -> TouchButton:
	return _buttons[id]


func _add(id: String, text: String, parent: Control, space: Vector2, pressed: Signal, font: int) -> void:
	_buttons[id] = Page._button(parent, text, space, font)
	_buttons[id].pressed.connect(pressed.emit)
