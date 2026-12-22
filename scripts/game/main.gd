class_name Main
extends Node3D
## 灰盒版入口：把 GameFlow 的状态变化翻译成画面切换。

const _FADE_SECONDS := 0.35
const _FOG_START := 40.0
const _FOG_END := 160.0

@export var save_path := "user://save.json"

var flow := GameFlow.new(Zone.ZONES.size())
var stats := FrameStats.new()
var build: CarBuild
var roadside: Roadside

## 正在黑屏切换，期间不接受输入。
var switching := false

var _noise := FastNoiseLite.new()
var _environment := Environment.new()

@onready var car: Car = $Car
@onready var road: Road = $Road
@onready var zone: Zone = $Zone
@onready var player: Player = $Player
@onready var controls: TouchControls = $TouchControls
@onready var hud: Hud = $Hud
@onready var build_mode: BuildMode = $BuildMode


func _ready() -> void:
	DisplayServer.screen_set_keep_on(true)
	_set_up_environment()
	hud.primary_pressed.connect(_on_primary)
	hud.secondary_pressed.connect(_on_secondary)
	hud.tertiary_pressed.connect(_on_tertiary)
	hud.zone_chosen.connect(_on_zone_chosen)
	build_mode.changed.connect(_save)
	build_mode.closed.connect(_on_building_closed)

	_load()
	road.visible = false
	_show_zone()
	car.rebuild(build)
	player.enter_car()


func _process(delta: float) -> void:
	stats.tick()
	controls.mode = _touch_mode()
	if flow.state == GameFlow.State.CRUISING and not switching:
		_cruise(delta)
	player.sway = _sway()
	_refresh_hud()


func _touch_mode() -> TouchControls.Mode:
	if switching or hud.is_map_open():
		return TouchControls.Mode.OFF
	return TouchControls.Mode.POINT if build_mode.is_open() else TouchControls.Mode.WALK


func _cruise(delta: float) -> void:
	road.advance(flow.tick_cruise(delta))
	stats.cruise_seconds += delta
	if flow.has_arrived():
		_switch(func() -> void:
			flow.try_arrive()
			road.visible = false
			_show_zone()
			_save())


func _on_zone_chosen(index: int) -> void:
	if switching or not flow.try_depart(index, build.cruise_seconds()):
		return
	hud.hide_map()
	var route := GameFlow.CRUISE_SPEED * (flow.cruise_seconds - GameFlow.RAMP_SECONDS)
	roadside = Roadside.new(build.roadside_count(), route)
	_switch(func() -> void:
		zone.unload()
		road.start_trip(roadside)
		road.visible = true)


func _on_primary() -> void:
	if switching:
		return
	match flow.state:
		GameFlow.State.IN_CAR:
			flow.try_exit_car()
			stats.car_switches += 1
			_switch(func() -> void:
				car.show_interior(false)
				player.exit_car())
		GameFlow.State.EXPLORING:
			var crate := zone.find_crate(player.position)
			if crate >= 0:
				_search(crate)
			elif _near_car():
				flow.try_enter_car()
				stats.car_switches += 1
				_switch(func() -> void:
					car.show_interior(true)
					player.enter_car())
		GameFlow.State.CRUISING:
			_pick_roadside()


func _on_secondary() -> void:
	if switching:
		return
	if flow.state == GameFlow.State.IN_CAR:
		hud.show_map(flow.zone_index)
	elif flow.state == GameFlow.State.CRUISING:
		flow.skip_to_arrival()


func _on_tertiary() -> void:
	if switching or not flow.try_start_building():
		return
	_switch(func() -> void:
		player.process_mode = Node.PROCESS_MODE_DISABLED
		build_mode.open())


func _on_building_closed() -> void:
	if switching or not flow.try_finish_building():
		return
	_switch(func() -> void:
		build_mode.close()
		car.show_interior(true)
		player.process_mode = Node.PROCESS_MODE_INHERIT
		player.enter_car())


func _search(index: int) -> void:
	var crate := zone.crate(index)
	zone.open_crate(index)
	var text := ""
	if crate.found != "":
		build.gain_found(crate.found)
		text = "\n捡到装饰：%s！" % Catalog.FACILITIES[crate.found]["name"]
	_collect(Loot.CONTAINERS[crate.container]["name"],
		Loot.search(crate.container, crate.loot_seed, build.extra_salvage()), text)


func _pick_roadside() -> void:
	var index := roadside.reachable()
	if index < 0:
		return
	roadside.taken[index] = true
	_collect("路边物资", Loot.roadside(randi(), build.extra_salvage()), "")


## 收集物当场拆成材料，并提示拆出了什么。
func _collect(source: String, items: Array[String], extra_text: String) -> void:
	var amounts := Loot.dismantle(items)
	var lost := build.gain(amounts)
	var text := "%s：%s\n拆出 %s" % [source, "、".join(items), Catalog.describe(amounts)]
	if not lost.is_empty():
		text += "\n仓库满了，没带走 %s" % Catalog.describe(lost)
	hud.show_toast(text + extra_text)
	_save()


func _save() -> void:
	var data := zone.to_dict()
	data["zone"] = flow.zone_index
	data["car"] = build.to_dict()
	if not SaveFile.new(save_path).write(data):
		hud.show_toast("存档失败，请检查手机剩余空间")


func _load() -> void:
	var data := SaveFile.new(save_path).read()
	var saved_car: Variant = data.get("car")
	build = CarBuild.from_dict(saved_car if saved_car is Dictionary else {})
	build_mode.build = build
	flow.zone_index = clampi(int(data.get("zone", 0)), 0, Zone.ZONES.size() - 1)
	zone.from_dict(data)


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
	zone.load_zone(flow.zone_index)
	var color: Color = Zone.ZONES[flow.zone_index]["fog"]
	_environment.background_color = color
	_environment.fog_light_color = color
	_environment.ambient_light_color = color.lerp(Color.WHITE, 0.3)


func _set_up_environment() -> void:
	_environment.background_mode = Environment.BG_COLOR
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_environment.ambient_light_energy = 0.7
	_environment.fog_enabled = true
	_environment.fog_mode = Environment.FOG_MODE_DEPTH
	_environment.fog_depth_begin = _FOG_START
	_environment.fog_depth_end = _FOG_END
	_environment.fog_density = 1.0
	_environment.fog_sun_scatter = 0.0
	$WorldEnvironment.environment = _environment


func _sway() -> Vector2:
	var strength := flow.speed_ratio() * build.sway()
	var time := flow.cruise_elapsed * 150.0
	return Vector2(_noise.get_noise_2d(time, 0.0), _noise.get_noise_2d(0.0, time)) * 0.5 * strength


func _near_car() -> bool:
	return car.distance_to(player.position) < Car.ENTER_DISTANCE


func _refresh_hud() -> void:
	var here: String = Zone.ZONES[flow.zone_index]["name"]
	match flow.state:
		GameFlow.State.IN_CAR:
			hud.set_texts("%s\n%s  温馨度 %d" % [
				here, Catalog.HOME_LEVELS[build.home_level()]["name"], build.comfort()], stats.summary())
			hud.set_buttons("下车", "地图", "改造")
		GameFlow.State.CRUISING:
			hud.set_texts("开往%s\n还有 %d 秒，留意路边的橙色物资" % [
				Zone.ZONES[flow.destination]["name"], ceili(flow.cruise_remaining())], stats.summary())
			hud.set_buttons("捡物资" if roadside.reachable() >= 0 else "", "快进")
		GameFlow.State.EXPLORING:
			hud.set_texts("%s\n还有 %d 处没搜，离车 %d 米" % [
				here, zone.crates_left(), roundi(car.distance_to(player.position))], stats.summary())
			var crate := zone.find_crate(player.position)
			if crate >= 0:
				hud.set_buttons("搜" + Loot.CONTAINERS[zone.crate(crate).container]["name"])
			else:
				hud.set_buttons("上车" if _near_car() else "")
		GameFlow.State.BUILDING:
			hud.set_buttons("")
