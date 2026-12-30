class_name TileGrid
extends ItemView
## 竖着滚动的图标格子，背包、合成、焊接共用。改造界面底下那一排也用这里的 Tile。


class Tile:
	var key := "" ## 图标编号，见 Icons
	var title := ""
	var badge := "" ## 右下角的数量或等级
	var bright := true ## 现在能不能用
	var icon := "" ## 图标和编号不一样时才写
	var picture: Texture2D ## 有现成的图就不查图标
	var glyph := "" ## 单色图标，见 UiGlyph
	var tag := "" ## 左上角的小牌，例如“可摆”
	var hot := false ## 小牌用提醒的黄色
	var held := false ## 正拿着、穿着
	var color := Color.WHITE ## 名字的颜色，用来分品质
	var on_press := Callable()


	func to_item(category := "") -> UiItem:
		var item := UiItem.make(key, title, category, badge)
		item.icon = picture if picture != null else (Icons.icon(icon if icon != "" else key) if glyph == "" else null)
		item.glyph = glyph
		item.enabled = bright
		item.tag = tag
		item.hot = hot
		item.held = held
		if color != Color.WHITE:
			item.color = color
			item.rarity = color
		return item


var _tiles: Array[Tile] = []
## button() 返回的小点，摆在那一格正中间，测试拿它来点。
var _probe := Control.new()


func _init(cell_size := Vector2(136, 136), with_titles := false) -> void:
	super()
	horizontal = false
	titled = with_titles
	cell = cell_size
	gap = 11.0
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_probe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_probe.top_level = true
	add_child(_probe)
	item_pressed.connect(_choose)
	item_dragged_out.connect(_choose)


func show_tiles(tiles: Array[Tile], chosen_key: String) -> void:
	_tiles = tiles
	var list: Array[UiItem] = []
	for tile in tiles:
		list.append(tile.to_item())
	show_items(list, chosen_key)


func first_page() -> void:
	scroll_home()


func _choose(key: String) -> void:
	for tile in _tiles:
		if tile.key == key:
			Sounds.play("tap", -12.0)
			tile.on_press.call()
			return


## 滚到看得见这一格，返回它正中间的一个点；没有这一格返回 null。
func button(key: String) -> Control:
	var at := reveal(key)
	if at == Vector2.INF:
		return null
	_speed = 0.0
	_probe.global_position = at
	return _probe
