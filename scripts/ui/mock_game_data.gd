class_name MockGameData
extends Control
## 联调用的假游戏：不需要 3D 场景，直接运行 scenes/ui/ui_demo.tscn 就能点遍整套界面。
## 它也是接线的范例：真正的游戏就是照这个样子连接信号、写入数据。
## 正式游戏里没有这个节点。

const _HELP := "F1-F3 巡航/搜刮/建造  F4 扣油  F5 扣耐久  F6 扣血  F7 换威胁  F8 路障  F9 酸雨  F10 背包  F11 用电  F12 换车辆等级"
## 编号、名字、分类、用电、个数
const _FURNITURE: Array[Array] = [
	["bed", "床", "survive", 0], ["kitchen", "小厨房", "survive", 1], ["water", "净水器", "survive", 1], ["planter", "种植箱", "survive", 1],
	["lamp", "落地灯", "survive", 1], ["sofa", "沙发", "survive", 0], ["stove", "暖炉", "survive", 0], ["table", "小餐桌", "survive", 0],
	["fridge", "冰箱", "survive", 1], ["chair", "椅子", "survive", 0], ["desk", "书桌", "survive", 0], ["tv", "电视", "survive", 1],
	["bathtub", "浴缸", "survive", 0], ["toilet", "马桶", "survive", 0],
	["solar", "太阳能板", "power", -3], ["battery", "电瓶组", "power", -2], ["wind", "小风车", "power", -2],
	["turret", "机枪塔", "defense", 1], ["ram", "防撞刺", "defense", 0], ["fence", "护栏", "defense", 0], ["tesla", "电弧塔", "defense", 2],
	["locker", "储物柜", "storage", 0], ["roof_box", "储物箱", "storage", 0], ["ammo", "弹药架", "storage", 0],
]
const _CATEGORIES: Array[Array] = [["material", "材料"], ["food", "食物"], ["weapon", "武器"], ["medical", "药品"]]

@export var ui: GameUI
## 演示手指有没有穿过界面传到 3D：在空白处拖动，这个方块会跟着转。
@export var car: Node3D

var bag: Dictionary[String, int] = {"钢铁": 12, "木头": 8, "罐头": 3, "水管": 1, "急救包": 2}
var vehicle: Dictionary[String, int] = {"钢铁": 40, "布料": 15, "罐头": 6}
## 手指漏到 3D 场景的次数，自动测试也用它。
var world_touches := 0

var _held := ""
## 手上是快捷栏第几格。
var _in_hand := 0
var _log := Label.new()
var _cruising := true
var _target_left := 3.0

const _KINDS: Dictionary[String, String] = {"钢铁": "material", "木头": "material", "布料": "material", "罐头": "food", "水管": "weapon", "急救包": "medical"}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_test_bar()
	_connect_ui()
	var data := ui.data
	data.fuel = 72
	data.hull = 86
	data.hp = 100
	data.hunger = 44
	data.power_used = 2
	data.power_max = 5
	data.route_progress = 0.1
	data.poi = UiData.Poi.WRECK
	data.poi_name = "废弃收费站"
	data.poi_distance = 480
	data.car_distance = 36
	data.clock = "第 3 天  17:20"
	data.objective = "去镇上的诊所，从冷柜里取出病毒样本"
	data.objective_distance = 128
	data.level = 7
	data.xp = 812
	data.xp_need = 940
	data.car_name = "面包车"
	data.car_level = 4
	data.track_title = "双层面包车"
	data.track_needs = [[null, 52, 70], [null, 18, 18]]
	_show_bar()
	ui.explore.set_bag(_action("bag", "背包", "bag", "5/14"))
	for hud: HudBase in [ui.cruise, ui.explore, ui.build]:
		var menu: Array[UiAction] = [_action("bag", "背包", "bag", "5/14"), _action("tree", "成长", "grow", "!"), _action("map", "地图", "map", "")]
		hud.set_top(menu.slice(1) if hud == ui.explore else menu)
	_show_furniture()


## 快捷栏：两把武器、急救包、食物、一件等着摆的，后面空着。
func _show_bar() -> void:
	var items: Array[UiItem] = []
	for row: Array in [["axe", "attack", ""], ["gun", "gun", "24"], ["medkit", "medkit", "2"], ["food", "hunger", "3"], ["bed", "decorate", ""]]:
		var item := UiItem.make(row[0], "", "", row[2])
		item.glyph = row[1]
		items.append(item)
	items.resize(Hotbar.SIZE)
	ui.explore.bar.show_slots(items, _in_hand)


# ---- 接线范例：3D 那边要接的信号都在这里 ----

func _connect_ui() -> void:
	# UIStateManager：换镜头、换输入权限。
	ui.state.mode_changed.connect(func(previous: UIStateManager.Mode, current: UIStateManager.Mode) -> void:
		note("模式 %s → %s：在这里切换镜头" % [UIStateManager.Mode.keys()[previous], UIStateManager.Mode.keys()[current]]))
	ui.state.permissions_changed.connect(func(permissions: int) -> void:
		note("允许移动：%s" % (permissions & UIStateManager.Permission.MOVE != 0)))

	# 巡航：OnParkingClicked、车内管理、油门刹车。
	ui.cruise.parking_pressed.connect(func() -> void:
		note("停车：车减速，人下车")
		ui.state.switch_mode(UIStateManager.Mode.EXPLORE))
	ui.cruise.cabin_pressed.connect(func() -> void: ui.state.switch_mode(UIStateManager.Mode.BUILD))
	ui.cruise.pedal_changed.connect(func(id: String, on: bool) -> void: note("%s：%s" % ["加速" if id == "gas" else "刹车", on]))

	# 搜刮：摇杆、攻击、拾取、手电筒、背包。
	ui.explore.move_changed.connect(func(direction: Vector2) -> void: note("移动 %.1f, %.1f" % [direction.x, direction.y]))
	ui.explore.attack_changed.connect(func(on: bool) -> void: note("攻击 %s" % on))
	ui.explore.interact_changed.connect(_on_interact)
	ui.explore.flashlight_toggled.connect(func(on: bool) -> void: note("手电筒 %s" % on))
	ui.explore.swap_pressed.connect(func() -> void: note("换炮台"))
	ui.explore.bar.slot_pressed.connect(func(index: int) -> void:
		note("快捷栏第 %d 格" % (index + 1))
		if index < 2:
			_in_hand = index
			_show_bar())
	ui.explore.jump_pressed.connect(func() -> void: note("跳"))
	ui.explore.action_pressed.connect(func(id: String) -> void:
		note("快捷键 " + id)
		if id == "bag":
			open_inventory())

	# 建造：OnFurnitureSelected、旋转、确认、拆除。
	ui.build.furniture_selected.connect(_on_furniture_selected)
	ui.build.rotate_pressed.connect(func(degrees: float) -> void: note("预览模型转 %d 度" % degrees))
	ui.build.confirm_pressed.connect(_on_confirm)
	ui.build.cancel_pressed.connect(_put_down)

	# 弹窗。
	ui.event_popup.choice_made.connect(func(id: String, index: int) -> void: note("事件 %s 选了第 %d 个" % [id, index + 1]))
	ui.inventory_popup.transfer_requested.connect(_on_transfer)
	ui.inventory_popup.store_all_requested.connect(_on_store_all)


func _process(delta: float) -> void:
	var data := ui.data
	if ui.state.mode == UIStateManager.Mode.CRUISE and _cruising:
		var pace := 2.0 if ui.cruise.is_pedal_on("gas") else (0.3 if ui.cruise.is_pedal_on("brake") else 1.0)
		data.speed = roundi(60 * pace)
		data.route_progress = fmod(data.route_progress + delta * 0.02 * pace, 1.0)
		data.poi_distance = posmod(roundi(480 - data.route_progress * 1500), 480)
	elif ui.state.mode == UIStateManager.Mode.EXPLORE:
		data.car_angle = fmod(data.car_angle + delta * 20.0, 360.0)
		# 每隔几秒假装走到一件东西旁边。
		_target_left -= delta
		if _target_left < -4.0:
			_target_left = 3.0
		ui.explore.set_interact("拾取 罐头" if _target_left < 0.0 else "", 0.0, true)
		ui.explore.set_crosshair(true, _target_left < 0.0)


## 界面没用掉的手指会传到这里，说明空白处不挡 3D。
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed:
		world_touches += 1
		note("3D 场景收到点击 %d, %d" % [event.position.x, event.position.y])
	elif event is InputEventScreenDrag and car != null:
		car.rotate_y(event.relative.x * 0.01)
	elif event is InputEventKey and event.pressed and not event.echo:
		_on_key(event.physical_keycode)


func _on_key(key: Key) -> void:
	match key:
		KEY_F1: run("cruise")
		KEY_F2: run("explore")
		KEY_F3: run("build")
		KEY_F4: run("fuel")
		KEY_F5: run("hull")
		KEY_F6: run("hp")
		KEY_F8: run("roadblock")
		KEY_F9: run("storm")
		KEY_F10: run("bag")
		KEY_F11: run("power")
		KEY_F12: run("stage")


## 执行一条测试命令，按钮、快捷键和自动测试共用。
func run(command: String) -> void:
	var data := ui.data
	match command:
		"cruise": ui.state.switch_mode(UIStateManager.Mode.CRUISE)
		"explore": ui.state.switch_mode(UIStateManager.Mode.EXPLORE)
		"build":
			ui.state.switch_mode(UIStateManager.Mode.BUILD)
			ui.build.page = BuildHUD.Page.CATALOG
		"fuel": data.fuel = data.fuel - 15 if data.fuel > 0 else 100.0
		"hull": data.hull = data.hull - 15 if data.hull > 0 else 100.0
		"hp": data.hp = data.hp - 15 if data.hp > 0 else 100.0
		"power": data.power_used = (data.power_used + 2) % 9
		"stage": data.car_level = data.car_level % 7 + 1
		"roadblock": open_roadblock()
		"storm": open_storm()
		"bag": open_inventory()


func open_roadblock() -> void:
	ui.event_popup.open("roadblock", "前方路障", "几辆报废车横在路中间，后面好像有人影。", [
		["加速冲过路障", func() -> void: ui.data.hull -= 20],
		["停车搜刮物资", func() -> void: ui.state.switch_mode(UIStateManager.Mode.EXPLORE)],
		["绕路，多烧点油", func() -> void: ui.data.fuel -= 10]], "raider")


func open_storm() -> void:
	ui.event_popup.open("acid_rain", "酸雨要来了", "云层发黄，十分钟内会下酸雨，车体会被腐蚀。", [
		["加速冲出去", func() -> void: ui.data.fuel -= 12],
		["停车等雨过去", func() -> void: ui.data.hunger -= 10]], "storm")


# ---- 假的背包 ----

func open_inventory() -> void:
	ui.inventory_popup.open(_CATEGORIES)
	_show_inventory()


func _show_inventory() -> void:
	ui.inventory_popup.show_stock(_stock(bag), _stock(vehicle), "%d 件" % _total(bag), "%d 件" % _total(vehicle))


func _stock(from: Dictionary[String, int]) -> Array[UiItem]:
	var result: Array[UiItem] = []
	for id in from:
		result.append(UiItem.make(id, id, _KINDS[id], "×%d" % from[id]))
	return result


static func _total(from: Dictionary[String, int]) -> int:
	return from.values().reduce(func(sum: int, count: int) -> int: return sum + count, 0)


func _on_transfer(id: String, to_vehicle: bool) -> void:
	var from := bag if to_vehicle else vehicle
	var to := vehicle if to_vehicle else bag
	to[id] = to.get(id, 0) + from[id]
	from.erase(id)
	_show_inventory()


func _on_store_all(category: String) -> void:
	for id: String in bag.keys():
		if category == InventoryTransferPopup.ALL or _KINDS[id] == category:
			_on_transfer(id, true)


# ---- 假的建造 ----

func _show_furniture() -> void:
	var items: Array[UiItem] = []
	for row in _FURNITURE:
		items.append(UiItem.make(row[0], row[1], row[2], "" if row[3] == 0 else ("+%d" % -row[3] if row[3] < 0 else "-%d" % row[3])))
	ui.build.show_items(items, _held)


func _on_furniture_selected(id: String) -> void:
	_held = id
	note("选中 %s：在这里生成预览模型" % id)
	ui.build.show_placing(true)
	ui.build.show_hint("拖动预览模型，再点确认")


func _on_confirm() -> void:
	for row in _FURNITURE:
		if row[0] == _held:
			ui.data.power_used += maxi(0, row[3])
			ui.data.power_max += maxi(0, -row[3])
	_put_down()


func _put_down() -> void:
	_held = ""
	ui.build.page = BuildHUD.Page.CATALOG
	ui.build.show_hint("")
	_show_furniture()


func _on_interact(on: bool) -> void:
	if on:
		bag["罐头"] = bag.get("罐头", 0) + 1
		_target_left = 3.0
		note("拾取罐头")


# ---- 测试按钮 ----

func _build_test_bar() -> void:
	# 挂在 GameUI 里，手指才会分发给这些按钮。
	var bar := GridContainer.new()
	bar.name = "TestBar"
	bar.columns = 3
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(bar)
	ui.move_child(bar, ui.get_node("Popups").get_index())
	bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	bar.position += Vector2(28, -120)
	for pair: Array in [["cruise", "巡航"], ["explore", "搜刮"], ["build", "建造"], ["fuel", "扣油"], ["hull", "扣耐久"], ["hp", "扣血"],
			["roadblock", "路障"], ["storm", "酸雨"], ["bag", "背包"], ["power", "用电"], ["stage", "车等级"]]:
		var button := TouchButton.new()
		button.text = pair[1]
		button.font_size = 22
		button.custom_minimum_size = Vector2(92, 52)
		button.pressed.connect(run.bind(pair[0]))
		bar.add_child(button)
	_log.text = _HELP
	_log.add_theme_font_size_override("font_size", 20)
	_log.add_theme_constant_override("outline_size", 6)
	_log.add_theme_color_override("font_outline_color", Color.BLACK)
	add_child(_log)
	_log.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	_log.position += Vector2(28, -156)


func note(text: String) -> void:
	_log.text = text


static func _action(id: String, text: String, glyph: String, badge: String) -> UiAction:
	var action := UiAction.make(id, text)
	action.glyph = glyph
	action.badge = badge
	return action
