class_name BuildPanel
extends Control
## 改造界面：左边图标格，右边选车身和看状态，下面是选中那一项的说明。
## 只负责显示和转发点击，不懂任何改造规则。

signal tab_chosen(index: int)
signal body_chosen(id: String)
signal weld_pressed
signal gift_pressed
signal closed
signal rotate_pressed(degrees: float)
signal view_pressed
signal storey_pressed
signal confirm_pressed
signal remove_pressed
signal cancel_pressed


## 选中的一项。
class Offer:
	var title := ""
	var note := ""
	## 造价，或者现在不能造的原因。
	var detail := ""
	var action := "" ## 按钮文字，空表示没有按钮
	var can_act := false
	var progress := -1.0 ## 大工程投了几成，负数表示不是大工程
	var on_action := Callable()
	var undo := "" ## 第二个按钮，用来拆下
	var can_undo := false
	var on_undo := Callable()


const TABS: Array[String] = ["车体", "炮台", "营地", "车外", "墙地", "家具", "装饰", "机器", "补给"]
## 左右两栏占屏幕多宽，镜头要把车让到中间。
const LEFT := TileGrid.WIDTH
const RIGHT := 430.0
const BOTTOM := 262.0

const _BACK := Color(0.06, 0.08, 0.10, 0.88)
const _WARNING := Color(1.0, 0.62, 0.30)
const _COST := Color(0.80, 0.90, 0.80)

var grid: TileGrid

var _ui := TouchUi.new()
var _browsing := Control.new()
var _placing := Control.new()
var _blocks: Array[Panel] = []
var _done: Label
var _weld: Label
var _tabs: Array[Label] = []
var _cards: Dictionary[String, Label] = {}
var _status: Label
var _offer: Offer
var _detail_box: Panel
var _detail: Dictionary[String, Label] = {}
var _place_text: Label
var _hint: Label
var _view: Label
var _storey: Label
var _progress: Panel
var _progress_fill: Panel
var _place_buttons: Dictionary[String, Label] = {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	add_child(_browsing)
	_browsing.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_left()
	_build_right()
	_build_detail()
	_build_placing()
	_view = _ui.add_button(self, Control.PRESET_CENTER_TOP, Rect2(-10, 20, 250, 84), view_pressed.emit, 34)
	TouchUi.tint(_view.get_parent(), Color(0.12, 0.38, 0.56, 0.92))
	_storey = _ui.add_button(self, Control.PRESET_CENTER_TOP, Rect2(-220, 20, 200, 84), storey_pressed.emit, 34)
	TouchUi.tint(_storey.get_parent(), Color(0.25, 0.20, 0.48, 0.94))


func press_at(at: Vector2) -> bool:
	if not visible:
		return false
	if _ui.press_at(at):
		return true
	# 面板的空白处也算按到，免得手指误转了镜头。
	return _blocks.any(func(block: Panel) -> bool:
		return block.is_visible_in_tree() and block.get_global_rect().has_point(at))


func show_items(tab: int, tiles: Array[TileGrid.Tile], chosen: String, status: String) -> void:
	_browsing.visible = true
	_placing.visible = false
	_status.text = status
	for i in _tabs.size():
		TouchUi.highlight(_tabs[i], i == tab)
	grid.show_tiles(tiles, chosen)


func show_bodies(current: String, chosen: String, notes: Dictionary) -> void:
	for id in _cards:
		_cards[id].text = "%s\n%s" % [Catalog.BODIES[id]["name"], notes[id]]
		TouchUi.tint(_cards[id].get_parent(), TouchUi.GOOD_COLOR if id == current \
			else (Color(0.16, 0.50, 0.76, 0.95) if id == chosen else TouchUi.BUTTON_COLOR))


## 空的 offer 表示没有选中东西。
func show_offer(offer: Offer) -> void:
	_offer = offer
	_detail_box.visible = offer != null
	if offer == null:
		return
	_detail["title"].text = offer.title
	_detail["note"].text = offer.note
	_detail["detail"].text = offer.detail
	_detail["detail"].modulate = _COST if offer.can_act else _WARNING
	_progress.visible = offer.progress >= 0.0
	_progress_fill.size.x = maxf(4.0, (_progress.size.x - 6.0) * clampf(offer.progress, 0.0, 1.0))
	_show_button(_detail["action"], offer.action, offer.can_act)
	_show_button(_detail["undo"], offer.undo, offer.can_undo)


## 车的上方一行小字，教怎么操作，或者说为什么放不下。
func show_hint(text: String) -> void:
	_hint.text = text


## 换视角的按钮，空文字表示看的是车外，不需要。
## storey 是换楼层的按钮，只有一层时是空的。
func show_view(text: String, storey := "") -> void:
	TouchUi.set_button(_view, text)
	TouchUi.set_button(_storey, storey)


## 摆放时的界面。
func show_placing(text: String, can_confirm: bool, can_remove: bool, can_turn: bool) -> void:
	_browsing.visible = false
	_placing.visible = true
	_place_text.text = text
	_show_button(_place_buttons["confirm"], "放下", can_confirm)
	_show_button(_place_buttons["remove"], "收起" if can_remove else "", true)
	_show_button(_place_buttons["rotate"], "转 90°" if can_turn else "", true)
	_show_button(_place_buttons["tilt"], "转 15°" if can_turn else "", true)


func button(id: String) -> Label:
	if id == "view":
		return _view
	if id == "storey":
		return _storey
	return _detail[id] if _detail.has(id) else _place_buttons[id]


func tab_button(index: int) -> Label:
	return _tabs[index]


static func _show_button(label: Label, text: String, enabled: bool) -> void:
	TouchUi.set_button(label, text)
	label.modulate = Color.WHITE if enabled else TouchUi.DIM_TEXT


func _build_left() -> void:
	var left := TouchUi.add_panel(_browsing, Control.PRESET_LEFT_WIDE, Rect2(0, 0, LEFT, 0), _BACK, 0)
	_blocks.append(left)
	var title := TouchUi.add_text(left, Control.PRESET_TOP_LEFT, Rect2(24, 14, LEFT, 70), 52)
	title.text = "改造你的家"
	# 分两排，手指才按得准。
	const TAB := Vector2(110, 66)
	const TABS_PER_ROW := 5
	for i in TABS.size():
		var tab := _ui.add_button(left, Control.PRESET_TOP_LEFT,
			Rect2(Vector2(20 + i % TABS_PER_ROW * (TAB.x + 8.5), 84 + i / TABS_PER_ROW * (TAB.y + 8)), TAB), tab_chosen.emit.bind(i), 30)
		tab.text = TABS[i]
		_tabs.append(tab)
	grid = TileGrid.new(_ui, left, 240)


func _build_right() -> void:
	var right := TouchUi.add_panel(_browsing, Control.PRESET_RIGHT_WIDE, Rect2(-RIGHT, 0, RIGHT, 0), _BACK, 0)
	_blocks.append(right)
	_done = _ui.add_button(right, Control.PRESET_TOP_LEFT, Rect2(RIGHT - 190, 16, 170, 84), closed.emit, 38)
	_done.text = "完成"
	var title := TouchUi.add_text(right, Control.PRESET_TOP_LEFT, Rect2(24, 34, 220, 50), 36)
	title.text = "选择车身"
	var y := 116.0
	for id in Catalog.BODIES:
		var card := _ui.add_button(right, Control.PRESET_TOP_LEFT, Rect2(20, y, RIGHT - 40, 134), body_chosen.emit.bind(id), 27)
		card.offset_left = 150.0
		card.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
		TouchUi.add_icon(card.get_parent(), Rect2(10, 2, 140, 130)).texture = Icons.icon("body:" + id)
		_cards[id] = card
		y += 144.0
	_status = TouchUi.add_text(right, Control.PRESET_TOP_LEFT, Rect2(24, y + 4, RIGHT - 40, 300), 25)
	_weld = _ui.add_button(right, Control.PRESET_BOTTOM_LEFT, Rect2(20, -124, RIGHT - 40, 104), weld_pressed.emit, 38)
	_weld.text = "焊接部件"
	TouchUi.highlight(_weld, true)
	# 只有测试包里有，正式发布的包不会出现。
	if OS.is_debug_build():
		var gift := _ui.add_button(right, Control.PRESET_BOTTOM_LEFT, Rect2(20, -204, RIGHT - 40, 70), gift_pressed.emit, 28)
		gift.text = "测试加料"


func _build_detail() -> void:
	_hint = TouchUi.add_text(_browsing, Control.PRESET_TOP_WIDE, Rect2(LEFT, 112, -RIGHT, 44), 28)
	_hint.offset_right = -RIGHT
	_hint.offset_bottom = 156.0
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	TouchUi.outline(_hint)
	_detail_box = TouchUi.add_panel(_browsing, Control.PRESET_BOTTOM_WIDE, Rect2(), _BACK, 18)
	_detail_box.offset_left = LEFT + 20
	_detail_box.offset_right = -RIGHT - 20
	_detail_box.offset_top = -BOTTOM
	_detail_box.offset_bottom = -20
	_blocks.append(_detail_box)
	var top := Control.PRESET_TOP_WIDE
	_detail["title"] = TouchUi.add_text(_detail_box, top, Rect2(24, 10, -250, 50), 38)
	_detail["note"] = TouchUi.add_text(_detail_box, top, Rect2(24, 62, -250, 70), 26)
	_detail["detail"] = TouchUi.add_text(_detail_box, top, Rect2(24, 134, -250, 76), 26)
	for id: String in ["note", "detail"]:
		_detail[id].autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_progress = TouchUi.add_panel(_detail_box, top, Rect2(24, 214, -250, 14), Color(0, 0, 0, 0.5), 6)
	_progress.offset_bottom = 228.0
	_progress_fill = TouchUi.add_panel(_progress, Control.PRESET_TOP_LEFT, Rect2(3, 2, 10, 10), Color(0.95, 0.72, 0.25), 5)
	var corner := Control.PRESET_TOP_RIGHT
	_detail["action"] = _ui.add_button(_detail_box, corner, Rect2(-210, 120, 190, 92), _press_offer.bind(false), 36)
	_detail["undo"] = _ui.add_button(_detail_box, corner, Rect2(-210, 18, 190, 84), _press_offer.bind(true), 32)
	TouchUi.tint(_detail["action"].get_parent(), TouchUi.GOOD_COLOR)


func _build_placing() -> void:
	add_child(_placing)
	_placing.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_placing.visible = false
	_place_text = TouchUi.add_text(_placing, Control.PRESET_CENTER_TOP, Rect2(-700, 112, 1400, 110), 38)
	_place_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	TouchUi.outline(_place_text)
	var actions: Dictionary[String, Callable] = {
		"rotate": rotate_pressed.emit.bind(90.0), "tilt": rotate_pressed.emit.bind(15.0), "confirm": confirm_pressed.emit,
		"remove": remove_pressed.emit, "cancel": cancel_pressed.emit,
	}
	var x := -640.0
	for key in actions:
		_place_buttons[key] = _ui.add_button(_placing, Control.PRESET_CENTER_BOTTOM,
			Rect2(x, -160, 240, 120), actions[key])
		x += 260.0
	_place_buttons["cancel"].text = "取消"


func _press_offer(undo: bool) -> void:
	if undo:
		if _offer.can_undo:
			_offer.on_undo.call()
	elif _offer.can_act:
		_offer.on_action.call()
