class_name Main
extends Node3D
## 游戏入口：把 GameFlow 和 GameState 的变化翻译成画面切换，把按钮翻译成操作。

const _FADE_SECONDS := 0.35
const _FAINT_HEALTH := 40.0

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
## 正在拆的物件编号和进度（秒）。
var _salvaging := -1
var _salvage_time := 0.0
var _clank_left := 0.0
## 守夜前的完整存档，输了就退回来。
var _before_night := {}
var _title_open := false
var _slow_seconds := 0.0
var _save_left := 0.0

@onready var car: Car = $Car
@onready var road: Road = $Road
@onready var world: World = $World
@onready var player: Player = $Player
@onready var controls: TouchControls = $TouchControls
@onready var hud: Hud = $Hud
@onready var build_mode: BuildMode = $BuildMode
@onready var workshop: Workshop = $Workshop
@onready var battle: Battle = $Battle
@onready var effects: Effects = $Effects
@onready var sky: SkyLight = $SkyLight


func _ready() -> void:
	DisplayServer.screen_set_keep_on(true)
	hud.action_pressed.connect(_on_action)
	hud.zone_chosen.connect(_on_zone_chosen)
	build_mode.changed.connect(_save)
	build_mode.closed.connect(_close_garage)
	build_mode.weld_requested.connect(_open_welding)
	workshop.changed.connect(_save)
	workshop.closed.connect(_close_garage)
	battle.player_down.connect(_on_player_down)
	battle.car_destroyed.connect(_lose_night.bind("车被拆烂了"))
	battle.night_won.connect(_win_night)
	battle.wave_started.connect(func(index: int, total: int) -> void:
		hud.show_alert("第 %d 波" % (index + 1) if index < total - 1 else "最后一波"))

	sky.high_quality = _settings().get("quality", "high") == "high"
	_use_state(GameState.from_dict(SaveFile.new(save_path).read()))
	if show_title:
		_open_title()


## 换上一份进度：新游戏、读档和守夜失败都走这里。
func _use_state(new_state: GameState) -> void:
	state = new_state
	build_mode.state = state
	workshop.state = state
	battle.state = state
	flow.state = GameFlow.State.IN_CAR
	flow.zone_index = state.zone
	road.visible = false
	_salvaging = -1
	_show_zone()
	car.rebuild(state.build, state.turret_gun())
	car.show_interior(true)
	player.set_look(state)
	player.enter_car(car.driver_spot(), state.build.can_walk())


func _process(delta: float) -> void:
	stats.tick()
	controls.mode = _touch_mode()
	if _title_open:
		$TitleCamera.global_transform = _title_view()
		return
	if flow.state == GameFlow.State.CRUISING and not switching:
		_cruise(delta)
	elif flow.is_on_foot() and not switching and not hud.is_blocking():
		battle.tick(delta)
		_fight()
		_salvage(delta)
	player.sway = _sway()
	_check_quest()
	_check_infection()
	_refresh_hud()
	_watch_speed(delta)
	_save_left -= delta
	if _save_left < 0.0:
		_save_left = 20.0
		if flow.state == GameFlow.State.EXPLORING:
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
				stats.car_switches += 1
				_switch(func() -> void: _step_outside())
		"map":
			hud.show_map(state, flow.zone_index)
		"build":
			_open_garage(false)
		"weapon":
			_open_garage(true)
		"night":
			_ask_night()
		"pick":
			_pick_roadside()
		"skip":
			flow.skip_to_arrival()
		"context":
			_on_context()
		"swap":
			if state.is_zombie:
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


func _use(done: bool, good: String, bad: String) -> bool:
	hud.show_toast(good if done else bad)
	if done:
		Sounds.play("pickup")
	return done


func _on_context() -> void:
	if _salvaging >= 0:
		_stop_salvage()
		return
	var landmark := world.nearest_landmark(player.position)
	if landmark != "":
		_use_landmark(landmark)
		return
	var spot := world.nearest_spot(player.position)
	if spot >= 0:
		_salvaging = spot
		_salvage_time = 0.0
		_clank_left = 0.0
		player.busy = true
	elif _near_car() and flow.try_enter_car():
		stats.car_switches += 1
		_switch(func() -> void:
			battle.clear()
			car.show_interior(true)
			player.enter_car(car.driver_spot(), state.build.can_walk())
			_save())


func _step_outside() -> void:
	car.show_interior(false)
	player.set_look(state)
	player.exit_car(car.exit_spots())
	if flow.state == GameFlow.State.EXPLORING:
		battle.populate(world.plan)
		if state.salvaged == 0:
			hud.show_toast("左半屏拖动走路，右半屏拖动转视角\n按住红色按钮攻击")


func _near_car() -> bool:
	return car.distance_to(player.position) < Car.ENTER_DISTANCE


# ---- 拆东西 ----

func _salvage(delta: float) -> void:
	if _salvaging < 0:
		var near := world.nearest_spot(player.position) if not battle.is_night() else -1
		world.highlight(near)
		return
	var spot := world.plan.spots[_salvaging]
	if player.is_moving() or hud.is_attacking():
		_stop_salvage()
		return
	var info := Props.ALL[spot.prop]
	_salvage_time += delta * state.salvage_speed()
	player.face(spot.position)
	world.shake_spot(_salvaging, 0.025)
	_clank_left -= delta
	if _clank_left <= 0.0:
		_clank_left = 0.42
		player.swing(0.4)
		Sounds.play("clank", -4.0, 0.2)
		Sounds.buzz(15)
		effects.burst(spot.position + Vector3.UP * minf(1.0, Props.bounds(spot.prop).size.y * 0.6), Shapes.WARM_GLOW, 3, 0.05)
	if _salvage_time >= info["time"]:
		_finish_salvage(spot)


func _stop_salvage() -> void:
	world.shake_spot(_salvaging, 0.0)
	_salvaging = -1
	player.busy = false


func _finish_salvage(spot: ZonePlan.Spot) -> void:
	var info := Props.ALL[spot.prop]
	_stop_salvage()
	world.remove_spot(spot.id)
	battle.noise(spot.position, info["noise"])
	_collect(spot.prop, spot.loot_seed, spot.hidden, spot.position + Vector3.UP * 0.6, player)
	Sounds.play("break")
	Sounds.buzz(45)
	player.shake(0.25)


## 拆开一件东西，部件飞出来，提示拿到了什么。
func _collect(prop: String, loot_seed: int, hidden: String, from: Vector3, receiver: Node3D) -> void:
	var got := state.salvage(prop, loot_seed, hidden)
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
	var stock := Catalog.describe(got["cost"])
	var supplies := GameState.describe_supplies(got["supplies"])
	if stock != "" or supplies != "":
		lines.append("、".join([stock, supplies].filter(func(text: String) -> bool: return text != "")))
	if hidden != "":
		lines.append("捡到装饰：%s！" % Catalog.FACILITIES[hidden]["name"])
	if not got["lost"].is_empty():
		lines.append("仓库满了，没带走 %s" % Catalog.describe(got["lost"]))
	hud.show_toast("拆开%s\n%s" % [Props.ALL[prop]["name"], "\n".join(lines)])


# ---- 打架和感染 ----

func _fight() -> void:
	player.busy = _salvaging >= 0
	if hud.is_attacking() or Input.is_physical_key_pressed(KEY_J):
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
	if battle.is_night():
		_lose_night("你倒下了")
		return
	flow.try_enter_car()
	_stop_salvage()
	Sounds.play("lose")
	_switch(func() -> void:
		battle.clear()
		state.health = minf(_FAINT_HEALTH, state.max_health())
		state.food = maxf(0.0, state.food - 15.0)
		car.show_interior(true)
		player.enter_car(car.driver_spot(), state.build.can_walk())
		hud.show_dialog("你昏倒了", "醒来时躺在车里，不知道是怎么爬回来的。\n拆到的东西都还在，饱食少了 15。", [["继续", func() -> void: pass]])
		_save())


# ---- 过夜 ----

func _ask_night() -> void:
	var waves := state.night_waves()
	var turrets := state.build.slots_with("turret").size()
	var advice := "车顶还没有机枪塔，全靠你自己打。" if turrets == 0 else "车顶有 %d 座机枪塔帮你开火。" % turrets
	hud.show_dialog("在这里过夜？", "天黑后会来 %d 波丧尸，守住车就赢。\n%s\n车体耐久 %d / %d。\n\n守不住会退回到天黑之前，什么都不会丢。" % [
		waves.size(), advice, ceili(state.car_health), state.build.durability()],
		[["开始守夜", _start_night], ["再准备一下", func() -> void: pass]])


func _start_night() -> void:
	if not flow.try_start_night():
		return
	_before_night = state.to_dict().duplicate(true)
	_switch(func() -> void:
		sky.show_night()
		Sounds.ambience({"night": -6.0, "music": -14.0})
		_step_outside()
		world.highlight(-1)
		battle.start_night()
		hud.show_alert("守住你的车"))


func _win_night() -> void:
	if switching:
		return
	var final := state.flags.has("synth") and not state.flags.has("vaccine")
	if final:
		state.flags["vaccine"] = true
	var lines := state.finish_night()
	Sounds.play("win")
	hud.show_alert("天亮了")
	_switch(func() -> void:
		flow.end_night()
		battle.clear()
		sky.show_dawn()
		_day_sounds()
		car.show_interior(true)
		player.enter_car(car.driver_spot(), state.build.can_walk())
		_save()
		if final:
			_show_ending()
		else:
			hud.show_dialog("守住了第 %d 夜" % state.nights, "\n".join(lines) + "\n\n现在可以开车去别的地方了。", [["继续", func() -> void: pass]]))


func _lose_night(reason: String) -> void:
	if switching or flow.state != GameFlow.State.NIGHT:
		return
	Sounds.play("lose")
	_switch(func() -> void:
		battle.clear()
		_use_state(GameState.from_dict(_through_json(_before_night)))
		hud.show_dialog("没守住", "%s。时间退回到天黑之前，车和东西都还在。\n\n可以先去多拆点东西：给车焊上铁皮和尖刺、装机枪塔、拼一把更狠的武器，再来一次。" % reason, [["继续", func() -> void: pass]]))


static func _through_json(data: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(data))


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
				hud.show_toast("合成机正在运转，回车里过夜，守到天亮")
			elif state.flags.has("sample") and state.flags.has("herb"):
				_take("synth", "合成机启动了。它要响一整夜，丧尸会从四面八方过来。")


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
	var has_bed := state.build.placed.any(func(item: CarBuild.Placement) -> bool: return item.id == "bed")
	if short != "" or not has_bed:
		var needs: Array[String] = []
		if short != "":
			needs.append(short)
		if not has_bed:
			needs.append("车里还没有床")
		hud.show_dialog("阿灿", "“我是修车的，被困在这儿三天了。\n给我 10 个电子件修好对讲机，车上再给我留张床，我就跟你走。守夜的时候我帮你开枪，天亮了帮你修车。”\n\n%s。" % "，".join(needs), [["回头再来", func() -> void: _save()]])
		return
	hud.show_dialog("阿灿", "“电子件有了，床也有了。那我可就上车了！”", [["一起走", func() -> void:
		state.build.pay(Quests.CAN_COST)
		state.flags["can_joined"] = true
		Sounds.play("win", -4.0)
		hud.show_toast("阿灿加入了：守夜时帮你开枪，天亮后修车 60 点")
		world.refresh_landmarks()
		_save()], ["再等等", func() -> void: pass]])


## 目标的位置。不在这个区域时指向车。
func _target_position() -> Variant:
	var step := Quests.step(state)
	if step.has("zone") and step["zone"] == flow.zone_index and step.has("target"):
		return world.plan.landmarks[step["target"]] + Vector3.UP * 1.6
	if step["id"] == "salvage" or step["id"] == "free":
		return null
	return Vector3(0, 2.2, 0)


# ---- 开车 ----

func _on_zone_chosen(index: int) -> void:
	if switching or index == flow.zone_index:
		return
	var problem := Quests.zone_problem(state, index)
	if problem == "" and not state.rested:
		problem = "在这里守过一夜才能走"
	if problem != "":
		hud.hide_map()
		hud.show_toast(problem)
		return
	if not flow.try_depart(index, state.build.cruise_seconds()):
		return
	hud.hide_map()
	if state.fuel < GameState.TRIP_FUEL:
		hud.show_toast("油不够，硬开过去，车体耐久 -20")
	state.start_trip()
	var route := GameFlow.CRUISE_SPEED * (flow.cruise_seconds - GameFlow.RAMP_SECONDS)
	roadside = Roadside.new(state.build.roadside_count(), route, randi())
	_switch(func() -> void:
		world.unload()
		sky.show_day(flow.zone_index)
		road.start_trip(roadside)
		road.visible = true
		Sounds.ambience({"engine": -10.0, "wind": -16.0, "music": -12.0}))


func _cruise(delta: float) -> void:
	road.advance(flow.tick_cruise(delta))
	stats.cruise_seconds += delta
	if flow.has_arrived():
		_switch(func() -> void:
			flow.try_arrive()
			state.zone = flow.zone_index
			road.visible = false
			_show_zone()
			_save()
			hud.show_alert(ZonePlan.ZONES[flow.zone_index]["name"]))


func _pick_roadside() -> void:
	var index := roadside.reachable()
	if index < 0:
		return
	roadside.taken[index] = true
	_collect(roadside.props[index], randi(), "", road.pile_position(index) + Vector3.UP, player)
	Sounds.play("break", -4.0)


# ---- 改造和拼装 ----

func _open_garage(weapon_mode: bool) -> void:
	if not flow.try_start_building():
		return
	_switch(func() -> void:
		player.process_mode = Node.PROCESS_MODE_DISABLED
		if weapon_mode:
			workshop.open(true)
		else:
			build_mode.open())


func _open_welding() -> void:
	if switching:
		return
	_switch(func() -> void:
		build_mode.close()
		car.visible = true
		workshop.open(false))


func _close_garage() -> void:
	if switching:
		return
	if workshop.is_open() and not workshop.is_weapon_mode():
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
		workshop.close()
		car.visible = true
		car.rebuild(state.build, state.turret_gun())
		car.show_interior(true)
		player.set_look(state)
		player.process_mode = Node.PROCESS_MODE_INHERIT
		player.enter_car(car.driver_spot(), state.build.can_walk())
		_save())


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
	hud.show_title("公路求生", "废土上什么都能拆，拆下来的什么都能拼。\n把一辆破出租车，变成你的家。", options)


func _close_title() -> void:
	_title_open = false
	_switch(func() -> void:
		car.show_interior(true)
		player.enter_car(car.driver_spot(), state.build.can_walk()))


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


static func _title_view() -> Transform3D:
	var angle := Time.get_ticks_msec() * 0.00012 + 2.4
	var from := Vector3(sin(angle) * 8.5, 2.6, cos(angle) * 8.5)
	return Transform3D(Basis.IDENTITY, from).looking_at(Vector3(0, 0.4, 0))


# ---- 其他 ----

func _save() -> void:
	# 守夜中途不存，退出再进来还是天黑之前。
	if flow.state == GameFlow.State.NIGHT:
		return
	if not SaveFile.new(save_path).write(state.to_dict()):
		hud.show_toast("存档失败，请检查手机剩余空间")


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED and state != null:
		_save()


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
	battle.clear()
	world.load_zone(flow.zone_index, state)
	sky.show_day(flow.zone_index)
	_day_sounds()


func _day_sounds() -> void:
	Sounds.ambience({"wind": -14.0, "music": -10.0})


func _sway() -> Vector2:
	var strength := flow.speed_ratio() * state.build.sway()
	var time := flow.cruise_elapsed * 150.0
	return Vector2(_noise.get_noise_2d(time, 0.0), _noise.get_noise_2d(0.0, time)) * 0.5 * strength


func _refresh_hud() -> void:
	hud.show_status(state, stats.summary() if OS.is_debug_build() else "")
	var objective: String = Quests.step(state)["text"]
	var side := Quests.side_text(state)
	match flow.state:
		GameFlow.State.IN_CAR:
			hud.set_objective(objective, side)
			hud.set_mode(false, "", {"exit": "下车", "map": "地图", "build": "改造", "weapon": "武器",
				"night": "过夜" if not state.rested or state.flags.has("synth") and not state.flags.has("vaccine") else ""})
			hud.set_marker(null, null, 0.0)
		GameFlow.State.CRUISING:
			var near := roadside.reachable()
			hud.set_objective("开往%s，还有 %d 秒" % [ZonePlan.ZONES[flow.destination]["name"], ceili(flow.cruise_remaining())],
				"路边发蓝光的东西可以顺手捡走")
			hud.set_mode(false, "", {"pick": "捡" + Props.ALL[roadside.props[near]]["name"] if near >= 0 else "", "skip": "快进"})
			hud.set_marker(null, null, 0.0)
		GameFlow.State.EXPLORING:
			hud.set_objective(objective, side)
			hud.set_mode(true, _context_text(), {})
			var target: Variant = _target_position()
			var gap := 0.0 if target == null else Vector2(target.x - player.position.x, target.z - player.position.z).length()
			hud.set_marker(get_viewport().get_camera_3d(), target, gap)
		GameFlow.State.NIGHT:
			hud.set_objective("守住你的车！" + battle.waves_left(), side)
			hud.set_mode(true, "", {})
			hud.set_marker(get_viewport().get_camera_3d(), Vector3(0, 2.2, 0), car.distance_to(player.position))
		_:
			hud.set_mode(false, "", {})
	hud.set_progress(_salvage_time / float(Props.ALL[world.plan.spots[_salvaging].prop]["time"]) if _salvaging >= 0 else -1.0)


func _context_text() -> String:
	if _salvaging >= 0:
		return "停手"
	var landmark := world.nearest_landmark(player.position)
	if landmark != "":
		return World.LANDMARKS[landmark]["action"]
	var spot := world.nearest_spot(player.position)
	if spot >= 0:
		return "拆" + Props.ALL[world.plan.spots[spot].prop]["name"]
	return "上车" if _near_car() else ""
