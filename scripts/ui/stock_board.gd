@tool
class_name StockBoard
extends Control
## 改造页左上角：家现在什么样、离下一级还差多少，下面九宫格放材料，一样一格，图标加数量，格底那条线是占了多少仓。
## 选中一件东西时，要用到的材料亮起来，不够的标红。

const COLUMNS := 3
const CELL := Vector2(140, 76)
const GAP := 8.0
## 材料上面那几行占多高。
const HEAD := 92.0
const FOOT := 32.0


## 家的情况。goal 是升到下一级要的温馨度，满级是 0。
class Home:
	var title := ""
	var comfort := 0
	var goal := 0
	var next := ""
	var durability := 0
	## 每样材料最多存多少。
	var room := 0


var _home: Home
## 每样是 [图片, 名字, 有多少]。
var _items: Array[Array] = []
## 材料名 -> 够不够，只有选中的那件要用到的。
var _marks: Dictionary[String, bool] = {}


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	item_rect_changed.connect(queue_redraw)


func show_stock(home: Home, items: Array[Array]) -> void:
	_home = home
	_items = items
	var rows := ceili(items.size() / float(COLUMNS))
	custom_minimum_size = Vector2(COLUMNS * (CELL.x + GAP) - GAP, HEAD + rows * (CELL.y + GAP) - GAP + FOOT)
	queue_redraw()


## 选中的那件要哪些材料，格式和 NeedGrid 一样。空的就都不标。
func mark(needs: Array) -> void:
	_marks.clear()
	for need: Array in needs:
		_marks[need[1]] = not NeedGrid.is_short(need)
	queue_redraw()


func is_filled() -> bool:
	return _home != null


## 标成不够的材料。
func short_names() -> Array[String]:
	return _marks.keys().filter(func(title: String) -> bool: return not _marks[title])


func _draw() -> void:
	if _home == null:
		return
	var wide := size.x
	UiTheme.draw_text(self, Vector2(0, 30), _home.title, 32, UiTheme.TEXT)
	UiTheme.draw_text(self, Vector2(0, 30), "耐久 %d" % _home.durability, 26, UiTheme.DIM, HORIZONTAL_ALIGNMENT_RIGHT, wide)
	var full := _home.goal <= 0
	UiTheme.draw_bar(self, Rect2(2, 42, wide - 4, 10), 1.0 if full else float(_home.comfort) / _home.goal, UiTheme.XP)
	UiTheme.draw_text(self, Vector2(0, 80), "温馨度 %d" % _home.comfort if full else "温馨度 %d/%d" % [_home.comfort, _home.goal], 24, UiTheme.TAG)
	UiTheme.draw_text(self, Vector2(0, 80), "已经是最好的家" if full else "下一级：" + _home.next, 24, UiTheme.DIM, HORIZONTAL_ALIGNMENT_RIGHT, wide)
	for i in _items.size():
		_draw_item(Rect2(Vector2(i % COLUMNS * (CELL.x + GAP), HEAD + i / COLUMNS * (CELL.y + GAP)), CELL), _items[i])
	UiTheme.draw_text(self, Vector2(0, size.y - 4), "每种最多存 %d" % _home.room, 22, UiTheme.DIM, HORIZONTAL_ALIGNMENT_RIGHT, wide)


func _draw_item(area: Rect2, item: Array) -> void:
	var wanted := _marks.has(item[1])
	var lacking: bool = wanted and not _marks[item[1]]
	# 选中东西以后，用不到的材料暗下去。
	var clear := 1.0 if wanted or _marks.is_empty() else 0.45
	draw_rect(area, Color(UiTheme.CELL if wanted and not lacking else UiTheme.INK, 0.7 if wanted else 0.5))
	if lacking:
		draw_rect(area.grow(-1.0), UiTheme.DANGER, false, 2.0)
	if item[0] != null:
		draw_texture_rect(item[0], Rect2(area.position + Vector2(4, 6), Vector2(58, 58)), false, Color(1, 1, 1, clear))
	UiTheme.draw_text(self, area.position + Vector2(66, 27), item[1], 22, Color(UiTheme.DIM, clear), HORIZONTAL_ALIGNMENT_LEFT, -1, 4)
	UiTheme.draw_text(self, area.position + Vector2(66, 61), str(item[2]), 34, Color(UiTheme.BAD_TEXT if lacking else UiTheme.TEXT, clear))
	var ratio := clampf(float(item[2]) / maxf(1.0, _home.room), 0.0, 1.0)
	draw_rect(Rect2(area.position.x, area.end.y - 5, area.size.x, 5), Color(UiTheme.INK, 0.8))
	draw_rect(Rect2(area.position.x, area.end.y - 5, area.size.x * ratio, 5), Color(UiTheme.WARN if ratio >= 1.0 else UiTheme.XP, clear))
