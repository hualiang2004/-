class_name BuildPanel
extends RefCounted
## 把改造界面的内容（BuildMode 算好的图标、造价、提示）摆到 BuildHUD 上，再把点击转回去。
## 不懂任何改造规则。

signal tab_chosen(index: int)
signal weld_pressed
signal gift_pressed
signal closed
signal rotate_pressed(degrees: float)
signal view_pressed
signal storey_pressed
signal confirm_pressed
signal remove_pressed
signal cancel_pressed


## 选中的一项，加上按钮按下后做什么。
class Offer extends BuildHUD.Detail:
	var on_action := Callable()
	var on_undo := Callable()


const TABS: Array[String] = ["生存", "储能", "防御", "储物", "车体", "墙地", "装饰", "机器", "补给"]
const _TAB_GLYPHS: Array[String] = ["hunger", "power", "gun", "box", "car", "home", "decorate", "factory", "medkit"]
## 右侧卡片和底部选择栏占多大，镜头要把车让开。
const RIGHT := BuildHUD.RIGHT
const BOTTOM := BuildHUD.BOTTOM

var visible := false:
	set(value):
		visible = value
		_hud.page = BuildHUD.Page.CATALOG if value else BuildHUD.Page.MANAGE
		if not value:
			_hud.show_hint("")

var _hud: BuildHUD
var _tiles: Array[TileGrid.Tile] = []
var _offer: Offer
var _view := ""
var _storey := ""
var _placing := false


func _init(hud: BuildHUD) -> void:
	_hud = hud
	var tabs: Array[Array] = []
	for i in TABS.size():
		tabs.append([str(i), TABS[i], _TAB_GLYPHS[i]])
	hud.set_categories(tabs)
	hud.category_selected.connect(func(id: String) -> void: tab_chosen.emit(int(id)))
	hud.furniture_selected.connect(_on_item)
	hud.rotate_pressed.connect(rotate_pressed.emit)
	hud.confirm_pressed.connect(confirm_pressed.emit)
	hud.remove_pressed.connect(remove_pressed.emit)
	hud.cancel_pressed.connect(cancel_pressed.emit)
	hud.detail_confirmed.connect(func() -> void:
		if _offer.can_act:
			_offer.on_action.call())
	hud.detail_undone.connect(func() -> void:
		if _offer.can_undo:
			_offer.on_undo.call())
	hud.action_pressed.connect(_on_action)


func show_items(tab: int, tiles: Array[TileGrid.Tile], chosen: String, build: CarBuild) -> void:
	_placing = false
	_tiles = tiles
	if _hud.page != BuildHUD.Page.CATALOG:
		_hud.page = BuildHUD.Page.CATALOG
	_hud.show_category(str(tab))
	var items: Array[UiItem] = []
	for tile in tiles:
		items.append(tile.to_item(str(tab)))
	_hud.show_items(items, chosen)
	_show_stock(build)
	_show_top()


func _show_stock(build: CarBuild) -> void:
	var level := build.home_level()
	var home := StockBoard.Home.new()
	home.title = Catalog.HOME_LEVELS[level]["name"]
	home.comfort = build.comfort()
	home.durability = build.durability()
	home.room = build.storage()
	if level + 1 < Catalog.HOME_LEVELS.size():
		home.goal = Catalog.HOME_LEVELS[level + 1]["comfort"]
		home.next = Catalog.HOME_LEVELS[level + 1]["name"]
	var items: Array[Array] = []
	for id in Catalog.MATERIALS:
		if id in Catalog.LOCAL and build.materials[id] == 0:
			continue
		items.append([Icons.icon("material:" + id), Catalog.MATERIALS[id], build.materials[id]])
	_hud.show_stock(home, items)


## 空的 offer 表示没有选中东西。
func show_offer(offer: Offer) -> void:
	_offer = offer
	_hud.show_detail(offer)


## 屏幕上方一行小字，教怎么操作，或者说为什么放不下。
func show_hint(text: String) -> void:
	_hud.show_hint(text)


## 换视角的按钮，空文字表示看的是车外，不需要。
## storey 是换楼层的按钮，只有一层时是空的。
func show_view(text: String, storey := "") -> void:
	_view = text
	_storey = storey


## 摆放时的界面。placed 表示拿的是已经摆好的那件，这时能收回背包，也能取消放回原处。
func show_placing(text: String, can_confirm: bool, placed: bool, can_remove: bool, can_turn: bool) -> void:
	_placing = true
	_hud.show_placing(can_confirm, can_turn, placed, can_remove)
	_hud.show_hint(text)
	var extra: Array[UiAction] = []
	if can_turn:
		extra.append(UiAction.make("tilt", "转 15°"))
	if placed:
		extra.append(UiAction.make("cancel", "放回原处"))
	_hud.set_place_extra(extra)
	_show_top()


## 按编号找按钮：action、undo、confirm、remove、rotate、tilt、cancel、view、storey、weld、gift、done。
func button(id: String) -> TouchButton:
	var found := _hud.named_button(id)
	if found == null:
		found = _hud.find_button(id)
	# 新拿的东西没有“收回背包”，那个按钮就是取消。
	return _hud.named_button("remove") if id == "cancel" and found == null else found


func tab_button(index: int) -> TouchButton:
	return _hud.tab_button(str(index))


func tiles() -> Array[TileGrid.Tile]:
	return _tiles


## 滚到看得见这一格，返回屏幕位置。没有这一格返回 Vector2.INF。
func item_at(key: String) -> Vector2:
	return _hud.item_view().reveal(key)


func _show_top() -> void:
	var actions: Array[UiAction] = []
	if _storey != "":
		actions.append(UiAction.make("storey", _storey))
	if _view != "":
		actions.append(UiAction.make("view", _view))
	if not _placing:
		# 只有试玩包里有，正式上架的包不会出现。
		if Playtest.is_on():
			actions.append(UiAction.make("gift", "测试加料"))
		actions.append(UiAction.make("weld", "焊接部件"))
		actions.append(UiAction.make("done", "完成", TouchButton.Look.PRIMARY))
	_hud.set_tools(actions)


func _on_item(key: String) -> void:
	for tile in _tiles:
		if tile.key == key:
			tile.on_press.call()
			return


func _on_action(id: String) -> void:
	if not visible:
		return
	match id:
		"done": closed.emit()
		"weld": weld_pressed.emit()
		"gift": gift_pressed.emit()
		"view": view_pressed.emit()
		"storey": storey_pressed.emit()
		"tilt": rotate_pressed.emit(15.0)
		"cancel": cancel_pressed.emit()
