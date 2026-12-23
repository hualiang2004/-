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

var flow := GameFlow.new()
var stats := FrameStats.new()
var state: GameState

## 正在黑屏切换，期间不接受输入。
var switching := false

var _noise := FastNoiseLite.new()
## 正在拆的物件编号。
var _salvaging := -1
## 每件东西已经砸了几成，走开再回来接着砸。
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
## 睡下时修车铺的门和人的状况，变差了就惊醒。
var _door_before_sleep := 0.0
var _health_before_sleep := 0.0
## 自动巡航这一趟一共多远，画进度条用。
var _route_total := 1.0
var _look_left := 0.0
var _status_left := 0.0
## 离得最近的树枝或者树，隔一会儿才重新找。
var _hint: Variant = null
var _hint_until := 0
## 现在站在哪种地方，换了就报一下地名。
var _place := -1
## 切到后台的时刻，回来时把工坊的活补上。
var _left_at := 0.0
## 玩家自己整理过背包，走远以前不再自动倒进后备箱。
var _keep_bag := false
## 后备箱满的提醒不要刷屏。
var _full_warned := false

@onready var car: Car = $Car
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
@onready var shop: Shop = $Shop
@onready var cart: Cart = $Cart


func _ready() -> void:
	DisplayServer.screen_set_keep_on(true)
	hud.action_pressed.connect(_on_action)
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
	driver.route_ended.connect(_on_route_ended)
	shop.door_broken.connect(func() -> void: hud.show_alert("门被砸开了", true))
	hud.map_panel.closed.connect(hud.map_panel.close)
	hud.map_panel.pin_pressed.connect(func(at: Vector3) -> void:
		state.pin = at
		hud.map_panel.close()
		hud.show_toast("标好了，跟着绿色的标记走" if at != Vector3.INF else "标记取消了"))
	hud.map_panel.go_pressed.connect(_on_go_pressed)
	hud.tech_panel.closed.connect(func() -> void:
		hud.tech_panel.close()
		_save())
	hud.tech_panel.invest_pressed.connect(_on_invest)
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
	for part: Node in [build_mode, workshop, forge, battle, driver, gunner, car.camp, shop]:
		part.set("state", state)
	gunner.stop()
	driver.active = false
	driver.route.clear()
	battle.driving = false
	hud.factory_panel.close()
	hud.bag_panel.close()
	hud.map_panel.close()
	hud.tech_panel.close()
	_turret_shown = state.turret_gun()
	_salvaging = -1
	_cracks.clear()
	_place = -1
	car.transform = state.car_pose
	car.rebuild(state.build, state.turret_gun())
	car.camp.forget_ground()
	state.scout = world.standing_spots
	var inside := state.foot == Vector3.INF
	world.start(state, car.position if inside else state.foot)
	shop.reset()
	_park()
	car.camp.refresh()
	player.set_look(state)
	flow.state = GameFlow.State.IN_CAR if inside else GameFlow.State.EXPLORING
	if inside:
		_sit_inside()
	else:
		_stand_at(state.foot, -90.0)
	battle.populate()
	_show_dropped()
	_play_ambience()


## 车停在现在的位置，挡住走路。还没拼好的车不挡。
func _park() -> void:
	world.lift_car()
	if state.build.stage != CarBuild.Stage.PARTS:
		world.park_car(car.transform, car.outline_box())


## 人站在外面的某一处，第三人称。
func _stand_at(at: Vector3, yaw: float) -> void:
	car.show_interior(false)
	battle.visible = true
	player.process_mode = Node.PROCESS_MODE_INHERIT
	player.go_outside()
	player.teleport(at + Vector3.UP * 0.05, yaw, -14.0)


## 人回到车里，第一人称。at 是站在哪儿，默认在驾驶座旁边。
func _sit_inside(at: Variant = null) -> void:
	if at == null:
		car.set_storey(0)
		at = car.driver_spot()
	player.process_mode = Node.PROCESS_MODE_INHERIT
	car.visible = true
	car.show_interior(true)
	battle.visible = _is_under_siege() or flow.state == GameFlow.State.CRUISING
	player.enter_car(car, car.free_spot(at))
	_play_records()


func _process(delta: float) -> void:
	stats.tick()
	controls.mode = _touch_mode()
	if _title_open:
		$TitleCamera.global_transform = _title_view()
		sky.show_time(state.clock.hour, WorldMap.biome(WorldMap.index_at(car.position)), car.position)
		shop.tick(delta, player.position)
		cart.visible = false
		return
	var running := not switching and not hud.is_blocking()
	match flow.state:
		GameFlow.State.EXPLORING when running:
			battle.tick(delta)
			_salvage(delta)
			_fight()
			_unload_bag()
		GameFlow.State.DRIVING when running:
			battle.tick(delta)
			driver.tick(delta)
			driver.tick_view(delta)
		GameFlow.State.CRUISING when running:
			battle.tick(delta)
		GameFlow.State.GUNNING when running:
			battle.tick(delta)
			# 车可能就在这一下被拆烂，人已经不在炮台后面了。
			if flow.state == GameFlow.State.GUNNING:
				gunner.tick(_is_attacking())
		GameFlow.State.IN_CAR when running:
			if _is_under_siege():
				battle.tick(delta)
	_run_time(delta)
	_look_around(delta)
	_run_factory(delta)
	player.sway = _sway()
	shop.tick(delta, player.position)
	cart.visible = flow.is_on_foot() and state.has_cart() and not player.is_resting()
	if cart.visible:
		cart.follow(player, state.bag, delta)
	_rest(delta)
	_check_quest()
	_check_infection()
	_refresh_hud()
	_watch_speed(delta)
	_save_left -= delta
	if _save_left < 0.0:
		_save_left = 20.0
		_save()


## 车带着人自动往前开。和人的走动放在同一拍里算，人才不会从车里掉出去。
func _physics_process(delta: float) -> void:
	if state == null or _title_open or switching or hud.is_blocking() or flow.state != GameFlow.State.CRUISING:
		return
	var before := car.transform
	driver.tick(delta)
	car.sync_shell()
	player.carry(before, car.transform)


## 镜头跟着的人或者车在哪里。
func _focus() -> Vector3:
	return player.position if flow.is_on_foot() else car.position


## 附近的格子跟着人摆出来，走过的地方在地图上亮起来。
func _look_around(delta: float) -> void:
	var here := _focus()
	world.watch = here + Vector3.UP * (1.2 if flow.is_on_foot() else 1.0)
	var index := WorldMap.index_at(here)
	sky.show_time(state.clock.hour, WorldMap.biome(index), car.position)
	_look_left -= delta
	if _look_left > 0.0:
		return
	_look_left = 0.5
	var fresh := not state.seen.has(index)
	state.seen[index] = true
	if "antenna" in state.build.mounted.values():
		for x in [-1, 0, 1]:
			for y in [-1, 0, 1]:
				var next := WorldMap.cell(index) + Vector2i(x, y)
				if WorldMap.has_cell(next):
					state.seen[WorldMap.index_of(next)] = true
	if index != _place:
		if _place >= 0 and (WorldMap.zone_of(index) >= 0 or index == WorldMap.home_index()):
			hud.show_alert(WorldMap.title(index))
			if fresh:
				hud.show_toast("地图上多了一处：%s" % WorldMap.title(index))
		_place = index
	if state.pin != Vector3.INF and _flat_distance(state.pin, here) < 14.0 and not driver.is_auto():
		state.pin = Vector3.INF
	if driver.travelled > 120.0:
		state.flags["drove"] = true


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
			var driving := flow.state == GameFlow.State.DRIVING
			if flow.try_go(GameFlow.State.EXPLORING):
				if driving:
					driver.stop()
					_step_outside()
				else:
					_switch(_step_outside)
		"drive":
			_start_driving()
		"park":
			# 开着的时候回车里，或者叫停自动巡航。
			if flow.try_go(GameFlow.State.IN_CAR):
				var was_inside := not driver.is_auto()
				driver.stop()
				if was_inside:
					_switch(_sit_inside)
				battle.calm()
		"auto":
			_on_go_pressed(state.pin)
		"manual":
			driver.route.clear()
		"tree":
			_stop_salvage()
			hud.tech_panel.open(state)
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
			_stop_salvage()
			var heading := player.view_yaw() if flow.is_on_foot() else car.rotation.y
			hud.map_panel.open(state, _focus(), heading, not flow.is_on_foot() and flow.state != GameFlow.State.GUNNING)
		"build":
			_open_garage(false)
		"decorate":
			_open_garage(false, true)
		"use":
			_use_item()
		"weapon":
			_open_garage(true)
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
	hud.bag_panel.open(state, tab, not flow.is_on_foot() or _near_pile())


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
	if not flow.try_go(GameFlow.State.GUNNING):
		return
	_switch(func() -> void:
		player.get_up()
		_hide_player()
		battle.visible = true
		gunner.start(gunner.guns()[0])
		hud.show_toast("%s\n拖动瞄准，按住攻击键开火。换武器键换下一座" % gunner.title()))


func _leave_gun() -> void:
	if flow.state == GameFlow.State.GUNNING and flow.try_go(GameFlow.State.IN_CAR):
		gunner.stop()


## 一键展开、一键收起。护栏上有丧尸趴着也照样收。
func _toggle_camp() -> void:
	if not state.build.is_home() or not state.build.has_camp() or not _can_camp():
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
	if player.is_resting():
		player.get_up()
		return
	if _near_dropped():
		_pick_up_bag()
		return
	var landmark := world.nearest_landmark(player.position)
	if landmark != "":
		_use_landmark(landmark)
	elif _at_bay():
		_fit_next_part()
	elif shop.nearest(player.position) != "":
		_use_station(shop.nearest(player.position))
	elif _near_car():
		_stop_salvage()
		if not state.build.is_home():
			_start_driving()
		elif flow.try_go(GameFlow.State.IN_CAR):
			_unload_bag()
			_switch(func() -> void:
				battle.calm()
				_sit_inside()
				_save())


func _step_outside() -> void:
	car.show_interior(false)
	car.seat_driver(false, "", null)
	battle.visible = true
	player.process_mode = Node.PROCESS_MODE_INHERIT
	player.set_look(state)
	player.exit_car(car)
	_play_ambience()


## 从车里或者车边直接开走，自动巡航时接过方向盘。
func _start_driving() -> void:
	if state.build.stage == CarBuild.Stage.PARTS or flow.is_on_foot() and not _near_car():
		return
	var on_foot := flow.is_on_foot()
	if on_foot:
		_stop_salvage()
		_unload_bag()
	if not flow.try_go(GameFlow.State.DRIVING):
		return
	driver.route.clear()
	_hide_player()
	car.seat_driver(true, "zombie_hero" if state.is_zombie else "hero", null)
	battle.visible = true
	driver.start()
	Sounds.ambience({"engine": -12.0, "wind": -18.0, "music": -12.0})
	if state.fuel <= 0.0:
		hud.show_toast("没油了，只能慢慢挪。拆报废车、加油机能找到燃油")


# ---- 自动巡航 ----

## 沿着马路自己开到 at。有小屋时人回到车里，可以到处走；骨架车上只能坐着。
func _on_go_pressed(at: Vector3) -> void:
	if at == Vector3.INF or flow.is_on_foot():
		return
	var problem := driver.route_problem(at)
	if problem != "":
		hud.show_toast(problem)
		hud.map_panel.close()
		return
	state.pin = at
	hud.map_panel.close()
	if state.siege:
		hud.show_toast("你丢下合成机走了，得再守一夜才行")
	if flow.state == GameFlow.State.CRUISING or not state.build.is_home():
		driver.set_route(at)
		_route_total = maxf(1.0, driver.route_left())
		return
	var from_wheel := flow.state == GameFlow.State.DRIVING
	if not flow.try_go(GameFlow.State.CRUISING):
		return
	var begin := func() -> void:
		if from_wheel:
			_sit_inside()
		battle.visible = true
		driver.start(false)
		driver.set_route(at)
		_route_total = maxf(1.0, driver.route_left())
		_play_records()
	if from_wheel:
		_switch(begin)
	else:
		begin.call()


func _on_route_ended(reason: String) -> void:
	if flow.state == GameFlow.State.CRUISING and flow.try_go(GameFlow.State.IN_CAR):
		driver.stop()
		_play_records()
	Sounds.play("tap")
	hud.show_toast(reason if reason != "" else "到了：%s" % WorldMap.title(WorldMap.index_at(car.position)))
	if reason == "":
		state.pin = Vector3.INF
	_save()


func _hide_player() -> void:
	player.process_mode = Node.PROCESS_MODE_DISABLED
	player.model.visible = false
	car.show_interior(false)


func _near_car() -> bool:
	return state.build.stage != CarBuild.Stage.PARTS and not player.is_high() and car.distance_to(player.position) < Car.ENTER_DISTANCE


## 站在能倒东西的地方：车边，或者修车铺的院子里。
func _near_pile() -> bool:
	return Shop.is_home(player.position) or state.build.stage != CarBuild.Stage.PARTS and car.distance_to(player.position) < 3.0


# ---- 修车铺 ----

func _use_station(id: String) -> void:
	match id:
		"bench":
			_on_action("tree")
		"straw":
			var bed := Shop.at("straw")
			_stop_salvage()
			_unload_bag()
			player.lie_down(bed + Vector3(0, 0.42, 0.85), 0.0)
			_lying = true
			hud.show_toast("躺下睡一会儿，时间过得很快。推摇杆起身")
		"furnace", "grinder":
			_on_action("factory")
		"forge":
			_open_garage(true)


## 站在车棚里，车还没拼好。
func _at_bay() -> bool:
	return state.build.stage == CarBuild.Stage.PARTS and state.next_car_part() != "" and _flat_distance(player.position, state.car_pose.origin) < 4.2


func _fit_next_part() -> void:
	var id := state.next_car_part()
	if not state.fit_car_part(id):
		return
	var at := car.transform * (Car.frame_parts(id)[0][0] as Vector3)
	car.rebuild(state.build)
	Sounds.play("weld")
	Sounds.buzz(60)
	player.swing(0.5)
	player.shake(0.3)
	effects.ring(Vector3(at.x, 0.1, at.z), 2.2, Shapes.BLUE_GLOW)
	effects.burst(at, Shapes.WARM_GLOW, 14, 0.09)
	var left := state.car_parts_left().size()
	if left > 0:
		hud.show_toast("%s装上了，还差 %d 样" % [Tech.CAR_PARTS[id]["name"], left])
	else:
		Sounds.play("win")
		hud.show_alert("骨架车能开了")
		hud.show_toast("走到车边点“开车”。没有壳，丧尸会直接扑上来，先别往人堆里开")
		_park()
		if car.covers(player.position, 0.4):
			player.position = car.push_out(player.position, 0.5)
	_save()


func _on_invest(id: String) -> void:
	var stage := state.build.stage
	var put := Tech.invest(state, id)
	if put.is_empty() and not state.lit.has(id):
		hud.show_toast("手上没有它要的材料")
		return
	Sounds.play("weld" if state.lit.has(id) else "clank", -4.0)
	if state.lit.has(id):
		_on_lit(id, stage)
	hud.tech_panel.refresh()
	_save()


## 点亮了一个节点，世界里跟着变样。
func _on_lit(id: String, stage: CarBuild.Stage) -> void:
	Sounds.play("win", -6.0)
	Sounds.buzz(80)
	hud.show_alert("点亮：%s" % Tech.title(id))
	hud.show_toast(Tech.NODES[id]["gives"])
	shop.refresh()
	player.set_look(state)
	if stage != state.build.stage and flow.state == GameFlow.State.DRIVING:
		driver.stop()
		flow.try_go(GameFlow.State.EXPLORING)
		car.rebuild(state.build, state.turret_gun())
		_step_outside()
	elif state.build.stage != CarBuild.Stage.PARTS:
		_turret_shown = state.turret_gun()
		car.rebuild(state.build, _turret_shown)
	_park()
	if flow.is_on_foot():
		car.show_interior(false)
		if state.build.stage != CarBuild.Stage.PARTS and car.covers(player.position, 0.4):
			player.position = car.push_out(player.position, 0.5)


# ---- 掉在地上的包 ----

func _show_dropped() -> void:
	var old := get_node_or_null("DroppedBag")
	if old != null:
		old.free()
	if state.dropped.is_empty():
		return
	var bag := Shapes.model(Icons.parts_of("tool:pack"))
	bag.name = "DroppedBag"
	bag.material_overlay = Shapes.highlight()
	add_child(bag)
	bag.position = Vector3(state.dropped["at"][0], 0, state.dropped["at"][1])


func _near_dropped() -> bool:
	return not state.dropped.is_empty() and _flat_distance(player.position, Vector3(state.dropped["at"][0], 0, state.dropped["at"][1])) < 2.0


func _pick_up_bag() -> void:
	for prop: String in state.dropped["bag"]:
		state.bag.append(prop)
	hud.show_toast("包找回来了，里面 %d 件东西都在" % state.dropped["bag"].size())
	state.dropped = {}
	Sounds.play("pickup")
	_show_dropped()
	_save()


# ---- 拆东西 ----

## 按着攻击键，跟前没有要打的丧尸，就砸身边的东西。砸到一半走开，进度留着。
func _salvage(delta: float) -> void:
	var near := _target_spot()
	var spot := world.spot(near)
	var problem := state.bag_problem(spot.prop) if spot != null else ""
	world.highlight(near, problem != "")
	if near < 0 or player.is_resting() or not _is_attacking() or _has_foe():
		_stop_salvage()
		return
	if problem != "":
		_stop_salvage()
		hud.show_toast(problem)
		return
	if near != _salvaging:
		_stop_salvage()
		_salvaging = near
		_clank_left = 0.0
	_cracks[near] = _cracks.get(near, 0.0) + delta / state.salvage_seconds(spot.prop)
	player.face(spot.position)
	world.shake_spot(near, 0.025)
	_clank_left -= delta
	if _clank_left <= 0.0:
		_clank_left = 0.42
		player.swing(0.4)
		Sounds.play("clank", -4.0, 0.2)
		Sounds.buzz(15)
		var dust: Color = Shapes.WOOD if Props.TRUNKS.has(spot.prop) else Shapes.WARM_GLOW
		effects.burst(spot.position + Vector3.UP * minf(1.0, Props.bounds(spot.prop).size.y * 0.6), dust, 3, 0.05)
	if _cracks[near] >= 1.0:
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
	if spot.prop in ["tree", "pine"]:
		for flag: String in ["tree1", "tree2", "trees"]:
			if not state.flags.has(flag):
				state.flags[flag] = true
				break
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
		lines.append("丢上了车" if in_car else "背上了 %d / %d" % [state.bag.size(), state.bag_size()])
	if hidden != "":
		lines.append("捡到装饰：%s！" % Catalog.FACILITIES[hidden]["name"])
	if in_car and not got["junk"]:
		lines.append("料堆满了，没带上")
	if Props.ALL[prop].has("kit"):
		lines.push_front("底下压着一副完好的车架！")
	hud.show_toast("%s\n%s" % [Props.ALL[prop]["name"], "\n".join(lines)])


## 走到车边或者修车铺，背着的东西一件件飞进料堆。
func _unload_bag() -> void:
	var near := not flow.is_on_foot() or _near_pile()
	if not near:
		_keep_bag = false
	if _keep_bag or state.bag.is_empty() or not near:
		return
	var before := state.build.materials.duplicate()
	var moved := state.unload()
	var target: Node3D = shop.pile if Shop.is_home(player.position) and flow.is_on_foot() else car
	for i in mini(moved.size(), 8):
		effects.collect(Shapes.model_mesh(Props.ALL[moved[i]]["parts"]), player.position + Vector3.UP, target, i * 0.07)
	for material: String in before:
		if state.build.materials[material] > before[material]:
			hud.feed(material, state.build.materials[material] - before[material])
	if not moved.is_empty():
		Sounds.play("clank", -6.0)
		hud.show_toast("%d 件东西倒进料堆%s" % [moved.size(), "，分解机开始干活" if state.lit.has("grinder") else ""])
	_full_warned = _full_warned and not state.bag.is_empty()
	if not state.bag.is_empty() and not _full_warned:
		_full_warned = true
		hud.show_toast("料堆满了，先在“成长”里花掉一些")


func _show_transfer() -> void:
	var counts: Dictionary[String, int] = {}
	for prop in state.bag:
		counts[prop] = counts.get(prop, 0) + 1
	hud.ui.inventory_popup.show_stock(_junk_items(counts), _junk_items(state.factory.trunk),
		"%d / %d" % [state.bag.size(), state.bag_size()], "%d / %d" % [state.factory.trunk_count(), state.build.trunk()])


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


## 开车撞到的东西：木头石头进料堆，别的丢上车。
func _on_driver_picked(prop: String, from: Vector3) -> void:
	state.salvaged += 1
	if Props.ALL[prop]["cost"].is_empty():
		return
	if state.stow(prop):
		effects.collect(Shapes.model_mesh(Props.ALL[prop]["parts"]), from, car, 0.0)
		hud.show_toast("撞下%s，丢上了车" % Props.ALL[prop]["name"])
	else:
		hud.show_toast("料堆满了，%s没带上" % Props.ALL[prop]["name"])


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
	var spot := world.spot(id)
	if spot == null or not world.has_spot(id):
		return
	if id == _salvaging:
		_stop_salvage()
	world.remove_spot(id)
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
	if seconds < 90.0 or flow.is_moving() or not state.lit.has("grinder"):
		return
	var before := state.factory.level()
	var made := state.factory.catch_up(seconds, state)
	for id: int in state.taken.keys():
		if world.has_spot(id):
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
	if not state.must_choose() or switching or hud.is_blocking() or not flow.is_on_foot() or player.is_resting():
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
	var home := state.build.is_home()
	var final := state.siege
	if home and flow.is_on_foot():
		flow.try_go(GameFlow.State.IN_CAR)
	_stop_salvage()
	Sounds.play("lose")
	_switch(func() -> void:
		player.get_up()
		var lost := not state.bag.is_empty()
		if lost:
			# 包留在倒下的地方，自己回去捡。
			state.dropped = {"at": [player.position.x, player.position.z], "bag": state.bag.duplicate()}
			state.bag.clear()
			_show_dropped()
		battle.clear()
		for i in 20:
			# 分成小步走，天黑天亮都不会漏掉。
			_skip_hours(_FAINT_HOURS / 20.0)
		state.health = minf(_FAINT_HEALTH, state.max_health())
		state.food = maxf(0.0, state.food - 15.0)
		if home:
			_sit_inside()
		else:
			_stand_at(Shop.at("straw") + Vector3(-1.6, 0, -1.2), 90.0)
		_arrive_here()
		hud.show_dialog("你昏倒了", "醒来时躺在%s里，不知道是怎么爬回来的。\n过去了两个小时，饱食少了 15。%s" % [
			"车" if home else "修车铺", "\n背着的东西掉在了倒下的地方，地图上标出来了，回去还能捡。" if lost else ""], [["继续", func() -> void:
				# 昏着的时候天亮了，疫苗也做好了。
				if final and not state.siege:
					_show_ending()]])
		_save())


## 突然到了一个远地方：先把周围摆好，再让人看见。
func _arrive_here() -> void:
	world.watch = _focus()
	world.finish_loading()
	battle.populate()


# ---- 昼夜 ----

## 时间什么时候在走：在外面、在车里、开车都走；开着界面、改造、拼武器时停下。
func _is_time_running() -> bool:
	return not switching and not _title_open and not hud.is_blocking() and flow.state != GameFlow.State.BUILDING


## 睡着时时间过得快，车、门或者人一挨打就惊醒。
func _run_time(delta: float) -> void:
	if not _is_time_running():
		return
	var asleep := _is_sleeping()
	if asleep and _slept > 0.5 and (state.car_health < _car_before_sleep - 1.0 or state.door < _door_before_sleep or state.health < _health_before_sleep - 1.0):
		player.get_up()
		hud.show_toast("外面砸得哐哐响，你惊醒了")
		asleep = false
	_slept = _slept + delta if asleep else 0.0
	if _slept <= delta:
		_car_before_sleep = state.car_health
	_door_before_sleep = state.door
	_health_before_sleep = state.health
	match state.pass_time(delta * (_SLEEP_SPEED if asleep and _slept > 1.0 else 1.0)):
		"dusk":
			_on_dusk()
		"dawn":
			_on_dawn()


func _is_sleeping() -> bool:
	return player.is_resting() and _lying and flow.state in [GameFlow.State.IN_CAR, GameFlow.State.CRUISING, GameFlow.State.EXPLORING]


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
	var waves := state.night_waves().size()
	if not state.build.is_home():
		var plan := "尸潮会冲着你来，躲进铺子守住门" if waves > 0 else "今晚没有尸潮，只有零星几只在转悠"
		hud.show_toast(plan + ("。去草床上睡到天亮" if state.lit.has("straw") and waves == 0 else ("。先封上门" if not state.lit.has("board") else "")))
	elif state.build.has_camp() and not car.camp.is_out() and not flow.is_moving():
		hud.show_toast("今晚会有 %d 波尸潮冲着车来\n点右上角“展开营地”，把护栏竖起来" % waves)
	else:
		hud.show_toast("丧尸变多了，也更凶了。今晚会有 %d 波尸潮冲着车来" % waves)
	_play_ambience()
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
	if flow.state == GameFlow.State.IN_CAR:
		battle.calm()
		battle.visible = false
	var lines := state.finish_night(not flow.is_on_foot())
	shop.refresh()
	car.camp.refresh()
	var ground := car.outline_box()
	if car.camp.is_out():
		var space := car.camp.area().grow(0.5)
		ground = AABB(Vector3(space.position.x, 0, space.position.y), Vector3(space.size.x, 1, space.size.y))
	var box := car.transform * ground
	world.refresh_spots([Rect2(box.position.x, box.position.z, box.size.x, box.size.z),
		Rect2(player.position.x - 1.5, player.position.z - 1.5, 3, 3)])
	hud.show_alert("天亮了")
	hud.show_toast("撑过了第 %d 夜\n%s" % [state.nights, "\n".join(lines)])
	_save()
	if final:
		_show_ending()


func _on_car_wrecked() -> void:
	if switching:
		return
	_leave_gun()
	var home := state.build.is_home()
	if driver.active:
		driver.stop()
	flow.try_go(GameFlow.State.IN_CAR if home else GameFlow.State.EXPLORING)
	_stop_salvage()
	Sounds.play("lose")
	_switch(func() -> void:
		var retry := state.siege
		var lost := state.wreck_car()
		state.health = maxf(state.health, minf(_FAINT_HEALTH, state.max_health()))
		battle.end_night()
		_play_ambience()
		if home:
			_sit_inside()
		else:
			_step_outside()
		battle.populate()
		hud.show_dialog("车被拆烂了", "丧尸闹到天亮才散。你在残骸里缩了一夜，车勉强还能修。\n\n%s%s\n\n%s" % [
			"被抢走了" + Catalog.describe(lost) + "。" if not lost.is_empty() else ("它们只冲着合成机来，东西都还在。" if retry else "没什么值钱的可抢。"),
			"\n合成机停了，下一个夜晚会重新响起来。" if retry else "",
			"天黑前把营地展开，护栏和炮台升上去，记得修车。" if home else "骨架车挡不住丧尸，夜里把它停在一边，人躲进铺子里。"], [["继续", func() -> void: pass]])
		_save())


func _play_ambience() -> void:
	if flow.state in [GameFlow.State.IN_CAR, GameFlow.State.CRUISING]:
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
		"plan_van", "plan_fire", "plan_tesla":
			var opens: String = {"plan_van": "面包车", "plan_fire": "消防车", "plan_tesla": "电弧塔"}[id]
			_take(id, "拿到%s的图纸，去“成长”里看看还要什么" % opens)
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
		text = "“水通了！草药给你，再带上一支血清。\n研究所在东北边的采石岭后头，隧道让废车堵着，得有切割机。\n合成机应该还能用，它一响，整片的丧尸都会来，你把车收拾结实了再去。”"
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


## 目标的位置，不用去哪儿时是 null。刚开局的几步指着最近的树枝和树。
func _target_position() -> Variant:
	var target: Variant = Quests.target(state)
	if target != null:
		return target + Vector3.UP * 1.6
	var wanted: Array = {"gather": ["branches", "stones"], "trees": ["tree", "pine"]}.get(Quests.step(state)["id"], [])
	if wanted.is_empty() or not flow.is_on_foot() or state.bag.size() >= state.bag_size():
		return null
	if Time.get_ticks_msec() < _hint_until:
		return _hint
	_hint_until = Time.get_ticks_msec() + 400
	var best: Variant = null
	var nearest := 60.0
	for spot in world.standing_spots():
		if spot.prop in wanted and spot.position.distance_to(player.position) < nearest:
			nearest = spot.position.distance_to(player.position)
			best = spot.position + Vector3.UP * 1.2
	_hint = best
	return best


# ---- 改造和拼装 ----

## decorating 是从“装修”进来的：直接翻到家具那一页，站在原地看。
func _open_garage(weapon_mode: bool, decorating := false) -> void:
	if not flow.try_go(GameFlow.State.BUILDING):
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
		_park()
		player.set_look(state)
		if flow.is_on_foot():
			_stand_at(player.position, rad_to_deg(player.view_yaw()))
		else:
			_sit_inside(player.position)
		_save())


# ---- 在车里过日子 ----

## 手边能用的东西是第几件，车外或者没有时是 -1。
func _reachable_item() -> int:
	if player.is_outside() or player.is_resting():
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
		var heat := maxf(car.camp.warmth(player.position), shop.warmth(player.position))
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
	hud.show_title("公路求生", "从两手空空开始，砍树，捡废铁，拼出第一辆车。\n再一点点把它变成会跑的工坊和家。", options)


func _close_title() -> void:
	_title_open = false
	_switch(func() -> void:
		if flow.is_on_foot():
			_stand_at(state.foot, -90.0)
			if state.salvaged == 0:
				hud.show_toast("左半屏拖动走路，右半屏拖动转视角\n按住攻击键：捡东西、砍树、打丧尸")
		else:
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
	# 画质设置一直没变过，老版本留下的也能用。
	return SaveFile.new(_settings_path()).read(2)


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
	var time := Time.get_ticks_msec() * 0.001
	if state.build.stage == CarBuild.Stage.PARTS or Shop.is_home(car.position):
		# 修车铺和车棚，镜头在马路对面轻轻晃。
		var eye := Vector3(-4.5 + sin(time * 0.10) * 1.2, 2.5, 9.5 + cos(time * 0.13) * 1.5)
		return Transform3D(Basis.IDENTITY, eye).looking_at(Vector3(14.0, 1.6, 1.0))
	var angle := time * 0.12 + 2.4
	var from := Vector3(sin(angle) * 9.5, 2.8, cos(angle) * 9.5)
	return Transform3D(Basis.IDENTITY, car.position + from).looking_at(car.position + Vector3(0, 0.4, 0))


# ---- 其他 ----

func _save() -> void:
	if driver.active:
		state.car_pose = car.transform
	if not _title_open:
		var out := flow.is_on_foot() or not state.build.is_home()
		state.foot = (player.position if flow.is_on_foot() else car.exit_spots()[0]) * Vector3(1, 0, 1) if out else Vector3.INF
		if flow.is_on_foot() and player.is_high():
			state.foot = Vector3.INF
	if not SaveFile.new(save_path).write(state.to_dict()):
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


func _outside_sounds() -> void:
	Sounds.ambience({"night": -6.0, "music": -14.0} if state.clock.is_night() else {"wind": -14.0, "music": -10.0})


func _sway() -> Vector2:
	if flow.state != GameFlow.State.CRUISING:
		return Vector2.ZERO
	var strength := driver.speed / Catalog.TOP_SPEED * state.build.sway()
	var time := driver.travelled * 10.0
	return Vector2(_noise.get_noise_2d(time, 0.0), _noise.get_noise_2d(0.0, time)) * 0.5 * strength


func _refresh_hud() -> void:
	hud.show_foes(get_viewport().get_camera_3d(), battle.foes if battle.visible else ([] as Array[Zombie]))
	_status_left -= get_process_delta_time()
	if _status_left <= 0.0:
		# 数字不用每帧都算。
		_status_left = 0.15
		hud.show_status(state, stats.summary() if OS.is_debug_build() else "")
	hud.set_threat(UiData.ThreatLevel.ZOMBIE if battle.visible and battle.hunting_count() > 0 else UiData.ThreatLevel.NONE)
	hud.set_camp("" if not state.build.is_home() or not state.build.has_camp() or not _can_camp() else ("收营地" if car.camp.is_out() else "展开营地"),
		state.clock.is_night() and not car.camp.is_out())
	hud.set_objective(Quests.step(state)["text"], Quests.side_text(state))
	hud.set_marker(null, null, 0.0)
	match flow.state:
		GameFlow.State.IN_CAR:
			hud.show_cabin(_use_text(), _ladder_text(1), _ladder_text(-1))
		GameFlow.State.CRUISING:
			_show_route()
			hud.show_ride(false, ["park", "停车"], ["drive", "自己开"],
				{"up": _ladder_text(1), "down": _ladder_text(-1), "use": _use_text()})
		GameFlow.State.DRIVING:
			if driver.is_auto():
				_show_route()
				hud.show_ride(false, ["exit", "停下来"], ["manual", "自己开"], {})
			else:
				_show_goal()
				hud.show_ride(true, ["exit", "停车下来"], ["park", "车内管理"] if state.build.is_home() else ["", ""],
					{"auto": "自动巡航" if state.pin != Vector3.INF else ""})
		GameFlow.State.EXPLORING:
			_show_walk()
		GameFlow.State.GUNNING:
			hud.set_objective(gunner.title() if gunner.slot != "" else "", "拖动瞄准，按住攻击键开火")
			hud.show_walk("离开炮台", "", 0.0, false)
			hud.set_way_back(0.0, -1.0)
			hud.set_cross(gunner.slot != "", gunner.slot != "" and gunner.aimed_at() != null)


## 自动巡航：走了几成，还剩多远。
func _show_route() -> void:
	var left := driver.route_left()
	hud.set_route(clampf(1.0 - left / _route_total, 0.0, 1.0), UiData.Poi.PLACE,
		WorldMap.title(WorldMap.index_at(state.pin)) if state.pin != Vector3.INF else "目的地", left, driver.speed)


## 自己开车时，显示标记的地方或者任务目标有多远。
func _show_goal() -> void:
	var target: Variant = state.pin if state.pin != Vector3.INF else _target_position()
	if target == null:
		hud.set_route(-1.0, UiData.Poi.NONE, "", 0.0, driver.speed)
		return
	var away := _flat_distance(target, car.position)
	hud.set_route(-1.0, UiData.Poi.PLACE, "标记" if state.pin != Vector3.INF else "目标", away, driver.speed)
	hud.set_marker(get_viewport().get_camera_3d(), target, away)


## 准星落在攻击键会打到或砸到的东西上；没有目标就不显示，免得挡着人。
func _show_walk() -> void:
	var camera := get_viewport().get_camera_3d()
	var near := _target_spot()
	var foe := battle.locked_target()
	var title := ""
	var ratio := 0.0
	var aim: Variant = null
	if near >= 0:
		var spot := world.spot(near)
		title = _verb(spot.prop) + Props.ALL[spot.prop]["name"]
		ratio = _cracks.get(near, 0.0)
		aim = spot.position + Vector3.UP * minf(1.0, Props.bounds(spot.prop).size.y * 0.6)
	if foe != null:
		aim = foe.chest()
	hud.show_walk(_context_text(), title, ratio, _near_car())
	var seen: bool = aim != null and not camera.is_position_behind(aim)
	hud.set_cross(seen, foe != null, camera.unproject_position(aim) if seen else null)
	var target: Variant = _target_position()
	var bearings := {}
	if _flat_distance(player.position, Shop.at("bay")) > 30.0:
		bearings["home"] = _bearing(Shop.at("bay"))
	if target != null:
		bearings["goal"] = _bearing(target)
	if state.pin != Vector3.INF:
		bearings["pin"] = _bearing(state.pin)
	if not state.dropped.is_empty():
		bearings["bag"] = _bearing(Vector3(state.dropped["at"][0], 0, state.dropped["at"][1]))
	var has_car := state.build.stage != CarBuild.Stage.PARTS
	hud.set_way_back(_bearing(car.position), car.distance_to(player.position) if has_car else -1.0, -rad_to_deg(player.view_yaw()), bearings)
	hud.set_marker(camera, target, 0.0 if target == null else _flat_distance(target, player.position))


## 那里在镜头正前方的左边还是右边，单位是度，隔两度才变一次，免得一直重画。
func _bearing(at: Vector3) -> float:
	var way := (at - player.position).rotated(Vector3.UP, -player.view_yaw())
	return snappedf(rad_to_deg(atan2(way.x, -way.z)), 2.0)


static func _verb(prop: String) -> String:
	if prop in ["branches", "stones"]:
		return "捡"
	if prop in ["tree", "pine", "bush", "log_pile"]:
		return "砍"
	return "敲" if prop in ["ore", "bricks"] else "拆"


static func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _context_text() -> String:
	if player.is_resting():
		return "起身"
	if _near_dropped():
		return "捡回背包"
	var landmark := world.nearest_landmark(player.position)
	if landmark != "":
		return World.LANDMARKS[landmark]["action"]
	if player.is_high():
		return "下来"
	if car.camp.near_lift(player.position):
		return "上高台"
	if _at_bay():
		return "装上" + Tech.CAR_PARTS[state.next_car_part()]["name"]
	var station := shop.nearest(player.position)
	if station != "":
		return Shop.STATIONS[station]["action"]
	return "上车" if _near_car() and state.build.is_home() else ""
