class_name BuildPanel
extends Control
## 改造界面。只负责显示和转发点击，不懂任何改造规则。
## 两种样子：右侧的清单，或者摆放家具时底部的一排按钮。

signal tab_chosen(index: int)
signal page_turned(step: int)
signal arrange_pressed
signal gift_pressed
signal closed
signal rotate_pressed
signal confirm_pressed
signal remove_pressed
signal cancel_pressed


## 清单里的一行。
class Row:
	var title := ""
	var note := ""
	## 造价，或者现在不能造的原因。
	var detail := ""
	var action := "" ## 右侧按钮文字，空表示没有按钮
	var can_act := false
	var on_action := Callable()
	var undo := "" ## 第二个按钮，用来拆下
	var can_undo := false
	var on_undo := Callable()


const TABS: Array[String] = ["车体", "车外", "车内", "装饰"]
const ROWS_PER_PAGE := 5
## 清单占屏幕右边多宽，镜头要按这个宽度把车让到左边。
const LIST_WIDTH := 1080.0

const _MARGIN := 24.0
const _INNER := LIST_WIDTH - 110.0
const _ROW_HEIGHT := 136.0
const _ROWS_TOP := 252.0
const _WARNING := Color(1.0, 0.62, 0.30)
const _COST := Color(0.80, 0.78, 0.72)

var _ui := TouchUi.new()
var _list: Panel
var _placing := Control.new()
var _tabs: Array[Label] = []
var _header: Label
var _rows: Array[Dictionary] = []
var _shown: Array[Row] = []
var _page: Label
var _arrange: Label
var _place_text: Label
var _place_buttons: Dictionary[String, Label] = {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	_build_list()
	_build_placing()


func press_at(at: Vector2) -> bool:
	if not visible:
		return false
	# 清单的空白处也算按到，免得手指误转了镜头。
	return _ui.press_at(at) or _list.is_visible_in_tree() and _list.get_global_rect().has_point(at)


func show_list(tab: int, header: String, rows: Array[Row], page: int, can_arrange: bool) -> void:
	_list.visible = true
	_placing.visible = false
	_header.text = header
	for i in _tabs.size():
		TouchUi.highlight(_tabs[i], i == tab)
	var pages := page_count(rows.size())
	_page.text = "%d / %d" % [page + 1, pages]
	TouchUi.set_button(_arrange, "调整摆放" if can_arrange else "")
	_shown = rows.slice(page * ROWS_PER_PAGE, (page + 1) * ROWS_PER_PAGE)
	for i in ROWS_PER_PAGE:
		var labels := _rows[i]
		labels["box"].visible = i < _shown.size()
		if i >= _shown.size():
			continue
		var row := _shown[i]
		labels["title"].text = row.title
		labels["note"].text = row.note
		labels["detail"].text = row.detail
		labels["detail"].modulate = _COST if row.can_act else _WARNING
		_show_button(labels["action"], row.action, row.can_act)
		_show_button(labels["undo"], row.undo, row.can_undo)


## 摆放时的界面。confirm 为空表示手上没有拿东西。
func show_placing(text: String, holding: bool, can_confirm: bool, can_remove: bool) -> void:
	_list.visible = false
	_placing.visible = true
	_place_text.text = text
	_show_button(_place_buttons["rotate"], "旋转" if holding else "", true)
	_show_button(_place_buttons["confirm"], "放下" if holding else "", can_confirm)
	_show_button(_place_buttons["remove"], "拆除" if can_remove else "", true)
	_show_button(_place_buttons["cancel"], "取消" if holding else "返回清单", true)


static func page_count(rows: int) -> int:
	return maxi(1, ceili(rows / float(ROWS_PER_PAGE)))


static func _show_button(label: Label, text: String, enabled: bool) -> void:
	TouchUi.set_button(label, text)
	label.modulate = Color.WHITE if enabled else TouchUi.DIM_TEXT


func _build_list() -> void:
	_list = TouchUi.add_panel(self, Control.PRESET_RIGHT_WIDE,
		Rect2(-LIST_WIDTH, 0, LIST_WIDTH, 0), Color(0.07, 0.07, 0.065, 0.92), 0)

	const TAB := Vector2(188, 90)
	for i in TABS.size():
		var tab := _ui.add_button(_list, Control.PRESET_TOP_LEFT,
			Rect2(Vector2(_MARGIN + i * (TAB.x + 8), 20), TAB), tab_chosen.emit.bind(i), 38)
		tab.text = TABS[i]
		_tabs.append(tab)
	var done := _ui.add_button(_list, Control.PRESET_TOP_LEFT,
		Rect2(Vector2(_MARGIN + _INNER - 170, 20), Vector2(170, 90)), closed.emit, 38)
	done.text = "完成"

	_header = TouchUi.add_text(_list, Control.PRESET_TOP_LEFT, Rect2(_MARGIN, 120, _INNER, 124), 28)

	for i in ROWS_PER_PAGE:
		var box := TouchUi.add_panel(_list, Control.PRESET_TOP_LEFT,
			Rect2(_MARGIN, _ROWS_TOP + i * _ROW_HEIGHT, _INNER, _ROW_HEIGHT - 8), Color(1, 1, 1, 0.06), 12)
		var top := Control.PRESET_TOP_LEFT
		_rows.append({
			"box": box,
			"title": TouchUi.add_text(box, top, Rect2(18, 4, 560, 46), 34),
			"note": TouchUi.add_text(box, top, Rect2(18, 48, 560, 36), 26),
			"detail": TouchUi.add_text(box, top, Rect2(18, 85, 560, 36), 26),
			"undo": _ui.add_button(box, top, Rect2(_INNER - 346, 16, 160, 96), _press_row.bind(i, true), 36),
			"action": _ui.add_button(box, top, Rect2(_INNER - 176, 16, 160, 96), _press_row.bind(i, false), 36),
		})

	var bottom := _ROWS_TOP + ROWS_PER_PAGE * _ROW_HEIGHT + 8
	var previous := _ui.add_button(_list, Control.PRESET_TOP_LEFT,
		Rect2(_MARGIN, bottom, 170, 96), page_turned.emit.bind(-1), 36)
	previous.text = "上一页"
	_page = TouchUi.add_text(_list, Control.PRESET_TOP_LEFT, Rect2(_MARGIN + 178, bottom, 110, 96), 34)
	_page.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_page.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var next := _ui.add_button(_list, Control.PRESET_TOP_LEFT,
		Rect2(_MARGIN + 296, bottom, 170, 96), page_turned.emit.bind(1), 36)
	next.text = "下一页"
	_arrange = _ui.add_button(_list, Control.PRESET_TOP_LEFT,
		Rect2(_MARGIN + 490, bottom, 220, 96), arrange_pressed.emit, 36)
	# 只有测试包里有，正式发布的包不会出现。
	if OS.is_debug_build():
		var gift := _ui.add_button(_list, Control.PRESET_TOP_LEFT,
			Rect2(_MARGIN + _INNER - 220, bottom, 220, 96), gift_pressed.emit, 36)
		gift.text = "测试加料"


func _build_placing() -> void:
	add_child(_placing)
	_placing.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_placing.visible = false
	_place_text = TouchUi.add_text(_placing, Control.PRESET_CENTER_TOP, Rect2(-700, 36, 1400, 110), 42)
	_place_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	TouchUi.outline(_place_text)
	var actions: Dictionary[String, Callable] = {
		"rotate": rotate_pressed.emit, "confirm": confirm_pressed.emit,
		"remove": remove_pressed.emit, "cancel": cancel_pressed.emit,
	}
	var x := -610.0
	for key in actions:
		_place_buttons[key] = _ui.add_button(_placing, Control.PRESET_CENTER_BOTTOM,
			Rect2(x, -160, 290, 120), actions[key])
		x += 310.0


func _press_row(index: int, undo: bool) -> void:
	var row := _shown[index]
	if undo and row.can_undo:
		row.on_undo.call()
	elif not undo and row.can_act:
		row.on_action.call()
