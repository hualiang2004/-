class_name SkyLight
extends WorldEnvironment
## 天空、雾和太阳，颜色跟着时间慢慢变。

@export var sun: DirectionalLight3D

## 屋里的环境光是外面的几倍。
const _INDOOR_AMBIENT := 1.45

var high_quality := true:
	set(value):
		high_quality = value
		sun.shadow_enabled = value
		var view := get_viewport()
		view.msaa_3d = Viewport.MSAA_2X if value else Viewport.MSAA_DISABLED
		environment.glow_enabled = value
		Landscape.high_quality = value
		_fit_resolution()

const _LAMP_ENERGY := 4.5
## 人在屋里：眼睛适应了暗处，环境光提亮一些。
var indoors := false
## 天色先不跟钟点走，由别处摆好，见 Poly.show_preset。
var held := false

var _sky := ShaderMaterial.new()
var _lamp := OmniLight3D.new()
var _shown_hour := -1.0
var _ambient := 0.5
var _adapted := 1.0
## 现在的天色和雾色，走进另一种地方时慢慢变过去。
var _tone_sky := Color.TRANSPARENT
var _tone_fog := Color.TRANSPARENT
var _shown_tone := Color.TRANSPARENT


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
	# 最远处也留一点本来的颜色，树影叠在远山前面才不会发白。
	environment.fog_density = 0.80
	environment.fog_sun_scatter = 0.0
	environment.fog_sky_affect = 0.0
	_sky.shader = preload("res://scripts/shaders/sky.gdshader")
	_sky.set_shader_parameter("noise", preload("res://assets/paint/noise.png"))
	environment.fog_depth_curve = 1.3
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.adjustment_enabled = true
	environment.adjustment_contrast = 1.12
	environment.adjustment_saturation = 1.14
	environment.glow_enabled = high_quality
	environment.glow_intensity = 0.35
	environment.glow_bloom = 0.02
	environment.glow_hdr_threshold = 1.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 34.0
	sun.shadow_blur = 1.5
	sun.shadow_opacity = 0.75
	add_child(_lamp)
	_lamp.position = Vector3(0, 4.2, -1.0)
	_lamp.light_color = Color(1.0, 0.82, 0.55)
	_lamp.omni_range = 19.0
	_lamp.light_energy = _LAMP_ENERGY
	_lamp.omni_attenuation = 0.8
	_lamp.visible = false
	get_viewport().size_changed.connect(_fit_resolution)


func _process(delta: float) -> void:
	_adapted = move_toward(_adapted, _INDOOR_AMBIENT if indoors else 1.0, delta * 0.8)
	environment.ambient_light_energy = _ambient * _adapted


## 一天里几个时刻的样子，中间的时刻两头混合。
## 每行：几点、天顶、地平线、环境光、环境光强度、阳光颜色、阳光强度、雾从多远开始、到多远全白、太阳高度、太阳方位。
## 天顶和地平线写 null 的用当地自己的颜色。环境光偏蓝，阳光偏暖，影子里才有冷暖对比。
const _HOURS: Array[Array] = [
	[0.0, Color(0.05, 0.10, 0.19), Color(0.14, 0.23, 0.32), Color(0.42, 0.58, 0.74), 0.60, Color(0.60, 0.76, 0.94), 0.75, 12.0, 84.0, -52.0, 142.0],
	[5.2, Color(0.08, 0.13, 0.27), Color(0.24, 0.31, 0.41), Color(0.46, 0.59, 0.74), 0.60, Color(0.62, 0.76, 0.94), 0.70, 14.0, 90.0, -40.0, 120.0],
	[6.3, Color(0.30, 0.44, 0.68), Color(0.98, 0.72, 0.52), Color(0.74, 0.74, 0.92), 0.50, Color(1.0, 0.70, 0.42), 1.5, 26.0, 116.0, -17.0, 60.0],
	[8.5, null, null, null, 0.52, Color(1.0, 0.86, 0.64), 1.75, 24.0, 118.0, -40.0, 128.0],
	[16.5, null, null, null, 0.52, Color(1.0, 0.85, 0.62), 1.75, 24.0, 118.0, -42.0, 150.0],
	[18.3, Color(0.32, 0.42, 0.62), Color(0.95, 0.68, 0.50), Color(0.70, 0.72, 0.84), 0.50, Color(1.0, 0.64, 0.38), 1.5, 22.0, 112.0, -13.0, 208.0],
	[19.4, Color(0.10, 0.15, 0.27), Color(0.32, 0.32, 0.40), Color(0.48, 0.58, 0.74), 0.60, Color(0.64, 0.76, 0.94), 0.70, 13.0, 86.0, -30.0, 190.0],
	[24.0, Color(0.05, 0.10, 0.19), Color(0.14, 0.23, 0.32), Color(0.42, 0.58, 0.74), 0.60, Color(0.60, 0.76, 0.94), 0.75, 12.0, 84.0, -52.0, 142.0],
]


## 车灯暗到几成，1 是照常。
func dim_lamp(share: float) -> void:
	_lamp.light_energy = _LAMP_ENERGY * share


## 按钟点和当地的颜色换天色，zone 是 ZonePlan.ZONES 里第几种。夜里车灯照亮四周，lamp_at 是车的位置。
func show_time(hour: float, zone: int, lamp_at: Vector3) -> void:
	if held:
		return
	_lamp.position = lamp_at + Vector3(0, 4.2, -1.0)
	_lamp.visible = hour < DayClock.DAWN or hour >= DayClock.DUSK - 0.3
	# 天色走得慢，不用每帧都改。
	var info := ZonePlan.ZONES[zone]
	var blend := 1.0 if _tone_sky.a == 0.0 else minf(1.0, get_process_delta_time() * 0.4)
	_tone_sky = _tone_sky.lerp(info["sky"], blend)
	_tone_fog = _tone_fog.lerp(info["fog"], blend)
	var shifted := absf(_tone_fog.r - _shown_tone.r) + absf(_tone_fog.g - _shown_tone.g) + absf(_tone_fog.b - _shown_tone.b)
	if absf(hour - _shown_hour) < 0.02 and shifted < 0.01:
		return
	_shown_hour = hour
	_shown_tone = _tone_fog
	var next := 1
	while _HOURS[next][0] < hour:
		next += 1
	var a := _day_look(_HOURS[next - 1])
	var b := _day_look(_HOURS[next])
	var t := smoothstep(0.0, 1.0, (hour - a[0]) / (b[0] - a[0]))
	var look: Array = []
	for i in a.size():
		look.append(lerp(a[i], b[i], t))
	sun.rotation_degrees = Vector3(look[9], look[10], 0)
	_apply(look[1], look[2], look[3], look[4], look[5], look[6], look[7], look[8])


func _day_look(row: Array) -> Array:
	var look := row.duplicate()
	if look[1] == null:
		look[1] = _tone_sky
		look[2] = _tone_fog
		look[3] = Color(0.76, 0.81, 0.93)
	return look


func _apply(top: Color, horizon: Color, ambient: Color, ambient_energy: float, light: Color, energy: float, near: float, far: float) -> void:
	var dark := 1.0 - smoothstep(0.1, 0.4, horizon.get_luminance())
	_sky.set_shader_parameter("top", top)
	_sky.set_shader_parameter("horizon", horizon)
	_sky.set_shader_parameter("cloud", horizon.lerp(light, 0.75).lightened(0.35 * (1.0 - dark)).darkened(0.45 * dark))
	_sky.set_shader_parameter("stars", dark)
	# 远处的东西比天边的雾蓝一点、暗一点，山和楼才压得住后面的群山，不会发白。
	environment.fog_light_color = Color(horizon.r * 0.81, horizon.g * 0.87, horizon.b * 0.92)
	environment.fog_depth_begin = near
	environment.fog_depth_end = far
	environment.ambient_light_color = ambient
	_ambient = ambient_energy
	sun.light_color = light
	sun.light_energy = energy
	Backdrop.show_light(horizon, light, energy, ambient, ambient_energy, sun.basis.z)


## 手机屏幕分辨率很高，三维画面最多按 1080 线渲染，省电又不发烫。界面仍然是满分辨率。
func _fit_resolution() -> void:
	var view := get_viewport()
	var lines := 1080.0 if high_quality else 720.0
	view.scaling_3d_scale = clampf(lines / maxf(1.0, view.get_visible_rect().size.y * view.get_screen_transform().get_scale().y), 0.4, 1.0)
