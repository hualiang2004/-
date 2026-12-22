class_name SkyLight
extends WorldEnvironment
## 天空、雾和太阳。白天、夜里、黎明各一套颜色。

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


func show_day(zone: int) -> void:
	var info := ZonePlan.ZONES[zone]
	_apply(info["sky"], info["fog"], info["fog"].lerp(Color.WHITE, 0.45), 0.62, Color(1.0, 0.93, 0.80), 1.15, 28.0, 100.0)
	sun.rotation_degrees = Vector3(-48, 35, 0)
	_lamp.visible = false


## 车灯照亮车的四周，at 是车的位置。
func show_night(at: Vector3) -> void:
	_lamp.position = at + Vector3(0, 4.2, -1.0)
	_apply(Color(0.03, 0.05, 0.12), Color(0.09, 0.12, 0.20), Color(0.42, 0.52, 0.80), 0.55, Color(0.62, 0.74, 1.0), 0.42, 14.0, 62.0)
	sun.rotation_degrees = Vector3(-58, -40, 0)
	_lamp.visible = true


func show_dawn() -> void:
	_apply(Color(0.35, 0.45, 0.66), Color(0.96, 0.68, 0.50), Color(1.0, 0.86, 0.78), 0.62, Color(1.0, 0.74, 0.50), 1.1, 30.0, 110.0)
	sun.rotation_degrees = Vector3(-18, 60, 0)
	_lamp.visible = false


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
