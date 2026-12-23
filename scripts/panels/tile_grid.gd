class_name TileGrid
extends RefCounted
## 左侧的图标格子，改造和拼装界面共用。一页 16 格，放不下就翻页。


class Tile:
	var key := "" ## 图标编号，见 Icons
	var title := ""
	var badge := "" ## 右上角的数量或等级
	var bright := true ## 现在能不能用
	var icon := "" ## 图标和编号不一样时才写
	var color := Color.WHITE ## 名字的颜色，用来分品质
	var on_press := Callable()


const COLUMNS := 4
const PER_PAGE := 16
const WIDTH := 624.0

const _SIZE := 138.0
const _GAP := 10.0

var _boxes: Array[Dictionary] = []
var _tiles: Array[Tile] = []
var _page := 0
var _pages: Label
var _turners: Array[Label] = []
var _chosen := ""


func _init(ui: TouchUi, parent: Control, top: float) -> void:
	for i in PER_PAGE:
		var at := Vector2(20 + i % COLUMNS * (_SIZE + _GAP), top + i / COLUMNS * (_SIZE + 38))
		var label := ui.add_button(parent, Control.PRESET_TOP_LEFT, Rect2(at, Vector2(_SIZE, _SIZE + 30)), _press.bind(i), 22)
		var box: Panel = label.get_parent()
		label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		label.clip_text = true
		TouchUi.outline(label)
		var badge := TouchUi.add_text(box, Control.PRESET_TOP_LEFT, Rect2(6, 2, _SIZE - 14, 30), 24)
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		TouchUi.outline(badge)
		var icon := TouchUi.add_icon(box, Rect2(12, 12, _SIZE - 24, _SIZE - 20))
		badge.move_to_front()
		box.draw.connect(_draw_chosen.bind(box, i))
		_boxes.append({"box": box, "icon": icon, "title": label, "badge": badge})
	var bottom := top + 4 * (_SIZE + 38) + 4
	for step: int in [-1, 1]:
		var turner := ui.add_button(parent, Control.PRESET_TOP_LEFT,
			Rect2(20 if step < 0 else WIDTH - 200, bottom, 180, 74), _turn.bind(step), 30)
		turner.text = "上一页" if step < 0 else "下一页"
		_turners.append(turner)
	_pages = TouchUi.add_text(parent, Control.PRESET_TOP_LEFT, Rect2(210, bottom, WIDTH - 420, 74), 30)
	_pages.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pages.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


func show_tiles(tiles: Array[Tile], chosen: String) -> void:
	_tiles = tiles
	_chosen = chosen
	_refresh()


func first_page() -> void:
	_page = 0


func _refresh() -> void:
	var pages := maxi(1, ceili(_tiles.size() / float(PER_PAGE)))
	_page = clampi(_page, 0, pages - 1)
	_pages.text = "%d / %d" % [_page + 1, pages]
	_pages.visible = pages > 1
	for turner in _turners:
		turner.get_parent().visible = pages > 1
	for i in PER_PAGE:
		var index := _page * PER_PAGE + i
		var view := _boxes[i]
		view["box"].visible = index < _tiles.size()
		if index >= _tiles.size():
			continue
		var tile := _tiles[index]
		view["icon"].texture = Icons.icon(tile.icon if tile.icon != "" else tile.key)
		view["title"].text = tile.title
		view["title"].modulate = tile.color
		view["badge"].text = tile.badge
		view["box"].modulate = Color.WHITE if tile.bright else Color(0.62, 0.62, 0.66)
		TouchUi.highlight(view["title"], tile.key == _chosen)
		view["box"].queue_redraw()


## 选中的格子四角加直角，和底部快捷栏一样。
func _draw_chosen(box: Panel, slot: int) -> void:
	var index := _page * PER_PAGE + slot
	if index < _tiles.size() and _tiles[index].key == _chosen:
		UiTheme.draw_corners(box, Rect2(Vector2.ZERO, box.size).grow(3.0))


func _press(index: int) -> void:
	_tiles[_page * PER_PAGE + index].on_press.call()


func _turn(step: int) -> void:
	_page += step
	_refresh()


## 第几格的按钮，测试时用来模拟点击。
func button(key: String) -> Label:
	for i in _tiles.size():
		if _tiles[i].key == key:
			_page = i / PER_PAGE
			_refresh()
			return _boxes[i % PER_PAGE]["title"]
	return null
