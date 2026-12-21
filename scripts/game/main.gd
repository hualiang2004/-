class_name Main
extends Node3D
## 灰盒版入口：把 GameFlow 的状态变化翻译成画面切换。

const _FADE_SECONDS := 0.35
const _FOG_START := 40.0
const _FOG_END := 160.0

var flow := GameFlow.new(Zone.ZONES.size())
var stats := FrameStats.new()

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


func _ready() -> void:
	DisplayServer.screen_set_keep_on(true)
	_set_up_environment()
	hud.primary_pressed.connect(_on_primary)
	hud.secondary_pressed.connect(_on_secondary)
	hud.zone_chosen.connect(_on_zone_chosen)

	road.visible = false
	_show_zone()
	car.show_interior(true)
	player.enter_car()


func _process(delta: float) -> void:
	stats.tick()
	var accepts_input := not switching and not hud.is_map_open()
	if controls.enabled != accepts_input:
		controls.enabled = accepts_input
	if flow.state == GameFlow.State.CRUISING and not switching:
		_cruise(delta)
	player.sway = _sway()
	_refresh_hud()


func _cruise(delta: float) -> void:
	road.advance(flow.tick_cruise(delta))
	stats.cruise_seconds += delta
	if flow.has_arrived():
		_switch(func() -> void:
			flow.try_arrive()
			road.visible = false
			_show_zone())


func _on_zone_chosen(index: int) -> void:
	if switching or not flow.try_depart(index):
		return
	hud.hide_map()
	_switch(func() -> void:
		zone.unload()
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
				zone.open_crate(crate)
			elif _near_car():
				flow.try_enter_car()
				stats.car_switches += 1
				_switch(func() -> void:
					car.show_interior(true)
					player.enter_car())
		GameFlow.State.CRUISING:
			flow.skip_to_arrival()


func _on_secondary() -> void:
	if not switching and flow.state == GameFlow.State.IN_CAR:
		hud.show_map(flow.zone_index)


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
	if flow.state != GameFlow.State.CRUISING:
		return Vector2.ZERO
	var strength := GameFlow.speed_at(flow.cruise_elapsed) / GameFlow.CRUISE_SPEED
	var time := flow.cruise_elapsed * 150.0
	return Vector2(_noise.get_noise_2d(time, 0.0), _noise.get_noise_2d(0.0, time)) * 0.5 * strength


func _near_car() -> bool:
	return Vector2(player.position.x, player.position.z).length() < Car.ENTER_DISTANCE


func _refresh_hud() -> void:
	var here: String = Zone.ZONES[flow.zone_index]["name"]
	var status := ""
	var primary := ""
	var secondary := ""
	match flow.state:
		GameFlow.State.IN_CAR:
			status = "%s\n车已停好，可以下车探索" % here
			primary = "下车"
			secondary = "地图"
		GameFlow.State.CRUISING:
			status = "开往%s\n还有 %d 秒，可以在车里走动" % [
				Zone.ZONES[flow.destination]["name"], ceili(flow.cruise_remaining())]
			primary = "快进"
		GameFlow.State.EXPLORING:
			status = "%s\n还有 %d 个箱子没搜，离车 %d 米" % [
				here, zone.crates_left(), roundi(player.position.length())]
			if zone.find_crate(player.position) >= 0:
				primary = "搜箱子"
			elif _near_car():
				primary = "上车"
	hud.set_texts(status, stats.summary())
	hud.set_buttons(primary, secondary)
