class_name BuildHUD
extends HudBase
## 车内建造和管理的界面，分三页：
##   MANAGE   站在车里，右下角是管理入口
##   CATALOG  底部是分类和家具选择栏
##   PLACING  手上拿着东西，攻击键的位置换成“放下”，左边是转一下和收回
## 能不能放、造价多少都由 3D 那边算，这里只显示。

signal category_selected(id: String)
## 对应规范里的 OnFurnitureSelected。
signal furniture_selected(id: String)
signal rotate_pressed(degrees: float)
signal confirm_pressed
## 手上是新拿的就是取消，是已经摆好的就是收回背包，见 show_placing 的 can_remove。
signal remove_pressed
signal cancel_pressed
## 边走边摆时，底部那排快捷格照样能点。
signal slot_pressed(index: int)
## 说明卡片上的两个按钮，例如“升级”“拆下”。
signal detail_confirmed
signal detail_undone

enum Page { MANAGE, CATALOG, PLACING }

## 底部选择栏占多高、右侧说明卡片占多宽，镜头取景时要让开。
const BOTTOM := 262.0
const RIGHT := 520.0


## 选中那一项的说明。
class Detail:
	var title := ""
	var note := ""
	## 造价，或者现在不能造的原因。
	var cost := ""
	## 要用的材料，每样是 [图片, 名字, 已经有的, 要多少]。
	var needs: Array = []
	var action := "" ## 按钮文字，空表示没有按钮
	var can_act := false
	var undo := ""
	var can_undo := false
	var undo_removes := false ## 第二个键会把东西拆掉，才用红色
	var progress := -1.0 ## 分批投料的进度，负数不显示


## 规范里的四个分类。游戏里还有别的，用 set_categories 换。
const CATEGORIES: Array[Array] = [["survive", "生存"], ["power", "储能"], ["defense", "防御"], ["storage", "储物"]]

var page := Page.MANAGE:
	set(value):
		page = value
		if page != Page.PLACING:
			siting = false
		_show_page()

## 人在屋外边走边摆：血条、任务和快捷栏都留着。换到别的页就自己关掉。
var siting := false:
	set(value):
		if siting != value:
			siting = value
			_show_page()

var _items: Array[UiItem] = []
var _category := ""
var _removable := false
var _tabs: Dictionary[String, TouchButton] = {}


## 边走边摆时底部那排快捷格。
@onready var bar: Hotbar = %Bar


func _ready() -> void:
	super()
	%Items.item_pressed.connect(furniture_selected.emit)
	%Items.item_dragged_out.connect(furniture_selected.emit)
	%Rotate.pressed.connect(rotate_pressed.emit.bind(90.0))
	%Confirm.pressed.connect(confirm_pressed.emit)
	bar.slot_pressed.connect(slot_pressed.emit)
	bar.tail.hide()
	%Remove.pressed.connect(func() -> void:
		if _removable:
			remove_pressed.emit()
		else:
			cancel_pressed.emit())
	%DetailAction.pressed.connect(detail_confirmed.emit)
	%DetailUndo.pressed.connect(detail_undone.emit)
	set_categories(CATEGORIES)
	show_detail(null)
	top.keep_track = true
	%PowerPanel.add_theme_stylebox_override("panel", Plate.make(UiTheme.GLASS, UiTheme.GLASS).pad(20, 6))
	%StockPanel.add_theme_stylebox_override("panel", Plate.make(UiTheme.PANEL, Color(UiTheme.INK, 0.5), Plate.Flow.RIGHT).pad(16, 10))
	%Detail.add_theme_stylebox_override("panel", UiTheme.card(UiTheme.LINE.darkened(0.2)))
	%Catalog.add_theme_stylebox_override("panel", UiTheme.fade_box())
	_show_page()


## 摆东西的键在走路时的攻击、跳那两处，玩家把那两个挪到哪，这几个就跟到哪。
func _key_groups() -> Array[KeyGroup]:
	return [KeyGroup.make("bar", "快捷栏", [bar], Vector2(0.5, 1.0)), KeyGroup.make("attack", "放下", [%Confirm, %PlaceExtra]), KeyGroup.make("jump", "收回", [%Remove, %Rotate])]


## 每一项是 [编号, 文字, 图标]，图标可以不写，不写就是文字标签。
func set_categories(list: Array[Array]) -> void:
	for id in _tabs:
		_tabs[id].queue_free()
	_tabs.clear()
	%Tabs.add_theme_constant_override("separation", 0 if list[0].size() > 2 else 8)
	for pair in list:
		var tab := TouchButton.new()
		tab.custom_minimum_size = Vector2(124, 62)
		tab.font_size = 30
		tab.shape = TouchButton.Shape.CHIP
		tab.text = pair[1]
		if pair.size() > 2:
			tab.shape = TouchButton.Shape.KIND
			tab.glyph = pair[2]
			tab.icon_size = 48
			tab.font_size = 26
			tab.custom_minimum_size = Vector2(112, 88)
		tab.pressed.connect(_on_tab.bind(pair[0]))
		%Tabs.add_child(tab)
		_tabs[pair[0]] = tab
	_on_category(list[0][0])


## 全部家具和挂件，按 category 自动分到各页。
func show_items(items: Array[UiItem], chosen := "") -> void:
	_items = items
	%Items.show_items(_items.filter(func(item: UiItem) -> bool: return item.category == _category), chosen)


func show_category(id: String) -> void:
	if _category != id:
		_on_category(id)
		%Items.scroll_home()


func category() -> String:
	return _category


func show_detail(detail: Detail) -> void:
	%Detail.visible = detail != null and page == Page.CATALOG
	%Stock.mark([] if detail == null else detail.needs)
	if detail == null:
		return
	%DetailTitle.text = detail.title
	%DetailNote.text = detail.note
	%DetailNeeds.show_needs(detail.needs)
	%DetailCost.text = detail.cost
	%DetailCost.visible = detail.cost != ""
	%DetailCost.add_theme_color_override("font_color", UiTheme.GOOD if detail.can_act else UiTheme.BAD_TEXT)
	%DetailProgress.visible = detail.progress >= 0.0
	%DetailProgress.value = detail.progress
	%DetailAction.text = detail.action
	%DetailAction.visible = detail.action != ""
	%DetailAction.disabled = not detail.can_act
	%DetailUndo.text = detail.undo
	%DetailUndo.visible = detail.undo != ""
	%DetailUndo.disabled = not detail.can_undo
	%DetailUndo.look = TouchButton.Look.DANGER if detail.undo_removes else TouchButton.Look.NORMAL


## 手上拿着东西。removable 表示它原来就摆着，这时收回发 remove_pressed；新拿出来的发 cancel_pressed。两样都是回背包。
func show_placing(can_confirm: bool, can_rotate := true, removable := false, can_remove := true) -> void:
	page = Page.PLACING
	_removable = removable
	%Confirm.disabled = not can_confirm
	%Rotate.visible = can_rotate
	%Remove.disabled = removable and not can_remove


## 顶上一行小字，教怎么操作，或者说为什么放不下。
func show_hint(text: String) -> void:
	_text(%Hint, text)


## 左上角：家的情况和材料库存，每样材料是 [图片, 名字, 有多少]。
func show_stock(home: StockBoard.Home, items: Array[Array]) -> void:
	%Stock.show_stock(home, items)
	%StockPanel.visible = page == Page.CATALOG


## 站在车里时右下角的管理入口。nearby 是手边的东西能做什么，单独一排，不会挤动固定的入口。
func set_manage(actions: Array[UiAction], nearby: Array[UiAction] = []) -> void:
	set_actions(%Manage, actions, Vector2(128, 128), 25, 60)
	set_actions(%ManageExtra, nearby, Vector2(230, 88), 30)


## 改造页右上角的一排文字按钮，和主画面的菜单不是一回事。
func set_tools(actions: Array[UiAction]) -> void:
	set_actions(%TopActions, actions, Vector2(164, 76), 29)


## 三个按钮下面的附加按钮，例如“转 15°”。
func set_place_extra(actions: Array[UiAction]) -> void:
	set_actions(%PlaceExtra, actions, Vector2(196, 78), 28)


func item_view() -> ItemView:
	return %Items


func tab_button(id: String) -> TouchButton:
	return _tabs.get(id)


func stock_board() -> StockBoard:
	return %Stock


## rotate、confirm、remove、action、undo，给引导和测试用。
func named_button(id: String) -> TouchButton:
	return {"rotate": %Rotate, "confirm": %Confirm, "remove": %Remove, "action": %DetailAction, "undo": %DetailUndo}.get(id)


func _show_page() -> void:
	%Catalog.visible = page == Page.CATALOG
	%Detail.visible = %Detail.visible and page == Page.CATALOG
	%StockPanel.visible = page == Page.CATALOG and %Stock.is_filled()
	%PlaceButtons.visible = page == Page.PLACING
	%ManageBox.visible = page == Page.MANAGE
	top.visible = page == Page.MANAGE or siting
	top.menu.visible = not siting
	%PowerPanel.visible = not siting
	bar.visible = siting
	%TopActions.visible = page != Page.MANAGE


func _on_tab(id: String) -> void:
	_on_category(id)
	%Items.scroll_home()
	show_items(_items)
	category_selected.emit(id)


func _on_category(id: String) -> void:
	_category = id
	for key in _tabs:
		_tabs[key].active = key == id


func _on_changed(field: StringName) -> void:
	super(field)
	match field:
		&"power_used", &"power_max":
			var over := data.is_overloaded()
			%Power.max_value = maxf(1.0, data.power_max)
			%Power.value = data.power_used
			var full := data.power_used == data.power_max
			%Power.add_theme_stylebox_override("fill", Plate.make(UiTheme.DANGER if over else (UiTheme.WARN if full else UiTheme.ACCENT), UiTheme.DANGER if over else UiTheme.ACCENT_DEEP))
			%PowerText.text = "电力 %d / %d%s" % [data.power_used, data.power_max, "  超载" if over else ""]
			%PowerText.add_theme_color_override("font_color", UiTheme.BAD_TEXT if over else UiTheme.TEXT)
			%PowerGlyph.color = UiTheme.DANGER if over else UiTheme.ACCENT
