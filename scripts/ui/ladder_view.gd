@tool
class_name LadderView
extends UiTouchable
## 成长页中间的阶梯：左边一根轴，每一级一个六角螺母，右边是这一级的卡片。手指上下拖动滚动，点一下选中。
## 全部自己画，几十张卡也只算一个控件。

signal card_pressed(id: String)

## 卡片下面那条写什么、什么颜色：还没到、能做了、已经有了、材料投了一部分。
enum Mark { LOCKED, OPEN, READY, DONE }


class Card:
	var id := ""
	var kind := "" ## 名字上面的小字，例如“武器”
	var title := ""
	var icon: Texture2D
	var glyph := "" ## 没有图片时画哪个图标
	var shaded := false ## 只画剪影
	var foot := ""
	var mark := Mark.OPEN
	var progress := 0.0 ## 材料投了几成


class Rung:
	var label := "" ## 螺母里的数字
	var note := "" ## 螺母右边的字
	var lit := true
	var now := false
	var cards: Array[Card] = []


const CARD := Vector2(352, 184)
const GAP := 16.0
const _AXIS := 46.0
const _LEFT := 226.0
const _TAP := 16.0

var rungs: Array[Rung] = []
var chosen := ""

var _scroll := 0.0
var _speed := 0.0
var _finger := -1
var _pressed_at := Vector2.ZERO
var _last := Vector2.ZERO
var _travel := 0.0
## 页面刚打开还没排好版时要滚到哪张卡，排好再滚。
var _wanted := ""

static var _boxes: Dictionary[String, Plate] = {}


func _init() -> void:
	super()
	clip_contents = true
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	resized.connect(func() -> void:
		if _wanted != "" and size.y > CARD.y:
			reveal(_wanted))


func _process(delta: float) -> void:
	if _finger >= 0 or absf(_speed) < 5.0:
		return
	_speed *= exp(-5.0 * delta)
	_scroll_to(_scroll + _speed * delta)


func show_rungs(new_rungs: Array[Rung], chosen_id: String) -> void:
	rungs = new_rungs
	chosen = chosen_id
	_scroll_to(_scroll)


func scroll_home() -> void:
	_speed = 0.0
	_scroll_to(0.0)


## 滚到看得见这张卡，返回它在屏幕上的中心；没有返回 Vector2.INF。
func reveal(id: String) -> Vector2:
	_wanted = id if size.y <= CARD.y else ""
	for pair in _layout():
		if pair[0].id == id:
			var area: Rect2 = pair[1]
			_speed = 0.0
			if area.position.y < GAP:
				_scroll_to(_scroll + area.position.y - GAP)
			elif area.end.y > size.y - GAP:
				_scroll_to(_scroll + area.end.y - size.y + GAP)
			for again in _layout():
				if again[0].id == id:
					return get_global_transform() * (again[1] as Rect2).get_center()
	return Vector2.INF


func touch_began(finger: int, at: Vector2) -> void:
	if _finger >= 0:
		return
	_finger = finger
	_pressed_at = at
	_last = at
	_travel = 0.0
	_speed = 0.0


func touch_moved(finger: int, at: Vector2, _relative: Vector2) -> void:
	if finger != _finger:
		return
	var step := (_last.y - at.y) / get_global_transform().get_scale().y
	_last = at
	_travel = maxf(_travel, at.distance_to(_pressed_at))
	if _travel > _TAP:
		_scroll_to(_scroll + step)
		_speed = step / maxf(get_process_delta_time(), 0.001)


func touch_ended(finger: int, cancelled: bool) -> void:
	if finger != _finger:
		return
	_finger = -1
	if cancelled or _travel > _TAP:
		return
	var spot := get_global_transform().affine_inverse() * _pressed_at
	for pair in _layout():
		if (pair[1] as Rect2).has_point(spot):
			card_pressed.emit(pair[0].id)
			return


func _columns() -> int:
	return maxi(1, floori((size.x - _LEFT + GAP) / (CARD.x + GAP)))


func _lines(rung: Rung) -> int:
	return maxi(1, ceili(rung.cards.size() / float(_columns())))


func _rung_height(rung: Rung) -> float:
	return _lines(rung) * (CARD.y + GAP) + 12.0


## 每张卡现在在哪里：[Card, Rect2]。
func _layout() -> Array[Array]:
	var result: Array[Array] = []
	var y := GAP - _scroll
	for rung in rungs:
		for i in rung.cards.size():
			result.append([rung.cards[i], Rect2(Vector2(_LEFT + i % _columns() * (CARD.x + GAP), y + i / _columns() * (CARD.y + GAP)), CARD)])
		y += _rung_height(rung)
	return result


func _scroll_to(value: float) -> void:
	var tall := GAP
	for rung in rungs:
		tall += _rung_height(rung)
	_scroll = clampf(value, 0.0, maxf(0.0, tall - size.y))
	queue_redraw()


func _draw() -> void:
	var y := GAP - _scroll
	for i in rungs.size():
		var rung := rungs[i]
		var tall := _rung_height(rung)
		var middle := y + CARD.y * 0.5
		if not rung.lit:
			draw_rect(Rect2(118, y - 8, size.x - 118, tall - 4), Color(UiTheme.INK, 0.36))
		# 轴的上半段看这一级到没到，下半段看下一级。
		var ink := UiTheme.ACCENT if rung.lit else Color(UiTheme.LINE, 0.5)
		draw_line(Vector2(_AXIS, y - GAP if i > 0 else y - GAP * 2.0), Vector2(_AXIS, middle), ink, 9.0)
		if i + 1 < rungs.size():
			draw_line(Vector2(_AXIS, middle), Vector2(_AXIS, y + tall), UiTheme.ACCENT if rungs[i + 1].lit else Color(UiTheme.LINE, 0.5), 9.0)
		if middle > -60.0 and middle < size.y + 60.0:
			UiTheme.draw_nut(self, Vector2(_AXIS, middle), 45.0, rung.label, rung.lit, rung.now)
			var note_ink := UiTheme.ACCENT if rung.now else (UiTheme.TEXT if rung.lit else UiTheme.DIM)
			var lines := rung.note.split("\n")
			for n in lines.size():
				UiTheme.draw_text(self, Vector2(112, middle + 9 + (n - (lines.size() - 1) * 0.5) * 32), lines[n], 27, note_ink)
		y += tall
	for pair in _layout():
		var area: Rect2 = pair[1]
		if area.end.y > -20.0 and area.position.y < size.y + 20.0 and pair[0].id != chosen:
			_draw_card(pair[0], area, false)
	for pair in _layout():
		if pair[0].id == chosen:
			_draw_card(pair[0], pair[1], true)


func _draw_card(card: Card, area: Rect2, picked: bool) -> void:
	var locked := card.mark == Mark.LOCKED
	var key := "%s%s" % [locked, picked]
	if not _boxes.has(key):
		var made := Plate.make(Color(UiTheme.INK, 0.4 if locked else 0.6), Color(UiTheme.INK if locked else UiTheme.CELL_LIT, 0.4 if locked else 0.6)).with_line(Color(UiTheme.LINE, 0.1 if locked else 0.24), 2.0)
		made.selected = picked
		_boxes[key] = made
	draw_style_box(_boxes[key], area)
	var fade := 0.55 if locked else 1.0
	var picture := Rect2(area.position + Vector2(CARD.x - 176, 6), Vector2(166, 132))
	if card.icon != null:
		var shape := card.icon.get_size()
		var fit := shape * minf(picture.size.x / shape.x, picture.size.y / shape.y)
		draw_texture_rect(card.icon, Rect2(picture.get_center() - fit * 0.5, fit), false, UiTheme.SHADE if card.shaded else (Color(0.66, 0.68, 0.7, 0.75) if locked else Color.WHITE))
	elif card.glyph != "":
		UiGlyph.paint(self, card.glyph, picture.grow(-16), Color(UiTheme.DIM, fade))
	UiTheme.draw_text(self, area.position + Vector2(18, 34), card.kind, 24, Color(UiTheme.TAG, fade), HORIZONTAL_ALIGNMENT_LEFT, -1, 0)
	# 名字长就折成两行。
	var title := card.title
	if title.length() > 6:
		var cut := 5 if title.length() > 9 else ceili(title.length() * 0.5)
		UiTheme.draw_text(self, area.position + Vector2(18, 72), title.left(cut), 32, Color(UiTheme.TEXT, fade), HORIZONTAL_ALIGNMENT_LEFT, -1, 6)
		UiTheme.draw_text(self, area.position + Vector2(18, 110), title.substr(cut), 32, Color(UiTheme.TEXT, fade), HORIZONTAL_ALIGNMENT_LEFT, -1, 6)
	else:
		UiTheme.draw_text(self, area.position + Vector2(18, 76), title, 36, Color(UiTheme.TEXT, fade), HORIZONTAL_ALIGNMENT_LEFT, -1, 6)
	var foot := Rect2(area.position.x, area.end.y - 44, area.size.x, 44)
	var ink := UiTheme.TEXT
	match card.mark:
		Mark.DONE:
			draw_rect(foot, UiTheme.GOOD_FILL)
		Mark.READY:
			draw_rect(foot, UiTheme.ACCENT)
			ink = UiTheme.ON_ACCENT
		_:
			draw_rect(foot, Color(UiTheme.INK, 0.7))
			if card.progress > 0.0:
				draw_rect(Rect2(foot.position.x, foot.end.y - 6, foot.size.x * card.progress, 6), UiTheme.ACCENT)
	var glyph: String = {Mark.DONE: "confirm", Mark.READY: "build", Mark.LOCKED: "lock"}.get(card.mark, "")
	var x := 18.0
	if glyph != "":
		UiGlyph.paint(self, glyph, Rect2(foot.position + Vector2(16, 9), Vector2(26, 26)), Color(ink, fade))
		x = 54.0
	UiTheme.draw_text(self, foot.position + Vector2(x, 32), card.foot, 27, Color(ink, maxf(fade, 0.75)), HORIZONTAL_ALIGNMENT_LEFT, area.size.x - x - 8, 0)
