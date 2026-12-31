extends "res://tests/test_case.gd"
## 单独测 scenes/ui 这套界面，不加载游戏：模式切换、数据绑定、手指分发、遮挡面积、两个弹窗。

const SIZE := Vector2(1920, 1080)

var ui: GameUI
var mock: MockGameData


func run() -> void:
	var demo: Node = load("res://scenes/ui/ui_demo.tscn").instantiate()
	tree.root.add_child(demo)
	mock = demo.get_node("Layer/MockGameData")
	ui = mock.ui
	await _frames(3)
	_test_safe_area()
	await _test_modes()
	await _test_binding()
	await _test_track()
	await _test_free_view()
	await _test_compass()
	await _test_fingers()
	await _test_build()
	await _test_event()
	await _test_inventory()
	await _test_skills()
	await _test_key_layout()
	_test_letters()
	demo.free()
	_test_saved_keys()
	await _test_key_page()


func _frames(count := 2) -> void:
	for i in count:
		await tree.process_frame


## 和手机上一样，从系统的触摸事件进来。
func _touch(finger: int, at: Vector2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = finger
	event.position = tree.root.get_final_transform() * at
	event.pressed = down
	tree.root.push_input(event)


func _slide(finger: int, at: Vector2, relative: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = finger
	event.position = tree.root.get_final_transform() * at
	event.relative = relative
	tree.root.push_input(event)


func _tap(at: Vector2) -> void:
	_touch(4, at, true)
	await _frames(1)
	_touch(4, at, false)
	await _frames(2)


func _middle(control: Control) -> Vector2:
	return control.get_global_rect().get_center()


func _test_safe_area() -> void:
	var insets := SafeArea.insets_for(Rect2(120, 0, 2280, 1080), Rect2(0, 0, 2400, 1080), Vector2(2400, 1080))
	_check(insets == Vector4(120, 0, 0, 0), "刘海在左边就只让左边")
	insets = SafeArea.insets_for(Rect2(0, 0, 2700, 1260), Rect2(0, 0, 2800, 1260), Vector2(2400, 1080))
	_check(is_equal_approx(insets.z, 100.0 * 2400.0 / 2800.0), "屏幕像素换算成界面坐标")
	_check(SafeArea.insets_for(Rect2(), Rect2(0, 0, 100, 100), SIZE) == Vector4.ZERO, "取不到安全区就不留边")


func _test_modes() -> void:
	var seen: Array = []
	var allowed: Array = []
	ui.state.mode_changed.connect(func(before: UIStateManager.Mode, now: UIStateManager.Mode) -> void: seen.append([before, now]))
	ui.state.permissions_changed.connect(func(permissions: int) -> void: allowed.append(permissions))
	ui.state.switch_mode(UIStateManager.Mode.EXPLORE)
	_check(ui.explore.visible and not ui.cruise.visible and not ui.build.visible, "切到搜刮只显示搜刮界面")
	_check(seen == [[UIStateManager.Mode.CRUISE, UIStateManager.Mode.EXPLORE]] and ui.state.can(UIStateManager.Permission.COMBAT), "切换时通知镜头和控制器")
	ui.state.switch_mode(UIStateManager.Mode.EXPLORE)
	_check(seen.size() == 1, "切到同一个模式不重复通知")
	ui.state.switch_mode(UIStateManager.Mode.MODAL_POPUP)
	_check(allowed[-1] == 0 and ui.explore.visible, "弹窗时什么都不能操作，下面的界面还在")
	ui.state.switch_mode(UIStateManager.Mode.BUILD)
	_check(ui.state.mode == UIStateManager.Mode.MODAL_POPUP and ui.build.visible, "弹窗开着时换模式，先换下面那层")
	ui.state.close_modal()
	_check(ui.state.mode == UIStateManager.Mode.BUILD, "关掉弹窗回到新的模式")
	ui.state.switch_mode(UIStateManager.Mode.CRUISE)


func _test_binding() -> void:
	var data := ui.data
	data.fuel = 150.0
	_check(data.fuel == 100.0, "数值限制在 0 到 100")
	data.hp = 12.0
	await _frames()
	_check(_bar(ui.build, &"hp")._value == 12.0 and _bar(ui.explore, &"hp")._value == 12.0, "改一次数据，每个界面都跟着变")
	_check(UiTheme.level_color(0.12) == UiTheme.DANGER and UiTheme.level_color(0.4) == UiTheme.WARN and UiTheme.level_color(0.9) == UiTheme.SAFE, "三种状态色")
	var count := [0]
	var counter := func(field: StringName) -> void: count[0] += int(field == &"hp")
	data.changed.connect(counter)
	data.hp = 12.0
	await _frames()
	_check(count[0] == 0, "值没变就不刷新")
	data.changed.disconnect(counter)
	data.power_max = 5
	data.power_used = 7
	await _frames()
	_check("超载" in ui.build.get_node("%PowerText").text, "用电超了会写超载")
	var panel: StyleBox = load("res://scenes/ui/wasteland_theme.tres").get_stylebox("panel", "PanelContainer")
	_check(panel is Plate and panel.from.is_equal_approx(UiTheme.PANEL), "主题和代码里的颜色一致")


func _bar(hud: HudBase, field: StringName) -> StatBar:
	return hud.find_children("*", "Control", true, false).filter(func(node: Node) -> bool: return node is StatBar and node.field == field)[0]


## “正在攒”只在数字变化后出来一会儿，站在车里时一直显示。
func _test_track() -> void:
	mock.run("explore")
	var top := ui.explore.top
	ui.data.track_title = "木工作台"
	ui.data.track_needs = [[null, 1, 8]]
	await _frames()
	_check(top._track.visible, "数字一变就出来")
	top._track_left = 0.01
	await _frames(4)
	_check(not top._track.visible, "过几秒自己淡掉")
	ui.data.track_needs = [[null, 2, 8]]
	await _frames()
	_check(top._track.visible, "又攒了一点，再出来")
	mock.run("build")
	ui.build.top._track_left = 0.0
	await _frames()
	_check(ui.build.top._track.visible, "在车里一直看得见")


func _test_free_view() -> void:
	for command: String in ["cruise", "explore", "build"]:
		mock.run(command)
		ui.explore.set_interact("")
		await _frames()
		var covered := _covered(ui)
		_check(covered < 0.30, "%s 遮挡 %.1f%%" % [command, covered * 100.0])
		var view := ui.get_viewport_rect().size
		for x: float in [0.3, 0.5, 0.65]:
			for y: float in [0.25, 0.4, 0.6]:
				_check(not ui.press(9, view * Vector2(x, y)), "%s 画面中间 %s %s 不挡手指" % [command, x, y])
	# 画面空白处不能有控件把鼠标事件截走。
	var blockers := ui.find_children("*", "Control", true, false).filter(func(node: Control) -> bool: return node.mouse_filter != Control.MOUSE_FILTER_IGNORE)
	_check(blockers.is_empty(), "没有控件偷偷拦截：%s" % [blockers])


## 方位条不和左上、右上的面板重叠。
func _test_compass() -> void:
	mock.run("explore")
	ui.data.bearings = {"home": 0.0, "goal": -40.0}
	ui.data.objective = "捡点树枝和石头"
	await _frames()
	var compass: Compass = ui.explore.get_node("%Compass")
	var solid := ui.explore.top.find_children("*", "PanelContainer", true, false).filter(func(node: Control) -> bool: return node.is_visible_in_tree())
	_check(solid.size() > 2 and solid.all(func(node: Control) -> bool: return not node.get_global_rect().intersects(compass.get_global_rect())), "方位条不和左右两边的面板重叠")


func _test_fingers() -> void:
	mock.run("explore")
	await _frames()
	var view := ui.get_viewport_rect().size
	var before := mock.world_touches
	_touch(0, view * 0.5 + Vector2(0, -120), true)
	_touch(0, view * 0.5 + Vector2(0, -120), false)
	_check(mock.world_touches == before + 1, "点空白处，3D 场景收得到")
	var moves: Array = []
	ui.explore.move_changed.connect(func(direction: Vector2) -> void: moves.append(direction))
	var stick := Vector2(200, view.y - 250)
	_touch(0, stick, true)
	_slide(0, stick + Vector2(0, -StickArea.RADIUS), Vector2(0, -StickArea.RADIUS))
	_touch(1, _middle(ui.explore.attack_button()), true)
	_check(moves[-1].is_equal_approx(Vector2(0, 1)) and ui.explore.attack_button().is_held(), "一手推摇杆一手攻击")
	_check(mock.world_touches == before + 1, "按到按钮的手指不会漏到 3D")
	ui.state.switch_mode(UIStateManager.Mode.CRUISE)
	_check(not ui.explore.attack_button().is_held() and moves[-1] == Vector2.ZERO, "换模式时按着的键全部松开")
	_touch(0, stick, false)
	_touch(1, stick, false)
	ui.cruise.pedals = CruiseHUD.Pedals.TOGGLE
	await _frames()
	await _tap(_middle(ui.cruise.pedal_button("gas")))
	_check(ui.cruise.is_pedal_on("gas"), "点一下加速，松手还在加速")
	await _tap(_middle(ui.cruise.pedal_button("brake")))
	_check(ui.cruise.is_pedal_on("brake") and not ui.cruise.is_pedal_on("gas"), "刹车和加速只能开一个")
	await _tap(_middle(ui.cruise.get_node("%Parking")))
	_check(ui.state.mode == UIStateManager.Mode.EXPLORE, "点停车搜刮")
	var torch := []
	ui.explore.flashlight_toggled.connect(func(on: bool) -> void: torch.append(on))
	await _tap(_middle(ui.explore.light_button()))
	await _tap(_middle(ui.explore.light_button()))
	_check(torch == [true, false], "手电筒开了又关")
	await _tap(_middle(ui.explore.bar.slot(1)))
	_check(ui.explore.bar.slot(1).active and not ui.explore.bar.slot(0).active, "点快捷栏第二格就换过去")
	_check(ui.explore.bar.slot_at(_middle(ui.explore.bar.slot(6))) == 6 and ui.explore.bar.slot_at(view * 0.5) == -1, "知道手指在哪一格上")
	_check(absf(_middle(ui.explore.bar.slot(3)).x + _middle(ui.explore.bar.slot(4)).x - view.x) < 80.0, "八格差不多在屏幕中间")
	await _test_rows(ui.explore.bar)
	var keys: Array[Control] = [ui.explore.attack_button(), ui.explore.jump_button(), ui.explore.light_button(), ui.explore.find_button("bag"), ui.explore.bar.slot(0), ui.explore.bar.slot(7)]
	for i in keys.size():
		for j in i:
			_check(not keys[i].get_global_rect().intersects(keys[j].get_global_rect()), "底下的按键不叠在一起：%s %s" % [keys[i].name, keys[j].name])
	mock._target_left = -0.5
	await _frames()
	_check(ui.explore.interact_button().is_visible_in_tree() and ui.explore.interact_button().text == "拾取 罐头", "靠近东西才出现拾取按钮")
	var cans: int = mock.bag["罐头"]
	await _tap(_middle(ui.explore.interact_button()))
	_check(mock.bag["罐头"] == cans + 1 and not ui.explore.interact_button().is_visible_in_tree(), "拾取完按钮消失")


func _test_build() -> void:
	mock.run("build")
	await _frames()
	var chosen: Array = []
	ui.build.furniture_selected.connect(func(id: String) -> void: chosen.append(id))
	for pair in BuildHUD.CATEGORIES:
		await _tap(_middle(ui.build.tab_button(pair[0])))
		_check(ui.build.category() == pair[0] and not ui.build.item_view().items.is_empty() \
			and ui.build.item_view().items.all(func(item: UiItem) -> bool: return item.category == pair[0]), "分类 " + pair[1])
	await _tap(_middle(ui.build.tab_button("survive")))
	# 横着拖是滚动，不是选中。
	var strip := _middle(ui.build.item_view())
	_touch(2, strip, true)
	for i in 5:
		_slide(2, strip - Vector2(60 * (i + 1), 0), Vector2(-60, 0))
		await _frames(1)
	_touch(2, strip - Vector2(300, 0), false)
	_check(chosen.is_empty() and ui.build.item_view()._scroll > 20.0, "横着拖是滚动")
	_check(not ui.build.get_node("%PlaceButtons").visible, "没拿东西时不显示三个按钮")
	var detail := BuildHUD.Detail.new()
	for pair: Array in [["拆下", true], ["升级", false]]:
		detail.undo = pair[0]
		detail.undo_removes = pair[1]
		ui.build.show_detail(detail)
		_check((ui.build.named_button("undo").look == TouchButton.Look.DANGER) == pair[1], "只有拆东西的键是红的：" + pair[0])
	# 左上角标出选中的那件缺什么。
	var home := StockBoard.Home.new()
	home.title = "能住人"
	home.goal = 30
	home.room = 80
	ui.build.show_stock(home, [[null, "木头", 12], [null, "废铁", 7], [null, "零件", 9]])
	detail.needs = [[null, "废铁", 7, 24], [null, "零件", 6, 6]]
	ui.build.show_detail(detail)
	await _frames()
	_check(ui.build.stock_board().is_visible_in_tree() and ui.build.stock_board().short_names() == ["废铁"], "左上角只标出不够的材料")
	ui.build.show_detail(null)
	_check(ui.build.stock_board().short_names().is_empty(), "没选中东西就不标")
	ui.build.item_view()._speed = 0.0
	await _tap(ui.build.item_view().reveal("toilet"))
	_check(chosen == ["toilet"] and ui.build.page == BuildHUD.Page.PLACING and ui.build.named_button("confirm").is_visible_in_tree(), "点一下选中，出现三个按钮")
	await _tap(_middle(ui.build.named_button("remove")))
	_check(ui.build.page == BuildHUD.Page.CATALOG, "取消后回到选择栏")
	# 往上拖出栏外，直接拿起来。
	var bed := ui.build.item_view().reveal("bed")
	_touch(2, bed, true)
	_slide(2, bed - Vector2(0, 300), Vector2(0, -300))
	_touch(2, bed - Vector2(0, 300), false)
	await _frames()
	_check(chosen == ["toilet", "bed"], "往上拖出来也算选中")
	var used := ui.data.power_used
	mock._on_furniture_selected("kitchen")
	await _frames()
	await _tap(_middle(ui.build.named_button("confirm")))
	_check(ui.data.power_used == used + 1, "确认放置")


func _test_event() -> void:
	mock.run("cruise")
	ui.data.hull = 80.0
	mock.run("roadblock")
	await _frames()
	_check(ui.state.mode == UIStateManager.Mode.MODAL_POPUP and ui.event_popup.button(2).visible and not ui.event_popup.button(3).visible, "三个选择的事件卡片")
	var before := mock.world_touches
	await _tap(Vector2(20, 500))
	_check(mock.world_touches == before, "弹窗开着时点不到后面")
	await _tap(_middle(ui.event_popup.button(0)))
	_check(not ui.event_popup.visible and ui.data.hull == 60.0 and ui.state.mode == UIStateManager.Mode.CRUISE, "选完执行回调并关闭")
	mock.run("roadblock")
	await _frames()
	await _tap(_middle(ui.event_popup.button(1)))
	_check(ui.state.mode == UIStateManager.Mode.EXPLORE, "回调里能切换模式")
	ui.event_popup.open("a", "一", "", [["继续", func() -> void: ui.event_popup.open("b", "二", "", [["好"]])]])
	await _frames()
	await _tap(_middle(ui.event_popup.button(0)))
	_check(ui.event_popup.visible and ui.event_popup.event_id == "b", "回调里能接着弹下一张")
	await _tap(_middle(ui.event_popup.button(0)))
	_check(not ui.event_popup.visible, "没有回调的按钮只是关闭")


func _test_inventory() -> void:
	mock.run("bag")
	await _frames()
	var popup := ui.inventory_popup
	var steel: int = mock.vehicle["钢铁"]
	await _tap(popup.item_view(false).reveal("钢铁"))
	_check(not mock.bag.has("钢铁") and mock.vehicle["钢铁"] == steel + 12, "点一下整组存进车里")
	await _tap(popup.item_view(true).reveal("布料"))
	_check(mock.bag.get("布料") == 15, "点一下拿回背包")
	await _tap(_middle(popup.tab_button("food")))
	_check(popup.item_view(false).items.size() == 1 and popup.item_view(true).items.size() == 1, "按分类筛选")
	await _tap(_middle(popup.store_all_button()))
	_check(not mock.bag.has("罐头") and mock.bag.has("木头"), "筛选时只存这一类")
	await _tap(_middle(popup.tab_button("")))
	await _tap(_middle(popup.store_all_button()))
	_check(mock.bag.is_empty() and popup.store_all_button().disabled, "一键全部存入")
	await _tap(_middle(popup.close_button()))
	_check(not popup.visible and ui.state.mode == UIStateManager.Mode.EXPLORE, "关掉回到原来的模式")
	for command: String in ["fuel", "hull", "hp", "power", "stage", "storm", "cruise", "explore", "build"]:
		mock.run(command)
	await _frames()


## 快捷格有两排：点箭头翻过去；手上换到另一排的东西，或者叫到另一排的工具，自己翻过去。
func _test_rows(bar: Hotbar) -> void:
	await _tap(_middle(bar.flip_button()))
	_check(bar.row == 1 and bar.slot(8) != null and bar.slot(0) == null and bar.flip_button().active, "箭头翻到第二排，手上那件在另一排时箭头亮着")
	_check(bar.slot_at(_middle(bar.slot(10))) == 10, "第二排接着数")
	var items := bar._items.duplicate()
	bar.show_slots(items, 1)
	_check(bar.row == 1, "玩家自己翻过去的不会被拉回来")
	bar.show_slots(items, 2)
	_check(bar.row == 0 and bar.slot(2).active, "换了手上的东西就翻回那一排")
	items[9] = UiItem.make("tool:axe", "斧头")
	bar.show_slots(items, 2, 9)
	_check(bar.row == 1, "该换的工具在第二排就翻过去")
	await _tap(_middle(bar.flip_button()))
	bar.show_slots(items, 1)
	bar.show_row(0)
	bar.hover(_middle(bar.flip_button()))
	await _frames(24)
	bar.hover(null)
	_check(bar.row == 1, "拎着东西停在箭头上会翻排")
	bar.show_row(0)


## 技能键：学会一个出现一个，冷却时写着还剩几秒，默认位置谁也不压谁。
func _test_skills() -> void:
	ui.event_popup.close()
	mock.run("explore")
	var hud := ui.explore
	var dash := UiSkill.make("dash", "急闪")
	var stomp := UiSkill.make("stomp", "震开")
	var brace := UiSkill.make("brace", "硬撑")
	var shown := func() -> Array: return ["dash", "stomp", "brace"].filter(func(id: String) -> bool: return hud.skill_button(id).is_visible_in_tree())
	_check(shown.call() == [], "一个都没学会，什么都不多")
	hud.set_skills([dash])
	_check(shown.call() == ["dash"], "学会急闪只出现急闪")
	hud.set_skills([dash, stomp, brace])
	hud.set_extra([UiAction.make("drive", "开车")])
	await _frames()
	_check(shown.call() == ["dash", "stomp", "brace"], "三个都学会")
	var groups := hud._key_groups()
	for i in groups.size():
		for other in groups.slice(i + 1):
			_check(not groups[i].presses(other, hud.size), "默认位置“%s”不压“%s”" % [groups[i].title, other.title])
	var pressed: Array = []
	hud.skill_pressed.connect(func(id: String) -> void: pressed.append(id))
	stomp.left = 30.2
	stomp.wait = 40.0
	brace.running = 8.0
	brace.seconds = 8.0
	brace.left = 300.0
	brace.wait = 300.0
	hud.set_skills([dash, stomp, brace])
	_check(hud.skill_button("dash")._count == "" and hud.skill_button("stomp")._count == "31" and is_equal_approx(hud.skill_button("stomp")._ratio, 0.245), "冷却写着还剩几秒，圈转到相应的地方")
	_check(hud.skill_button("brace")._count == "8" and hud.skill_button("brace")._ratio == 1.0, "生效时先数生效的那几秒")
	brace.running = 0.0
	brace.left = 292.0
	hud.set_skills([dash, stomp, brace])
	_check(hud.skill_button("brace")._count == "4:52", "过后接着数冷却，长的写成几分几秒")
	for id: String in ["dash", "stomp", "brace"]:
		await _tap(hud.skill_button(id).get_global_rect().get_center())
	_check(pressed == ["dash", "stomp", "brace"], "没好的也按得下去，由外面说为什么：%s" % [pressed])
	hud.set_skills([])
	hud.set_extra([])
	await _frames()
	_check(shown.call() == [], "站到炮台后面全收起来")


## 挪过、放大过的键：不出屏幕，换一台宽窄不同的手机还在手边，没动过的和场景里一样。
func _test_key_layout() -> void:
	var layout := TouchLayout.new()
	ui.event_popup.close()
	mock.run("explore")
	await _frames()
	var hud := ui.explore
	var before := {}
	for group: Control in [hud.attack_button(), hud.jump_button(), hud.bar, hud.light_button()]:
		before[group] = group.get_global_rect()
	ui.follow_keys(layout)
	await _frames()
	_check(before.keys().all(func(node: Control) -> bool: return node.get_global_rect().is_equal_approx(before[node])), "没调过就和原来一样")
	var area := hud.size
	layout.move("attack", Vector2(area.x - 300.0, area.y - 400.0), area)
	layout.set_size("attack", 1.5)
	var attack := hud.attack_button().get_global_rect()
	_check(attack.get_center().is_equal_approx(hud.global_position + area - Vector2(300, 400)) and is_equal_approx(attack.size.x, 232.0 * 1.5), "挪到哪就在哪，放大以后中心不动：%s" % attack)
	var pressed: Array = []
	hud.attack_changed.connect(func(on: bool) -> void: pressed.append(on))
	await _tap(attack.position + Vector2(12, attack.size.y * 0.5))
	_check(pressed == [true, false], "放大出来的边上也按得到")
	_check(ui.build.get_node("%Confirm").get_global_rect().is_equal_approx(attack), "摆东西的“放下”跟着攻击键走")
	# 往四个角外面拖，都停在屏幕里，也不挡上边。
	for corner: Vector2 in [Vector2(-900, -900), Vector2(9000, -900), Vector2(-900, 9000), Vector2(9000, 9000)]:
		for id: String in ["attack", "jump", "bar", "interact", "extra", "dash", "stomp", "brace"]:
			layout.move(id, corner, area)
			layout.set_size(id, TouchLayout.LARGEST)
		await _frames(1)
		for group in hud.key_groups():
			var box := group.box(area)
			_check(box.position.x >= -0.5 and box.position.y >= TouchLayout.TOP - 0.5 and box.end.x <= area.x + 0.5 and box.end.y <= area.y + 0.5, "%s不出边：%s" % [group.title, box])
	layout.reset()
	await _frames()
	_check(before.keys().all(func(node: Control) -> bool: return node.get_global_rect().is_equal_approx(before[node])), "恢复默认就回到原来的样子")
	# 右下角的键记的是离右下角多远。
	layout.move("jump", Vector2(1700, 900), Vector2(1864, 1040))
	_check(layout.spot("jump", Vector2.ZERO, Vector2(2300, 1040)) == Vector2(2136, 900), "屏幕变宽，键还贴着右边")
	layout.move("bar", Vector2(932, 1040), Vector2(1864, 1040))
	_check(layout.spot("bar", Vector2.ZERO, Vector2(2300, 1040)) == Vector2(1150, 1040), "中间的还在中间")
	ui.follow_keys(TouchLayout.new())


## 设置存得住，坏掉的不影响别的。
func _test_saved_keys() -> void:
	Comfort.keys.move("attack", Vector2(1500, 700), Vector2(1864, 1040))
	Comfort.keys.set_size("bar", 0.9)
	Comfort.look_speed = 1.4
	var saved: Dictionary = JSON.parse_string(JSON.stringify(Comfort.to_dict()))
	Comfort.load_dict({})
	_check(Comfort.keys.is_default() and Comfort.look_speed == 1.0 and Comfort.shaking, "老版本的设置里没有这几样，就用默认")
	Comfort.load_dict(saved)
	_check(Comfort.keys.spot("attack", Vector2.ZERO, Vector2(1864, 1040)).is_equal_approx(Vector2(1500, 700)) and is_equal_approx(Comfort.keys.size_of("bar"), 0.9) and is_equal_approx(Comfort.look_speed, 1.4), "存了再读一样")
	Comfort.load_dict({"look": "坏的", "keys": {"attack": {"side": [1, "x"], "gap": [0, 0], "size": 50}, "jump": 3}})
	_check(not Comfort.keys.is_moved("attack") and Comfort.keys.size_of("attack") == TouchLayout.LARGEST and Comfort.look_speed == 1.0, "坏掉的当作没调过")
	Comfort.load_dict({})
	var controls := TouchControls.new()
	controls.turn(Vector2(100, 0))
	var normal := controls.take_look().x
	Comfort.look_speed = 2.0
	controls.turn(Vector2(100, 0))
	_check(is_equal_approx(controls.take_look().x, normal * 2.0), "视角调快一倍就转快一倍")
	controls.free()
	Comfort.load_dict({})


## 真的游戏里：升到了等级键才出来，按下去开始转圈，变成丧尸全收起来。
func _try_skills(game: RefCounted) -> void:
	var hud: Hud = game.main.hud
	var state: GameState = game.main.state
	_check(["dash", "stomp", "brace"].all(func(id: String) -> bool: return not hud.button("skill:" + id).is_visible_in_tree()), "刚开局没有技能键")
	state.extra_xp = Hero.LEVELS[Skills.ALL["stomp"]["level"] - 1]
	await _frames()
	_check(hud.button("skill:dash").is_visible_in_tree() and hud.button("skill:stomp").is_visible_in_tree() and not hud.button("skill:brace").is_visible_in_tree(), "8 级有两个键")
	await game._tap(hud.button("skill:stomp"))
	await _frames()
	_check(state.skills.left("stomp") > 0.0 and hud.button("skill:stomp")._count != "" and hud.button("skill:dash")._count == "", "按一下震开就放出来，键上开始数冷却")
	_check(range(1, Hero.LEVELS.size() + 1).all(func(level: int) -> bool: return "、".join(Skills.learns(level) + Array(Gear.learns(level).map(Gear.name_of), TYPE_STRING, "", null)).length() <= 18), "装备页那行“几级学会”一行写得下")
	await game._seconds(1.5)
	await game._tap(hud.button("skill:dash"))
	await _frames()
	_check(state.skills.left("dash") > 0.0 and hud.button("skill:dash")._count == str(int(Skills.ALL["dash"]["wait"])), "急闪也按得出来：%s" % hud.button("skill:dash")._count)
	state.is_zombie = true
	await _frames()
	_check(not hud.button("skill:dash").is_visible_in_tree(), "变成丧尸就没有技能键")
	state.is_zombie = false
	state.skills.rest()
	state.extra_xp = 0
	await game._seconds(1.0)


## 在真的游戏里走一遍：标题页进去调，背包页也能进去，调完马上生效，重开还在。
func _test_key_page() -> void:
	var game: RefCounted = load("res://tests/game_test.gd").new()
	game.tree = tree
	await game._start_game(true)
	var hud: Hud = game.main.hud
	var page := hud.key_page
	var at := range(5).filter(func(i: int) -> bool: return hud.dialog_button(i).visible and hud.dialog_text(i) == "调按键")
	_check(at.size() == 1, "标题页有“调按键”")
	await game._tap(hud.dialog_button(at[0]))
	_check(page.visible and hud.is_blocking() and page.button("larger").disabled, "打开了，还没选键不能放大")
	await _pull(game, page.box_of("attack").get_center(), Vector2(-150, -120))
	var moved := page.box_of("attack")
	_check(page.chosen() == "attack" and Comfort.keys.is_moved("attack"), "拖着挪")
	await game._tap(page.button("larger"))
	_check(page.box_of("attack").size.x > moved.size.x and page.box_of("attack").get_center().is_equal_approx(moved.get_center()), "放大")
	await game._tap(page.button("faster"))
	_check(is_equal_approx(Comfort.look_speed, 1.1), "视角调快一格")
	await game._tap(page.button("reset"))
	_check(Comfort.keys.is_default() and Comfort.look_speed == 1.0, "恢复默认")
	await game._tap(page.button("reset"))
	_check(Comfort.keys.is_moved("attack") and is_equal_approx(Comfort.look_speed, 1.1), "按错了还能撤销")
	var wanted := page.box_of("attack")
	await game._tap(page.button("done"))
	_check(not page.visible and hud.dialog_button(0).is_visible_in_tree(), "调完回到标题页")
	await game._tap(hud.dialog_button(0))
	await game._seconds(0.5)
	_check(hud.button("attack").get_global_rect().is_equal_approx(wanted), "游戏里的攻击键就在调好的地方：%s，要 %s" % [hud.button("attack").get_global_rect(), wanted])
	await _try_skills(game)
	# 游戏里从背包进去，在空白处划动能试视角。
	await game._menu("bag")
	await game._tap(hud.bag_panel.keys_button())
	_check(page.visible and not hud.bag_panel.visible, "背包右上角也能进来")
	var yaw: float = game.main.player.view_yaw()
	await _pull(game, Vector2(900, 500), Vector2(200, 0))
	_check(absf(angle_difference(game.main.player.view_yaw(), yaw)) > 0.3, "空白处划动转视角")
	await game._tap(page.button("ride"))
	await _pull(game, page.box_of("gas").get_center(), Vector2(0, -90))
	_check(Comfort.keys.is_moved("gas"), "开车的键也能挪")
	await game._tap(page.button("done"))
	_check(not hud.is_blocking(), "调完接着玩")
	Comfort.load_dict({})
	await game._start_game(true)
	_check(Comfort.keys.is_moved("attack") and Comfort.keys.is_moved("gas") and is_equal_approx(Comfort.look_speed, 1.1), "关掉再开还在")
	SaveFile.new(game.main._settings_path()).erase()
	Comfort.load_dict({})
	game._stop_game()
	checks += game.checks
	failures += game.failures


func _pull(game: RefCounted, from: Vector2, by: Vector2) -> void:
	game._press(7, from)
	for i in 4:
		game._drag(7, from + by * (i + 1) / 4.0, by / 4.0)
		await game._frame()
	game._lift(7)
	await game._frame()


## 字体是裁剪过的，新文案用到没有的字会变成方块。
func _test_letters() -> void:
	var font: Font = load("res://assets/fonts/NotoSansSC-subset.otf")
	var missing := {}
	for folder: String in ["res://scripts/ui", "res://scripts/panels", "res://scripts/game", "res://scripts/core", "res://scripts/world", "res://scripts/art", "res://scenes/ui"]:
		for file in DirAccess.get_files_at(folder):
			if not file.get_extension() in ["gd", "tscn"]:
				continue
			for line in FileAccess.get_file_as_string(folder.path_join(file)).split("\n"):
				if line.strip_edges().begins_with("#"):
					continue
				for letter in line.get_slice(" ## ", 0):
					if letter.unicode_at(0) > 127 and not font.has_char(letter.unicode_at(0)):
						missing[letter] = file
	_check(missing.is_empty(), "字体里没有这些字：%s" % missing)
