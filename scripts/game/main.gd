class_name Main
extends Node3D
## 游戏入口：把 GameFlow 和 GameState 的变化翻译成画面切换，把按钮翻译成操作。

## 升级时那句话最多写几样。
const _NEWS := 6
const _FADE_SECONDS := 0.35
## 昏倒耽误几个小时。
const _FAINT_HOURS := 2.0
## 睡觉时时间快几倍。
const _SLEEP_SPEED := 15.0
## 砍下来的材料飞出来时缩到图标模型的几成。
const _CHUNK := 0.4
## 收招的时候点了一下攻击，记住这么久，收完就接着打。
const _TAP_MEMORY := 0.3
## 合成机响着的时候离开研究所，过几秒就算丢下它了。
const _LEAVE_SECONDS := 10.0
## 最后一夜守赢，零号倒下到弹出结局隔多久。
const _FALL_SECONDS := 2.2
## 车离得多近才搬得动大件。
const _LOAD_DISTANCE := 45.0
const _RETRY := "备好了再守一夜，下次来的会少一些。"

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

## 在屋里屋外摆工作台、炉子这些。
var placer := Placer.new()

var _noise := FastNoiseLite.new()
var _hud_feed := HudFeed.new(self)
## 正在拆的物件编号。
var _salvaging := -1
## 拆东西抡到哪儿了，每一下多长。
var _chop_time := 0.0
var _chop_beat := 1.0
## 收招时点的那一下还记着几秒。
var _tap_left := 0.0
## 感染快到顶的提醒说过了。
var _fever_warned := false
## 上次看到的人物等级，涨了就报喜。
var _hero_level := 0
## 打开改造界面时车几级。
var _car_level := 0
## 离开响着的合成机，还剩几秒。
var _leave_left := _LEAVE_SECONDS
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
@onready var dread: Dread = $Dread
var mates := Mates.new()
var holds: Array[Stronghold] = [Stronghold.new("toll"), Stronghold.new("stilts"), Posse.new("block"), Posse.new("raid"), Quarry.new(), LogYard.new()]
var errands := Errands.new()
var wayside := Wayside.new()
var lair := Lair.new()
## 离人最近的那座营地。
var hold: Stronghold:
	get:
		return battle.hold
var mask := MaskView.new()
var caster := Caster.new(self)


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
	build_mode.changed.connect(func() -> void:
		if state.build.car_level > _car_level:
			_announce_car()
		_car_level = state.build.car_level
		_save())
	build_mode.closed.connect(_close_garage)
	build_mode.weld_requested.connect(_open_welding)
	add_child(placer)
	placer.setup(self)
	placer.finished.connect(_on_station_placed)
	hud.bag_panel.place_pressed.connect(place_kit)
	hud.bag_panel.pack_pressed.connect(func(id: String) -> void:
		state.build.homestead.take(id)
		shop.refresh()
		_save())
	workshop.changed.connect(_save)
	forge.changed.connect(_save)
	forge.closed.connect(_close_garage)
	driver.picked.connect(_on_driver_picked)
	driver.route_ended.connect(_on_route_ended)
	driver.stranded.connect(func() -> void:
		hud.show_toast("这儿过不去，绕到前面的马路上接着走")
		_switch(driver.put_on_road))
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
	car.height = world.height
	car.tow.world = world
	battle.player_down.connect(_on_player_down)
	battle.car_destroyed.connect(_on_car_wrecked)
	battle.crystal_found.connect(func(tier: String) -> void: hud.feed(tier, 1))
	battle.boss_fell.connect(_on_boss_fell)

	sky.car = car
	sky.high_quality = _settings().get("quality", "high") == "high"
	Comfort.load_dict(_settings())
	hud.keys_changed.connect(_save_settings)
	mates.car = car
	mates.world = world
	mates.battle = battle
	add_child(mates)
	battle.mate_out = mates.out_position
	battle.holds = holds
	for each in holds:
		each.car = car
		each.world = world
		each.battle = battle
		each.effects = effects
		add_child(each)
		each.said.connect(hud.show_toast)
		each.fee_due.connect(_on_fee_due)
		each.cleared.connect(_on_hold_cleared.bind(each))
	add_child(errands)
	errands.setup(car, world, battle, effects, mates, [holds[2], holds[3]] as Array[Posse])
	errands.said.connect(hud.show_toast)
	errands.failed.connect(func(title: String, why: String) -> void:
		Sounds.play("lose", -4.0)
		_tell(title, why))
	add_child(wayside)
	wayside.setup(car, world, battle, effects, sky, player, driver)
	wayside.goal = _target_position
	wayside.said.connect(hud.show_toast)
	wayside.gained.connect(_on_wayside_gained)
	add_child(lair)
	lair.setup(car, world, battle, effects, player)
	lair.cleared.connect(_on_lair_cleared)
	battle.screened = lair.screens
	add_child(mask)
	player.splashed.connect(func() -> void: battle.splash(player.position))
	mates.said.connect(hud.show_toast)
	mates.felled.connect(_on_mate_felled)
	mates.brought.connect(_on_mate_brought)
	_use_state(GameState.from_dict(SaveFile.new(save_path).read()))
	if show_title:
		_open_title()


## 换上一份进度：新游戏和读档都走这里。
func _use_state(new_state: GameState) -> void:
	state = new_state
	for part: Node in [build_mode, workshop, forge, battle, driver, gunner, car.camp, car.tow, shop, placer, mates] + holds + [errands, wayside, lair]:
		part.set("state", state)
	placer.drop()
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
	_hero_level = 0
	_place = -1
	car.transform = state.car_pose
	car.rebuild(state.build, state.turret_gun())
	car.camp.forget_ground()
	state.scout = world.standing_spots
	player.surface = world.height
	player.crowd = battle.slide_past
	var inside := state.foot == Vector3.INF
	world.start(state, car.position if inside else state.foot)
	shop.reset()
	car.put(state.car_pose)
	_park()
	car.camp.refresh()
	player.set_look(state)
	flow.state = GameFlow.State.IN_CAR if inside else GameFlow.State.EXPLORING
	if inside:
		_sit_inside()
	else:
		_stand_at(state.foot, -90.0)
	battle.populate()
	battle.bring_back(state.wave_left)
	dread.reset()
	_show_dropped()
	_show_relief()
	_play_ambience()


## 车停在现在的位置，挡住走路。还没拼好的车不挡。
func _park() -> void:
	world.lift_car()
	car.tow.arrange()
	if state.build.stage != CarBuild.Stage.PARTS:
		world.park_car(car.parked_blocks())


## 人站在外面的某一处，第三人称。
func _stand_at(at: Vector3, yaw: float) -> void:
	car.show_interior(false)
	battle.visible = true
	player.process_mode = Node.PROCESS_MODE_INHERIT
	player.go_outside()
	player.teleport(Vector3(at.x, maxf(at.y, world.height(at)) + 0.05, at.z), yaw, -14.0)


## 人回到车里，第一人称。at 是站在哪儿，默认在驾驶座旁边。
func _sit_inside(at: Variant = null) -> void:
	if at == null:
		car.set_storey(0)
		at = car.driver_spot()
	player.process_mode = Node.PROCESS_MODE_INHERIT
	car.visible = true
	car.show_interior(true)
	battle.visible = true
	player.enter_car(car, car.free_spot(at))
	_play_records()


func _process(delta: float) -> void:
	stats.tick()
	controls.mode = _touch_mode()
	if _title_open:
		$TitleCamera.global_transform = _title_view()
		sky.show_time(state.clock.hour, Lands.of(WorldMap.index_at(car.position))["row"], car.position)
		shop.tick(delta, player.position)
		cart.visible = false
		return
	var running := not switching and not hud.is_blocking()
	match flow.state:
		GameFlow.State.EXPLORING when running and placer.is_active():
			battle.tick(delta)
			placer.tick()
		GameFlow.State.EXPLORING when running:
			battle.tick(delta)
			_salvage(delta)
			_fight(delta)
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
				gunner.tick(_is_attacking(), delta)
		GameFlow.State.IN_CAR when running:
			if _is_under_siege():
				battle.tick(delta)
			else:
				battle.idle(delta)
	_run_time(delta)
	if _is_time_running():
		caster.tick(delta)
	_look_around(delta)
	_breathe(delta)
	_run_factory(delta)
	if not hud.is_blocking():
		mates.driving = flow.state in [GameFlow.State.DRIVING, GameFlow.State.CRUISING]
		mates.hidden = flow.state in [GameFlow.State.BUILDING, GameFlow.State.GUNNING]
		mates.tick(delta)
		errands.tick(delta)
		wayside.tick(delta)
		lair.tick(delta)
		for each in holds:
			each.tick(delta)
	player.sway = _sway() + dread.view_tilt(player.view_yaw())
	shop.tick(delta, player.position)
	cart.visible = flow.is_on_foot() and state.has_cart() and not player.is_resting()
	if cart.visible:
		cart.follow(player, state.cargo(), delta)
	_rest(delta)
	_check_quest()
	_announce_hero()
	_check_infection()
	_hud_feed.refresh()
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
	world.on_foot = flow.is_on_foot()
	player.shelter = world.roof_over(player.position) if world.on_foot else null
	player.ground = world.height(player.position)
	sky.day = state.clock.day
	sky.horde = _is_under_siege() and state.clock.is_night()
	sky.indoors = player.shelter != null and player.shelter.closed
	sky.dark = sky.indoors and player.shelter.dark
	var index := WorldMap.index_at(here)
	sky.show_time(state.clock.hour, Lands.of(index)["row"], car.position)
	_look_left -= delta
	if _look_left > 0.0:
		return
	_look_left = 0.5
	_settle_car()
	_free_from_car()
	var fresh := not state.seen.has(index)
	state.seen[index] = true
	# 站在山顶的瞭望点，或者车上架了天线，周围几格也看得清。
	var sight := 2 if world.on_foot and world.at_lookout(player.position) else (1 if "antenna" in state.build.mounted.values() else 0)
	if sight > 0:
		for x in range(-sight, sight + 1):
			for y in range(-sight, sight + 1):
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
	if driver.active and here.z < WorldMap.LANDMARKS["city_exit"].z:
		state.flags["city_exit"] = true


## 毒雾：吸进去、罐子用掉多少，听见什么、看见什么。打开面板时停下。
func _breathe(delta: float) -> void:
	var here := Vector2(_focus().x, _focus().z)
	var clean := Miasma.PURIFIER in state.build.mounted.values() and not driver.active
	Mire.cleared = Vector3(car.position.x, car.position.z, Miasma.CLEAR_REACH) if clean else Vector3.ZERO
	var thick := Mire.poison(here)
	var outside := flow.is_on_foot()
	battle.sight_share = Miasma.sight_share(thick) if outside else 1.0
	player.wade = Miasma.WADE if outside and Water.depth(here) > 0.0 and Mire.deck(here, WorldMap.index_at(_focus())) <= 0.0 else 1.0
	if hud.is_blocking() or switching:
		mask.tick(0.0, 0.0, 0.0, false, false)
		return
	var choking := Miasma.breathe(state, thick, not outside, delta)
	mask.tick(delta, thick, Miasma.strain(state, thick), Miasma.has_mask_on(state) and outside, choking)


## 车停在坡上时，那一格刚摆出来或者换了车身，要重新踩稳。存档里也只记平的位置。
func _settle_car() -> void:
	if driver.active or not world.is_loaded(WorldMap.index_at(car.position)):
		return
	var pose := car.settled(car.transform)
	if pose.is_equal_approx(car.transform):
		return
	if not flow.is_on_foot():
		player.carry(car.transform, pose)
	car.transform = pose
	state.car_pose = pose
	_park()
	car.camp.refresh()


## 人在车外却嵌进了车身里（比如车变大了），走不动，挪到车边空着的地方。站在车顶和架子上不算。
func _free_from_car() -> void:
	if flow.state != GameFlow.State.EXPLORING or switching or player.is_resting() or not car.visible:
		return
	if state.build.is_home() and car.covers(player.position, -0.05) and player._is_blocked(player.position):
		player.exit_car(car)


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
		"gear":
			_open_bag(BagPanel.Tab.GEAR)
		"hero":
			_open_bag(BagPanel.Tab.HERO)
		"jump":
			player.jump()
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
		"swap":
			gunner.next()
			hud.show_toast(gunner.title())
		"medkit":
			_use(state.heal(), "生命恢复了", "不用包扎" if state.health >= state.max_health() and state.infection <= 0.0 else "没有急救包")
		"food":
			_use(state.eat(), "吃了一份食物", "没有食物" if state.supplies["food"] <= 0 else "已经吃饱了")
		"serum":
			if _use(state.use_serum(), "血清起效了，感染清除", "现在不用打血清"):
				player.set_look(state)
		_ when id.begins_with("skill:"):
			if caster.use(id.get_slice(":", 1)):
				# 冷却尽快记进存档，关掉重开也还在。
				_save_left = minf(_save_left, 1.0)
		_ when id.begins_with("slot:"):
			_use_slot(state.quick.key(state, int(id.get_slice(":", 1))))
		_ when id.begins_with("tool:") or id.begins_with("weapon:"):
			_use_slot(id)


## 点了快捷栏的一格：武器拿到手上，药和吃的当场用掉，能摆的开始摆。
func _use_slot(key: String) -> void:
	var id := key.get_slice(":", 1)
	if placer.is_active() and key != "" and not key.begins_with("supply:"):
		# 再点一下手上那格就是收回去，点别的先收回再换。
		var same := key == "kit:home:" + placer.id
		placer.cancel()
		if same:
			return
	match key.get_slice(":", 0):
		"":
			hud.show_toast("这格空着，在背包里把东西拖进来")
		"weapon":
			if state.is_zombie:
				hud.show_toast("丧尸只会用爪子")
			elif flow.state == GameFlow.State.GUNNING:
				hud.show_toast("先从炮台上下来")
			elif state.hold(int(id)):
				Sounds.play("pickup", -8.0)
				player.set_look(state)
				hud.show_toast(state.weapon().title())
				# 黄框马上跳过去，不等状态栏下一次刷新。
				_hud_feed.refresh(true)
		"tool":
			if state.is_zombie:
				hud.show_toast("丧尸只会用爪子")
			elif flow.state == GameFlow.State.GUNNING:
				hud.show_toast("先从炮台上下来")
			elif state.hold_tool(id):
				_stop_salvage()
				Sounds.play("pickup", -8.0)
				player.set_look(state)
				hud.show_toast(Tech.tool_name(state, id))
				_hud_feed.refresh(true)
		"supply":
			_on_action(id)
		"kit":
			if flow.state == GameFlow.State.GUNNING:
				hud.show_toast("先从炮台上下来")
			else:
				place_kit(key.trim_prefix("kit:"))


## 这个技能现在用不了的原因，能用是空的。
func skill_problem(id: String) -> String:
	return caster.problem(id)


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
		hud.show_toast("%s\n拖动瞄准，按住攻击键开火。点“换炮台”换下一座" % gunner.title()))


func _leave_gun() -> void:
	if flow.state == GameFlow.State.GUNNING and flow.try_go(GameFlow.State.IN_CAR):
		gunner.stop()


## 一键展开、一键收起。护栏上有丧尸趴着也照样收。
func _toggle_camp() -> void:
	if not state.build.is_home() or not state.build.has_camp() or not _can_camp():
		return
	if not car.camp.is_out() and not car.camp.is_level():
		hud.show_toast("坡上不平，营地展不开，把车开到平地上")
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
	if _near_relief():
		_open_relief()
		return
	if _hold_text() != "":
		_use_hold()
		return
	var landmark := world.nearest_landmark(player.position)
	if landmark != "":
		_use_landmark(landmark)
	elif _wagon_door() >= 0:
		_enter_wagon(_wagon_door())
	elif _hitch_text() != "":
		_toggle_hitch()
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


# ---- 后面的车厢 ----

## 站在第几节能住人的车厢门口，没有返回 -1。
func _wagon_door() -> int:
	return car.tow.door_near(player.position) if state.build.is_home() and not player.is_high() else -1


## 从门口走进后面的车厢。出来还在这个门口。
func _enter_wagon(index: int) -> void:
	_stop_salvage()
	if not flow.try_go(GameFlow.State.IN_CAR):
		return
	_unload_bag()
	_switch(func() -> void:
		battle.calm()
		car.set_storey(CarBuild.WAGON + index)
		_sit_inside(car.driver_spot())
		_save())


## 人在后面的车厢里时，开车前先回到驾驶座旁边。
func _back_to_cab() -> void:
	if car.in_wagon() and not flow.is_on_foot():
		player.get_up()
		_sit_inside()


## 站在车钩边上能做什么。
func _hitch_text() -> String:
	return ("卸下车厢" if state.build.hitched else "挂上车厢") if car.tow.near_hook(player.position) else ""


func _toggle_hitch() -> void:
	if state.build.hitched:
		car.tow.unhitch()
		hud.show_toast("车厢卸在这儿了，车跑得快一些。回来停在它前面就能再挂上")
	else:
		var problem := car.tow.hitch_problem()
		if problem != "":
			hud.show_toast(problem)
			return
		car.tow.hitch()
		hud.show_toast("车厢挂好了。倒车会顺着开过来的路退")
	Sounds.play("clank", -4.0)
	Sounds.buzz(40)
	car.camp.refresh()
	_park()
	_save()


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
	car.set_storey(0)
	driver.route.clear()
	_hide_player()
	car.seat_driver(true, "zombie_hero" if state.is_zombie else "hero", null, state.worn)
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
		hud.show_toast("一离开研究所，合成机就会停，今晚就白守了")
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
	if from_wheel or car.in_wagon():
		_switch(func() -> void:
			_back_to_cab()
			begin.call())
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
	return state.build.stage != CarBuild.Stage.PARTS and not player.is_high() and car.cab_distance(player.position) < Car.ENTER_DISTANCE


## 站在能倒东西的地方：车边，或者修车铺的院子里。
func _near_pile() -> bool:
	return Shop.is_home(player.position) or state.build.stage != CarBuild.Stage.PARTS and car.distance_to(player.position) < 3.0


# ---- 修车铺 ----

func _use_station(id: String) -> void:
	match id:
		"bench":
			_on_action("tree")
		"straw":
			var bed := shop.seat("straw", state.build.homestead.placed["straw"])
			_stop_salvage()
			_unload_bag()
			player.lie_down(bed * Vector3(0, 0.50, 0.85), rad_to_deg(bed.basis.get_euler().y))
			_lying = true
			hud.show_toast("躺下睡一会儿，时间过得很快。推摇杆起身")
		"furnace", "grinder":
			_on_action("factory")
		"forge":
			_on_action("gear")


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


## 投料。car 是升车，wagon 是加车厢，别的是工坊节点。点亮过的设施再点就是摆放。
func _on_invest(id: String) -> void:
	if state.lit.has(id) and Homestead.of_node(id) != "":
		hud.tech_panel.close()
		place_kit("home:" + Homestead.of_node(id))
		return
	if id == Garage.CAR or id == Garage.WAGON:
		_invest_car(id)
		return
	var put := Tech.invest(state, id)
	if put.is_empty() and not state.lit.has(id):
		hud.show_toast("手上没有它要的材料")
		return
	Sounds.play("weld" if state.lit.has(id) else "clank", -4.0)
	if state.lit.has(id):
		_on_lit(id)
	hud.tech_panel.refresh()
	_save()


func _invest_car(id: String) -> void:
	var stage := state.build.stage
	var level := state.build.car_level
	var wagons: int = state.build.levels["trailer"]
	var put := Garage.invest(state) if id == Garage.CAR else Garage.invest_wagon(state)
	var done := state.build.car_level > level or state.build.levels["trailer"] > wagons
	if put.is_empty() and not done:
		hud.show_toast("手上没有它要的材料")
		return
	Sounds.play("weld" if done else "clank", -4.0)
	if done:
		if state.build.car_level > level:
			_announce_car()
		else:
			Sounds.play("win", -6.0)
			hud.show_alert("车厢 %d 级" % state.build.levels["trailer"])
		_show_new_car(stage)
	hud.tech_panel.refresh()
	_save()


## 车升级了，说清楚多了什么。
func _announce_car() -> void:
	var level := state.build.car_level
	Sounds.play("win", -6.0)
	Sounds.buzz(80)
	hud.show_alert("车辆 %d 级：%s" % [level, Catalog.CAR_LEVELS[level - 1]["name"]])
	var names := Garage.gives(level).map(func(item: Array) -> String: return item[0])
	hud.show_toast("能造：" + "、".join(names) if not names.is_empty() else Catalog.CAR_LEVELS[level - 1]["note"])


## 人升级了，说清楚学会了什么。
func _announce_hero() -> void:
	var level := state.hero_level()
	if _hero_level > 0 and level > _hero_level:
		var names: Array[String] = []
		for step in range(_hero_level + 1, level + 1):
			names.append_array(Skills.learns(step))
			for id in Gear.learns(step):
				names.append(Gear.name_of(id))
		Sounds.play("win", -8.0)
		hud.show_alert("人物 %d 级" % level)
		# 一下子升好几级时只写前几样，不然一行写不下。
		hud.show_toast("学会了：%s%s" % ["、".join(names.slice(0, _NEWS)), "等 %d 样" % names.size() if names.size() > _NEWS else ""])
	_hero_level = level


## 点亮了一个节点，世界里跟着变样。
func _on_lit(id: String) -> void:
	Sounds.play("win", -6.0)
	Sounds.buzz(80)
	hud.show_alert("点亮：%s" % Tech.title(id))
	hud.show_toast(Tech.NODES[id]["gives"])
	if state.build.homestead.packed(state.lit).has(Homestead.of_node(id)):
		hud.show_toast("%s做好了，在背包里。点“摆放”，自己挑个地方" % Homestead.title(Homestead.of_node(id)))
	shop.refresh()
	player.set_look(state)
	if state.build.stage != CarBuild.Stage.PARTS:
		_show_new_car(state.build.stage)


## 车变样了，重新画出来。stage 是变之前造到哪一步；刚从骨架变成小屋时人坐在车顶外面，要下来。
func _show_new_car(stage: CarBuild.Stage) -> void:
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


# ---- 自己选地方摆 ----

## 把背包里的一件拿出来摆，key 见 CarBuild.packed()。家里的设施在外面边走边挑，别的到改造界面里摆。
func place_kit(key: String) -> void:
	if switching:
		return
	var id := key.get_slice(":", 1)
	if key.begins_with("home:"):
		if flow.state != GameFlow.State.EXPLORING:
			hud.show_toast("先下车，再找地方摆")
			return
		_stop_salvage()
		if player.is_resting():
			player.get_up()
		placer.start(id)
		return
	if not state.build.is_home():
		hud.show_toast("车有了小屋才能装")
		return
	if flow.is_on_foot() and not _near_car():
		hud.show_toast("走到车边再摆")
		return
	_open_garage(false, false, key)


func _on_station_placed(id: String, placed: bool) -> void:
	Sounds.play("weld" if placed else "tap", -6.0)
	if placed:
		Sounds.buzz(40)
		var at := shop.seat(id, state.build.homestead.placed[id]).origin
		effects.ring(at + Vector3.UP * 0.1, 1.4, Shapes.BLUE_GLOW)
		if player.is_outside() and player._is_blocked(player.position):
			player.position = world.grid.way_out(player.position)
	else:
		hud.show_toast("%s收在背包里，随时能再摆" % Homestead.title(id))
	_save()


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
	bag.position.y = world.height(bag.position)


func _near_dropped() -> bool:
	return not state.dropped.is_empty() and _flat_distance(player.position, Vector3(state.dropped["at"][0], 0, state.dropped["at"][1])) < 2.0


func _pick_up_bag() -> void:
	for prop: String in state.dropped["bag"]:
		state.bag.append(prop)
	var chips: Dictionary = state.dropped.get("chips", {})
	for material: String in chips:
		state.chips[material] = state.chips.get(material, 0) + chips[material]
	state.chip_load += state.dropped.get("load", 0.0)
	hud.show_toast("包找回来了，里面的东西都在")
	state.dropped = {}
	Sounds.play("pickup")
	_show_dropped()
	_save()


# ---- 门口的箱子 ----

## 下车点再往车尾一点，一出门就看得见，又不挡着上车。
func _by_door() -> Vector3:
	return world.grid.way_out(car.transform * Vector3(car.half_width() + 1.7, 0, 1.7))


func _show_relief() -> void:
	var old := get_node_or_null("Relief")
	if old != null:
		old.free()
	if state.relief == Vector3.INF:
		return
	var box := Shapes.model(Props.ALL["gun_crate"]["parts"])
	box.name = "Relief"
	box.scale = Vector3.ONE * 0.55
	box.material_overlay = Shapes.highlight()
	add_child(box)
	box.position = Vector3(state.relief.x, world.height(state.relief), state.relief.z)
	box.rotation.y = car.rotation.y + 0.4


func _near_relief() -> bool:
	return state.relief != Vector3.INF and _flat_distance(player.position, state.relief) < 1.8


## 还没见过林婶，就只有一张没署名的纸条。
func _open_relief() -> void:
	var box := state.relief_box()
	state.take_relief()
	Sounds.play("open")
	_show_relief()
	hud.show_dialog("林婶留的箱子" if state.flags.has("met_lin") else "没署名的纸条",
		"“昨晚的动静我听见了。先把伤养好，别急着出门。”\n\n拿到%s。" % GameState.describe_supplies(box), [["收下", func() -> void: _save()]])


# ---- 拆东西 ----

## 按着攻击键，跟前没有要打的丧尸，就砸身边的东西。砸到一半走开，进度留着。
func _salvage(delta: float) -> void:
	var near := _target_spot()
	var spot := world.spot(near)
	var problem := state.bag_problem(spot.prop) if spot != null else ""
	if spot != null and problem == "":
		problem = state.hand_problem(spot.prop)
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
		hold.touched(spot)
		_chop_beat = state.chop_seconds(spot.prop)
		_chop_time = 0.0
	player.face(spot.position)
	_chop(spot, delta)


## 砍中一下，掉下来的那几份马上飞进背包，旁边弹出得到了什么。最后一下连壳一起拆走。
func _earn(spot: ZonePlan.Spot) -> void:
	if spot.prop in ["blast_drum", "gas_drum", "log_rack"]:
		hold.light(spot.id)
		_stop_salvage()
		return
	var before: float = state.cut.get(spot.id, 0.0)
	var now := state.next_cut(spot.prop, spot.loot_seed, before)
	if now >= 1.0:
		_finish_salvage(spot)
		return
	state.cut[spot.id] = now
	world.crack_spot(spot.id)
	_show_pieces(state.chip(spot.prop, spot.loot_seed, before, now), spot.position + Vector3.UP * 0.8, player)


## 掰下来的东西飞过来，被砍的那儿弹出这一下得到了什么。
func _show_pieces(got: Dictionary, from: Vector3, receiver: Node3D) -> void:
	var delay := 0.0
	for kind: String in ["materials", "comps", "supplies"]:
		for id: String in got[kind]:
			hud.gain(from, id, got[kind][id], _have(kind, id))
			if kind != "supplies":
				effects.collect(Shapes.model_mesh(Components.ALL[id]["parts"] if kind == "comps" else Icons.parts_of("material:" + id)), from, receiver, delay, 1.0 if kind == "comps" else _CHUNK)
				delay += 0.08


## 这样东西身上和家里一共有几个。
func _have(kind: String, id: String) -> int:
	match kind:
		"materials":
			return state.build.materials[id] + state.chips.get(id, 0)
		"comps":
			return state.parts.get(id, 0)
	return floori(state.fuel) if id == "fuel" else state.supplies[id]


## 抡一下，打中的那一刻才有声音和火花，东西跟着晃一下。
func _chop(spot: ZonePlan.Spot, delta: float) -> void:
	var before := _chop_time / _chop_beat
	_chop_time += delta
	var now := _chop_time / _chop_beat
	if before == 0.0 or floori(now) > floori(before):
		player.swing(_chop_beat, "" if state.is_zombie else Tech.tool_swing(state.lit, state.tool))
	var since := fposmod(now - Battle.HIT_AT, 1.0) * _chop_beat if now >= Battle.HIT_AT else INF
	world.shake_spot(spot.id, 0.06 * maxf(0.0, 1.0 - since / 0.18))
	if floori(now + 1.0 - Battle.HIT_AT) <= floori(before + 1.0 - Battle.HIT_AT):
		return
	Sounds.play("clank", -4.0, 0.2)
	Sounds.buzz(20)
	player.shake(0.06)
	var dust: Color = Shapes.WOOD if Props.TRUNKS.has(spot.prop) else Shapes.WARM_GLOW
	effects.burst(spot.position + Vector3.UP * minf(1.0, Props.bounds(spot.prop).size.y * 0.6), dust, 5, 0.06)
	_earn(spot)


## 现在按攻击键会拆哪一件：够得着、面前的优先。正在砸的那件不会被别的抢走。
func _target_spot() -> int:
	return world.nearest_spot(player.position, player.facing(), _salvaging, _is_handy)


## 手上的家伙拆得动它：几样东西挨在一起时，先挑拆得动的。
func _is_handy(prop: String) -> bool:
	return state.hand_problem(prop) == "" and Tech.tool_problem(state.lit, prop) == ""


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
	var done: float = state.cut.get(spot.id, 0.0)
	_stop_salvage()
	world.remove_spot(spot.id)
	battle.noise(spot.position, info["noise"])
	if spot.prop in ["tree", "pine"]:
		for flag: String in ["tree1", "tree2", "trees"]:
			if not state.flags.has(flag):
				state.flags[flag] = true
				break
	_collect(spot.prop, spot.loot_seed, spot.hidden, spot.position + Vector3.UP * 0.6, player, done)
	Sounds.play("break")
	Sounds.buzz(45)
	player.shake(0.25)


## 拆开一件东西，部件飞出来，提示拿到了什么。
func _collect(prop: String, loot_seed: int, hidden: String, from: Vector3, receiver: Node3D, done: float) -> void:
	var got := state.salvage(prop, loot_seed, hidden, false, done)
	_show_pieces(got, from, receiver)
	for part: Array in Props.ALL[prop]["parts"].slice(0, 4):
		effects.burst(from, part[2], 3, 0.12)
	var lines: Array[String] = []
	if not Props.ALL[prop]["cost"].is_empty():
		lines.append("背上了 %d / %d" % [state.bag_used(), state.bag_size()])
	if hidden != "":
		lines.append("捡到装饰：%s！" % Catalog.FACILITIES[hidden]["name"])
	if Props.ALL[prop].has("kit"):
		lines.push_front("底下压着一副完好的车架！")
	hud.show_toast("%s\n%s" % [Props.ALL[prop]["name"], "\n".join(lines)])


## 走到车边或者修车铺，背着的东西一件件飞进料堆。
func _unload_bag() -> void:
	var near := not flow.is_on_foot() or _near_pile()
	if not near:
		_keep_bag = false
	if _keep_bag or not state.is_loaded() or not near:
		return
	var before := state.build.materials.duplicate()
	var loose := state.chips.duplicate()
	var moved := state.unload()
	var target: Node3D = shop.pile if Shop.is_home(player.position) and flow.is_on_foot() else car
	for i in mini(moved.size(), 8):
		effects.collect(Shapes.model_mesh(Props.ALL[moved[i]]["parts"]), player.position + Vector3.UP, target, i * 0.07)
	for material: String in loose:
		loose[material] -= state.chips.get(material, 0)
		if loose[material] > 0:
			effects.collect(Shapes.model_mesh(Icons.parts_of("material:" + material)), player.position + Vector3.UP, target, 0.0, _CHUNK)
	for material: String in before:
		# 散料砍下来的时候已经报过一次了。
		var more: int = state.build.materials[material] - before[material] - loose.get(material, 0)
		if more > 0:
			hud.feed(material, more)
	var poured: Array[String] = []
	if loose.values().any(func(amount: int) -> bool: return amount > 0):
		poured.append(Catalog.describe(loose))
	if not moved.is_empty():
		poured.append("%d 件大件" % moved.size())
	if not poured.is_empty():
		Sounds.play("clank", -6.0)
		hud.show_toast("%s倒进料堆%s" % ["和".join(poured), "，分解机开始干活" if state.factory.owns("grinder") and not moved.is_empty() else ""])
	_full_warned = _full_warned and state.is_loaded()
	if state.is_loaded() and not _full_warned:
		_full_warned = true
		hud.show_toast("料堆满了，先在“成长”里花掉一些")


func _show_transfer() -> void:
	var counts: Dictionary[String, int] = {}
	for prop in state.bag:
		counts[prop] = counts.get(prop, 0) + 1
	hud.ui.inventory_popup.show_stock(_junk_items(counts), _junk_items(state.factory.trunk),
		"%d / %d" % [state.bag_used(), state.bag_size()], "%d / %d" % [state.factory.trunk_count(), state.build.trunk()])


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
	if state.stow(prop, true):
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
		if Factory.is_rig(event["machine"]):
			_show_rig_catch(event)
		elif event.has("spot"):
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


# ---- 路边收费站 ----

## 开到收费的地方：先停住，交钱、冲过去还是停在这儿，自己选。
func _on_fee_due() -> void:
	var auto := driver.route.duplicate()
	driver.speed = 0.0
	var short := Raiders.fee_problem(state)
	var pay := func() -> void:
		if short != "":
			hud.show_toast(short)
			return
		Raiders.pay_fee(state)
		hold.paid = true
		Sounds.play("pickup")
		hud.show_toast("“走吧，走吧。”")
		driver.route = auto
	hud.show_dialog("路边收费站", "门口的人抬手拦在路中间：“停车！这条路是我们的。\n燃油 %d，食物 %d，交了放你过去。”%s" % [Raiders.FEE["fuel"], Raiders.FEE["food"], "\n\n" + short + "。" if short != "" else ""],
		[["交过路费", pay], ["冲过去", func() -> void:
			driver.route = auto
			driver.speed = 4.0
			hold.refuse()], ["停在这儿", func() -> void: driver.route.clear()]])


func _on_hold_cleared(loot: String, camp: Stronghold) -> void:
	Sounds.play("win", -2.0)
	hud.show_alert("%s拿下来了" % camp.info["name"])
	hud.show_toast("搜出来%s\n笼子里还关着人" % loot)
	_save()


## 路上的事给的东西：弹出来几样，飞到人身上。
func _on_wayside_gained(at: Vector3, materials: Dictionary, supplies: Dictionary) -> void:
	for id: String in materials:
		hud.gain(at, id, materials[id], _have("materials", id))
	for id: String in supplies:
		hud.gain(at, id, supplies[id], _have("supplies", id))
	Sounds.play("pickup")
	_save()


## 巢穴打掉了。
func _on_lair_cleared(_at: Vector3, loot: String) -> void:
	Sounds.play("win", -2.0)
	hud.feed("blue", NestRules.CRYSTALS["blue"])
	hud.show_toast("心跳声停了\n里头翻出来%s" % loot)
	_save()


## 弹一个窗说件事，正有别的窗开着就等它关了再说。
func _tell(title: String, text: String) -> void:
	while hud.is_dialog_open() or switching:
		await get_tree().process_frame
	hud.show_dialog(title, text, [["知道了", func() -> void: _save()]])


func _hold_text() -> String:
	if not player.is_outside() or player.is_resting():
		return ""
	if hold.yielding(player.position) != null:
		return "放他走"
	if hold.near_cage(player.position):
		return "打开笼子"
	if hold.handy(player.position) != "":
		return hold.handy(player.position)
	if lair.handy(player.position) != "":
		return lair.handy(player.position)
	if errands.near_boy(player.position):
		return "带他回去"
	if wayside.near_crate(player.position) >= 0:
		return "撬箱子"
	if not hold.near_folk(player.position):
		return ""
	return "说话" if not errands.talk(hold.id).is_empty() else "换东西"


func _use_hold() -> void:
	var man := hold.yielding(player.position)
	if man != null:
		hold.let_go(man)
	elif hold.near_cage(player.position):
		state.flags[hold.id + "_cage"] = true
		Sounds.play("open")
		if hold.id == "stilts":
			hud.show_dialog("笼子里的人", "“他们让我趟水去采药，采不够就不给饭……\n这台子结实，四面都是水，丧尸上不来。我去把走散的人找回来，往后这儿就是我们的家。\n药草和那种会发光的菌子，你有多的就拿来，我们会做血清。”", [["保重", func() -> void: _save()]])
			return
		if hold.id == "yard":
			hud.show_dialog("笼子里的人", "“他们让我背矿石，一天两百斤，背不动就挨打……\n钻机停了，耳朵里还在嗡嗡响。底下塌着的石头后头还有矿，我知道在哪儿。\n我去把跑散的矿工找回来，往后这儿我们自己挖。”", [["保重", func() -> void: _save()]])
			return
		if hold.id == "timber":
			hud.show_dialog("笼子里的人", "“火是我生的，汤是我煮的，他们说这样才有人肯进来……\n你怎么知道他们躲在后头的？算了，都过去了。\n这满坡的木头够盖好几间屋子。我去叫人，往后你路过，拿几根走就是。”", [["保重", func() -> void: _save()]])
			return
		hud.show_dialog("笼子里的两个人", "“他们拦车、抢人，关了我们六天……\n你把这儿打下来了？那我们不走了，把路口守起来，往后谁过都不收钱。\n过两天再来，有什么跟你换什么。”", [["保重", func() -> void: _save()]])
	elif hold.handy(player.position) != "":
		hold.use(player.position)
	elif lair.handy(player.position) != "":
		var short := lair.use(player.position)
		if short != "":
			hud.show_toast(short)
		_save()
	elif errands.near_boy(player.position):
		errands.call_boy()
		_save()
	elif wayside.near_crate(player.position) >= 0:
		wayside.pry(wayside.near_crate(player.position))
	else:
		var gift := state.jobs.gift(state, hold.id)
		if gift > 0:
			hud.show_toast("“油给你留着呢。”　燃油 +%d" % gift)
		if Raiders.wood_gift(state, hold.id):
			hud.show_toast("“锯好的，拿去用。”　木头 +%d" % Raiders.WOOD_GIFT)
			_save()
		var topic := errands.talk(hold.id)
		if topic.is_empty():
			_open_trade()
			return
		var options: Array = topic[2].map(func(choice: Array) -> Array: return [choice[0], func() -> void:
			choice[1].call()
			_save()])
		hud.show_dialog(topic[0], topic[1], options + [["换东西", func() -> void: _open_trade.call_deferred()], ["走了", func() -> void: pass]])


## 据点每天换两样，另外有一趟捎东西的活。
func _open_trade() -> void:
	var options: Array = []
	for index in Raiders.offers(state.clock.day, hold.id, state.jobs.trades(hold.id)):
		var deal := Raiders.deal(index)
		options.append(["%s换%s" % [Raiders.describe(deal[0]), Raiders.describe(deal[1])], func() -> void:
			var short := Raiders.trade_problem(state, index)
			if short != "":
				hud.show_toast(short)
				return
			Raiders.trade(state, index)
			Sounds.play("pickup")
			hud.show_toast("换到%s" % Raiders.describe(deal[1]))
			_save()])
	if hold.id == "toll" and not state.flags.has("errand") and not state.flags.has("errand_done"):
		options.append(["帮忙捎一箱罐头", func() -> void:
			state.flags["errand"] = true
			hud.show_toast("罐头装上车了，送去绿谷农场给林婶")
			_save()])
	options.append(["走了", func() -> void: pass])
	if hold.id == "stilts":
		hud.show_dialog("寨子里的人", "“上来坐，水边的鱼刚晾好。车停路边就行，夜里我们有人望着。\n今天能换这些，换完明天再来。”", options)
		return
	if hold.id == "yard":
		hud.show_dialog("矿上的人", "“坑里露出来的矿你随便敲，过几天又能敲出来。\n石头我们收，铜炼好了给你做成零件。今天能换这些，换完明天再来。”", options)
		return
	if hold.id == "timber":
		hud.show_dialog("木料堆的人", "“锅里是真汤，坐下喝一碗。坡上种了新苗，过几年又是一片林子。\n今天能换这些，换完明天再来。”", options)
		return
	hud.show_dialog("收费站的人", "“路过就歇歇脚，车停边上，夜里我们帮你看着。\n今天能换这些，换完明天再来。”", options)


## 大山放倒了一棵，扛着往回走。
func _on_mate_felled(id: int) -> void:
	var spot := world.spot(id)
	if spot == null or not world.has_spot(id):
		return
	if id == _salvaging:
		_stop_salvage()
	world.remove_spot(id)
	Sounds.play_at("break", spot.position, -8.0, 0.15)
	effects.burst(spot.position + Vector3.UP * 0.6, Shapes.WOOD, 6, 0.10)


func _on_mate_brought(made: Dictionary, at: Vector3) -> void:
	for id: String in made:
		hud.feed(id, made[id])
	if not flow.state in [GameFlow.State.DRIVING, GameFlow.State.CRUISING]:
		effects.number(at + Vector3.UP * 1.6, "+" + Factory.describe(made), Color(0.75, 1.0, 0.62))
		Sounds.play_at("pickup", at, -8.0)


## 跟前站着哪个伙伴，没有返回空。
func _near_mate() -> String:
	if player.is_resting() or flow.state == GameFlow.State.CRUISING and car.in_wagon():
		return ""
	return mates.near(player.position, player.look_direction(), not player.is_outside())


## 树倒下、矿裂开，再一趟趟飞到机器上，机器吐进车里。
func _show_rig_catch(event: Dictionary) -> void:
	var spot := world.spot(event["spot"])
	var rig := car.camp.rig(event["machine"])
	if spot == null or not world.has_spot(spot.id):
		return
	if spot.id == _salvaging:
		_stop_salvage()
	world.remove_spot(spot.id)
	var is_tree := Props.TRUNKS.has(spot.prop)
	if spot.position.distance_to(player.position if not flow.state == GameFlow.State.IN_CAR else car.position) < 40.0:
		Sounds.play("break", -12.0, 0.15)
	effects.burst(spot.position + Vector3.UP * 0.6, Shapes.WOOD if is_tree else Shapes.ROCK, 6, 0.10)
	if rig == null:
		return
	var load := Shapes.model_mesh([[Vector3.ZERO, Vector3(0.34, 1.5, 0.34), Shapes.WOOD, Shapes.ROD, Vector3(90, 0, 0)]] if is_tree \
		else Props.ALL["stones"]["parts"])
	for i in 3:
		effects.collect(load, spot.position + Vector3.UP * 0.8, rig, 0.8 + i * 0.35)
	effects.number(rig.global_position + Vector3.UP * 1.6, "+" + Factory.describe(event["made"]), Color(0.75, 1.0, 0.62))


func _announce_level(before: int) -> void:
	if state.factory.level() <= before:
		return
	Sounds.play("win", -8.0)
	hud.show_alert("工坊 %d 级" % state.factory.level())
	hud.show_toast(Factory.unlocks(state.factory.level()))


func _on_machine_built(id: String) -> void:
	var kit := state.factory.kit(id)
	if kit != "":
		hud.factory_panel.close()
		place_kit(kit)
		return
	var done := state.factory.craft(id)
	if done:
		hud.show_toast("%s做好了，在背包里。点“摆放”，在车%s挑个地方" % [Factory.info(id)["name"], "边" if Factory.is_rig(id) else "里"])
		hud.factory_panel.refresh(state)
	_factory_done(done)


func _factory_done(done: bool) -> void:
	Sounds.play("weld" if done else "tap", -8.0)
	if done:
		_save()


## 离开的这段时间工坊没停，告诉玩家攒了多少。
func _welcome_back(seconds: float) -> void:
	seconds = minf(seconds, GameState.MAX_AWAY)
	if seconds < 90.0 or flow.is_moving() or not state.factory.owns("grinder"):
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

func _fight(delta: float) -> void:
	_tap_left = _TAP_MEMORY if _is_attacking() and _salvaging < 0 else _tap_left - delta
	if _tap_left > 0.0 and _salvaging < 0 and battle.player_attack():
		_tap_left = 0.0
	var gun := state.weapon().is_gun() and not state.is_zombie and state.supplies["ammo"] > 0
	player.model.pose = ActorModel.Pose.AIM if gun and _salvaging < 0 and battle.locked_target() != null \
		else (ActorModel.Pose.REACH if state.is_zombie else ActorModel.Pose.NORMAL)


func _check_infection() -> void:
	if state.infection >= GameState.SAFE_INFECTION and state.infection_cap() < GameState.TURN_AT and not state.is_zombie and not _fever_warned:
		_fever_warned = true
		hud.show_toast("伤口在发烧。急救包能压下去一些，在床上睡一觉也管用")
	elif state.infection < GameState.SAFE_INFECTION - 20.0:
		_fever_warned = false
	if not state.must_choose() or switching or hud.is_blocking() or not flow.is_on_foot() or player.is_resting() or battle.is_boss_near():
		return
	var options: Array = []
	if state.supplies["serum"] > 0:
		options.append(["打血清（还有 %d 支）" % state.supplies["serum"], func() -> void:
			state.use_serum()
			player.set_look(state)
			hud.show_toast("血清起效了，你还是人")])
	elif state.recipe_problem("serum") == "":
		options.append(["用手上的材料赶做一支血清", func() -> void:
			state.make("serum")
			state.use_serum()
			player.set_look(state)
			hud.show_toast("血清起效了，你还是人")])
	options.append(["变成丧尸，继续玩", func() -> void:
		state.turn_into_zombie()
		player.set_look(state)
		Sounds.play("groan1")
		hud.show_alert("你变成了丧尸")])
	hud.show_dialog("感染到了 100", "身体开始不听使唤。\n\n打一支血清，感染清零，继续做人。\n\n或者变成丧尸：别的丧尸不再理你，力气更大，拆东西更快；但不能用武器，也没人敢和你说话。以后做出血清还能变回来。", options)


## 首领倒下：只说拿到了什么，马上存一次。
func _on_boss_fell(id: String, things: Array[String]) -> void:
	Sounds.play("win", -4.0)
	if id == "mire_mother":
		world.refresh_landmarks()
		hud.show_toast("菌母死了，巢穴的雾散了\n拿到了净化塔的图纸")
		_save()
		return
	var short := Bosses.missing(state)
	var left := "五份血样齐了，合成机能启动了" if short.is_empty() else "疫苗还差 %d 份血样" % short.size()
	hud.show_toast("拿到了" + "、".join(things.map(Bosses.title)) + ("" if state.flags.has("synth") else "\n" + left))
	world.light_tubes()
	_save()


func _on_player_down() -> void:
	if switching:
		return
	var home := state.build.is_home()
	var final := state.siege
	if final:
		# 守合成机的人倒下了，这一夜就不算数。
		state.lose_siege()
	Bosses.lose_to(state, battle.rival())
	errands.player_fell()
	var by := "最后是%s把你放倒的。" % Foes.info(battle.floored_by)["name"] if battle.floored_by != "" else ""
	if Bosses.TIPS.has(battle.floored_by):
		by += "\n%s\n" % Bosses.TIPS[battle.floored_by]
	if home and flow.is_on_foot():
		flow.try_go(GameFlow.State.IN_CAR)
	_stop_salvage()
	Sounds.play("lose")
	_switch(func() -> void:
		player.get_up()
		caster.stop()
		var lost := state.is_loaded()
		if lost:
			# 包留在倒下的地方，自己回去捡。
			state.dropped = {"at": [player.position.x, player.position.z], "bag": state.bag.duplicate(), "chips": state.chips.duplicate(), "load": state.chip_load}
			state.empty_bag()
			_show_dropped()
		# 冲着车来的那一波还在外面，不会因为你昏倒就散了。
		battle.clear(home)
		for i in 20:
			# 分成小步走，天黑天亮都不会漏掉。
			_skip_hours(_FAINT_HOURS / 20.0)
		state.health = state.wake_health(final)
		state.food = maxf(0.0, state.food - 15.0)
		if home:
			_sit_inside()
		else:
			_stand_at(world.grid.way_out(Shop.at("straw") + Vector3(-1.6, 0, -1.2)), 90.0)
		_arrive_here(home)
		hud.show_dialog("你昏倒了", "%s醒来时躺在%s里，不知道是怎么爬回来的。\n过去了两个小时，饱食少了 15。%s%s" % [
			by, "车" if home else "家", "\n背着的东西掉在了倒下的地方，地图上标出来了，回去还能捡。" if lost else "",
			"\n\n人倒下了，没人看着，合成机就停了。血少的时候先退回车里。" + _RETRY if final else ""], [["继续", func() -> void: pass]])
		_save())


## 突然到了一个远地方：先把周围摆好，再让人看见。
func _arrive_here(keep_raiders := false) -> void:
	world.watch = _focus()
	world.finish_loading()
	battle.populate(keep_raiders)


# ---- 昼夜 ----

## 时间什么时候在走：在外面、在车里、开车都走；开着界面、改造、拼武器时停下。
func _is_time_running() -> bool:
	return not switching and not _title_open and not hud.is_blocking() and flow.state != GameFlow.State.BUILDING


## 睡着时时间过得快，车、门或者人一挨打就惊醒。
func _run_time(delta: float) -> void:
	if not _is_time_running():
		return
	_guard_synth(delta)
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
	match state.pass_time(0.0 if wayside.holds_clock() else delta * (_SLEEP_SPEED if asleep and _slept > 1.0 or _is_idling() else 1.0)):
		"dusk":
			_on_dusk()
		"dawn":
			_on_dawn()


## 合成机响着的时候，人和车都得留在研究所。走开了先提醒，不回来就断了。
func _guard_synth(delta: float) -> void:
	if not state.siege or _at_lab(car.position) and _at_lab(_focus()):
		_leave_left = _LEAVE_SECONDS
		return
	if _leave_left == _LEAVE_SECONDS:
		hud.show_alert("快回研究所", true)
		hud.show_toast("合成机没人守着，%d 秒后就会停" % _LEAVE_SECONDS)
	_leave_left -= delta
	if _leave_left > 0.0:
		return
	# 自己走开的不算输，下次来的不会变少。
	state.siege = false
	Sounds.play("lose")
	hud.show_alert("合成机停了", true)
	hud.show_toast("你离开了研究所，合成机停了，得再守一夜")
	battle.start_night()
	_save()


static func _at_lab(at: Vector3) -> bool:
	return WorldMap.zone_of(WorldMap.index_at(at)) == Quests.LAB_ZONE


func _is_sleeping() -> bool:
	return player.is_resting() and _lying and flow.state in [GameFlow.State.IN_CAR, GameFlow.State.CRUISING, GameFlow.State.EXPLORING]


## 白天停着车，坐在座位上等：时间也过得快，天一黑就慢回来。
func _is_idling() -> bool:
	return player.is_resting() and not _lying and flow.state == GameFlow.State.IN_CAR and not state.clock.is_night()


## 夜里人在车里时，外面的丧尸照样来。
func _is_under_siege() -> bool:
	return flow.state == GameFlow.State.IN_CAR and (state.clock.is_night() or hold.is_fighting())


func _skip_hours(hours: float) -> void:
	var rate := (DayClock.NIGHT_SECONDS if state.clock.is_night() else DayClock.DAY_SECONDS) \
		/ (24.0 - DayClock.DUSK + DayClock.DAWN if state.clock.is_night() else DayClock.DUSK - DayClock.DAWN)
	match state.pass_time(hours * rate):
		"dusk":
			_on_dusk()
		"dawn":
			_on_dawn()


## 天黑、尸潮、门破了都不出字，花凉要玩家自己看、自己听。
func _on_dusk() -> void:
	Sounds.play("horde", -10.0)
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
	var fell := final and battle.fell_zero()
	battle.end_night()
	if flow.state == GameFlow.State.IN_CAR:
		battle.calm()
	var lines := state.finish_night(not flow.is_on_foot())
	if holds[0].is_cleared() and not state.flags.has("toll_news"):
		state.flags["toll_news"] = true
		lines.append("收音机里说：“收费站那帮人散了，路通了。”")
	for each in holds:
		each.move_in()
	NestRules.dawn(state)
	world.refresh_landmarks()
	if fell:
		lines.push_front("零号跟着机器一起停了，拿到了" + "、".join(Bosses.spoils("zero").map(Bosses.title)))
	shop.refresh()
	car.camp.refresh()
	var ground := car.camp_box()
	if car.camp.is_out():
		var space := car.camp.area().grow(0.5)
		ground = AABB(Vector3(space.position.x, 0, space.position.y), Vector3(space.size.x, 1, space.size.y))
	var box := car.transform * ground
	world.refresh_spots([Rect2(box.position.x, box.position.z, box.size.x, box.size.z),
		Rect2(player.position.x - 1.5, player.position.z - 1.5, 3, 3)])
	hud.show_alert("天亮了")
	hud.show_toast("撑过了第 %d 夜\n%s" % [state.nights, "\n".join(lines)])
	_save()
	if fell:
		# 看着它倒下去，再说疫苗做好了。
		await get_tree().create_timer(_FALL_SECONDS, false).timeout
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
	# 坐在车里和首领打，车被拆烂也算输给它。
	Bosses.lose_to(state, battle.rival())
	_switch(func() -> void:
		var retry := state.siege
		var why := _why_lost(home)
		var again := state.beaten > 0
		var lost := state.wreck_car(_by_door() if home else Vector3.INF)
		state.health = maxf(state.health, state.wake_health(retry))
		_show_relief()
		battle.end_night()
		_play_ambience()
		if home:
			_sit_inside()
		else:
			_step_outside()
		battle.populate()
		hud.show_dialog("车被拆烂了", "丧尸闹到天亮才散。你在残骸里缩了一夜，车勉强还能修。\n\n%s\n\n%s%s" % [why,
			"被抢走了" + Catalog.describe(lost) + "。" if not lost.is_empty() else ("它们只冲着合成机来，东西都还在。" if retry else ("它们砸完就散了，东西都还在。" if again else "没什么值钱的可抢。")),
			"\n合成机停了。" + _RETRY if retry else ""], [["继续", func() -> void: pass]])
		_save())


## 这一夜为什么没守住：谁砸的，加上最缺的一两样。
func _why_lost(home: bool) -> String:
	var lines: Array[String] = [state.guard.culprit()]
	if home:
		lines.append_array(state.guard.reasons(state))
	else:
		lines.append("骨架车挡不住丧尸，夜里停在一边，人回家关好门。")
	return "\n".join(lines.filter(func(line: String) -> bool: return line != ""))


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
			state.build.gain(Quests.CLINIC_GIFT)
			_take("sample", "拿到病毒样本，顺手带走一包%s。\n下一步要找草药和合成机" % Catalog.describe(Quests.CLINIC_GIFT))
		"radio":
			state.flags["radio"] = true
			Sounds.play("tap")
			hud.show_dialog("收音机", "停电一整夜了，只有这台收音机还在响。\n\n“……不要留在城市。重复，不要留在城市。往北走，山里的研究所还在做疫苗。天黑以后别待在外面……”\n\n后面就只剩沙沙声了。\n你背好包。先弄件趁手的家伙，再想办法弄辆车。", [["出发", func() -> void: pass]])
			_save()
		"filter":
			_take("filter", "拿到净水滤芯。林婶一定用得上。")
		"plan_van", "plan_fire", "plan_tesla":
			_take(id, "拿到%s，去“成长”里看看还要什么" % Catalog.FINDS[id]["name"])
		"lin":
			_talk_to_lin()
		"can":
			_talk_to_can()
		"synth":
			if state.flags.has("vaccine"):
				hud.show_toast("合成机还在生产疫苗")
			elif state.flags.has("sample") and state.flags.has("herb") and not state.flags.has("synth") and not state.flags.has(Quests.BIG_PARTS):
				_take(Quests.BIG_PARTS, "合成机响了两声就跳闸了")
				Sounds.play("zap")
				hud.show_dialog("合成机跳闸了", "机器烫得没法碰，屏幕上写着两行字：\n\n冷却系统缺失。供电不足。\n\n绿谷农场的温室里有一台大冷却机，烂尾工地上有一台大发电机。都太大了，得把车升上去，挂上车厢去拉。", [["知道了", func() -> void: pass]])
			elif not state.flags.has("synth") and state.flags.has(Quests.BIG_PARTS) and not (state.flags.has("cooler_pad") and state.flags.has("gen_pad")):
				hud.show_toast("合成机还缺%s" % ("大冷却机，在绿谷农场的温室里" if not state.flags.has("cooler_pad") else "大发电机，在烂尾工地上"))
			elif state.flags.has("synth"):
				if state.siege:
					hud.show_toast("合成机响着，守到天亮就好了")
				else:
					_show_checklist("合成机正在预热，天黑以后会响一整夜。")
			elif not Bosses.missing(state).is_empty():
				hud.show_toast("疫苗还差%s的血样，凑齐了才能启动" % Bosses.names(Bosses.missing(state)))
			elif state.flags.has("sample") and state.flags.has("herb"):
				_take("synth", "合成机启动了")
				_show_checklist("合成机启动了。天黑以后它会响一整夜，丧尸会从四面八方过来。")
		"herbalist":
			_talk_to_herbalist()
		"ship_filter":
			_take("ship_filter", "拆下船用滤网。在“改造”里做成空气过滤器，车里就进不来毒雾")
		"doctor_box":
			_take("doctor_box", "找到采药人的药箱，给船屋送回去")
		"xiaoman":
			_open_cold_store()
		"logger":
			_free_logger()
		_:
			_move_big(id)


## 船屋里的采药人白芷：头一回见面送一个防毒面罩，再托人找药箱，找回来就跟着上车。
func _talk_to_herbalist() -> void:
	if not state.armor.has(Miasma.MASK):
		state.armor[Miasma.MASK] = 0
		Gear.wear(state, Miasma.MASK)
		player.set_look(state)
		Sounds.play("pickup")
		hud.show_dialog("采药人", "“你就这么喘着气走进来的？……嗓子疼不疼？\n这个拿着，戴上。雾最浓的地方，罐子撑两分半，淡些就久些。离开雾，它自己会透干净。”\n\n她把一个防毒面罩扣在你脸上。", [["谢谢", func() -> void: _save()]])
		return
	if not state.flags.has("doctor_box"):
		hud.show_dialog("白芷", "“我叫白芷，以前在船上当医生。跑出来的时候药箱落在镇上诊所了，雾太浓，我一个人不敢回去。\n马路南边那条淹了的街，左手第一间。你要是顺路……”%s" % (
			"" if state.flags.has("ship_filter") or state.build.has(Miasma.FILTER) else "\n\n“往西南还有条搁浅的货轮，机舱里那张滤网是好的，装到你车上，雾就进不来。”"), [["我去看看", func() -> void: _save()]])
		return
	var needs := Crew.bed_problem(state)
	if needs != "":
		hud.show_dialog("白芷", "“……是它。扣子还是我自己缝的。\n你车上还有没有空床？有的话，我跟你走，看病熬药都归我。”\n\n%s。" % needs, [["回头再来", func() -> void: _save()]])
		return
	hud.show_dialog("白芷", "“……是它。扣子还是我自己缝的。\n雾里长的东西，用对了都是药。你采，我来熬。”", [["一起走", func() -> void:
		Crew.join(state, "baizhi")
		Sounds.play("win", -4.0)
		hud.show_toast("白芷上车了，每天早上用 %d 份药草做一支血清" % Crew.SERUM_HERBS)
		world.refresh_landmarks()
		_save()], ["再等等", func() -> void: pass]])


## 小满躲在加油站的冷库里，外面的打完才敢开门。
func _open_cold_store() -> void:
	if not state.flags.has("cold_clear"):
		hud.show_toast("里面有人敲门：“外头那几只还在！先收拾掉再开！”")
		return
	var needs := Crew.bed_problem(state)
	if needs != "":
		hud.show_dialog("小满", "“可算有人了！我是这儿快餐店的厨子，在冷库里啃了四天冻薯条。\n你车上有地方睡吗？有张床我就跟你走，一日三餐包在我身上。”\n\n%s。" % needs, [["回头再来", func() -> void: _save()]])
		return
	hud.show_dialog("小满", "“可算有人了！我是这儿快餐店的厨子，在冷库里啃了四天冻薯条。\n有床？那还等什么，走！灶台归我，谁也别抢。”", [["一起走", func() -> void:
		Crew.join(state, "xiaoman")
		Sounds.play("win", -4.0)
		hud.show_toast("小满上车了，每天早上做一顿热饭%s" % ("" if state.build.has("kitchen") else "。车里要有小厨房"))
		world.refresh_landmarks()
		_save()], ["再等等", func() -> void: pass]])


## 大山的腿压在树干底下，电锯锯开，再给一个急救包。
func _free_logger() -> void:
	var needs: Array[String] = []
	if Tech.tool_problem(state.lit, "logger_trunk") != "":
		needs.append("树干太粗，要用电锯")
	if state.supplies["medkit"] < Crew.DASHAN_COST["medkit"]:
		needs.append("要一个急救包")
	if Crew.bed_problem(state) != "":
		needs.append(Crew.bed_problem(state))
	if not needs.is_empty():
		hud.show_dialog("大山", "“……别费劲了，这树三个人都抬不动。\n有锯子的话，另说。”\n\n%s。" % "，".join(needs), [["回头再来", func() -> void: _save()]])
		return
	hud.show_dialog("大山", "“电锯？……行。锯那头，别锯我。\n出来了我给你砍树，不白吃你的饭。”", [["锯开树干", func() -> void:
		state.supplies["medkit"] -= Crew.DASHAN_COST["medkit"]
		state.flags["logger_trunk"] = true
		state.flags["logger_joined"] = true
		Crew.join(state, "dashan")
		Sounds.play("break")
		hud.show_toast("大山上车了，白天停车时他会去附近砍树")
		world.refresh_landmarks()
		_save()], ["再等等", func() -> void: pass]])


## 搬大件：拆下来、装上车、拉到研究所接上。
func _move_big(id: String) -> void:
	var problem := Quests.big_problem(state, id)
	if problem == "" and car.distance_to(player.position) > _LOAD_DISTANCE:
		problem = "太重了，把车开近一点再搬"
	if problem != "":
		hud.show_toast(problem)
		return
	Sounds.play("weld")
	Sounds.buzz(60)
	match id:
		"roof_kit", "wreck_fire", "blast_plate":
			_take(id, "%s捆在了车上，去“成长”里升级" % Catalog.FINDS[id]["name"])
		"old_trailer":
			state.build.levels["trailer"] = maxi(2, state.build.levels["trailer"])
			state.build.hitched = true
			_take(id, "旧拖车修好了，挂在车后面。走到它门口能进去住")
			state.trail.reset(car.transform)
			car.rebuild(state.build, state.turret_gun())
			_park()
			if car.covers(player.position, 0.4):
				player.position = car.push_out(player.position, 0.5)
		"cooler", "big_gen":
			_take(id, "装上车了，拉回研究所。它一路上哐哐响，丧尸会追过来")
			battle.ambush()
		"cooler_pad":
			_take(id, "冷却机接上了，机器凉了下来。可是电还是不够")
		"gen_pad":
			_take(id, "大发电机轰的一声，整栋楼都亮了")


## 守最后一夜之前，还差什么一条条写清楚。
func _show_checklist(opening: String) -> void:
	var lines: Array[String] = []
	for item in state.siege_checklist():
		lines.append("%s　%s" % ["备好了" if item["ready"] else "还不够", item["text"]])
	if state.antibody > 0:
		opening += "\n你把 %d 份抗体倒了进去，机器转得快了不少，今晚能少守 %d 波。" % [state.antibody, state.antibody]
	hud.show_dialog("守一夜", "%s\n车要停在研究所，人倒下、车烂了或者走开，都得重来。\n\n%s" % [opening, "\n".join(lines)],
		[["知道了", func() -> void: pass]])


func _take(flag: String, text: String) -> void:
	state.flags[flag] = true
	Sounds.play("win", -6.0)
	hud.show_toast(text)
	world.refresh_landmarks()
	_save()


func _talk_to_lin() -> void:
	var topic := errands.at_lin()
	if not topic.is_empty():
		hud.show_dialog("林婶", topic[0], topic[1].map(func(choice: Array) -> Array: return [choice[0], func() -> void:
			choice[1].call()
			_save()]))
		return
	if state.flags.has("errand"):
		state.flags.erase("errand")
		state.flags["errand_done"] = true
		state.build.gain(Raiders.ERRAND_PAY["materials"])
		state.gain_supplies(Raiders.ERRAND_PAY["supplies"])
		Sounds.play("win", -4.0)
		hud.show_dialog("林婶", "“收费站的人捎来的？那条路总算有人管了。\n这些你拿着，别跟我客气。”\n\n拿到%s，%s。" % [Catalog.describe(Raiders.ERRAND_PAY["materials"]), GameState.describe_supplies(Raiders.ERRAND_PAY["supplies"])], [["谢谢", func() -> void: _save()]])
		return
	var text := "“车不错。需要吃的就自己摘，别客气。”"
	if not state.flags.has("met_lin"):
		state.flags["met_lin"] = true
		text = "“别怕，我这里没有丧尸。你在找疫苗的材料？我种的草药正好能用。\n不过营地的净水器坏了，草药快旱死了。工地里有一台大过滤器，你把滤芯拆回来，草药就归你。”"
		state.gain_supplies({"food": 3})
		hud.show_toast("林婶给了你 3 份食物")
	elif state.flags.has("filter") and not state.flags.has("herb"):
		state.flags["herb"] = true
		state.gain_supplies({"food": 3, "serum": 1})
		for material: String in Quests.LIN_GIFT:
			state.build.materials[material] += Quests.LIN_GIFT[material]
		var furnace := "那台旧熔炉也搬走，废铁和木头丢进去就出钢材。" if state.gain_lin_furnace() else ""
		text = "“水通了！草药给你，再带上一支血清。棚子后面那堆钢材和零件也拿去，把车壁加厚。" + furnace + "\n研究所在东北边的采石岭后头，隧道让废车堵着，得有切割机。\n合成机应该还能用，它一响，整片的丧尸都会来，你把车收拾结实了再去。”"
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
		hud.show_dialog("阿灿", "“我是修车的，被困在这儿三天了。\n给我 %d 个电子件修好对讲机，车上再给我留张床，我就跟你走。晚上我帮你开枪，天亮了帮你修车。”\n\n%s。" % [Quests.CAN_COST["electronics"], "，".join(needs)], [["回头再来", func() -> void: _save()]])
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
	var wanted: Array = {"gather": ["chair", "branches", "stones"], "trees": ["tree", "pine"]}.get(Quests.step(state)["id"], [])
	if wanted.is_empty() or not flow.is_on_foot() or state.bag_used() >= state.bag_size():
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

## decorating 是从“装修”进来的：直接翻到家具那一页，站在原地看。kit 是要从背包里拿出来摆的那件。
func _open_garage(weapon_mode: bool, decorating := false, kit := "") -> void:
	if not flow.try_go(GameFlow.State.BUILDING):
		return
	_switch(func() -> void:
		player.get_up()
		player.process_mode = Node.PROCESS_MODE_DISABLED
		_car_level = state.build.car_level
		if weapon_mode:
			forge.open()
		elif kit != "":
			build_mode.open()
			build_mode.hold_kit(kit)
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
	if _near_mate() != "":
		mates.talk(_near_mate())
		return
	var index := _reachable_item()
	if index < 0:
		if _by_wheel():
			_settle_down(car.wheel_pose(), false)
		return
	var item := state.build.placed[index]
	match Catalog.FACILITIES[item.id]["use"]:
		"sit", "lie":
			_settle_down(car.rest_pose(index), Catalog.FACILITIES[item.id]["use"] == "lie")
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
			_on_action("gear")


## 停着车，人站在驾驶座旁边，脸朝前面。
func _by_wheel() -> bool:
	return flow.state == GameFlow.State.IN_CAR and not player.is_resting() and car.near_wheel(player.position, player.look_direction())


## 坐下或者躺下。白天停着车时，坐着躺着时间都过得快。
func _settle_down(pose: Array, lying: bool) -> void:
	player.rest(pose[0], pose[1], pose[2])
	_lying = lying
	if lying:
		hud.show_toast("躺下睡一会儿，时间过得很快。推摇杆起身")
	else:
		hud.show_toast("坐下歇一会儿，%s。推摇杆起身" % ("时间过得很快" if _is_idling() else "生命慢慢恢复"))


## 手边的东西能做什么，写在按钮上。
func _use_text() -> String:
	if player.is_resting():
		return "起身"
	if _near_mate() != "":
		return "和%s说话" % mates.title(_near_mate())
	var index := _reachable_item()
	if index < 0:
		return "坐下" if _by_wheel() else ""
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
	return "看装备" if flow.state == GameFlow.State.IN_CAR else ""


## 站在梯子边才有上下楼的按钮。
func _ladder_text(step: int) -> String:
	var target := car.storey() + step
	if player.is_outside() or player.is_resting() or car.in_wagon() or target < 0 or target >= state.build.storeys() or not car.near_ladder(player.position):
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
	options.append(["震屏：" + ("开" if Comfort.shaking else "关"), func() -> void:
		Comfort.shaking = not Comfort.shaking
		_save_settings()
		_open_title()])
	options.append(["调按键", hud.open_keys.bind(_open_title)])
	hud.show_title(state, "公路求生", "丧尸爆发第二天，你在家里醒来。\n砍树，捡废铁，拼出第一辆车，把它变成会跑的家。", options)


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
	_save_settings()


func _save_settings() -> void:
	SaveFile.new(_settings_path()).write(Comfort.to_dict().merged({"quality": "high" if sky.high_quality else "low"}))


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
	var from_there := car.position + from
	from_there.y = maxf(from_there.y, world.height(from_there) + 1.5)
	return Transform3D(Basis.IDENTITY, from_there).looking_at(car.position + Vector3(0, 0.4, 0))


# ---- 其他 ----

func _save() -> void:
	if driver.active:
		state.car_pose = car.transform
	if not _title_open:
		state.wave_left = battle.wave_left()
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
	# 夜里在外面不放音乐，才听得清哪边有动静。
	Sounds.ambience({"night": -6.0} if state.clock.is_night() else {"wind": -14.0, "music": -10.0})


func _sway() -> Vector2:
	if flow.state != GameFlow.State.CRUISING:
		return Vector2.ZERO
	var strength := driver.speed / Catalog.TOP_SPEED * state.build.sway()
	var time := driver.travelled * 10.0
	return Vector2(_noise.get_noise_2d(time, 0.0), _noise.get_noise_2d(0.0, time)) * 0.5 * strength


static func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _context_text() -> String:
	if player.is_resting():
		return "起身"
	if _near_dropped():
		return "捡回背包"
	if _near_relief():
		return "打开箱子"
	if _hold_text() != "":
		return _hold_text()
	var landmark := world.nearest_landmark(player.position)
	if landmark != "":
		return World.LANDMARKS[landmark]["action"]
	if _wagon_door() >= 0:
		return "进车厢"
	if _hitch_text() != "":
		return _hitch_text()
	if player.is_high():
		return "下来"
	if car.camp.near_lift(player.position):
		return "上高台"
	if _at_bay():
		return "装上" + Tech.CAR_PARTS[state.next_car_part()]["name"]
	var station := shop.nearest(player.position)
	if station != "":
		return Shop.ACTIONS[station]
	return "上车" if _near_car() and state.build.is_home() else ""
