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
	await _test_threats()
	await _test_fingers()
	await _test_build()
	await _test_event()
	await _test_inventory()
	_test_letters()
	demo.free()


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
	_check(panel is CutBox and panel.from.is_equal_approx(UiTheme.PANEL), "主题和代码里的颜色一致")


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


func _hit(way: Vector2, fresh := 1.0, fence := false) -> ThreatMarks.Hit:
	var hit := ThreatMarks.Hit.new()
	hit.way = way
	hit.fresh = fresh
	hit.fence = fence
	return hit


## 谁在打车：画面外的用箭头，同方向合成一个，最多四个，不挡按键。
func _test_threats() -> void:
	var one := ThreatMarks.merge([_hit(Vector2.RIGHT, 0.4, true), _hit(Vector2.RIGHT.rotated(0.2), 0.9)])
	_check(one.size() == 1 and is_equal_approx(one[0].fresh, 0.9) and not one[0].fence, "同一方向合成一个，按最近一次的深浅，打车盖过啃护栏")
	_check(ThreatMarks.merge([_hit(Vector2.RIGHT, 1.0, true)])[0].fence, "只啃护栏的是橙色")
	var ring: Array[ThreatMarks.Hit] = []
	for i in 8:
		ring.append(_hit(Vector2.RIGHT.rotated(TAU * i / 8.0), 0.2 + 0.1 * i))
	var most := ThreatMarks.merge(ring)
	_check(most.size() == ThreatMarks.MOST and is_equal_approx(most[-1].fresh, 0.6), "最多四个，留最新的")

	mock.run("explore")
	await _frames()
	var marks := ThreatMarks.new()
	ui.add_child(marks)
	marks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var seen := _hit(Vector2.UP)
	seen.seen = true
	marks.show_hits([seen, _hit(Vector2.LEFT)])
	_check(marks.marks().size() == 1 and marks.arrows().size() == 1, "画面里的画红标，画面外的画箭头")
	marks.show_hits([])
	_check(marks.marks().is_empty() and marks.arrows().is_empty(), "没有人打就什么都不画")
	var corner := Vector2(ui.explore.stick.global_position.x, ui.explore.stick.get_global_rect().end.y)
	var stick := Rect2(corner + Vector2(30, -30 - StickArea.RADIUS * 2.0), Vector2.ONE * StickArea.RADIUS * 2.0)
	for hud: Control in [ui.explore, ui.cruise]:
		mock.run("explore" if hud == ui.explore else "cruise")
		await _frames()
		var solid: Array[Rect2] = [Rect2(marks.size * 0.5, Vector2.ZERO).grow(60.0)]
		for node in hud.find_children("*", "Control", true, false):
			if node is UiTouchable and not node is StickArea and node.is_visible_in_tree():
				solid.append(node.get_global_rect())
		if hud == ui.explore:
			solid.append(stick)
		var bad := {}
		for degree in range(0, 360, 3):
			var arrow := Rect2(marks.arrow_spot(Vector2.from_angle(deg_to_rad(degree))), Vector2.ZERO).grow(34.0)
			for rect in solid:
				if rect.intersects(arrow):
					bad[degree] = rect
		_check(bad.is_empty(), "%s的箭头不挡按键、摇杆和准星：%s" % [hud.name, bad])
	marks.free()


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
	for command: String in ["fuel", "hull", "hp", "threat", "power", "stage", "storm", "cruise", "explore", "build"]:
		mock.run(command)
	await _frames()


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
