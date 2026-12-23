class_name BuildHUD
extends HudBase
## 车内建造和管理的界面，分三页：
##   MANAGE   站在车里，右下角是管理入口
##   CATALOG  底部是分类和家具选择栏
##   PLACING  手上拿着东西，右侧是旋转、确认、拆除三个按钮
## 能不能放、造价多少都由 3D 那边算，这里只显示。

signal category_selected(id: String)
## 对应规范里的 OnFurnitureSelected。
signal furniture_selected(id: String)
signal rotate_pressed(degrees: float)
signal confirm_pressed
## 手上是新拿的就是取消，是已经摆好的就是拆除，见 show_placing 的 can_remove。
signal remove_pressed
signal cancel_pressed
## 说明卡片上的两个按钮，例如“升级”“拆下”。
signal detail_confirmed
signal detail_undone

enum Page { MANAGE, CATALOG, PLACING }

## 底部选择栏占多高、右侧说明卡片占多宽，镜头取景时要让开。
const BOTTOM := 236.0
const RIGHT := 500.0


## 选中那一项的说明。
class Detail:
	var title := ""
	var note := ""
	## 造价，或者现在不能造的原因。
	var cost := ""
	var action := "" ## 按钮文字，空表示没有按钮
	var can_act := false
	var undo := ""
	var can_undo := false
	var progress := -1.0 ## 分批投料的进度，负数不显示


## 规范里的四个分类。游戏里还有别的，用 set_categories 换。
const CATEGORIES: Array[Array] = [["survive", "生存"], ["power", "储能"], ["defense", "防御"], ["storage", "储物"]]

var page := Page.MANAGE:
	set(value):
		page = value
		_show_page()

var _items: Array[UiItem] = []
var _category := ""
var _removable := false
var _tabs: Dictionary[String, TouchButton] = {}


func _ready() -> void:
	super()
	%Items.item_pressed.connect(furniture_selected.emit)
	%Items.item_dragged_out.connect(furniture_selected.emit)
	%Rotate.pressed.connect(rotate_pressed.emit.bind(90.0))
	%Confirm.pressed.connect(confirm_pressed.emit)
	%Remove.pressed.connect(func() -> void:
		if _removable:
			remove_pressed.emit()
		else:
			cancel_pressed.emit())
	%DetailAction.pressed.connect(detail_confirmed.emit)
	%DetailUndo.pressed.connect(detail_undone.emit)
	set_categories(CATEGORIES)
	show_detail(null)
	%StockPanel.add_theme_stylebox_override("panel", UiTheme.shade_box())
	%Catalog.add_theme_stylebox_override("panel", UiTheme.fade_box())
	_show_page()


## 每一项是 [编号, 文字]。
func set_categories(list: Array[Array]) -> void:
	for id in _tabs:
		_tabs[id].queue_free()
	_tabs.clear()
	for pair in list:
		var tab := TouchButton.new()
		tab.custom_minimum_size = Vector2(112, 56)
		tab.font_size = 27
		tab.tab = true
		tab.text = pair[1]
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
	if detail == null:
		return
	%DetailTitle.text = detail.title
	%DetailNote.text = detail.note
	%DetailCost.text = detail.cost
	%DetailCost.add_theme_color_override("font_color", UiTheme.GOOD if detail.can_act else UiTheme.WARN)
	%DetailProgress.visible = detail.progress >= 0.0
	%DetailProgress.value = detail.progress
	%DetailAction.text = detail.action
	%DetailAction.visible = detail.action != ""
	%DetailAction.disabled = not detail.can_act
	%DetailUndo.text = detail.undo
	%DetailUndo.visible = detail.undo != ""
	%DetailUndo.disabled = not detail.can_undo


## 手上拿着东西。removable 表示它原来就摆在车里，第三个按钮变成“拆除”。
func show_placing(can_confirm: bool, can_rotate := true, removable := false, can_remove := true) -> void:
	page = Page.PLACING
	_removable = removable
	%Confirm.disabled = not can_confirm
	%Rotate.visible = can_rotate
	%Remove.text = "拆除" if removable else "取消"
	%Remove.glyph = "remove" if removable else "cancel"
	%Remove.disabled = removable and not can_remove


## 顶上一行小字，教怎么操作，或者说为什么放不下。
func show_hint(text: String) -> void:
	_text(%Hint, text)


## 左上角的几行小字，例如材料库存。
func show_stock(text: String) -> void:
	%Stock.text = text
	%StockPanel.visible = text != "" and page == Page.CATALOG


## 站在车里时右下角的管理入口。nearby 是手边的东西能做什么，单独一排，不会挤动固定的入口。
func set_manage(actions: Array[UiAction], nearby: Array[UiAction] = []) -> void:
	set_actions(%Manage, actions, Vector2(122, 122), 23, 50)
	set_actions(%ManageExtra, nearby, Vector2(210, 84))


func set_top(actions: Array[UiAction]) -> void:
	# 管理页是带图标的圆按钮，改造页是一排文字。
	set_actions(%TopActions, actions, Vector2(150, 64) if page != Page.MANAGE else Vector2(108, 108), 25 if page != Page.MANAGE else 21, 46)


## 三个按钮下面的附加按钮，例如“转 15°”。
func set_place_extra(actions: Array[UiAction]) -> void:
	set_actions(%PlaceExtra, actions, Vector2(188, 72), 26)


func item_view() -> ItemView:
	return %Items


func tab_button(id: String) -> TouchButton:
	return _tabs.get(id)


## rotate、confirm、remove、action、undo，给引导和测试用。
func named_button(id: String) -> TouchButton:
	return {"rotate": %Rotate, "confirm": %Confirm, "remove": %Remove, "action": %DetailAction, "undo": %DetailUndo}.get(id)


func _show_page() -> void:
	%Catalog.visible = page == Page.CATALOG
	%Detail.visible = %Detail.visible and page == Page.CATALOG
	%StockPanel.visible = page == Page.CATALOG and %Stock.text != ""
	%PlaceButtons.visible = page == Page.PLACING
	%ManageBox.visible = page == Page.MANAGE
	%StatBars.visible = page == Page.MANAGE
	%Status.visible = page == Page.MANAGE
	%Goal.visible = page == Page.MANAGE
	# 管理页右上角先放时间和警示灯，按钮往下让一行。
	%TopActions.offset_top = 62.0 if page == Page.MANAGE else 0.0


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
			%Power.add_theme_stylebox_override("fill", UiTheme.box(UiTheme.DANGER if over else (UiTheme.WARN if data.power_used == data.power_max else UiTheme.SAFE), Color.TRANSPARENT, 0, 0))
			%PowerText.text = "电力 %d / %d%s" % [data.power_used, data.power_max, "  超载" if over else ""]
			%PowerText.add_theme_color_override("font_color", UiTheme.DANGER if over else UiTheme.TEXT)
			%PowerGlyph.color = UiTheme.DANGER if over else UiTheme.TEXT
		&"vehicle_stage":
			%Stage.text = "%s  %d / 3" % [UiData.STAGE_NAMES[data.vehicle_stage], data.vehicle_stage]
