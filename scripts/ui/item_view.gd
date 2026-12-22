@tool
class_name ItemView
extends UiTouchable
## 物品格子。横向一排（家具选择栏）或者竖向多列（背包），手指拖动滚动，点一下选中。
## 格子全部自己画，几十件也只算一个控件。

signal item_pressed(id: String)
## 横排时把一格往上拖出栏外，用来直接拖进车里。之后手指归 3D 那边管。
signal item_dragged_out(id: String)

const _TAP := 16.0

@export var horizontal := true
@export var cell := Vector2(128, 132)
@export var gap := 8.0

var items: Array[UiItem] = []
var chosen := ""

var _scroll := 0.0
var _speed := 0.0
var _finger := -1
var _pressed_at := Vector2.ZERO
var _last := Vector2.ZERO
var _travel := 0.0
var _picked := ""


func _init() -> void:
	super()
	clip_contents = true


func _process(delta: float) -> void:
	if _finger >= 0 or absf(_speed) < 5.0:
		return
	_speed *= exp(-5.0 * delta)
	_scroll_to(_scroll + _speed * delta)


## 换一批格子。滚动位置保留，换分类时另外调 scroll_home。
func show_items(new_items: Array[UiItem], chosen_id := "") -> void:
	items = new_items
	chosen = chosen_id
	_scroll_to(_scroll)


func scroll_home() -> void:
	_speed = 0.0
	_scroll_to(0.0)


## 滚到看得见这一格，返回它在屏幕上的中心；没有这一格返回 Vector2.INF。
func reveal(id: String) -> Vector2:
	for i in items.size():
		if items[i].id == id:
			var area := _cell_rect(i)
			var low := area.position.x if horizontal else area.position.y
			var high := area.end.x - size.x if horizontal else area.end.y - size.y
			if low < 0.0:
				_scroll_to(_scroll + low)
			elif high > 0.0:
				_scroll_to(_scroll + high)
			return global_position + _cell_rect(i).get_center()
	return Vector2.INF


func touch_began(finger: int, at: Vector2) -> void:
	if _finger >= 0:
		return
	_finger = finger
	_pressed_at = at
	_last = at
	_travel = 0.0
	_speed = 0.0
	_picked = _item_at(at - global_position)


func touch_moved(finger: int, at: Vector2, _relative: Vector2) -> void:
	if finger != _finger:
		return
	var step := at - _last
	_last = at
	_travel = maxf(_travel, at.distance_to(_pressed_at))
	if horizontal and _picked != "" and at.y < global_position.y - 10.0:
		var id := _picked
		_picked = ""
		item_dragged_out.emit(id)
		return
	if _travel > _TAP and (not horizontal or _picked != "" or at.y >= global_position.y):
		var along := -step.x if horizontal else -step.y
		_speed = along / maxf(get_process_delta_time(), 0.001)
		_scroll_to(_scroll + along)


func touch_ended(finger: int, cancelled: bool) -> void:
	if finger != _finger:
		return
	_finger = -1
	if not cancelled and _travel <= _TAP and _picked != "":
		_speed = 0.0
		item_pressed.emit(_picked)


func _columns() -> int:
	return maxi(1, items.size()) if horizontal else maxi(1, floori((size.x + gap) / (cell.x + gap)))


func _cell_rect(index: int) -> Rect2:
	var place := Vector2(index % _columns(), index / _columns()) * (cell + Vector2.ONE * gap)
	return Rect2(place - (Vector2(_scroll, 0) if horizontal else Vector2(0, _scroll)), cell)


func _item_at(at: Vector2) -> String:
	for i in items.size():
		if _cell_rect(i).has_point(at):
			return items[i].id
	return ""


func _scroll_to(target: float) -> void:
	var step := (cell.x if horizontal else cell.y) + gap
	var lines := items.size() if horizontal else ceili(items.size() / float(_columns()))
	_scroll = clampf(target, 0.0, maxf(0.0, lines * step - gap - (size.x if horizontal else size.y)))
	queue_redraw()


func _draw() -> void:
	var font := get_theme_default_font()
	var normal := UiTheme.edge_box(Color(UiTheme.GLASS, 0.5), UiTheme.LINE, SIDE_BOTTOM, 2)
	var picked := UiTheme.edge_box(Color(1, 1, 1, 0.20), Color.WHITE, SIDE_BOTTOM, 2)
	for i in items.size():
		var area := _cell_rect(i)
		if not Rect2(Vector2.ZERO, size).intersects(area):
			continue
		var item := items[i]
		var fade := 1.0 if item.enabled else 0.45
		draw_style_box(picked if item.id == chosen else normal, area)
		if item.id == chosen:
			UiTheme.draw_corners(self, area.grow(-2.0))
		var side := area.size.y - 42.0
		var picture := Rect2(area.position + Vector2((area.size.x - side) * 0.5, 6), Vector2.ONE * side)
		if item.icon != null:
			draw_texture_rect(item.icon, picture, false, Color(1, 1, 1, fade))
		else:
			UiGlyph.paint(self, item.glyph, picture.grow(-side * 0.18), Color(UiTheme.DIM, fade))
		draw_string(font, area.position + Vector2(4, area.size.y - 10), item.title, HORIZONTAL_ALIGNMENT_CENTER, area.size.x - 8, 21, Color(item.color, maxf(fade, 0.65)))
		if item.badge != "":
			var at := area.position + Vector2(4, 24)
			draw_string_outline(font, at, item.badge, HORIZONTAL_ALIGNMENT_RIGHT, area.size.x - 12, 21, 8, Color(0, 0, 0, 0.7))
			draw_string(font, at, item.badge, HORIZONTAL_ALIGNMENT_RIGHT, area.size.x - 12, 21, UiTheme.TEXT)
