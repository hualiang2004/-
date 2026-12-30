class_name Page
extends PageFrame
## 整屏页面的共同部分：顶上的分页固定是背包、装备、成长、属性、地图，右上角摆材料数量。
## 点别的分页会发 nav_pressed，由 Hud 关掉这页、打开那页。

const NAV: Array[Array] = [
	["bag", "背包"], ["gear", "装备"], ["weapon", "合成"], ["tree", "成长"], ["hero", "属性"], ["map", "地图"]]

## 随机合成先收起来了，只有合成页自己打开时才有那个分页。
var can_forge := false

var _stock := Control.new()
var _stock_items: Array[Array] = []
var _keys := TouchButton.new()
## [文字, 条满几成, 颜色]，空的就画材料。
var _rank: Array = []
## 左上角：等级、生命、饱食、感染。
var _life := Control.new()
var _life_of: GameState


func _init() -> void:
	super()
	visible = false
	_stock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stock.draw.connect(_draw_stock)
	corner.add_child(_stock)
	_life.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_life.draw.connect(_draw_life)
	_stage.add_child(_life)
	# 去调按键的页面，和点分页一样由 Hud 切过去。
	_keys.glyph = "adjust"
	_keys.icon_size = 46
	_keys.shape = TouchButton.Shape.BARE
	_keys.custom_minimum_size = Vector2(72, HEAD)
	_keys.pressed.connect(nav_pressed.emit.bind("keys"))
	corner.add_child(_keys)


## 右上角的“按键”。
func keys_button() -> TouchButton:
	return _keys


func show_nav(current: String) -> void:
	set_nav(NAV.filter(func(row: Array) -> bool: return row[0] != "weapon" or can_forge), current)


## 顶上哪几页有能办的事，名字旁边亮小菱形。
func show_marks(state: GameState) -> void:
	set_nav_mark("gear", BagPanel.gear_news(state))
	set_nav_mark("hero", state.lit.has("train") and state.hero.can_upgrade_any())
	set_nav_mark("tree", TechPanel.has_news(state))


## 右上角的材料，每样是 [图片, 数量]。
func show_stock(items: Array[Array]) -> void:
	_stock_items = items
	_rank = []
	_stock.custom_minimum_size = Vector2(items.size() * 128.0, HEAD)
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


## 右上角改成等级：一行字、一根条。人物和车辆那两页用。
func show_rank(text: String, ratio: float, ink: Color) -> void:
	show_stock([])
	_rank = [text, ratio, ink]
	_stock.custom_minimum_size = Vector2(330, HEAD)


## 手上有几份，材料和部件都能问。
static func stock_count(state: GameState, id: String) -> int:
	return (state.build.materials if Catalog.MATERIALS.has(id) else state.parts).get(id, 0)


## 说明卡里“要用的东西”的一格，put 是已经投进去的。
static func need_of(state: GameState, id: String, put: int, total: int) -> Array:
	var material := Catalog.MATERIALS.has(id)
	return [Icons.icon(("material:" if material else "part:") + id), Catalog.MATERIALS[id] if material else Components.ALL[id]["name"],
		mini(total, put + stock_count(state, id)), total]


## 一份造价里的材料和部件，全部换成 need_of 那样的格子。paid 是已经投进去的。
static func needs_of(state: GameState, info: Dictionary, paid := {}) -> Array:
	var result := []
	for list: String in ["comps", "cost"]:
		for id: String in info.get(list, {}):
			result.append(need_of(state, id, paid.get(id, 0), info[list][id]))
	return result


## 左上角画人物的等级和三样数值。
func show_life(state: GameState) -> void:
	_life_of = state
	_life.queue_redraw()


func _draw_life() -> void:
	if _life_of == null:
		return
	UiTheme.draw_nut(_life, Vector2(38, HEAD * 0.5), 36.0, str(_life_of.hero_level()))
	var rows: Array[Array] = [
		["hp", ceili(_life_of.health), _life_of.max_health()], ["hunger", ceili(_life_of.food), 100.0], ["infection", ceili(_life_of.infection), 100.0]]
	for i in rows.size():
		# 没被咬过就不写感染。
		if i == 2 and rows[i][1] <= 0:
			continue
		var x := 100.0 + i * 146.0
		var ink := UiTheme.level_color(rows[i][1] / rows[i][2])
		if i == 2:
			ink = UiTheme.SICK.lightened(0.3)
		elif i == 0:
			ink = Color("ff5f55")
		UiGlyph.paint(_life, rows[i][0], Rect2(x, HEAD * 0.5 - 23, 46, 46), ink)
		UiTheme.draw_text(_life, Vector2(x + 58, HEAD * 0.5 + 13), str(rows[i][1]), 38, UiTheme.TEXT if i == 0 else ink)


func _draw_stock() -> void:
	if not _rank.is_empty():
		UiTheme.draw_text(_stock, Vector2(0, 58), _rank[0], 32, UiTheme.TEXT, HORIZONTAL_ALIGNMENT_RIGHT, 330)
		UiTheme.draw_bar(_stock, Rect2(2, 74, 326, 10), _rank[1], _rank[2])
		return
	for i in _stock_items.size():
		var x := i * 128.0
		if _stock_items[i][0] != null:
			_stock.draw_texture_rect(_stock_items[i][0], Rect2(x, HEAD * 0.5 - 28, 56, 56), false)
		UiTheme.draw_text(_stock, Vector2(x + 62, HEAD * 0.5 + 13), str(_stock_items[i][1]), 36, UiTheme.TEXT)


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


## 左上角一排图标分类，每一项是 [编号, 名字, 图标]，按了把编号交给 pick，按钮记进 chips。
## 那条线一直拉到和格子一样宽，note 是写在线上右边的一句话。
static func _kind_row(kinds: Array[Array], chips: Dictionary[String, TouchButton], pick: Callable, note := "") -> HBoxContainer:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 0)
	row.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	row.custom_minimum_size.x = PageGrid.WIDE
	for kind: Array in kinds:
		var chip := _button(row, kind[1], Vector2(PageGrid.WIDE / 7.0, 108), 30, TouchButton.Shape.KIND)
		chip.glyph = kind[2]
		chip.icon_size = 62
		chip.stacked = true
		chip.pressed.connect(func() -> void:
			Sounds.play("tap", -12.0)
			pick.call(kind[0]))
		chips[kind[0]] = chip
	if kinds.size() < 7:
		var rest := Control.new()
		rest.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rest.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rest.draw.connect(func() -> void:
			rest.draw_rect(Rect2(0, rest.size.y - 2.0, rest.size.x, 2.0), Color(UiTheme.LINE, 0.28))
			UiTheme.draw_text(rest, Vector2(0, rest.size.y - 26.0), note, 28, UiTheme.DIM, HORIZONTAL_ALIGNMENT_RIGHT, rest.size.x))
		row.add_child(rest)
	return row


static func _space(tall: float) -> Control:
	var space := Control.new()
	space.custom_minimum_size.y = tall
	space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return space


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
