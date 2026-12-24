@tool
class_name PickupFeed
extends Control
## 左边一行行冒出来的东西：捡到的、机器做出来的。同一种会合并数量，几秒后淡掉。自己画，不接手指。

const _SECONDS := 3.5
const _MOST := 5
const _ROW := 58.0

## 分解机正在拆什么，空的就不显示。ratio 是拆了几成。
var work := ""
var work_ratio := 0.0

## 每行 {id, icon, title, amount, ink, left}。
var _lines: Array[Dictionary] = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func add(id: String, icon: Texture2D, title: String, amount: int, ink := UiTheme.TEXT) -> void:
	for line in _lines:
		if line["id"] == id:
			line["amount"] += amount
			line["left"] = _SECONDS
			return
	_lines.append({"id": id, "icon": icon, "title": title, "amount": amount, "ink": ink, "left": _SECONDS})
	if _lines.size() > _MOST:
		_lines.pop_front()


func _process(delta: float) -> void:
	for line in _lines:
		line["left"] -= delta
	_lines = _lines.filter(func(line: Dictionary) -> bool: return line["left"] > 0.0)
	queue_redraw()


func _draw() -> void:
	var y := 0.0
	if work != "":
		_plate(y, 1.0, 330.0)
		UiGlyph.paint(self, "factory", Rect2(12, y + 9, 34, 34), UiTheme.DIM)
		UiTheme.draw_text(self, Vector2(58, y + 35), work, 27, UiTheme.TEXT)
		draw_rect(Rect2(0, y + _ROW - 13, 300.0 * work_ratio, 5), UiTheme.ACCENT)
		y += _ROW
	for line in _lines:
		var clear := clampf(line["left"] * 2.0, 0.0, 1.0)
		_plate(y, clear, 330.0)
		if line["icon"] != null:
			draw_texture_rect(line["icon"], Rect2(6, y + 1, 50, 50), false, Color(1, 1, 1, clear))
		UiTheme.draw_text(self, Vector2(64, y + 36), line["title"], 29, Color(line["ink"], clear))
		UiTheme.draw_text(self, Vector2(76 + UiTheme.text_width(self, line["title"], 29), y + 36), "+%d" % line["amount"], 31, Color(UiTheme.ACCENT, clear))
		y += _ROW


func _plate(y: float, clear: float, wide: float) -> void:
	var dark := Color(UiTheme.INK, 0.7 * clear)
	var none := Color(UiTheme.INK, 0.0)
	draw_polygon(PackedVector2Array([Vector2(0, y), Vector2(wide, y), Vector2(wide, y + _ROW - 8), Vector2(0, y + _ROW - 8)]), PackedColorArray([dark, none, none, dark]))
