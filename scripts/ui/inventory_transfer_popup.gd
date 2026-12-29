class_name InventoryTransferPopup
extends UiTouchable
## 背包和车载箱对倒：左右两栏，点一下整组搬到对面，不用拖。
## 只发请求，东西真的搬没搬由外面决定，搬完再调用 show_stock 刷新。

signal opened
signal closed
## to_vehicle 为真是存进车里，为假是拿回背包。
signal transfer_requested(item_id: String, to_vehicle: bool)
## 一键全部存入。category 是当前筛选的分类，空的是全部。
signal store_all_requested(category: String)

const ALL := ""

var _bag: Array[UiItem] = []
var _vehicle: Array[UiItem] = []
var _category := ALL
var _tabs: Dictionary[String, TouchButton] = {}


func _ready() -> void:
	visible = false
	material = UiTheme.blurred()
	%BagItems.item_pressed.connect(func(id: String) -> void: transfer_requested.emit(id, true))
	%VehicleItems.item_pressed.connect(func(id: String) -> void: transfer_requested.emit(id, false))
	%StoreAll.pressed.connect(func() -> void: store_all_requested.emit(_category))
	%Close.pressed.connect(close)


## categories 每一项是 [编号, 文字]，“全部”会自动加在最前面。
func open(categories: Array[Array]) -> void:
	for id in _tabs:
		_tabs[id].queue_free()
	_tabs.clear()
	for pair: Array in [[ALL, "全部"]] + categories:
		var tab := TouchButton.new()
		tab.shape = TouchButton.Shape.CHIP
		tab.custom_minimum_size = Vector2(140, 70)
		tab.font_size = 31
		tab.text = pair[1]
		tab.pressed.connect(_on_tab.bind(pair[0]))
		%Tabs.add_child(tab)
		_tabs[pair[0]] = tab
	_on_tab(ALL)
	visible = true
	opened.emit()


func close() -> void:
	if visible:
		visible = false
		closed.emit()


## 两边各有什么。bag_note、vehicle_note 写在标题后面，例如“5 / 14”。
func show_stock(bag: Array[UiItem], vehicle: Array[UiItem], bag_note := "", vehicle_note := "") -> void:
	_bag = bag
	_vehicle = vehicle
	%BagNote.text = bag_note
	%VehicleNote.text = vehicle_note
	_refresh()


func tab_button(id: String) -> TouchButton:
	return _tabs[id]


func store_all_button() -> TouchButton:
	return %StoreAll


func close_button() -> TouchButton:
	return %Close


func item_view(vehicle: bool) -> ItemView:
	return %VehicleItems if vehicle else %BagItems


func _on_tab(id: String) -> void:
	_category = id
	for key in _tabs:
		_tabs[key].active = key == id
	%BagItems.scroll_home()
	%VehicleItems.scroll_home()
	_refresh()


func _refresh() -> void:
	var fits := func(item: UiItem) -> bool: return _category == ALL or item.category == _category
	%BagItems.show_items(_bag.filter(fits))
	%VehicleItems.show_items(_vehicle.filter(fits))
	%BagEmpty.visible = %BagItems.items.is_empty()
	%VehicleEmpty.visible = %VehicleItems.items.is_empty()
	%StoreAll.disabled = %BagItems.items.is_empty()
