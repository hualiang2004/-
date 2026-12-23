class_name Page
extends PageFrame
## 整屏页面的共同部分：顶上的分页固定是背包、合成、成长、属性、地图，右上角摆材料数量。
## 点别的分页会发 nav_pressed，由 Hud 关掉这页、打开那页。

const NAV: Array[Array] = [
	["bag", "背包", "bag"], ["weapon", "合成", "craft"], ["tree", "成长", "grow"], ["hero", "属性", "hero"], ["map", "地图", "map"]]

## 人在车里才能去合成炉，别的时候不显示那一页。
var can_forge := false

var _stock := Control.new()
var _stock_items: Array[Array] = []


func _init() -> void:
	super()
	visible = false
	_stock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stock.draw.connect(_draw_stock)
	corner.add_child(_stock)


func show_nav(current: String) -> void:
	set_nav(NAV.filter(func(row: Array) -> bool: return row[0] != "weapon" or can_forge), current)


## 右上角的材料，每样是 [图片, 数量]。
func show_stock(items: Array[Array]) -> void:
	_stock_items = items
	_stock.custom_minimum_size = Vector2(items.size() * 124.0, HEAD)
	_stock.queue_redraw()


## 手上最常用的几样材料，或者指定的几样。
static func stock_of(state: GameState, wanted: Array = ["wood", "scrap", "steel", "parts"]) -> Array[Array]:
	var result: Array[Array] = []
	for id: String in wanted:
		if Catalog.MATERIALS.has(id):
			result.append([Icons.icon("material:" + id), state.build.materials[id]])
		elif Components.ALL.has(id):
			result.append([Icons.icon("part:" + id), state.parts.get(id, 0)])
	return result


func _draw_stock() -> void:
	for i in _stock_items.size():
		var x := i * 124.0
		if _stock_items[i][0] != null:
			_stock.draw_texture_rect(_stock_items[i][0], Rect2(x, HEAD * 0.5 - 30, 60, 60), false)
		UiTheme.draw_text(_stock, Vector2(x + 62, HEAD * 0.5 + 12), str(_stock_items[i][1]), 33, UiTheme.TEXT)


func close() -> void:
	visible = false


## 三栏排版的底子，铺满内容区。
func _columns(gap := 40) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", gap)
	body.add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return row


static func _column(parent: Control, wide: float, gap := 14, grow := false) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.custom_minimum_size.x = wide
	column.add_theme_constant_override("separation", gap)
	if grow:
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(column)
	return column


static func _text(parent: Control, font_size: int, ink := UiTheme.TEXT, text := "") -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", ink)
	parent.add_child(label)
	return label


static func _button(parent: Control, text: String, space: Vector2, font_size: int, shape := TouchButton.Shape.BAR, look := TouchButton.Look.NORMAL) -> TouchButton:
	var button := TouchButton.new()
	button.shape = shape
	button.text = text
	button.look = look
	button.font_size = font_size
	button.custom_minimum_size = space
	button.stacked = false
	parent.add_child(button)
	return button
