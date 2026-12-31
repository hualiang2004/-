class_name SkyLight
extends WorldEnvironment
## 天空、雾、太阳、大灯和天气，跟着时间和地方慢慢变。每个时刻的数值在 Moods。

@export var sun: DirectionalLight3D

## 屋里的环境光是外面的几倍。
const _INDOOR_AMBIENT := 1.45
const _DARK_AMBIENT := 0.22 ## 窗户全糊死的屋里
## 尸潮的红天压过来、散开要多少秒。
const _HORDE_SECONDS := 6.0
## 走进另一种地方，几秒里把天色换过去。
const _MOVE_SECONDS := 4.0
## 雪原是 Lands 的第几行，那里飘雪不飘沙。
const _SNOW := 2
## 毒雾最浓的时候：雾的颜色、从几米开始、到几米全白。
const _MURK := [Color(0.60, 0.66, 0.34), 1.0, 46.0]

var high_quality := true:
	set(value):
		high_quality = value
		sun.shadow_enabled = value
		var view := get_viewport()
		view.msaa_3d = Viewport.MSAA_2X if value else Viewport.MSAA_DISABLED
		environment.glow_enabled = value
		Landscape.high_quality = value
		_fit_resolution()

## 人在屋里：眼睛适应了暗处，环境光提亮一些。
var indoors := false
var dark := false ## 屋里没有光
## 正在守车：天边发红，火星乱飞。
var horde := false
## 第几天，决定下不下酸雨。
var day := 1
## 大灯装在这辆车上。
var car: Car
## 拍图时不管日子，直接摆成 "acid" 或 "horde"。
var forced := ""

var _sky := ShaderMaterial.new()
var _round := OmniLight3D.new()
var _beams := Beams.new()
var _weather := Weather.new()
var _corners := Corners.new()
var _shown_hour := -1.0
var _shown_horde := 0.0
var _ambient := 0.5
var _adapted := 1.0
var _roofed := 0.0
var _dim := 1.0
var _horde := 0.0
var _look := {}
## 上一种地方和现在这种地方，换到了几成。
var _from := -1
var _place := -1
var _moved := 1.0
## 镜头在多浓的毒雾里，慢慢跟上。
var _murk := 0.0
var _shown_murk := 0.0


func _init() -> void:
	environment = Environment.new()


func _ready() -> void:
	var sky := Sky.new()
	sky.sky_material = _sky
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	environment.fog_enabled = true
	environment.fog_mode = Environment.FOG_MODE_DEPTH
	environment.fog_density = 1.0
	environment.fog_sun_scatter = 0.0
	environment.fog_sky_affect = 0.0
	environment.fog_depth_curve = 1.0
	_sky.shader = preload("res://scripts/shaders/sky.gdshader")
	_sky.set_shader_parameter("noise", preload("res://assets/paint/noise.png"))
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	# 手机渲染器的亮度上限是 2，白点不能再高，辉光也要低于 1 才看得见。
	environment.tonemap_white = 2.0
	environment.adjustment_enabled = true
	environment.glow_enabled = high_quality
	environment.glow_bloom = 0.0
	environment.glow_hdr_threshold = 0.9
	# 影子只画近处一张图，不分级。
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 40.0
	sun.shadow_blur = 1.0
	sun.shadow_opacity = 0.85
	add_child(_round)
	_round.light_color = Color(1.0, 0.82, 0.55)
	_round.omni_range = 19.0
	_round.omni_attenuation = 0.8
	_round.light_cull_mask &= ~Cabin.LAYER # 这盏灯没有影子，别照进车里
	add_child(_beams)
	add_child(_weather)
	var layer := CanvasLayer.new()
	# 在三维画面上面，在界面下面。
	layer.layer = -1
	add_child(layer)
	layer.add_child(_corners)
	_corners.set_anchors_preset(Control.PRESET_FULL_RECT)
	get_viewport().size_changed.connect(_fit_resolution)


func _process(delta: float) -> void:
	_adapted = move_toward(_adapted, (_DARK_AMBIENT if dark else _INDOOR_AMBIENT) if indoors else 1.0, delta * 0.8)
	_roofed = move_toward(_roofed, 1.0 if indoors else 0.0, delta * 1.8)
	environment.ambient_light_energy = _ambient * _adapted
	ActorModel.show_sun(minf(_adapted, 1.0)) # 人和丧尸在黑屋子里也不自己发亮
	_horde = move_toward(_horde, 1.0 if horde or forced == "horde" else 0.0, delta / _HORDE_SECONDS)
	_moved = minf(1.0, _moved + delta / _MOVE_SECONDS)
	var camera := get_viewport().get_camera_3d()
	if camera != null:
		_murk = move_toward(_murk, 0.0 if indoors else Mire.poison(Vector2(camera.global_position.x, camera.global_position.z)), delta * 0.5)
	if _look.is_empty():
		return
	# 屋里不积沙，也不下雨。
	(Shapes.material("solid") as ShaderMaterial).set_shader_parameter("dust_share", 0.35 * (1.0 - _roofed))
	_weather.share = 0.0 if indoors else _look["air"] * (1.0 if high_quality else 0.5)
	if car == null or not car.is_inside_tree():
		return
	var box := car.outline_box()
	_weather.shelter = (car.global_transform * Transform3D(Basis.from_scale(box.size * 0.5), box.get_center())).affine_inverse()
	_beams.global_transform = car.global_transform * Transform3D(Basis.IDENTITY, Vector3(0, 0.95, box.position.z))
	_beams.shine(_look["beam"] * _dim, _look["lamp"] * _dim)


## 车灯暗到几成，1 是照常。
func dim_lamp(share: float) -> void:
	_dim = share
	if not _look.is_empty():
		_round.light_energy = _look["round"] * share


## 按钟点和当地换天色，place 是 Lands 里的 row。夜里车灯照亮四周，lamp_at 是车的位置。
func show_time(hour: float, place: int, lamp_at: Vector3) -> void:
	_round.position = lamp_at + Vector3(0, 4.2, -1.0)
	if place != _place:
		_from = place if _place < 0 else _place
		_place = place
		_moved = 0.0
	# 天色走得慢，不用每帧都改。
	if absf(hour - _shown_hour) < 0.02 and _shown_horde == _horde and absf(_shown_murk - _murk) < 0.01 and _moved >= 1.0 and forced == "":
		return
	_shown_hour = hour
	_shown_horde = _horde
	_shown_murk = _murk
	var rain := 1.0 if forced == "acid" else Moods.rain(day, hour)
	_look = Moods.at(hour, _place, rain, _horde)
	if _moved < 1.0 and _from != _place:
		_look = Moods.blend(Moods.at(hour, _from, rain, _horde), _look, smoothstep(0.0, 1.0, _moved))
	_weather.kind = "rain" if rain > 0.0 else ("ember" if _horde > 0.5 else ("snow" if _place == _SNOW else "dust"))
	_apply(rain)


func _apply(rain: float) -> void:
	var haze: Color = _look["haze"]
	var murk: Color = (_MURK[0] as Color).darkened(0.72 * _look["stars"])
	haze = haze.lerp(murk, _murk)
	Cabin.rain = rain
	Sounds.rain(rain)
	sun.rotation_degrees = Vector3(_look["angle"].x, _look["angle"].y, 0)
	sun.light_color = _look["sun"]
	sun.light_energy = _look["sun_power"]
	_round.visible = _look["round"] > 0.05
	_round.light_energy = _look["round"] * _dim
	environment.ambient_light_color = _look["shade"]
	_ambient = _look["shade_power"]
	environment.fog_light_color = haze
	environment.fog_depth_begin = lerpf(_look["near"], _MURK[1], _murk)
	# 先收近处，浓到一半就看不远了。
	environment.fog_depth_end = lerpf(_look["far"], _MURK[2], sqrt(_murk))
	environment.fog_sky_affect = _murk * 0.82
	environment.adjustment_saturation = _look["saturation"]
	environment.glow_intensity = _look["glow"]
	for i in 3:
		_sky.set_shader_parameter(["top", "middle", "horizon"][i], _look["sky"][i])
	for key: String in ["cloud", "disc", "disc_size", "cover", "stars", "haze"]:
		_sky.set_shader_parameter(key, _look[key])
	Backdrop.show_light(haze, (_look["hills"][0] as Color).lerp(haze, _murk), (_look["hills"][1] as Color).lerp(haze, _murk), _look["cloud"], sun.light_color, sun.basis.z)
	var glint: Color = (_look["sky"][1] as Color).lerp(_look["sky"][2], 0.5)
	for each: ShaderMaterial in [Shapes.material("solid"), Landscape.ground_paint()]:
		each.set_shader_parameter("wet", rain)
		each.set_shader_parameter("sky_tint", glint)
	for each: ShaderMaterial in [Shapes.material("solid"), Facades.paint()]:
		each.set_shader_parameter("dust", _look["dust"])
	ActorModel.show_light((haze.lerp(Color.WHITE, 0.25)).srgb_to_linear() * _look["edge"], _look["stars"])
	Landscape.show_night(_look["stars"])
	Facades.paint().set_shader_parameter("lit", 0.10 * _look["stars"])
	Water.show_sky(glint.lerp(haze, _murk))
	MireMist.show_light(haze, _look["stars"])
	if absf(_corners.strength - _look["corner"]) > 0.005:
		_corners.strength = _look["corner"]
		_corners.queue_redraw()


## 手机屏幕分辨率很高，三维画面最多按 1080 线渲染，省电又不发烫。界面仍然是满分辨率。
func _fit_resolution() -> void:
	var view := get_viewport()
	var lines := 1080.0 if high_quality else 720.0
	view.scaling_3d_scale = clampf(lines / maxf(1.0, view.get_visible_rect().size.y * view.get_screen_transform().get_scale().y), 0.4, 1.0)
