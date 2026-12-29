class_name PageGrid
extends TileGrid
## 左右翻页的大格子，一页五列四行。每一类占整数页，几类连成一长条，翻过这类最后一页就到下一类。背包和属性页用。

## 翻了一页，kind 是现在这页的类。手指翻的、点箭头翻的、reveal 翻的都算。
signal turned(kind: String)
## 在两头还往外翻，way 是 -1 或 1。
signal overflowed(way: int)

const COLUMNS := 5
const ROWS := 4
## 两边留给箭头的宽。
const _SIDE := 58.0

## 头尾外面还有没有别的，有就照样画箭头。
var more_before := false
var more_after := false

## 每一页是哪一类。
var _pages: Array[String] = []
## 每个格子排在长条上的第几格。
var _spots: Array[int] = []
## 空着也要画出来的格子。
var _blanks: Array[int] = []
var _page := 0


func _init() -> void:
	super()
	horizontal = true
	resized.connect(func() -> void: _jump(_page))


## groups 每一项是 [类, 这一类的格子, 一共装得下几个]，最后一项是 0 就不画空格子。
func show_groups(groups: Array, chosen_key: String) -> void:
	_pages.clear()
	_spots.clear()
	_blanks.clear()
	var all: Array[Tile] = []
	for group: Array in groups:
		var first := _pages.size() * COLUMNS * ROWS
		for i in group[1].size():
			_spots.append(first + i)
			all.append(group[1][i])
		for i in range(group[1].size(), group[2]):
			_blanks.append(first + i)
		for i in maxi(1, ceili(maxi(group[1].size(), group[2]) / float(COLUMNS * ROWS))):
			_pages.append(group[0])
	_page = clampi(_page, 0, maxi(0, _pages.size() - 1))
	show_tiles(all, chosen_key)


func kind() -> String:
	return _pages[_page] if not _pages.is_empty() else ""


## 直接跳到一类的第一页，last 是最后一页。
func open_kind(wanted: String, last := false) -> void:
	var at := _pages.rfind(wanted) if last else _pages.find(wanted)
	if at >= 0:
		_jump(at)


## 这一类的第几页、一共几页，一页的不写。
func page_note() -> String:
	var whole := _pages.count(kind())
	return "" if whole < 2 else " %d/%d" % [_page - _pages.find(kind()) + 1, whole]


func reveal(id: String) -> Vector2:
	for i in items.size():
		if items[i].id == id:
			_jump(_spots[i] / (COLUMNS * ROWS))
			return get_global_transform() * _cell_rect(i).get_center()
	return Vector2.INF


func first_page() -> void:
	_jump(0)


func _stride() -> float:
	return maxf(1.0, size.x)


func _jump(page: int) -> void:
	_scroll = page * _stride()
	_turn(page)


## 记下翻到哪一页，画面由 _process 滑过去。
func _turn(page: int) -> void:
	var before := _page
	_page = clampi(page, 0, maxi(0, _pages.size() - 1))
	queue_redraw()
	if _page != before:
		turned.emit(kind())


func _flip(way: int) -> void:
	if _page + way < 0 or _page + way >= _pages.size():
		overflowed.emit(way)
		return
	Sounds.play("tap", -14.0)
	_turn(_page + way)


func _process(delta: float) -> void:
	super(delta)
	_speed = 0.0
	var target := _page * _stride()
	if _finger < 0 and not is_equal_approx(_scroll, target):
		_scroll = target if absf(target - _scroll) < 1.0 else lerpf(_scroll, target, 1.0 - exp(-16.0 * delta))
		queue_redraw()


func touch_ended(finger: int, cancelled: bool) -> void:
	var mine := finger == _finger and not _lifted and not cancelled
	var pull := _scroll - _page * _stride()
	var tapped := mine and _travel <= _TAP and _picked == ""
	super(finger, cancelled)
	if not mine:
		return
	if tapped:
		var x := (get_global_transform().affine_inverse() * _pressed_at).x
		if x < _SIDE:
			_flip(-1)
		elif x > size.x - _SIDE:
			_flip(1)
	elif absf(pull) > _stride() * 0.12:
		_flip(1 if pull > 0.0 else -1)


## 两头能拉出去一点，松手弹回来。
func _scroll_to(target: float) -> void:
	_scroll = clampf(target, -_stride() * 0.3, (_pages.size() - 0.7) * _stride())
	queue_redraw()


func _cell_rect(index: int) -> Rect2:
	return _spot_rect(_spots[index]) if index < _spots.size() else Rect2()


func _spot_rect(spot: int) -> Rect2:
	var page := spot / (COLUMNS * ROWS)
	var on := spot % (COLUMNS * ROWS)
	var step := cell + Vector2.ONE * gap
	var left := (size.x - COLUMNS * step.x + gap) * 0.5
	return Rect2(Vector2(page * _stride() - _scroll + left + on % COLUMNS * step.x, 6.0 + on / COLUMNS * step.y), cell)


func _item_at(at: Vector2) -> String:
	return super(at) if at.x > _SIDE * 0.6 and at.x < size.x - _SIDE * 0.6 else ""


func _draw() -> void:
	for spot in _blanks:
		var area := _spot_rect(spot)
		if area.intersects(Rect2(Vector2.ZERO, size)):
			draw_style_box(UiTheme.blank_cell(), area)
	super()
	var middle := 6.0 + (ROWS * (cell.y + gap) - gap) * 0.5
	if _page > 0 or more_before:
		_draw_arrow(Vector2(16, middle), 1.0)
	if _page < _pages.size() - 1 or more_after:
		_draw_arrow(Vector2(size.x - 16, middle), -1.0)


## 竖着划不滚动，也就不画滚动条。
func _draw_thumb() -> void:
	pass


## 尖头朝外的箭头，way 是从尖头往里的方向。
func _draw_arrow(tip: Vector2, way: float) -> void:
	draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(26 * way, -44), tip + Vector2(19 * way, 0), tip + Vector2(26 * way, 44)]), UiTheme.LIT)
