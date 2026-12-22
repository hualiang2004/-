class_name Main
extends Node3D
## 游戏入口：把 GameFlow 和 GameState 的变化翻译成画面切换，把按钮翻译成操作。

const _FADE_SECONDS := 0.35
const _FAINT_HEALTH := 40.0
## 昏倒耽误几个小时。
const _FAINT_HOURS := 2.0
## 睡觉时时间快几倍。
const _SLEEP_SPEED := 10.0

## 背包对倒时的分类，按垃圾里最多的那种材料算。
const _JUNK_KINDS: Array[Array] = [["metal", "金属"], ["wood", "木头"], ["plastic", "塑料"], ["other", "其他"]]

@export var save_path := "user://save.json"
## 测试时跳过标题画面。
@export var show_title := true

var flow := GameFlow.new(ZonePlan.ZONES.size())
var stats := FrameStats.new()
var state: GameState
var roadside: Roadside

## 正在黑屏切换，期间不接受输入。
var switching := false

var _noise := FastNoiseLite.new()
## 正在拆的物件编号。
var _salvaging := -1
## 每件东西已经砸了多少秒，走开再回来接着砸。
var _cracks: Dictionary[int, float] = {}
var _clank_left := 0.0
## 正躺着睡觉睡了几秒，睡着后时间过得快。
var _slept := 0.0
var _car_before_sleep := 0.0
var _lying := false
## 炮塔上现在架着的是哪把，拆掉或换了就要重画车。
var _turret_shown: Weapon
var _title_open := false
var _slow_seconds := 0.0
var _save_left := 0.0
## 公路上是自己在开，还是自动巡航坐在车里。
var _manual := true
## 切到后台的时刻，回来时把工坊的活补上。
var _left_at := 0.0
## 玩家自己整理过背包，走远以前不再自动倒进后备箱。
var _keep_bag := false
## 后备箱满的提醒不要刷屏。
var _full_warned := false

@onready var car: Car = $Car
@onready var road: Road = $Road
@onready var world: World = $World
@onready var player: Player = $Player
@onready var controls: TouchControls = $TouchControls
@onready var hud: Hud = $Hud
@onready var build_mode: BuildMode = $BuildMode
@onready var workshop: Workshop = $Workshop
@onready var forge: Forge = $Forge
@onready var battle: Battle = $Battle
@onready var effects: Effects = $Effects
@onready var sky: SkyLight = $SkyLight
@onready var driver: Driver = $Driver
@onready var gunner: Gunner = $Gunner


func _ready() -> void:
	DisplayServer.screen_set_keep_on(true)
	hud.action_pressed.connect(_on_action)
	hud.zone_chosen.connect(_on_zone_chosen)
	hud.flashlight_toggled.connect(func(on: bool) -> void:
		Sounds.play("tap")
		player.set_flashlight(on))
	hud.transfer_requested.connect(func(prop: String, to_vehicle: bool) -> void:
		if to_vehicle:
			state.store_junk(prop)
		else:
			state.take_back(prop)
		_show_transfer())
	hud.store_all_requested.connect(func(category: String) -> void:
		for prop: String in state.bag.duplicate():
			if category in [InventoryTransferPopup.ALL, _junk_kind(prop)]:
				state.store_junk(prop)
		_show_transfer())
	hud.ui.inventory_popup.closed.connect(_save)
	build_mode.changed.connect(_save)
	build_mode.closed.connect(_close_garage)
	build_mode.weld_requested.connect(_open_welding)
	workshop.changed.connect(_save)
	forge.changed.connect(_save)
	forge.closed.connect(_close_garage)
	driver.picked.connect(_on_driver_picked)
	driver.reached_edge.connect(func() -> void:
		hud.show_map(state, flow.zone_index))
	var factory := hud.factory_panel
	factory.closed.connect(func() -> void:
		factory.close()
		_save())
	factory.build_pressed.connect(_on_machine_built)
	factory.upgrade_pressed.connect(func(id: String) -> void:
		_factory_done(state.factory.upgrade(id)))
	factory.pause_pressed.connect(func(id: String) -> void:
		if not state.factory.paused.erase(id):
			state.factory.paused[id] = true)
	factory.deliver_pressed.connect(func(index: int) -> void:
		var before := state.factory.level()
		_factory_done(state.factory.deliver(index, state))
		_announce_level(before))
	factory.skip_pressed.connect(func(index: int) -> void: state.factory.skip_order(index))
	workshop.closed.connect(_close_garage)
	hud.bag_panel.closed.connect(func() -> void:
		hud.bag_panel.close()
		_save())
	hud.bag_panel.changed.connect(func() -> void:
		player.set_look(state)
		if state.turret_gun() != _turret_shown:
			_turret_shown = state.turret_gun()
			car.rebuild(state.build, _turret_shown))
	hud.bag_panel.use_pressed.connect(_on_action)
	hud.bag_panel.transfer_pressed.connect(func() -> void:
		hud.bag_panel.close()
		_keep_bag = true
		hud.ui.inventory_popup.open(_JUNK_KINDS)
		_show_transfer())
	car.rebuilt.connect(car.camp.refresh)
	car.camp.breached.connect(func() -> void: hud.show_alert("护栏破了一个口子", true))
	battle.player_down.connect(_on_player_down)
	battle.car_destroyed.connect(_on_car_wrecked)
	battle.crystal_found.connect(func(tier: String) -> void: hud.feed(tier, 1))
	battle.wave_started.connect(func(index: int, total: int) -> void:
		hud.show_alert("第 %d 波尸潮" % (index + 1) if index < total - 1 else "最后一波尸潮", true))

	sky.high_quality = _settings().get("quality", "high") == "high"
	_use_state(GameState.from_dict(SaveFile.new(save_path).read()))
	if show_title:
		_open_title()


## 换上一份进度：新游戏和读档都走这里。
func _use_state(new_state: GameState) -> void:
	state = new_state
	build_mode.state = state
	workshop.state = state
	forge.state = state
	battle.state = state
	driver.state = state
	gunner.state = state
	gunner.stop()
	car.camp.state = state
	driver.mode = Driver.Mode.OFF
	hud.factory_panel.close()
	hud.bag_panel.close()
	_turret_shown = state.turret_gun()
	flow.state = GameFlow.State.IN_CAR
	flow.zone_index = state.zone
	road.visible = false
	car.transform = state.car_pose
	car.rebuild(state.build, state.turret_gun())
	_show_zone()
	player.set_look(state)
	_sit_inside()


## 人回到车里，第一人称。at 是站在哪儿，默认在驾驶座旁边。
func _sit_inside(at: Variant = null) -> void:
	if at == null:
		car.set_storey(0)
		at = car.driver_spot()
	player.process_mode = Node.PROCESS_MODE_INHERIT
	car.visible = true
	car.show_interior(true)
	battle.visible = _is_under_siege()
	player.enter_car(car, car.free_spot(at))
	_play_records()


func _process(delta: float) -> void:
	stats.tick()
	controls.mode = _touch_mode()
	if _title_open:
		$TitleCamera.global_transform = _title_view()
		sky.show_time(state.clock.hour, flow.zone_index, car.position)
		return
	if flow.state == GameFlow.State.CRUISING and not switching:
		_cruise(delta)
	elif flow.is_on_foot() and not switching and not hud.is_blocking():
		battle.tick(delta)
		_salvage(delta)
		_fight()
		_unload_bag()
	elif flow.state == GameFlow.State.DRIVING and not switching and not hud.is_blocking():
		battle.tick(delta)
		driver.tick_zone(delta)
	elif flow.state == GameFlow.State.GUNNING and _is_time_running():
		battle.tick(delta)
		# 车可能就在这一下被拆烂，人已经不在炮台后面了。
		if flow.state == GameFlow.State.GUNNING:
			gunner.tick(_is_attacking())
	elif _is_under_siege() and _is_time_running():
		battle.tick(delta)
	_run_time(delta)
	sky.show_time(state.clock.hour, flow.zone_index, car.position)
	_run_factory(delta)
	player.sway = _sway()
	world.watch = car.position + Vector3.UP if flow.state == GameFlow.State.DRIVING else player.position + Vector3.UP * 1.2
	_rest(delta)
	_check_quest()
	_check_infection()
	_refresh_hud()
	_watch_speed(delta)
	_save_left -= delta
	if _save_left < 0.0:
		_save_left = 20.0
		_save()


func _touch_mode() -> TouchControls.Mode:
	if switching or hud.is_blocking() or _title_open:
		return TouchControls.Mode.OFF
	return TouchControls.Mode.POINT if flow.state == GameFlow.State.BUILDING else TouchControls.Mode.WALK


# ---- 按钮 ----

func _on_action(id: String) -> void:
	if switching:
		return
	match id:
		"exit":
			if flow.try_exit_car():
				_switch(func() -> void: _step_outside())
			elif flow.try_park() and flow.try_exit_car():
				driver.stop()
				_step_outside()
		"drive":
			_start_driving()
		"park":
			if flow.try_park():
				driver.stop()
				_switch(_sit_inside)
				battle.calm()
		"auto":
			_set_manual(false)
		"factory":
			_unload_bag()
			hud.factory_panel.open(state)
		"bag":
			_open_bag(BagPanel.Tab.BAG)
		"up":
			_climb(1)
		"down":
			_climb(-1)
		"gun":
			_man_gun()
		"camp":
			_toggle_camp()
		"map":
			hud.show_map(state, flow.zone_index)
		"build":
			_open_garage(false)
		"decorate":
			_open_garage(false, true)
		"use":
			_use_item()
		"weapon":
			_open_garage(true)
		"pick":
			_pick_roadside()
		"skip":
			flow.skip_to_arrival()
		"context":
			_on_context()
		"swap", "equipped":
			if flow.state == GameFlow.State.GUNNING:
				gunner.next()
				hud.show_toast(gunner.title())
			elif state.is_zombie:
				hud.show_toast("丧尸只会用爪子")
			else:
				state.next_weapon()
				player.set_look(state)
				hud.show_toast("换上%s" % state.weapon().title())
		"medkit":
			_use(state.heal(), "生命恢复了", "不用包扎" if state.health >= state.max_health() else "没有急救包")
		"food":
			_use(state.eat(), "吃了一份食物", "没有食物" if state.supplies["food"] <= 0 else "已经吃饱了")
		"serum":
			if _use(state.use_serum(), "血清起效了，感染清除", "现在不用打血清"):
				player.set_look(state)


func _open_bag(tab: BagPanel.Tab) -> void:
	_stop_salvage()
	hud.bag_panel.open(state, tab, not flow.is_on_foot() or _near_car())


## 顺着车里的梯子上下楼。
func _climb(step: int) -> void:
	_switch(func() -> void:
		player.get_up()
		car.set_storey(car.storey() + step)
		player.teleport(car.ladder_spot(), rad_to_deg(car.rotation.y) + 180.0, 0.0))


func _use(done: bool, good: String, bad: String) -> bool:
	hud.show_toast(good if done else bad)
	if done:
		Sounds.play("pickup")
	return done


# ---- 炮台和营地 ----

## 从车里爬到炮台后面，自己瞄准开火。
func _man_gun() -> void:
	if gunner.guns().is_empty():
		hud.show_toast("车上还没有炮台，去“改造”的防御页装一座")
		return
	if not flow.try_man_gun():
		return
	_switch(func() -> void:
		player.get_up()
		_hide_player()
		battle.visible = true
		gunner.start(gunner.guns()[0])
		hud.show_toast("%s\n拖动瞄准，按住攻击键开火。换武器键换下一座" % gunner.title()))


func _leave_gun() -> void:
	if not flow.try_leave_gun():
		return
	gunner.stop()


## 一键展开、一键收起。护栏上有丧尸趴着也照样收。
func _toggle_camp() -> void:
	if not state.build.has_camp() or not _can_camp():
		return
	Sounds.play("weld", -6.0)
	Sounds.play("clank", -4.0)
	Sounds.buzz(40)
	if car.camp.is_out():
		if player.is_high():
			player.teleport(car.camp.lift_foot(), rad_to_deg(player.view_yaw()), -10.0)
		car.camp.stow()
		hud.show_toast("营地收好了，随时能开走")
	else:
		car.camp.deploy()
		state.flags["camp"] = true
		player.shake(0.2)
		hud.show_alert("营地展开")
		hud.show_toast("开车时会自动收起来")
		_push_out_of_things()
	_save()


## 展开的那一刻人正好站在架子或者护栏的位置上，挪到旁边。
func _push_out_of_things() -> void:
	if player.is_outside() and player._is_blocked(player.position):
		player.position = car.exit_spots()[0]


## 停着车，人在车里或者车附近，才能展开和收起。
func _can_camp() -> bool:
	match flow.state:
		GameFlow.State.IN_CAR, GameFlow.State.GUNNING:
			return true
		GameFlow.State.EXPLORING:
			return car.camp.covers(player.position, 2.0)
	return false


func _on_context() -> void:
	if flow.state == GameFlow.State.GUNNING:
		_switch(func() -> void:
			_leave_gun()
			_sit_inside())
		return
	if player.is_high():
		player.teleport(car.camp.lift_foot(), rad_to_deg(player.view_yaw()), -10.0)
		return
	if car.camp.near_lift(player.position):
		player.teleport(car.camp.lift_top(), rad_to_deg(player.view_yaw()), -22.0)
		Sounds.play("clank", -6.0)
		if not state.weapon().is_gun() and not state.is_zombie:
			hud.show_toast("手里没有枪，在上面只能放哨")
		return
	var landmark := world.nearest_landmark(player.position)
	if landmark != "":
		_use_landmark(landmark)
	elif _near_car() and flow.try_enter_car():
		_unload_bag()
		_switch(func() -> void:
			battle.calm()
			_sit_inside()
			_save())


func _step_outside() -> void:
	car.show_interior(false)
	battle.visible = true
	player.process_mode = Node.PROCESS_MODE_INHERIT
	player.set_look(state)
	player.exit_car(car)
	if flow.state == GameFlow.State.EXPLORING:
		if state.salvaged == 0:
			hud.show_toast("左半屏拖动走路，右半屏拖动转视角\n按住红色的攻击键，打丧尸，也砸开身边的东西")


## 从车里或者车边直接开走。公路上则是从自动巡航换成自己开。
func _start_driving() -> void:
	if flow.state == GameFlow.State.CRUISING:
		_set_manual(true)
		return
	if flow.state == GameFlow.State.EXPLORING and _near_car():
		_stop_salvage()
		_unload_bag()
		flow.try_enter_car()
	if not flow.try_start_driving():
		return
	_hide_player()
	battle.visible = true
	driver.start(Driver.Mode.ZONE)
	Sounds.ambience({"engine": -12.0, "wind": -18.0, "music": -12.0})


func _hide_player() -> void:
	player.process_mode = Node.PROCESS_MODE_DISABLED
	player.model.visible = false
	car.show_interior(false)


func _near_car() -> bool:
	return not player.is_high() and car.distance_to(player.position) < Car.ENTER_DISTANCE


# ---- 拆东西 ----

## 按着攻击键，跟前没有要打的丧尸，就砸身边的东西。砸到一半走开，进度留着。
func _salvage(delta: float) -> void:
	var near := _target_spot()
	world.highlight(near)
	if near < 0 or not _is_attacking() or _has_foe():
		_stop_salvage()
		return
	var spot := world.plan.spots[near]
	var problem := state.bag_problem(spot.prop)
	if problem != "":
		_stop_salvage()
		hud.show_toast(problem)
		return
	if near != _salvaging:
		_stop_salvage()
		_salvaging = near
		_clank_left = 0.0
	var info := Props.ALL[spot.prop]
	_cracks[near] = _cracks.get(near, 0.0) + delta * state.salvage_speed()
	player.face(spot.position)
	world.shake_spot(near, 0.025)
	_clank_left -= delta
	if _clank_left <= 0.0:
		_clank_left = 0.42
		player.swing(0.4)
		Sounds.play("clank", -4.0, 0.2)
		Sounds.buzz(15)
		effects.burst(spot.position + Vector3.UP * minf(1.0, Props.bounds(spot.prop).size.y * 0.6), Shapes.WARM_GLOW, 3, 0.05)
	if _cracks[near] >= info["time"]:
		_finish_salvage(spot)


## 现在按攻击键会拆哪一件：够得着、面前的优先。正在砸的那件不会被别的抢走。
func _target_spot() -> int:
	return world.nearest_spot(player.position, player.facing(), _salvaging)


func _is_attacking() -> bool:
	return hud.is_attacking() or Input.is_physical_key_pressed(KEY_J)


## 有丧尸要先对付：追过来的，或者已经贴到跟前的。
func _has_foe() -> bool:
	var foe := battle.locked_target()
	return foe != null and (foe.hunting or foe.position.distance_to(player.position) < state.weapon().reach() + 0.4)


func _stop_salvage() -> void:
	if _salvaging >= 0:
		world.shake_spot(_salvaging, 0.0)
		_salvaging = -1


func _finish_salvage(spot: ZonePlan.Spot) -> void:
	var info := Props.ALL[spot.prop]
	_stop_salvage()
	_cracks.erase(spot.id)
	world.remove_spot(spot.id)
	battle.noise(spot.position, info["noise"])
	_collect(spot.prop, spot.loot_seed, spot.hidden, spot.position + Vector3.UP * 0.6, player, false)
	Sounds.play("break")
	Sounds.buzz(45)
	player.shake(0.25)


## 拆开一件东西，部件飞出来，提示拿到了什么。
func _collect(prop: String, loot_seed: int, hidden: String, from: Vector3, receiver: Node3D, in_car: bool) -> void:
	var got := state.salvage(prop, loot_seed, hidden, in_car)
	var names: Array[String] = []
	var delay := 0.0
	for id: String in got["comps"]:
		names.append(Components.ALL[id]["name"])
		effects.collect(Shapes.model_mesh(Components.ALL[id]["parts"]), from, receiver, delay)
		delay += 0.12
	for part: Array in Props.ALL[prop]["parts"].slice(0, 4):
		effects.burst(from, part[2], 3, 0.12)
	var lines: Array[String] = []
	if not names.is_empty():
		lines.append("部件：" + "、".join(names))
	var supplies := GameState.describe_supplies(got["supplies"])
	if supplies != "":
		lines.append(supplies)
	if got["junk"]:
		lines.append("垃圾进了后备箱" if in_car else "垃圾背上了，回车边倒进后备箱（%d / %d）" % [state.bag.size(), GameState.BAG_SIZE])
	if hidden != "":
		lines.append("捡到装饰：%s！" % Catalog.FACILITIES[hidden]["name"])
	if in_car and not got["junk"]:
		lines.append("后备箱满了，垃圾没带上")
	hud.show_toast("拆开%s\n%s" % [Props.ALL[prop]["name"], "\n".join(lines)])


## 走到车边，背着的垃圾一件件飞进后备箱。
func _unload_bag() -> void:
	if car.distance_to(player.position) > 3.0 and flow.is_on_foot():
		_keep_bag = false
	if _keep_bag or state.bag.is_empty() or car.distance_to(player.position) > 3.0 and flow.is_on_foot():
		return
	var moved := state.unload()
	for i in mini(moved.size(), 8):
		effects.collect(Shapes.model_mesh(Props.ALL[moved[i]]["parts"]), player.position + Vector3.UP, car, i * 0.07)
	if not moved.is_empty():
		Sounds.play("clank", -6.0)
		hud.show_toast("%d 件垃圾倒进后备箱，分解机开始干活" % moved.size())
	_full_warned = _full_warned and not state.bag.is_empty()
	if not state.bag.is_empty() and not _full_warned:
		_full_warned = true
		hud.show_toast("后备箱满了，等分解机腾出地方")


func _show_transfer() -> void:
	var counts: Dictionary[String, int] = {}
	for prop in state.bag:
		counts[prop] = counts.get(prop, 0) + 1
	hud.ui.inventory_popup.show_stock(_junk_items(counts), _junk_items(state.factory.trunk),
		"%d / %d" % [state.bag.size(), GameState.BAG_SIZE], "%d / %d" % [state.factory.trunk_count(), state.build.trunk()])


static func _junk_items(counts: Dictionary[String, int]) -> Array[UiItem]:
	var items: Array[UiItem] = []
	for prop in counts:
		var item := UiItem.make(prop, Props.ALL[prop]["name"], _junk_kind(prop), "×%d" % counts[prop])
		item.icon = Icons.icon("junk:" + prop)
		items.append(item)
	return items


static func _junk_kind(prop: String) -> String:
	var cost: Dictionary = Props.ALL[prop]["cost"]
	var most := ""
	for id: String in cost:
		if most == "" or cost[id] > cost[most]:
			most = id
	return {"scrap": "metal", "parts": "metal", "electronics": "metal", "wood": "wood", "plastic": "plastic"}.get(most, "other")


## 开车撞到的东西。区域里只捡垃圾，公路上连部件一起捡。
func _on_driver_picked(prop: String, from: Vector3) -> void:
	if flow.state == GameFlow.State.CRUISING:
		_collect(prop, randi(), "", from, car, true)
		return
	state.salvaged += 1
	if Props.ALL[prop]["cost"].is_empty():
		return
	if state.factory.store(prop):
		effects.collect(Shapes.model_mesh(Props.ALL[prop]["parts"]), from, car, 0.0)
		hud.show_toast("撞下%s，丢进后备箱（%d / %d）" % [Props.ALL[prop]["name"], state.factory.trunk_count(), state.build.trunk()])
	else:
		hud.show_toast("后备箱满了，%s没带上" % Props.ALL[prop]["name"])


# ---- 工坊 ----

func _run_factory(delta: float) -> void:
	var before := state.factory.level()
	for event in state.factory.tick(delta, state):
		var made: Dictionary = event["made"]
		for id: String in made:
			hud.feed(id, made[id])
		if event.has("spot"):
			_show_drone_catch(event["spot"])
		elif flow.state == GameFlow.State.IN_CAR and not made.is_empty():
			effects.number(car.machine_position(event["machine"]), "+" + Factory.describe(made), Color(0.75, 1.0, 0.62))
			Sounds.play("clank", -20.0, 0.2)
	_announce_level(before)
	car.animate_machines(state.factory, delta)
	if hud.factory_panel.visible:
		hud.factory_panel.refresh(state)


## 无人机把外面的东西叼回来。
func _show_drone_catch(id: int) -> void:
	if world.plan == null:
		return
	var spot := world.plan.spots[id]
	if id == _salvaging:
		_stop_salvage()
	world.remove_spot(id)
	if flow.is_on_foot() or flow.state == GameFlow.State.DRIVING:
		effects.collect(Shapes.model_mesh(Props.ALL[spot.prop]["parts"]), spot.position + Vector3.UP * 2.0, car, 0.3)


func _announce_level(before: int) -> void:
	if state.factory.level() <= before:
		return
	Sounds.play("win", -8.0)
	hud.show_alert("工坊 %d 级" % state.factory.level())
	hud.show_toast(Factory.unlocks(state.factory.level()))


func _on_machine_built(id: String) -> void:
	var build := state.build
	var problem := build.craft_problem(id)
	var spot := build.suggest_anywhere(id)
	if problem == "" and not build.place(id, spot.at, spot.turn, spot.storey):
		hud.show_toast("车里放不下了，先在“装修”里腾块地方")
	if problem == "" and build.has(id):
		car.rebuild(build, state.turret_gun())
		if not player.is_outside():
			player.get_up()
			player.position = car.free_spot(player.position)
	_factory_done(build.has(id))


func _factory_done(done: bool) -> void:
	Sounds.play("weld" if done else "tap", -8.0)
	if done:
		_save()


## 离开的这段时间工坊没停，告诉玩家攒了多少。
func _welcome_back(seconds: float) -> void:
	seconds = minf(seconds, GameState.MAX_AWAY)
	if seconds < 90.0 or flow.state != GameFlow.State.IN_CAR and flow.state != GameFlow.State.EXPLORING:
		return
	var before := state.factory.level()
	var made := state.factory.catch_up(seconds, state)
	for id: int in state.taken[flow.zone_index]:
		world.remove_spot(id)
	if made.is_empty():
		return
	var minutes := roundi(seconds / 60.0)
	var text := "你不在的 %s，工坊没有停：\n\n%s" % [
		"%d 小时 %d 分" % [minutes / 60, minutes % 60] if minutes >= 60 else "%d 分钟" % minutes, Factory.describe(made)]
	if state.factory.level() > before:
		text += "\n\n工坊升到了 %d 级" % state.factory.level()
	hud.show_dialog("欢迎回来", text, [["收下", func() -> void: _save()]])


# ---- 打架和感染 ----

func _fight() -> void:
	if _is_attacking() and _salvaging < 0:
		battle.player_attack()
	var gun := state.weapon().is_gun() and not state.is_zombie and state.supplies["ammo"] > 0
	player.model.pose = ActorModel.Pose.AIM if gun and _salvaging < 0 and battle.locked_target() != null \
		else (ActorModel.Pose.REACH if state.is_zombie else ActorModel.Pose.NORMAL)


func _check_infection() -> void:
	if not state.must_choose() or switching or hud.is_blocking() or not flow.is_on_foot():
		return
	var options: Array = []
	if state.supplies["serum"] > 0:
		options.append(["打血清（还有 %d 支）" % state.supplies["serum"], func() -> void:
			state.use_serum()
			player.set_look(state)
			hud.show_toast("血清起效了，你还是人")])
	options.append(["变成丧尸，继续玩", func() -> void:
		state.turn_into_zombie()
		player.set_look(state)
		Sounds.play("groan1")
		hud.show_alert("你变成了丧尸")])
	hud.show_dialog("感染到了 100", "身体开始不听使唤。\n\n打一支血清，感染清零，继续做人。\n\n或者变成丧尸：别的丧尸不再理你，力气更大，拆东西更快；但不能用武器，也没人敢和你说话。以后做出血清还能变回来。", options)


func _on_player_down() -> void:
	if switching:
		return
	flow.try_enter_car()
	_stop_salvage()
	Sounds.play("lose")
	_switch(func() -> void:
		battle.calm()
		for i in 20:
			# 分成小步走，天黑天亮都不会漏掉。
			_skip_hours(_FAINT_HOURS / 20.0)
		state.health = minf(_FAINT_HEALTH, state.max_health())
		state.food = maxf(0.0, state.food - 15.0)
		_unload_bag()
		_sit_inside()
		hud.show_dialog("你昏倒了", "醒来时躺在车里，不知道是怎么爬回来的。\n拆到的东西都还在，过去了两个小时，饱食少了 15。", [["继续", func() -> void: pass]])
		_save())


# ---- 昼夜 ----

## 时间什么时候在走：在外面、在车里、开车都走；开着界面、改造、拼武器时停下。
func _is_time_running() -> bool:
	return not switching and not _title_open and not hud.is_blocking() and flow.state != GameFlow.State.BUILDING


## 躺在床上时间过得快，车一挨打就惊醒。
func _run_time(delta: float) -> void:
	if not _is_time_running():
		return
	var asleep := _is_sleeping()
	if asleep and _slept > 0.5 and state.car_health < _car_before_sleep - 1.0:
		player.get_up()
		hud.show_toast("车被砸得哐哐响，你惊醒了")
		asleep = false
	_slept = _slept + delta if asleep else 0.0
	if _slept <= delta:
		_car_before_sleep = state.car_health
	match state.pass_time(delta * (_SLEEP_SPEED if asleep and _slept > 1.0 else 1.0)):
		"dusk":
			_on_dusk()
		"dawn":
			_on_dawn()


func _is_sleeping() -> bool:
	return player.is_resting() and _lying and flow.state in [GameFlow.State.IN_CAR, GameFlow.State.CRUISING]


## 夜里人在车里时，外面的丧尸照样来。
func _is_under_siege() -> bool:
	return flow.state == GameFlow.State.IN_CAR and state.clock.is_night()


func _skip_hours(hours: float) -> void:
	var rate := (DayClock.NIGHT_SECONDS if state.clock.is_night() else DayClock.DAY_SECONDS) \
		/ (24.0 - DayClock.DUSK + DayClock.DAWN if state.clock.is_night() else DayClock.DUSK - DayClock.DAWN)
	match state.pass_time(hours * rate):
		"dusk":
			_on_dusk()
		"dawn":
			_on_dawn()


func _on_dusk() -> void:
	Sounds.play("horde", -10.0)
	hud.show_alert("合成机响了，守到天亮" if state.siege else "天黑了", true)
	hud.show_toast("丧尸变多了，也更凶了。今晚会有 %d 波尸潮冲着车来" % state.night_waves().size())
	_play_ambience()
	if flow.state != GameFlow.State.CRUISING:
		if state.build.has_camp() and not car.camp.is_out():
			hud.show_toast("今晚会有 %d 波尸潮冲着车来\n点右上角“展开营地”，把护栏竖起来" % state.night_waves().size())
		battle.start_night()
		battle.visible = true


func _on_dawn() -> void:
	var final := state.siege
	state.siege = false
	if final:
		state.flags["vaccine"] = true
	Sounds.play("win")
	_play_ambience()
	battle.end_night()
	if flow.state != GameFlow.State.CRUISING:
		if flow.state == GameFlow.State.IN_CAR:
			battle.calm()
			battle.visible = false
		var lines := state.finish_night(not player.is_outside())
		car.camp.refresh()
		var ground := car.outline_box()
		if car.camp.is_out():
			var space := car.camp.area().grow(0.5)
			ground = AABB(Vector3(space.position.x, 0, space.position.y), Vector3(space.size.x, 1, space.size.y))
		var box := car.transform * ground
		world.refresh_spots(Rect2(box.position.x, box.position.z, box.size.x, box.size.z))
		battle.repopulate(world.plan)
		hud.show_alert("天亮了")
		hud.show_toast("撑过了第 %d 夜\n%s" % [state.nights, "\n".join(lines)])
	else:
		state.finish_night()
		hud.show_alert("天亮了")
	_save()
	if final:
		_show_ending()


func _on_car_wrecked() -> void:
	if switching:
		return
	_leave_gun()
	if flow.try_park():
		driver.stop()
	flow.try_enter_car()
	_stop_salvage()
	Sounds.play("lose")
	_switch(func() -> void:
		var retry := state.siege
		var lost := state.wreck_car()
		state.health = maxf(state.health, minf(_FAINT_HEALTH, state.max_health()))
		battle.populate(world.plan)
		_play_ambience()
		_sit_inside()
		hud.show_dialog("车被拆烂了", "丧尸闹到天亮才散。你在残骸里缩了一夜，车勉强还能修。\n\n%s%s\n\n天黑前把营地展开，护栏和炮台升上去，记得修车。" % [
			"被抢走了" + Catalog.describe(lost) + "。" if not lost.is_empty() else "没什么值钱的可抢。",
			"\n合成机停了，下一个夜晚会重新响起来。" if retry else ""], [["继续", func() -> void: pass]])
		_save())


func _play_ambience() -> void:
	if flow.state == GameFlow.State.IN_CAR or flow.state == GameFlow.State.CRUISING:
		_play_records()
	else:
		_outside_sounds()


func _show_ending() -> void:
	Sounds.play("win")
	hud.show_dialog("疫苗做好了", "合成机亮起绿灯的时候，太阳刚好出来。\n第一批疫苗装上了你的车。\n\n守了 %d 夜，拆了 %d 样东西，打倒 %d 只丧尸。\n世界要慢慢恢复了，路还长，家就在车上。" % [
		state.nights, state.salvaged, state.kills], [["继续开", func() -> void: pass]])


# ---- 任务 ----

func _check_quest() -> void:
	if Quests.advance(state) <= 0:
		return
	Sounds.play("pickup")
	hud.show_alert("新目标")
	world.refresh_landmarks()
	_save()


func _use_landmark(id: String) -> void:
	var person := World.LANDMARKS[id].has("look")
	if person and state.is_zombie:
		hud.show_toast("对方看见你就往后退。先打一支血清变回人再来。")
		return
	match id:
		"sample":
			_take("sample", "拿到病毒样本。下一步要找草药和合成机。")
		"filter":
			_take("filter", "拿到净水滤芯。林婶一定用得上。")
		"lin":
			_talk_to_lin()
		"can":
			_talk_to_can()
		"synth":
			if state.flags.has("vaccine"):
				hud.show_toast("合成机还在生产疫苗")
			elif state.flags.has("synth"):
				hud.show_toast("合成机正在预热，天黑以后会响一整夜" if not state.siege else "合成机响着，守到天亮就好了")
			elif state.flags.has("sample") and state.flags.has("herb"):
				_take("synth", "合成机启动了。天黑以后它会响一整夜，丧尸会从四面八方过来，先把车收拾结实。")


func _take(flag: String, text: String) -> void:
	state.flags[flag] = true
	Sounds.play("win", -6.0)
	hud.show_toast(text)
	world.refresh_landmarks()
	_save()


func _talk_to_lin() -> void:
	var text := "“车不错。需要吃的就自己摘，别客气。”"
	if not state.flags.has("met_lin"):
		state.flags["met_lin"] = true
		text = "“别怕，我这里没有丧尸。你在找疫苗的材料？我种的草药正好能用。\n不过营地的净水器坏了，草药快旱死了。工地里有一台大过滤器，你把滤芯拆回来，草药就归你。”"
		state.gain_supplies({"food": 3})
		hud.show_toast("林婶给了你 3 份食物")
	elif state.flags.has("filter") and not state.flags.has("herb"):
		state.flags["herb"] = true
		state.gain_supplies({"food": 3, "serum": 1})
		text = "“水通了！草药给你，再带上一支血清。\n研究所在北边，合成机应该还能用。它一响，整片的丧尸都会来，你把车收拾结实了再去。”"
	elif not state.flags.has("filter"):
		text = "“滤芯在工地那台蓝色的大过滤器上，小心戴安全帽的那些家伙。”"
	Sounds.play("pickup")
	hud.show_dialog("林婶", text, [["知道了", func() -> void: _save()]])


func _talk_to_can() -> void:
	state.flags["met_can"] = true
	var short := state.build.cost_problem(Quests.CAN_COST)
	var has_bed := state.build.placed.any(func(item: Placement) -> bool: return item.id == "bed")
	if short != "" or not has_bed:
		var needs: Array[String] = []
		if short != "":
			needs.append(short)
		if not has_bed:
			needs.append("车里还没有床")
		hud.show_dialog("阿灿", "“我是修车的，被困在这儿三天了。\n给我 10 个电子件修好对讲机，车上再给我留张床，我就跟你走。晚上我帮你开枪，天亮了帮你修车。”\n\n%s。" % "，".join(needs), [["回头再来", func() -> void: _save()]])
		return
	hud.show_dialog("阿灿", "“电子件有了，床也有了。那我可就上车了！”", [["一起走", func() -> void:
		state.build.pay(Quests.CAN_COST)
		state.flags["can_joined"] = true
		Sounds.play("win", -4.0)
		hud.show_toast("阿灿加入了：夜里在车边帮你开枪，天亮后修车 60 点")
		world.refresh_landmarks()
		_save()], ["再等等", func() -> void: pass]])


## 目标的位置，不在这个区域时是 null。回车的方向另有箭头。
func _target_position() -> Variant:
	var step := Quests.step(state)
	if step.has("zone") and step["zone"] == flow.zone_index and step.has("target"):
		return world.plan.landmarks[step["target"]] + Vector3.UP * 1.6
	return null


# ---- 开车 ----

func _on_zone_chosen(index: int) -> void:
	if switching or index == flow.zone_index:
		return
	if flow.try_park():
		driver.stop()
		_depart(index)
		if flow.state == GameFlow.State.IN_CAR:
			# 走不了，继续开。
			_start_driving()
		return
	_depart(index)


func _depart(index: int) -> void:
	var problem := Quests.zone_problem(state, index)
	if problem != "":
		hud.hide_map()
		hud.show_toast(problem)
		return
	if not flow.try_depart(index, state.build.cruise_seconds()):
		return
	hud.hide_map()
	if state.fuel < GameState.TRIP_FUEL:
		hud.show_toast("油不够，硬开过去，车体耐久 -20")
	if state.siege:
		hud.show_toast("你丢下合成机走了，得再守一夜才行")
	car.camp.stow()
	state.start_trip()
	roadside = Roadside.new(state.build.roadside_count(), randi())
	state.plan = null
	_switch(func() -> void:
		battle.clear()
		world.unload()
		car.transform = Transform3D.IDENTITY
		road.start_trip(roadside)
		road.visible = true
		Sounds.ambience({"engine": -10.0, "wind": -16.0, "music": -12.0})
		_show_road_view())


## 自己开时镜头在车后面；自动巡航时坐在车里，可以到处走走。
func _show_road_view() -> void:
	if _manual:
		_hide_player()
		driver.start(Driver.Mode.ROAD)
		return
	driver.stop()
	car.transform = Transform3D.IDENTITY
	_sit_inside()


func _set_manual(manual: bool) -> void:
	if flow.state != GameFlow.State.CRUISING or manual == _manual:
		return
	_manual = manual
	_switch(_show_road_view)


func _cruise(delta: float) -> void:
	if _manual:
		driver.tick_road(delta, flow, roadside)
	else:
		road.advance(flow.tick_cruise(delta, hud.cruise_pace()))
	if flow.has_arrived():
		_switch(func() -> void:
			flow.try_arrive()
			state.zone = flow.zone_index
			road.visible = false
			driver.stop()
			state.car_pose = Transform3D.IDENTITY
			car.transform = Transform3D.IDENTITY
			_show_zone()
			_sit_inside()
			_save()
			hud.show_alert(ZonePlan.ZONES[flow.zone_index]["name"]))


func _pick_roadside() -> void:
	var index := roadside.reachable()
	if index < 0:
		return
	roadside.things[index].taken = true
	_collect(roadside.things[index].prop, randi(), "", road.thing_position(index) + Vector3.UP, player, true)
	Sounds.play("break", -4.0)


# ---- 改造和拼装 ----

## decorating 是从“装修”进来的：直接翻到家具那一页，站在原地看。
func _open_garage(weapon_mode: bool, decorating := false) -> void:
	if not flow.try_start_building():
		return
	_switch(func() -> void:
		player.get_up()
		player.process_mode = Node.PROCESS_MODE_DISABLED
		if weapon_mode:
			forge.open()
		elif decorating:
			build_mode.open(BuildMode.Tab.SURVIVE)
		else:
			build_mode.open())


func _open_welding() -> void:
	if switching:
		return
	_switch(func() -> void:
		build_mode.close()
		car.visible = true
		workshop.open())


func _close_garage() -> void:
	if switching:
		return
	if workshop.is_open():
		# 焊完回到改造界面。
		_switch(func() -> void:
			workshop.close()
			car.rebuild(state.build, state.turret_gun())
			build_mode.open())
		return
	if not flow.try_finish_building():
		return
	_switch(func() -> void:
		build_mode.close()
		forge.close()
		car.rebuild(state.build, state.turret_gun())
		world.park_car(car.transform, car.outline_box())
		player.set_look(state)
		_sit_inside(player.position)
		_save())


# ---- 在车里过日子 ----

## 手边能用的东西是第几件，车外或者没有时是 -1。
func _reachable_item() -> int:
	if player.is_outside() or player.is_resting() or flow.state == GameFlow.State.CRUISING and _manual:
		return -1
	return car.usable_item(player.position, player.look_direction())


func _use_item() -> void:
	if player.is_resting():
		player.get_up()
		return
	var index := _reachable_item()
	if index < 0:
		return
	var item := state.build.placed[index]
	match Catalog.FACILITIES[item.id]["use"]:
		"sit", "lie":
			var pose := car.rest_pose(index)
			player.rest(pose[0], pose[1], pose[2])
			_lying = Catalog.FACILITIES[item.id]["use"] == "lie"
			hud.show_toast("躺下睡一会儿，时间过得很快。推摇杆起身" if _lying else "歇一会儿，生命慢慢恢复。推摇杆起身")
		"lamp":
			item.off = not item.off
			car.refresh_item(index)
			Sounds.play("tap")
		"music":
			item.off = not item.off
			Sounds.play("tap")
			_play_records()
		"eat":
			_on_action("food")
		"play":
			hud.show_toast("扔了三镖，%d 环" % randi_range(3, 60) if item.id == "dartboard" else "打了一局，%d 分" % (randi_range(12, 999) * 10))
			Sounds.play("pickup")
		"pet":
			hud.show_toast("橘猫翻了个身，呼噜呼噜" if item.id == "cat_bed" else "抱了抱毛绒熊，心里踏实多了")
			Sounds.play("pickup", -10.0)
		"factory":
			_on_action("factory")
		"storage":
			_open_bag(BagPanel.Tab.STORAGE)
		"forge":
			_on_action("weapon")


## 手边的东西能做什么，写在按钮上。
func _use_text() -> String:
	if player.is_resting():
		return "起身"
	var index := _reachable_item()
	if index < 0:
		return ""
	var item := state.build.placed[index]
	var name: String = Catalog.FACILITIES[item.id]["name"]
	match Catalog.FACILITIES[item.id]["use"]:
		"sit":
			return "坐下"
		"lie":
			return "睡觉"
		"lamp":
			return ("打开" if item.off else "关掉") + name
		"music":
			return ("弹吉他" if item.id == "guitar" else "放音乐") if item.off else "停下音乐"
		"eat":
			return "吃东西"
		"play":
			return "玩" + name
		"pet":
			return "摸摸猫" if item.id == "cat_bed" else "抱抱熊"
		"factory":
			return "看工坊" if flow.state == GameFlow.State.IN_CAR else ""
		"storage":
			return "打开" + name
	return "合成武器" if flow.state == GameFlow.State.IN_CAR else ""


## 站在梯子边才有上下楼的按钮。
func _ladder_text(step: int) -> String:
	var target := car.storey() + step
	if player.is_outside() or player.is_resting() or target < 0 or target >= state.build.storeys() or not car.near_ladder(player.position):
		return ""
	return "上楼" if step > 0 else "下楼"


## 坐着躺着慢慢回血，站在篝火边也回。
func _rest(delta: float) -> void:
	if flow.is_on_foot() and _is_time_running():
		var heat := car.camp.warmth(player.position)
		if heat > 0.0 and state.health > 0.0:
			state.health = minf(state.max_health(), state.health + delta * heat)
	if player.is_resting():
		state.health = minf(state.max_health(), state.health + delta * 1.0)


## 车里有东西在放音乐，背景音乐就大声一点。
func _play_records() -> void:
	var playing := state.build.placed.any(func(item: Placement) -> bool:
		return Catalog.FACILITIES[item.id].get("use") == "music" and not item.off)
	if flow.state == GameFlow.State.CRUISING:
		Sounds.ambience({"engine": -14.0, "wind": -20.0, "music": 0.0 if playing else -12.0})
	else:
		Sounds.ambience({"night" if state.clock.is_night() else "wind": -22.0 if playing else -14.0, "music": 0.0 if playing else -10.0})


# ---- 标题画面 ----

func _open_title() -> void:
	_title_open = true
	car.show_interior(false)
	$TitleCamera.make_current()
	$TitleCamera.global_transform = _title_view()
	var options: Array = [["继续" if state.salvaged > 0 else "开始", _close_title]]
	if state.salvaged > 0:
		options.append(["重新开始", _ask_new_game])
	options.append(["画质：" + ("高" if sky.high_quality else "流畅"), _toggle_quality])
	hud.show_title("公路求生", "捡垃圾，分解，加工，越做越大。\n把一辆破出租车，变成会跑的工坊和家。", options)


func _close_title() -> void:
	_title_open = false
	_switch(func() -> void:
		_sit_inside()
		if state.saved_at > 0.0:
			_welcome_back(Time.get_unix_time_from_system() - state.saved_at)
			state.saved_at = 0.0)


func _ask_new_game() -> void:
	hud.show_dialog("重新开始？", "现在的车、武器和进度都会清掉，不能找回。", [
		["不，继续原来的", _open_title],
		["清掉，重新开始", func() -> void:
			_use_state(GameState.new())
			_save()
			_close_title()]])


func _toggle_quality() -> void:
	_set_quality(not sky.high_quality)
	_open_title()


func _set_quality(high: bool) -> void:
	sky.high_quality = high
	SaveFile.new(_settings_path()).write({"quality": "high" if high else "low"})


func _settings() -> Dictionary:
	return SaveFile.new(_settings_path()).read()


func _settings_path() -> String:
	return save_path.get_basename() + "_settings.json"


## 持续低于 24 帧就自动换成流畅画质。
func _watch_speed(delta: float) -> void:
	if not sky.high_quality or stats.fps <= 0.0 or DisplayServer.get_name() == "headless":
		return
	_slow_seconds = _slow_seconds + delta if stats.fps < 24.0 else 0.0
	if _slow_seconds > 6.0:
		_set_quality(false)
		hud.show_toast("手机有点吃力，已换成流畅画质")


func _title_view() -> Transform3D:
	var angle := Time.get_ticks_msec() * 0.00012 + 2.4
	var from := Vector3(sin(angle) * 9.5, 2.8, cos(angle) * 9.5)
	return Transform3D(Basis.IDENTITY, car.position + from).looking_at(car.position + Vector3(0, 0.4, 0))


# ---- 其他 ----

func _save() -> void:
	var data := state.to_dict()
	if flow.state == GameFlow.State.CRUISING:
		# 路上退出，下次直接从目的地开始。
		data["zone"] = flow.destination
	elif flow.state == GameFlow.State.DRIVING:
		data["car_at"] = [car.position.x, car.position.z, car.rotation.y]
	if not SaveFile.new(save_path).write(data):
		hud.show_toast("存档失败，请检查手机剩余空间")


func _notification(what: int) -> void:
	if state == null:
		return
	if what == NOTIFICATION_APPLICATION_PAUSED:
		_left_at = Time.get_unix_time_from_system()
		_save()
	elif what == NOTIFICATION_APPLICATION_RESUMED and _left_at > 0.0 and not _title_open:
		_welcome_back(Time.get_unix_time_from_system() - _left_at)
		_left_at = 0.0


## 渐黑、替换画面、渐亮。
func _switch(swap: Callable) -> void:
	switching = true
	var tween := create_tween()
	tween.tween_method(hud.set_fade, 0.01, 1.0, _FADE_SECONDS)
	await tween.finished
	# 完全变黑后再等一帧才替换，玩家不会看到物体突然消失。
	await get_tree().process_frame
	swap.call()
	await get_tree().physics_frame
	await get_tree().physics_frame
	tween = create_tween()
	tween.tween_method(hud.set_fade, 1.0, 0.0, _FADE_SECONDS)
	await tween.finished
	switching = false


func _show_zone() -> void:
	_salvaging = -1
	_cracks.clear()
	car.camp.forget_ground()
	world.load_zone(flow.zone_index, state)
	state.plan = world.plan
	world.park_car(car.transform, car.outline_box())
	car.camp.refresh()
	battle.populate(world.plan)
	_outside_sounds()


func _outside_sounds() -> void:
	Sounds.ambience({"night": -6.0, "music": -14.0} if state.clock.is_night() else {"wind": -14.0, "music": -10.0})


func _sway() -> Vector2:
	var strength := flow.speed_ratio() * state.build.sway()
	var time := flow.travelled * 10.0
	return Vector2(_noise.get_noise_2d(time, 0.0), _noise.get_noise_2d(0.0, time)) * 0.5 * strength


func _refresh_hud() -> void:
	hud.show_foes(get_viewport().get_camera_3d(), battle.foes if battle.visible else ([] as Array[Zombie]))
	hud.show_status(state, stats.summary() if OS.is_debug_build() else "")
	hud.set_threat(UiData.ThreatLevel.ZOMBIE if battle.visible and battle.hunting_count() > 0 else UiData.ThreatLevel.NONE)
	hud.set_camp("" if not state.build.has_camp() or not _can_camp() else ("收营地" if car.camp.is_out() else "展开营地"),
		state.clock.is_night() and not car.camp.is_out())
	hud.set_objective(Quests.step(state)["text"], Quests.side_text(state))
	hud.set_marker(null, null, 0.0)
	match flow.state:
		GameFlow.State.IN_CAR:
			hud.show_cabin(_use_text(), _ladder_text(1), _ladder_text(-1))
		GameFlow.State.CRUISING:
			hud.set_objective("开往%s，还有 %d 秒" % [ZonePlan.ZONES[flow.destination]["name"], ceili(flow.cruise_remaining())],
				"撞上发蓝光的东西就能捡走，躲开报废车" if _manual else "")
			_show_route()
			if _manual:
				hud.show_ride(true, ["", ""], ["auto", "自动巡航"], {})
			else:
				var near := roadside.reachable()
				hud.show_ride(false, ["pick", "搜刮" + Props.ALL[roadside.things[near].prop]["name"] if near >= 0 else "路边没东西"], ["", ""],
					{"up": _ladder_text(1), "down": _ladder_text(-1), "use": _use_text(), "skip": "快进", "drive": "自己开"}, near >= 0)
		GameFlow.State.DRIVING:
			hud.show_ride(true, ["exit", "停车搜刮"], ["park", "车内管理"], {})
			_show_zone_goal()
		GameFlow.State.EXPLORING:
			_show_walk()
		GameFlow.State.GUNNING:
			hud.set_objective(gunner.title() if gunner.slot != "" else "", "拖动瞄准，按住攻击键开火")
			hud.show_walk("离开炮台", "", 0.0, false)
			hud.set_way_back(0.0, -1.0)
			hud.set_cross(gunner.slot != "", gunner.slot != "" and gunner.aimed_at() != null)


## 公路上：走了几成，前面是什么。自动巡航只看路边能捡的，自己开还要提醒报废车和丧尸。
func _show_route() -> void:
	const AHEAD := 160.0
	var next := -1
	for i in roadside.things.size():
		var thing := roadside.things[i]
		if thing.taken or roadside.offset(i) > 0.0 or roadside.offset(i) < -AHEAD or not _manual and thing.kind != Roadside.Kind.SIDE:
			continue
		if next < 0 or roadside.offset(i) > roadside.offset(next):
			next = i
	var progress := flow.travelled / GameFlow.ROUTE
	var speed := flow.speed
	if next < 0:
		hud.set_route(progress, UiData.Poi.PLACE, ZonePlan.ZONES[flow.destination]["name"], GameFlow.ROUTE - flow.travelled, speed)
		return
	var found := roadside.things[next]
	var kind: UiData.Poi = {Roadside.Kind.WRECK: UiData.Poi.WRECK, Roadside.Kind.FOE: UiData.Poi.ZOMBIE}.get(found.kind, UiData.Poi.LOOT)
	var title: String = Foes.ALL[found.prop]["name"] if found.kind == Roadside.Kind.FOE else Props.ALL[found.prop]["name"]
	hud.set_route(progress, kind, title, -roadside.offset(next), speed)


## 在区域里开车没有固定路线，只显示目标有多远。
func _show_zone_goal() -> void:
	var target: Variant = _target_position()
	if target == null:
		hud.set_route(-1.0, UiData.Poi.NONE, "", 0.0, driver.speed)
		return
	hud.set_route(-1.0, UiData.Poi.PLACE, "目标", _flat_distance(target, car.position), driver.speed)
	hud.set_marker(get_viewport().get_camera_3d(), target, _flat_distance(target, car.position))


## 准星落在攻击键会打到或砸到的东西上；没有目标就不显示，免得挡着人。
func _show_walk() -> void:
	var camera := get_viewport().get_camera_3d()
	var near := _target_spot()
	var foe := battle.locked_target()
	var title := ""
	var ratio := 0.0
	var aim: Variant = null
	if near >= 0:
		var spot := world.plan.spots[near]
		title = Props.ALL[spot.prop]["name"]
		ratio = _cracks.get(near, 0.0) / float(Props.ALL[spot.prop]["time"])
		aim = spot.position + Vector3.UP * minf(1.0, Props.bounds(spot.prop).size.y * 0.6)
	if foe != null:
		aim = foe.chest()
	hud.show_walk(_context_text(), title, ratio, _near_car())
	var seen: bool = aim != null and not camera.is_position_behind(aim)
	hud.set_cross(seen, foe != null, camera.unproject_position(aim) if seen else null)
	var back := (car.position - player.position).rotated(Vector3.UP, -player.view_yaw())
	hud.set_way_back(rad_to_deg(atan2(back.x, -back.z)), car.distance_to(player.position), -rad_to_deg(player.view_yaw()))
	var target: Variant = _target_position()
	hud.set_marker(camera, target, 0.0 if target == null else _flat_distance(target, player.position))


static func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _context_text() -> String:
	var landmark := world.nearest_landmark(player.position)
	if landmark != "":
		return World.LANDMARKS[landmark]["action"]
	if player.is_high():
		return "下来"
	if car.camp.near_lift(player.position):
		return "上高台"
	return "上车" if _near_car() else ""
