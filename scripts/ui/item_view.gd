@tool
class_name ItemView
extends UiTouchable
## 物品格子。横向一排（家具选择栏）或者竖向多列（背包），手指拖动滚动，点一下选中。
## 格子全部自己画，几十件也只算一个控件。

signal item_pressed(id: String)
## 横排时把一格往上拖出栏外（竖排是往右，要打开 drags_out），用来直接拖进车里。之后手指归 3D 那边管。
signal item_dragged_out(id: String)

## 按住一格拎着走，at 是手指的位置。见 can_lift。
signal item_carried(id: String, at: Vector2)
## 拎着的那格松手了。cancelled 是画面切走了，不算数。
signal item_dropped(id: String, at: Vector2, cancelled: bool)

const _TAP := 16.0
## 按住不动多少秒算拎起来。
const _HOLD := 0.25

@export var horizontal := true
@export var cell := Vector2(128, 132)
@export var gap := 8.0
## 格子下面写不写名字。背包里名字写在右边的说明卡上，格子只放图。
@export var titled := true

## 竖排时能不能往右拖出去，焊接界面用。
@export var drags_out := false

## 收一个编号，返回这一格能不能拎起来。不写就都不能。按住不动一会儿，或者直接往下拖出栏外，就拎起来了。
var can_lift := Callable()

var items: Array[UiItem] = []
var chosen := ""

## 品质色和选没选中 -> 底板，格子一多就省得每次重做。
static var _plates: Dictionary[String, Plate] = {}

var _scroll := 0.0
var _speed := 0.0
var _finger := -1
var _pressed_at := Vector2.ZERO
var _last := Vector2.ZERO
var _travel := 0.0
var _picked := ""
var _lifted := false
var _held := 0.0


func _init() -> void:
	super()
	clip_contents = true


func _process(delta: float) -> void:
	if _finger >= 0 and not _lifted and _travel <= _TAP:
		_held += delta
		if _held >= _HOLD:
			_lift()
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
			return get_global_transform() * _cell_rect(i).get_center()
	return Vector2.INF


func touch_began(finger: int, at: Vector2) -> void:
	if _finger >= 0:
		return
	_finger = finger
	_pressed_at = at
	_last = at
	_travel = 0.0
	_speed = 0.0
	_lifted = false
	_held = 0.0
	queue_redraw()
	_picked = _item_at(get_global_transform().affine_inverse() * at)


func touch_moved(finger: int, at: Vector2, _relative: Vector2) -> void:
	if finger != _finger:
		return
	var step := at - _last
	_last = at
	_travel = maxf(_travel, at.distance_to(_pressed_at))
	if not _lifted and at.y > get_global_rect().end.y:
		_lift()
	if _lifted:
		item_carried.emit(_picked, at)
		return
	if _picked != "" and (at.y < global_position.y - 10.0 if horizontal else drags_out and at.x > get_global_rect().end.x + 10.0):
		var id := _picked
		_picked = ""
		item_dragged_out.emit(id)
		return
	if _travel > _TAP and (not horizontal or _picked != "" or at.y >= global_position.y):
		var along := (-step.x if horizontal else -step.y) / get_global_transform().get_scale().x
		_speed = along / maxf(get_process_delta_time(), 0.001)
		_scroll_to(_scroll + along)


func touch_ended(finger: int, cancelled: bool) -> void:
	if finger != _finger:
		return
	_finger = -1
	if _lifted:
		_lifted = false
		item_dropped.emit(_picked, _last, cancelled)
	if not cancelled and _travel <= _TAP and _picked != "":
		_speed = 0.0
		item_pressed.emit(_picked)


func _lift() -> void:
	if _picked != "" and can_lift.is_valid() and can_lift.call(_picked):
		_lifted = true
		_speed = 0.0
		item_carried.emit(_picked, _last)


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
	for i in items.size():
		var area := _cell_rect(i)
		if Rect2(Vector2.ZERO, size).intersects(area) and items[i].id != chosen:
			draw_cell(self, area, items[i], false, titled)
	# 选中的外面有一圈光，最后画才不会被旁边的格子盖住。
	for i in items.size():
		if items[i].id == chosen:
			draw_cell(self, _cell_rect(i).grow(-4.0), items[i], true, titled)
	_draw_thumb()


## 右边或者下边一条细线，看得出后面还有多少。
func _draw_thumb() -> void:
	var step := (cell.x if horizontal else cell.y) + gap
	var whole := (items.size() if horizontal else ceili(items.size() / float(_columns()))) * step - gap
	var seen := size.x if horizontal else size.y
	if whole <= seen + 1.0:
		return
	var long := seen * seen / whole
	var from := _scroll / whole * seen
	draw_rect(Rect2(from, size.y - 4.0, long, 4.0) if horizontal else Rect2(size.x - 5.0, from, 5.0, long), Color(UiTheme.LINE, 0.6))


## 画一个格子。别的自绘控件也用它。
static func draw_cell(canvas: Control, area: Rect2, item: UiItem, picked: bool, with_title := true) -> void:
	var key := "%s%s%s" % [item.rarity.to_html(), picked, item.held]
	if not _plates.has(key):
		_plates[key] = UiTheme.cell(item.rarity, picked, item.held)
	canvas.draw_style_box(_plates[key], area)
	var fade := 1.0 if item.enabled else 0.45
	var side := minf(area.size.x, area.size.y - (40.0 if with_title else 6.0)) - 12.0
	var picture := Rect2(area.position + Vector2((area.size.x - side) * 0.5, 6), Vector2.ONE * side)
	if item.icon != null:
		canvas.draw_texture_rect(item.icon, picture.grow(-side * 0.02), false, Color(1, 1, 1, fade))
	else:
		UiGlyph.paint(canvas, item.glyph, picture.grow(-side * 0.12), Color(UiTheme.DIM, fade))
	if item.fill >= 0.0:
		canvas.draw_rect(Rect2(area.position.x, area.end.y - 8.0, area.size.x * clampf(item.fill, 0.0, 1.0), 8.0), Color("3fbf83"))
	if with_title:
		UiTheme.draw_text(canvas, area.position + Vector2(4, area.size.y - 14), item.title, 26, Color(item.color if not item.held else UiTheme.TEXT, maxf(fade, 0.7)), HORIZONTAL_ALIGNMENT_CENTER, area.size.x - 8, 5)
	if item.badge != "":
		UiTheme.draw_count(canvas, area.end - Vector2(4, 44 if with_title else 6), item.badge)
	if item.tag != "":
		var wide := UiTheme.text_width(canvas, item.tag, 21)
		canvas.draw_rect(Rect2(area.position + Vector2(2, 2), Vector2(wide + 14, 28)), Color(UiTheme.INK, 0.72))
		UiTheme.draw_text(canvas, area.position + Vector2(9, 23), item.tag, 21, UiTheme.ACCENT if item.hot else UiTheme.TAG, HORIZONTAL_ALIGNMENT_LEFT, -1, 0)
