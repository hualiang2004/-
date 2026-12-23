class_name Hud
extends CanvasLayer
## 把游戏状态翻译给 GameUI：往 UiData 写数值，决定三个 HUD 上各放哪些按钮，再把点击转成 action_pressed。
## 地图、标题、黑屏、血条这些只有本游戏才有的东西也在这里。三个 HUD 和弹窗的样子在 scenes/ui。

signal action_pressed(id: String)
signal flashlight_toggled(on: bool)
## 背包和车载箱对倒，见 InventoryTransferPopup。
signal transfer_requested(prop: String, to_vehicle: bool)
signal store_all_requested(category: String)

const _TOAST_SECONDS := 3.6
const _PANEL := UiTheme.PANEL
const _BAR_WIDTH := 242.0
const _STAGES: Dictionary[String, UiData.VehicleStage] = {
	"taxi": UiData.VehicleStage.SEDAN, "van": UiData.VehicleStage.VAN, "fire": UiData.VehicleStage.RV}
## 自动巡航时点了加速、刹车，车速是平常的几倍。
const _FAST := 1.6
## 离屏幕边缘多近就算在画面外。
const _EDGE := 24.0
## 头顶的高度是胸口的几倍，见 Zombie.chest()。
const _HEAD := 2.06
const _SLOW := 0.4

@export var controls: TouchControls

var ui: GameUI
var build_panel: BuildPanel
var workshop_panel: WorkshopPanel
var forge_panel: ForgePanel
var factory_panel: FactoryPanel
var bag_panel: BagPanel
var map_panel: MapPanel
var tech_panel: TechPanel
## 正在拆的东西砸了几成。
var salvage_ratio := 0.0

var _ui := TouchUi.new()
var _root := Control.new()
## 走动时才显示的零碎：提示、血条、方位标；打开整屏界面时一起隐藏。
var _walking := Control.new()
var _safe := SafeArea.new()
var _dialog := ColorRect.new()
var _fade := ColorRect.new()

var _bars_layer := Control.new()
var _foe_bars: Array[Array] = []
## 指出谁在打车，和血条一起显示、一起隐藏。
var threat_marks := ThreatMarks.new()
var _toast: Label
var _toast_left := 0.0
var _alert: Label
var _alert_left := 0.0
## 分解机正在做什么，下面跟着刚做出来的东西。
var _work: Label
var _work_bar: Panel
var _feed: Array[Label] = []
var _feed_lines: Array[Dictionary] = []
var _marker := Control.new()
var _marker_text: Label
var _dialog_title: Label
var _dialog_text: Label
var _dialog_buttons: Array[Label] = []
var _dialog_actions: Array[Callable] = []
var _hurt := ColorRect.new()
var _hurt_left := 0.0
## 下车以后用 ExploreHUD 里的摇杆，在车里走动和打方向时用这个。
var _stick := StickArea.new()

## “停车搜刮”和“车内管理”现在代表哪个操作。
var _parking_id := ""
var _cabin_id := ""
## 浮动按钮现在代表什么：context 上车、对话；attack 按住拆东西。
var _interact_id := ""
var _held_interact := ""
var _can_upgrade := true
## 有几个节点的材料已经攒够。
var _ready_nodes := 0
var _camp_text := ""
var _camp_urgent := false


func _ready() -> void:
	add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_hurt)
	_hurt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hurt.color = Color(0.7, 0.05, 0.02, 0.0)
	_root.add_child(_bars_layer)
	_bars_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bars_layer.draw.connect(_draw_foe_bars)
	_bars_layer.add_child(threat_marks)
	threat_marks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_walking)
	_walking.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stick.passive = true
	_stick.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_walking.add_child(_stick)
	_stick.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_walking.add_child(_safe)
	_build_notes()
	_build_marker()

	# 左右两栏和整屏的界面也避开刘海。
	var pages := SafeArea.new()
	pages.margin = Vector2.ZERO
	_root.add_child(pages)
	workshop_panel = WorkshopPanel.new()
	pages.add_child(workshop_panel)
	forge_panel = ForgePanel.new()
	pages.add_child(forge_panel)
	factory_panel = FactoryPanel.new()
	pages.add_child(factory_panel)
	bag_panel = BagPanel.new()
	pages.add_child(bag_panel)
	map_panel = MapPanel.new()
	pages.add_child(map_panel)
	tech_panel = TechPanel.new()
	pages.add_child(tech_panel)

	ui = load("res://scenes/ui/game_ui.tscn").instantiate()
	# 手指统一由 TouchControls 分发。
	ui.handle_input = false
	_root.add_child(ui)
	build_panel = BuildPanel.new(ui.build)
	_connect_ui()

	_build_dialog()
	_root.add_child(_fade)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	set_fade(0.0)


func _connect_ui() -> void:
	ui.explore.stick.passive = true
	ui.cruise.parking_pressed.connect(func() -> void: action_pressed.emit(_parking_id))
	ui.cruise.cabin_pressed.connect(func() -> void: action_pressed.emit(_cabin_id))
	ui.explore.bag_pressed.connect(action_pressed.emit.bind("bag"))
	ui.explore.flashlight_toggled.connect(flashlight_toggled.emit)
	ui.explore.interact_changed.connect(func(on: bool) -> void:
		_held_interact = _interact_id if on else ""
		if on and _interact_id == "context":
			action_pressed.emit("context"))
	ui.inventory_popup.transfer_requested.connect(transfer_requested.emit)
	ui.inventory_popup.store_all_requested.connect(store_all_requested.emit)
	for hud: HudBase in [ui.cruise, ui.explore, ui.build]:
		hud.action_pressed.connect(func(id: String) -> void:
			# 改造界面顶上的几个按钮归 BuildPanel 管。
			if not build_panel.visible:
				Sounds.play("tap", -12.0)
				action_pressed.emit(id))


func _process(delta: float) -> void:
	var page_open := map_panel.visible or tech_panel.visible or _dialog.visible or workshop_panel.visible or forge_panel.visible or factory_panel.visible or bag_panel.visible
	ui.huds_visible = not page_open
	_walking.visible = not (page_open or build_panel.visible or ui.state.mode == UIStateManager.Mode.MODAL_POPUP)
	_bars_layer.visible = _walking.visible
	_show_feed(delta)
	_toast_left -= delta
	_toast.visible = _toast_left > 0.0
	_toast.modulate.a = clampf(_toast_left * 2.0, 0.0, 1.0)
	_alert_left -= delta
	_alert.visible = _alert_left > 0.0
	_alert.modulate.a = clampf(_alert_left * 1.5, 0.0, 1.0)
	_hurt_left = maxf(0.0, _hurt_left - delta * 2.0)
	_hurt.color.a = _hurt_left * 0.35

	var own := ui.state.base_mode != UIStateManager.Mode.EXPLORE
	_stick.visible = own and controls.is_stick_active()
	var stick := _stick if own else ui.explore.stick
	if controls.is_stick_active():
		stick.show_at(controls.stick_center, controls.get_move())
	else:
		stick.rest()


# ---- 手指 ----

## 触发手指位置上的按钮，返回是否按到了按钮。
func press_at(at: Vector2, finger := 0) -> bool:
	if _fade.visible:
		return false
	return _dialog.visible and _ui.press_at(at) or ui.press(finger, at) or _ui.press_at(at) \
		or workshop_panel.press_at(at) or forge_panel.press_at(at) or factory_panel.press_at(at) or bag_panel.press_at(at) \
		or map_panel.press_at(at) or tech_panel.press_at(at)


func drag(finger: int, at: Vector2, relative: Vector2) -> void:
	ui.drag(finger, at, relative)


func release(finger: int) -> void:
	ui.release(finger)


func release_all() -> void:
	ui.release_all()


## 油门 gas、刹车 brake 正被踩着。
func is_held(id: String) -> bool:
	return ui.cruise.is_visible_in_tree() and ui.cruise.is_pedal_on(id)


## 攻击键正被按着，或者按着浮动的“拆”按钮。
func is_attacking() -> bool:
	return ui.explore.attack_button().is_held() or _held_interact == "attack" and ui.explore.interact_button().is_held()


## 自动巡航时，玩家用加速、刹车开关选的车速倍数。
func cruise_pace() -> float:
	if ui.cruise.pedals != CruiseHUD.Pedals.TOGGLE:
		return 1.0
	return _FAST if ui.cruise.is_pedal_on("gas") else (_SLOW if ui.cruise.is_pedal_on("brake") else 1.0)


## 按操作编号找现在代表它的按钮，没有返回 null。
func button(id: String) -> TouchButton:
	if ui.cruise.visible:
		if id == _parking_id:
			return ui.cruise.get_node("%Parking")
		if id == _cabin_id:
			return ui.cruise.get_node("%Cabin")
	match id:
		"gas", "brake":
			return ui.cruise.pedal_button(id)
		"attack":
			return ui.explore.attack_button()
		"context":
			return ui.explore.interact_button()
		"bag":
			if ui.explore.visible:
				return ui.explore.bag_button()
	return ui.find_button(id)


## 对话框第几个按钮，标题画面也算。
func dialog_button(index: int) -> Control:
	return _dialog_buttons[index].get_parent() if _dialog.visible else ui.event_popup.button(index)


func dialog_text(index: int) -> String:
	return _dialog_buttons[index].text if _dialog.visible else ui.event_popup.button(index).text


# ---- 显示 ----

func set_fade(alpha: float) -> void:
	_fade.color = Color(0, 0, 0, alpha)
	_fade.visible = alpha > 0.0


func show_status(state: GameState, stats: String) -> void:
	var data := ui.data
	data.fuel = state.fuel / state.build.tank() * 100.0
	data.hull = state.car_health / maxf(1.0, state.build.durability()) * 100.0
	data.hp = state.health / maxf(1.0, state.max_health()) * 100.0
	data.hunger = state.food
	data.infection = state.infection if state.infection > 0.0 else -1.0
	data.power_used = state.build.power_used()
	data.power_max = state.build.power_supply()
	data.vehicle_stage = _STAGES[state.build.body] if state.build.is_home() else UiData.VehicleStage.NONE
	data.clock = state.clock.text()
	var factory := state.factory
	var lines: Array[String] = ["背着 %d/%d" % [state.bag.size(), state.bag_size()]]
	if state.lit.has("turret"):
		lines[0] = "弹药 %d   " % state.supplies["ammo"] + lines[0]
	if state.lit.has("grinder"):
		lines[0] += "   待分解 %d/%d" % [factory.trunk_count(), state.build.trunk()]
	var stock: Array[String] = []
	for material: String in ["wood", "stone", "scrap", "steel"]:
		if material != "steel" or state.lit.has("furnace"):
			stock.append("%s %d" % [Catalog.MATERIALS[material], state.build.materials[material]])
	lines.append("  ".join(stock))
	if stats != "":
		lines.append(stats)
	data.supplies = "\n".join(lines)
	ui.explore.show_car_bars(state.build.stage != CarBuild.Stage.PARTS)
	var working := factory.jobs.has("grinder")
	_work.get_parent().visible = working
	if working:
		_work.text = "分解%s" % Props.ALL[factory.jobs["grinder"]["item"]]["name"]
		_work_bar.size.x = maxf(6.0, _BAR_WIDTH * factory.progress("grinder"))

	_can_upgrade = state.lit.has("train") and state.hero.can_upgrade_any()
	_ready_nodes = Tech.ready_count(state)
	ui.explore.set_bag("!" if _can_upgrade else "")
	# 第一格是手上的武器，第二格是点一下就换上的那把。
	var weapon := state.weapon()
	var held := Icons.icon("supply:attack") if weapon.is_empty() else Icons.icon("part:" + weapon.main_part())
	ui.explore.set_attack_icon(held)
	var quick: Array[UiAction] = [UiAction.make("equipped", "", TouchButton.Look.NORMAL, held)]
	quick[0].active = true
	quick[0].badge = str(state.supplies["ammo"]) if weapon.is_gun() else ""
	var spare := not state.is_zombie and state.weapons.size() > 1
	quick.append(UiAction.make("swap", "", TouchButton.Look.NORMAL,
		Icons.icon("part:" + state.weapons[(state.equipped + 1) % state.weapons.size()].main_part()) if spare else Icons.icon("supply:swap")))
	for id: String in ["medkit", "food", "serum"]:
		if id == "serum" and state.supplies[id] <= 0:
			continue
		var action := UiAction.make(id, "", TouchButton.Look.NORMAL, Icons.icon("supply:" + id))
		action.badge = str(state.supplies[id])
		quick.append(action)
	for action in quick:
		action.slot = true
	ui.explore.set_quick(quick)


func set_threat(level: UiData.ThreatLevel) -> void:
	ui.data.threat_level = level


func set_objective(text: String, side := "") -> void:
	ui.data.objective = text
	ui.data.side_note = side


## 展开营地的按钮，空文字表示没有营地或者离车太远。
func set_camp(text: String, urgent: bool) -> void:
	_camp_text = text
	_camp_urgent = urgent


## 站在车里：建造模式的管理页。use 是手边的东西能做什么，up、down 是梯子。
func show_cabin(use: String, up: String, down: String) -> void:
	ui.state.switch_mode(UIStateManager.Mode.BUILD)
	var nearby: Array[UiAction] = []
	for pair: Array in [["up", up], ["down", down], ["use", use]]:
		if pair[1] != "":
			nearby.append(UiAction.make(pair[0], pair[1], TouchButton.Look.NORMAL))
	var actions: Array[UiAction] = []
	for row: Array in [["map", "地图"], ["gun", "上炮台"], ["factory", "工坊"], ["weapon", "武器"],
			["decorate", "装修"], ["build", "改造"], ["exit", "下车"], ["drive", "开车"]]:
		actions.append(UiAction.make(row[0], row[1], {"drive": TouchButton.Look.GOOD, "gun": TouchButton.Look.DANGER}.get(row[0], TouchButton.Look.NORMAL)))
		actions[-1].glyph = row[0]
	ui.build.set_manage(actions, nearby)
	ui.build.set_top(_corner_actions(true, false))


## 在路上或者自己开车。parking、cabin 是两个大按钮的 [操作编号, 文字]，文字为空就隐藏。
func show_ride(manual: bool, parking: Array, cabin: Array, extra: Dictionary, can_park := true) -> void:
	ui.state.switch_mode(UIStateManager.Mode.CRUISE)
	ui.cruise.pedals = CruiseHUD.Pedals.HOLD if manual else CruiseHUD.Pedals.TOGGLE
	_parking_id = parking[0]
	_cabin_id = cabin[0]
	ui.cruise.set_parking(parking[1], can_park)
	ui.cruise.set_cabin(cabin[1])
	var actions: Array[UiAction] = []
	for id: String in extra:
		if extra[id] != "":
			actions.append(UiAction.make(id, extra[id]))
	ui.cruise.set_extra(actions)
	ui.cruise.set_top(_corner_actions(true))


## 路线进度和前方的东西。progress 是负数时不显示进度条。
func set_route(progress: float, kind: UiData.Poi, title := "", distance := 0.0, speed := 0.0) -> void:
	ui.data.route_progress = snappedf(progress, 0.001)
	ui.data.poi = kind
	ui.data.poi_name = title
	ui.data.poi_distance = roundi(distance)
	ui.data.speed = roundi(absf(speed) * 3.6 * 1.5)


## 下车以后。context 是上车、对话这类按一下的操作，target 是攻击键会做什么，例如“砍松树”，ratio 是砸了几成。
## 浮动按钮先给 context，没有才是“拆某某”，按住它和按住攻击键一样。
func show_walk(context: String, target: String, ratio: float, can_drive: bool) -> void:
	ui.state.switch_mode(UIStateManager.Mode.EXPLORE)
	_interact_id = "context" if context != "" else "attack"
	salvage_ratio = ratio
	ui.explore.set_interact(context if context != "" else target, ratio)
	var actions: Array[UiAction] = []
	if can_drive:
		actions.append(UiAction.make("drive", "开车", TouchButton.Look.GOOD))
	ui.explore.set_extra(actions)
	ui.explore.set_top(_corner_actions(false))


## 准星。at 是屏幕位置，null 表示在正中间。
func set_cross(on: bool, locked := false, at: Variant = null) -> void:
	ui.explore.set_crosshair(on, locked, at)


## 车在哪边、多远。angle 是相对镜头正前方的度数，distance 为负数时隐藏。
func set_way_back(angle: float, distance: float, heading := 0.0, bearings := {}) -> void:
	ui.data.bearings = bearings
	ui.data.heading = snappedf(heading, 0.5)
	ui.data.car_angle = snappedf(angle, 2.0)
	ui.data.car_distance = roundi(distance)


func _corner_actions(with_bag: bool, with_map := true) -> Array[UiAction]:
	var actions: Array[UiAction] = []
	var tree := UiAction.make("tree", "成长")
	tree.glyph = "tree"
	tree.badge = str(_ready_nodes) if _ready_nodes > 0 else ""
	actions.append(tree)
	if with_map:
		var map := UiAction.make("map", "地图")
		map.glyph = "map"
		actions.append(map)
	if _camp_text != "":
		var camp := UiAction.make("camp", _camp_text, TouchButton.Look.NORMAL)
		camp.glyph = "camp"
		camp.urgent = _camp_urgent
		actions.append(camp)
	if with_bag:
		var bag := UiAction.make("bag", "背包", TouchButton.Look.NORMAL)
		bag.glyph = "bag"
		bag.badge = "!" if _can_upgrade else ""
		actions.append(bag)
	return actions


## 做出来的东西在左边一行行冒出来，同一种会合并。
func feed(id: String, amount: int) -> void:
	for line in _feed_lines:
		if line["id"] == id:
			line["amount"] += amount
			line["left"] = 3.5
			return
	_feed_lines.append({"id": id, "amount": amount, "left": 3.5})
	if _feed_lines.size() > _feed.size():
		_feed_lines.pop_front()


static func _feed_title(id: String) -> String:
	return Hero.CRYSTALS[id]["name"] if Hero.CRYSTALS.has(id) else Factory.title(id)


func _show_feed(delta: float) -> void:
	for line in _feed_lines:
		line["left"] -= delta
	_feed_lines = _feed_lines.filter(func(line: Dictionary) -> bool: return line["left"] > 0.0)
	for i in _feed.size():
		_feed[i].visible = i < _feed_lines.size()
		if _feed[i].visible:
			_feed[i].text = "+%d %s" % [_feed_lines[i]["amount"], _feed_title(_feed_lines[i]["id"])]
			_feed[i].add_theme_color_override("font_color", Hero.CRYSTALS[_feed_lines[i]["id"]]["color"] if Hero.CRYSTALS.has(_feed_lines[i]["id"]) else UiTheme.TEXT)
			_feed[i].modulate.a = clampf(_feed_lines[i]["left"] * 2.0, 0.0, 1.0)


## 挨过打的、精英和大块头头上显示血条。
func show_foes(camera: Camera3D, foes: Array[Zombie]) -> void:
	_foe_bars.clear()
	for foe in foes:
		if foe.alive and (foe.hurt_left > 0.0 or foe.elite and foe.hunting or foe.kind == "brute"):
			var head := foe.position + Vector3.UP * (1.75 * foe.scale.y)
			if not camera.is_position_behind(head) and camera.global_position.distance_to(head) < 26.0:
				_foe_bars.append([camera.unproject_position(head), clampf(foe.health / foe.max_health, 0.0, 1.0), foe.elite or foe.kind == "brute"])
	_bars_layer.queue_redraw()


func _draw_foe_bars() -> void:
	for bar in _foe_bars:
		var wide := 130.0 if bar[2] else 84.0
		var at: Vector2 = bar[0] - Vector2(wide * 0.5, 6.0)
		_bars_layer.draw_rect(Rect2(at - Vector2(2, 2), Vector2(wide + 4, 10)), Color(0, 0, 0, 0.45))
		_bars_layer.draw_rect(Rect2(at, Vector2(wide * bar[1], 6)), UiTheme.DANGER if bar[2] else UiTheme.TEXT)


## 最近两秒真的打中了车、人或护栏的丧尸，格式见 Battle.threats()。
func show_threats(camera: Camera3D, threats: Array[Dictionary]) -> void:
	var hits: Array[ThreatMarks.Hit] = []
	var frame := Rect2(Vector2.ZERO, _root.size).grow(-_EDGE)
	for threat in threats:
		var chest: Vector3 = threat["at"]
		var hit := ThreatMarks.Hit.new()
		hit.fence = threat["on"] == "fence"
		hit.fresh = threat["fresh"]
		if camera.is_position_behind(chest):
			# 身后的只看水平方向：正左正右贴着两边，越靠正后方越朝下。
			var flat := (chest - camera.global_position).rotated(Vector3.UP, -camera.global_rotation.y)
			hit.way = Vector2(flat.x * _root.size.aspect(), maxf(flat.z, 0.01))
		else:
			var at := camera.unproject_position(chest)
			hit.way = at - _root.size * 0.5
			hit.seen = frame.has_point(at)
			hit.at = camera.unproject_position(Vector3(chest.x, chest.y * _HEAD, chest.z))
			# 贴着镜头时头顶在画面外，标记留在画面上沿。
			hit.at.y = maxf(hit.at.y, _EDGE * 2.0)
		hits.append(hit)
	threat_marks.show_hits(hits)


## 目标的方位标。at 是屏幕位置，behind 表示在身后。
func set_marker(camera: Camera3D, target: Variant, distance: float) -> void:
	_marker.visible = target != null and distance > 3.0
	if not _marker.visible:
		return
	var view := _root.size
	var at := camera.unproject_position(target)
	if camera.is_position_behind(target):
		at = view - at
		at.y = view.y
	var low := Vector2(110, 230)
	var high := view - Vector2(110, 330)
	_marker.position = at.clamp(low, high)
	_marker_text.text = "%d 米" % roundi(distance)


## 屏幕上方显示几秒钟的提示，例如拆出了什么。
func show_toast(text: String) -> void:
	_toast.text = text
	_toast_left = _TOAST_SECONDS


## 屏幕中间的大字，例如第几波。
func show_alert(text: String, danger := false) -> void:
	_alert.add_theme_stylebox_override("normal", UiTheme.band_box(Color(0.56, 0.06, 0.07) if danger else UiTheme.DARK))
	_alert.text = text
	_alert_left = 2.6


func flash_hurt() -> void:
	_hurt_left = 1.0


## options 是一串 [按钮文字, 按下后调用的函数]，按下后自动关闭。
func show_dialog(title: String, text: String, options: Array) -> void:
	ui.event_popup.open("dialog", title, text, options, "")


## 标题画面：没有底框，看得见后面的车。
func show_title(title: String, text: String, options: Array) -> void:
	_dialog_title.text = title
	_dialog_text.text = text
	_dialog_actions.clear()
	for i in _dialog_buttons.size():
		var used := i < options.size()
		TouchUi.set_button(_dialog_buttons[i], options[i][0] if used else "")
		if used:
			_dialog_actions.append(options[i][1])
	_dialog.visible = true


## 地图、对话框或者整屏界面开着，不能走动。
func is_blocking() -> bool:
	return map_panel.visible or tech_panel.visible or factory_panel.visible or bag_panel.visible or is_dialog_open() or ui.inventory_popup.visible


func is_dialog_open() -> bool:
	return _dialog.visible or ui.event_popup.visible


# ---- 搭界面 ----

## 左边的产出、中间的提示。
func _build_notes() -> void:
	var corner := Control.PRESET_TOP_LEFT
	var work := TouchUi.add_panel(_safe, corner, Rect2(0, 306, _BAR_WIDTH + 8, 32), _PANEL, 10)
	_work_bar = TouchUi.add_panel(work, corner, Rect2(4, 25, _BAR_WIDTH, 4), UiTheme.WARN, 2)
	_work = TouchUi.add_text(work, corner, Rect2(12, -4, 230, 32), 21)
	_work.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	for i in 5:
		var line := TouchUi.add_text(_safe, corner, Rect2(6, 344 + i * 34, 300, 34), 27)
		TouchUi.outline(line)
		_feed.append(line)
	_toast = _add_center_text(292, 32)
	_alert = _add_center_text(210, 46)
	_alert.add_theme_stylebox_override("normal", UiTheme.band_box(UiTheme.DARK))


func _add_center_text(y: float, font_size: int) -> Label:
	var label := TouchUi.add_text(_walking, Control.PRESET_CENTER_TOP, Rect2(0, y, 0, 0), font_size)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	TouchUi.outline(label)
	return label


func _build_marker() -> void:
	_walking.add_child(_marker)
	var diamond := Polygon2D.new()
	diamond.polygon = PackedVector2Array([Vector2(0, -20), Vector2(15, 0), Vector2(0, 20), Vector2(-15, 0)])
	diamond.color = Color(1.0, 0.75, 0.2)
	_marker.add_child(diamond)
	_marker_text = TouchUi.add_text(_marker, Control.PRESET_TOP_LEFT, Rect2(-60, 20, 120, 34), 26)
	_marker_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	TouchUi.outline(_marker_text)
	_marker.visible = false


func _build_dialog() -> void:
	_root.add_child(_dialog)
	_dialog.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dialog.color = Color(0, 0, 0, 0.0)
	_dialog.visible = false
	var box := Control.new()
	_dialog.add_child(box)
	TouchUi.anchor(box, Control.PRESET_CENTER, Rect2(-640, -400, 1280, 800))
	_dialog_title = TouchUi.add_text(box, Control.PRESET_TOP_WIDE, Rect2(40, -60, -80, 80), 150)
	_dialog_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dialog_text = TouchUi.add_text(box, Control.PRESET_TOP_WIDE, Rect2(70, 130, -140, 110), 34)
	_dialog_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dialog_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	TouchUi.outline(_dialog_title)
	TouchUi.outline(_dialog_text)
	for i in 4:
		_dialog_buttons.append(_ui.add_button(box, Control.PRESET_TOP_LEFT,
			Rect2(60 + i % 2 * 590, 530 + i / 2 * 130, 570, 114), _press_dialog.bind(i), 38))


func _press_dialog(index: int) -> void:
	var action := _dialog_actions[index]
	_dialog.visible = false
	action.call()
