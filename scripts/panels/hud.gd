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

var _root := Control.new()
## 走动时才显示的零碎：提示、血条、方位标；打开整屏界面时一起隐藏。
var _walking := Control.new()
var _safe := SafeArea.new()
var _title := TitlePage.new()
var _fade := ColorRect.new()

var _bars_layer := Control.new()
var _foe_bars: Array[Array] = []
## 指出谁在打车，和血条一起显示、一起隐藏。
var threat_marks := ThreatMarks.new()
var _toast: Label
var _toast_left := 0.0
var _alert: Label
var _alert_left := 0.0
var _feed := PickupFeed.new()
var _marker := Control.new()
var _marker_text := ""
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
## 有没有节点的材料已经攒够。
var _any_ready := false
## 背着几件、最多几件。
var _bag_text := ""
## “正在攒”盯着哪个节点，最近一次投料的那个优先。
var _tracked := ""
## 有没有别的武器能换，下一把长什么样。
var _spare: Texture2D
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
	_root.add_child(Portraits.new())
	_root.add_child(_walking)
	_walking.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stick.passive = true
	_stick.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_walking.add_child(_stick)
	_stick.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_walking.add_child(_safe)
	_build_notes()
	_build_marker()

	ui = load("res://scenes/ui/game_ui.tscn").instantiate()
	# 手指统一由 TouchControls 分发。
	ui.handle_input = false
	_root.add_child(ui)
	build_panel = BuildPanel.new(ui.build)
	# 合成和焊接中间要透出 3D，两边的侧栏避开刘海。整屏页自己会避。
	var sides := SafeArea.new()
	sides.margin = Vector2.ZERO
	ui.pages.add_child(sides)
	workshop_panel = WorkshopPanel.new()
	sides.add_child(workshop_panel)
	forge_panel = ForgePanel.new()
	sides.add_child(forge_panel)
	factory_panel = FactoryPanel.new()
	bag_panel = BagPanel.new()
	map_panel = MapPanel.new()
	tech_panel = TechPanel.new()
	for page: Page in _pages():
		ui.pages.add_child(page)
		page.nav_pressed.connect(_go_page.bind(page))
	ui.pages.add_child(_title)
	_connect_ui()

	_root.add_child(_fade)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	set_fade(0.0)


func _pages() -> Array[Page]:
	return [factory_panel, bag_panel, map_panel, tech_panel]


## 点了顶上的分页：先照常关掉这页，再打开那页。背包和属性是同一页，直接切。
func _go_page(id: String, from: Page) -> void:
	if from == bag_panel and id in ["bag", "hero"]:
		bag_panel.show_tab(BagPanel.Tab.HERO if id == "hero" else BagPanel.Tab.BAG)
		return
	from.closed.emit()
	action_pressed.emit(id)


func _connect_ui() -> void:
	ui.explore.stick.passive = true
	ui.cruise.parking_pressed.connect(func() -> void: action_pressed.emit(_parking_id))
	ui.cruise.cabin_pressed.connect(func() -> void: action_pressed.emit(_cabin_id))
	ui.explore.swap_pressed.connect(action_pressed.emit.bind("swap"))
	tech_panel.invest_pressed.connect(func(id: String) -> void: _tracked = id)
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
				action_pressed.emit(id))


func _process(delta: float) -> void:
	var page_open := _title.visible or workshop_panel.visible or forge_panel.visible or _pages().any(func(page: Page) -> bool: return page.visible)
	ui.huds_visible = not page_open
	if not page_open:
		for page in _pages():
			page.can_forge = ui.state.base_mode == UIStateManager.Mode.BUILD
	_walking.visible = not (page_open or build_panel.visible or ui.state.mode == UIStateManager.Mode.MODAL_POPUP)
	_bars_layer.visible = _walking.visible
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
	var hit := ui.topmost_at(at) as TouchButton
	if hit != null and not hit.disabled and not hit in [ui.explore.attack_button(), ui.explore.interact_button(), ui.cruise.pedal_button("gas"), ui.cruise.pedal_button("brake")]:
		Sounds.play("tap", -12.0)
	return ui.press(finger, at)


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
		"swap":
			return ui.explore.swap_button()
	return ui.find_button(id)


## 对话框第几个按钮，标题画面也算。
func dialog_button(index: int) -> TouchButton:
	return _title.button(index) if _title.visible else ui.event_popup.button(index)


func dialog_text(index: int) -> String:
	return dialog_button(index).text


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
	data.car_name = "" if state.build.stage == CarBuild.Stage.PARTS else (Catalog.BODIES[state.build.body]["name"] if state.build.is_home() else "骨架车")
	data.clock = state.clock.text().replace("  ", " ")
	data.night = state.clock.is_night()
	var until := fposmod((DayClock.DAWN if data.night else DayClock.DUSK) - state.clock.hour, 24.0)
	data.clock_note = "离天%s %d 小时" % ["亮" if data.night else "黑", ceili(until)]
	data.supplies = stats
	# 走路时左边留空，只在车里显示分解机的进度。
	var working := state.factory.jobs.has("grinder") and ui.state.base_mode != UIStateManager.Mode.EXPLORE
	_feed.work = "分解" + str(Props.ALL[state.factory.jobs["grinder"]["item"]]["name"]) if working else ""
	_feed.work_ratio = state.factory.progress("grinder") if working else 0.0

	_can_upgrade = state.lit.has("train") and state.hero.can_upgrade_any()
	_any_ready = Tech.ready_count(state) > 0
	_bag_text = "%d/%d" % [state.bag.size(), state.bag_size()]
	_show_track(state)
	var weapon := state.weapon()
	data.weapon_name = weapon.title()
	data.weapon_note = "弹药 %d" % state.supplies["ammo"] if weapon.is_gun() else ("空着手" if weapon.is_empty() else str(Weapon.QUALITIES[weapon.quality]["name"]))
	data.weapon_color = weapon.color() if not weapon.is_empty() else UiTheme.LINE
	data.weapon_icon = Portraits.of(weapon, true)
	_spare = Portraits.of(state.weapons[(state.equipped + 1) % state.weapons.size()]) if not state.is_zombie and state.weapons.size() > 1 else null
	var quick: Array[UiAction] = []
	for id: String in ["medkit", "food", "serum"]:
		if id == "serum" and state.supplies[id] <= 0:
			continue
		var action := UiAction.make(id, "", TouchButton.Look.NORMAL, Icons.icon("supply:" + id))
		action.badge = str(state.supplies[id])
		action.enabled = state.supplies[id] > 0
		quick.append(action)
	ui.explore.set_quick(quick)


## 左上角的“正在攒”：最近投过料的那个节点，点亮了就换成差得最少的。只列还没投满的料，最多三样。
func _show_track(state: GameState) -> void:
	var data := ui.data
	var open_nodes := Tech.reachable(state)
	if not _tracked in open_nodes:
		_tracked = ""
		var least := INF
		for id in open_nodes:
			var short := 0.0
			for row in _short_of(state, id):
				short += 1.0 - minf(1.0, float(row[1]) / row[2])
			if short < least:
				least = short
				_tracked = id
	data.track_title = Tech.title(_tracked) if _tracked != "" else ""
	data.track_needs = _short_of(state, _tracked).slice(0, 3) if _tracked != "" else []


## 每项是 [图标, 已经有的（投进去的加手上的）, 一共要的]。
static func _short_of(state: GameState, id: String) -> Array:
	var info := Tech.NODES[id]
	var left := state.build.project_left("tech:" + id, info)
	var result: Array = []
	for item: String in left:
		var material := Catalog.MATERIALS.has(item)
		var total: int = info.get("cost" if material else "comps", {})[item]
		var have: int = (state.build.materials if material else state.parts).get(item, 0)
		result.append([Icons.icon(("material:" if material else "part:") + item), mini(total, total - left[item] + have), total])
	return result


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
	for row: Array in [["gun", "上炮台"], ["factory", "工坊"], ["weapon", "武器"],
			["decorate", "装修"], ["build", "改造"], ["exit", "下车"], ["drive", "开车"]]:
		actions.append(UiAction.make(row[0], row[1], TouchButton.Look.PRIMARY if row[0] == "drive" else TouchButton.Look.NORMAL))
		actions[-1].glyph = row[0]
	ui.build.set_manage(actions, nearby)
	ui.build.set_top(_corner_actions())
	ui.data.car_distance = -1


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
	ui.cruise.set_top(_corner_actions())
	ui.data.car_distance = -1


## 路线进度和前方的东西。progress 是负数时不显示进度条。
func set_route(progress: float, kind: UiData.Poi, title := "", distance := 0.0, speed := 0.0) -> void:
	ui.data.route_progress = snappedf(progress, 0.001)
	ui.data.poi = kind
	ui.data.poi_name = title
	ui.data.poi_distance = roundi(distance)
	ui.data.speed = roundi(absf(speed) * 3.6 * 1.5)


## 下车以后。context 是上车、对话这类按一下的操作，target 是攻击键会做什么，例如“砍松树”，ratio 是砸了几成。
## 浮动按钮先给 context，没有才是“拆某某”，按住它和按住攻击键一样。on_turret 时换武器键换的是下一座炮台。
func show_walk(context: String, target: String, ratio: float, can_drive: bool, on_turret := false) -> void:
	ui.state.switch_mode(UIStateManager.Mode.EXPLORE)
	_interact_id = "context" if context != "" else "attack"
	salvage_ratio = ratio
	ui.explore.set_interact(context if context != "" else target, ratio, context == "")
	ui.explore.set_swap(null if on_turret else _spare, on_turret or _spare != null)
	var actions: Array[UiAction] = []
	if can_drive:
		actions.append(UiAction.make("drive", "开车"))
		actions[0].glyph = "drive"
	ui.explore.set_extra(actions)
	ui.explore.set_top(_corner_actions())


## 准星。at 是屏幕位置，null 表示在正中间。
func set_cross(on: bool, locked := false, at: Variant = null) -> void:
	ui.explore.set_crosshair(on, locked, at)


## 车在哪边、多远。angle 是相对镜头正前方的度数，distance 为负数时隐藏。
func set_way_back(angle: float, distance: float, heading := 0.0, bearings := {}) -> void:
	ui.data.bearings = bearings
	ui.data.heading = snappedf(heading, 0.5)
	ui.data.car_angle = snappedf(angle, 2.0)
	ui.data.car_distance = roundi(distance)


## 目标在哪、离多远，写在主线那一行。没有目标是负数。
func set_goal_distance(meters: float) -> void:
	ui.data.objective_distance = roundi(meters)


## 右上角的菜单。
func _corner_actions() -> Array[UiAction]:
	var actions: Array[UiAction] = []
	for row: Array in [["bag", "背包", "!" if _can_upgrade else _bag_text], ["tree", "成长", "!" if _any_ready else ""], ["map", "地图", ""]]:
		actions.append(UiAction.make(row[0], row[1]))
		actions[-1].glyph = {"tree": "grow"}.get(row[0], row[0])
		actions[-1].badge = row[2]
	if _camp_text != "":
		var camp := UiAction.make("camp", _camp_text)
		camp.glyph = "camp"
		camp.urgent = _camp_urgent
		actions.append(camp)
	return actions


## 做出来、捡到的东西在左边一行行冒出来，同一种会合并。
func feed(id: String, amount: int) -> void:
	var crystal := Hero.CRYSTALS.has(id)
	var icon: Texture2D
	for kind: String in ["crystal", "material", "supply", "part"]:
		if icon == null:
			icon = Icons.icon("%s:%s" % [kind, id])
	_feed.add(id, icon, Hero.CRYSTALS[id]["name"] if crystal else Factory.title(id), amount, Hero.CRYSTALS[id]["color"] if crystal else UiTheme.TEXT)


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
		UiTheme.draw_bar(_bars_layer, Rect2(at, Vector2(wide, 9)), bar[1], UiTheme.DANGER)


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
	var text := "%d 米" % roundi(distance)
	if text != _marker_text:
		_marker_text = text
		_marker.queue_redraw()


## 屏幕上方显示几秒钟的提示，例如拆出了什么。
func show_toast(text: String) -> void:
	_toast.text = text
	_toast_left = _TOAST_SECONDS


## 屏幕中间的大字，例如第几波。
func show_alert(text: String, danger := false) -> void:
	_alert.add_theme_stylebox_override("normal", UiTheme.band_box(Color(0.62, 0.10, 0.07) if danger else UiTheme.INK))
	_alert.text = text
	_alert_left = 2.6


func flash_hurt() -> void:
	_hurt_left = 1.0


## options 是一串 [按钮文字, 按下后调用的函数]，按下后自动关闭。
func show_dialog(title: String, text: String, options: Array) -> void:
	ui.event_popup.open("dialog", title, text, options, "")


## 标题画面：没有底框，看得见后面的车。
func show_title(title: String, text: String, options: Array) -> void:
	_title.open(title, text, options)


## 地图、对话框或者整屏界面开着，不能走动。
func is_blocking() -> bool:
	return _pages().any(func(page: Page) -> bool: return page.visible) or is_dialog_open() or ui.inventory_popup.visible


func is_dialog_open() -> bool:
	return _title.visible or ui.event_popup.visible


# ---- 搭界面 ----

## 左边的产出、中间的提示。
func _build_notes() -> void:
	_safe.add_child(_feed)
	_feed.position = Vector2(0, 420)
	_feed.size = Vector2(340, 360)
	_toast = _add_center_text(268, 34)
	_alert = _add_center_text(158, 58)


func _add_center_text(y: float, font_size: int) -> Label:
	var label := Label.new()
	_walking.add_child(label)
	label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	label.offset_top = y
	label.offset_bottom = y
	label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_stylebox_override("normal", UiTheme.band_box(UiTheme.INK))
	UiTheme.halo(label)
	return label


func _build_marker() -> void:
	_walking.add_child(_marker)
	_marker.draw.connect(func() -> void:
		var tip := PackedVector2Array([Vector2(0, -24), Vector2(18, 0), Vector2(0, 24), Vector2(-18, 0)])
		_marker.draw_colored_polygon(Transform2D(0.0, Vector2.ONE * 1.3, 0.0, Vector2.ZERO) * tip, UiTheme.INK)
		_marker.draw_colored_polygon(tip, UiTheme.ACCENT)
		UiTheme.draw_text(_marker, Vector2(-80, 62), _marker_text, 29, UiTheme.TEXT, HORIZONTAL_ALIGNMENT_CENTER, 160))
	_marker.visible = false
