class_name SkyLight
extends WorldEnvironment
## 天空、雾和太阳，颜色跟着时间慢慢变。

@export var sun: DirectionalLight3D

var high_quality := true:
	set(value):
		high_quality = value
		sun.shadow_enabled = value
		var view := get_viewport()
		view.msaa_3d = Viewport.MSAA_2X if value else Viewport.MSAA_DISABLED
		_fit_resolution()

var _sky := ProceduralSkyMaterial.new()
var _lamp := OmniLight3D.new()
var _shown_hour := -1.0
var _shown_zone := -1


func _ready() -> void:
	environment = Environment.new()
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
	_sky.sky_curve = 0.12
	_sky.ground_curve = 0.02
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 34.0
	sun.shadow_blur = 1.5
	sun.shadow_opacity = 0.75
	add_child(_lamp)
	_lamp.position = Vector3(0, 4.2, -1.0)
	_lamp.light_color = Color(1.0, 0.82, 0.55)
	_lamp.omni_range = 19.0
	_lamp.light_energy = 4.5
	_lamp.omni_attenuation = 0.8
	_lamp.visible = false
	get_viewport().size_changed.connect(_fit_resolution)


## 一天里几个时刻的样子，中间的时刻两头混合。
## 每行：几点、天顶、地平线、环境光、环境光强度、阳光颜色、阳光强度、雾从多远开始、到多远全白、太阳高度、太阳方位。
## 天顶和地平线写 null 的用区域自己的颜色。
const _HOURS: Array[Array] = [
	[0.0, Color(0.03, 0.05, 0.12), Color(0.09, 0.12, 0.20), Color(0.42, 0.52, 0.80), 0.55, Color(0.62, 0.74, 1.0), 0.42, 14.0, 62.0, -58.0, -40.0],
	[5.2, Color(0.05, 0.08, 0.18), Color(0.16, 0.18, 0.28), Color(0.46, 0.54, 0.80), 0.55, Color(0.62, 0.74, 1.0), 0.40, 16.0, 70.0, -40.0, -60.0],
	[6.3, Color(0.35, 0.45, 0.66), Color(0.96, 0.68, 0.50), Color(1.0, 0.86, 0.78), 0.62, Color(1.0, 0.74, 0.50), 1.10, 30.0, 110.0, -18.0, 60.0],
	[8.5, null, null, null, 0.62, Color(1.0, 0.93, 0.80), 1.15, 28.0, 100.0, -46.0, 38.0],
	[16.5, null, null, null, 0.62, Color(1.0, 0.93, 0.80), 1.15, 28.0, 100.0, -46.0, -30.0],
	[18.3, Color(0.36, 0.34, 0.52), Color(0.98, 0.56, 0.34), Color(1.0, 0.78, 0.66), 0.60, Color(1.0, 0.58, 0.34), 1.0, 26.0, 100.0, -14.0, -62.0],
	[19.4, Color(0.06, 0.08, 0.18), Color(0.20, 0.18, 0.28), Color(0.46, 0.50, 0.76), 0.55, Color(0.62, 0.70, 1.0), 0.40, 16.0, 66.0, -30.0, -70.0],
	[24.0, Color(0.03, 0.05, 0.12), Color(0.09, 0.12, 0.20), Color(0.42, 0.52, 0.80), 0.55, Color(0.62, 0.74, 1.0), 0.42, 14.0, 62.0, -58.0, -40.0],
]


## 按钟点换天色。夜里车灯照亮四周，lamp_at 是车的位置。
func show_time(hour: float, zone: int, lamp_at: Vector3) -> void:
	_lamp.position = lamp_at + Vector3(0, 4.2, -1.0)
	_lamp.visible = hour < DayClock.DAWN or hour >= DayClock.DUSK - 0.3
	# 天色走得慢，不用每帧都改。
	if absf(hour - _shown_hour) < 0.02 and zone == _shown_zone:
		return
	_shown_hour = hour
	_shown_zone = zone
	var next := 1
	while _HOURS[next][0] < hour:
		next += 1
	var a := _day_look(_HOURS[next - 1], zone)
	var b := _day_look(_HOURS[next], zone)
	var t := smoothstep(0.0, 1.0, (hour - a[0]) / (b[0] - a[0]))
	var look: Array = []
	for i in a.size():
		look.append(lerp(a[i], b[i], t))
	_apply(look[1], look[2], look[3], look[4], look[5], look[6], look[7], look[8])
	sun.rotation_degrees = Vector3(look[9], look[10], 0)


static func _day_look(row: Array, zone: int) -> Array:
	var look := row.duplicate()
	if look[1] == null:
		var info := ZonePlan.ZONES[zone]
		look[1] = info["sky"]
		look[2] = info["fog"]
		look[3] = Color(info["fog"]).lerp(Color.WHITE, 0.45)
	return look


func _apply(top: Color, horizon: Color, ambient: Color, ambient_energy: float, light: Color, energy: float, near: float, far: float) -> void:
	_sky.sky_top_color = top
	_sky.sky_horizon_color = horizon
	_sky.ground_horizon_color = horizon
	_sky.ground_bottom_color = horizon.darkened(0.3)
	environment.fog_light_color = horizon
	environment.fog_depth_begin = near
	environment.fog_depth_end = far
	environment.ambient_light_color = ambient
	environment.ambient_light_energy = ambient_energy
	sun.light_color = light
	sun.light_energy = energy


## 手机屏幕分辨率很高，三维画面最多按 1080 线渲染，省电又不发烫。界面仍然是满分辨率。
func _fit_resolution() -> void:
	var view := get_viewport()
	var lines := 1080.0 if high_quality else 720.0
	view.scaling_3d_scale = clampf(lines / maxf(1.0, view.get_visible_rect().size.y * view.get_screen_transform().get_scale().y), 0.4, 1.0)
