class_name JobLamp
extends Node3D
## 据点门口的黄灯：有活派才亮。原点在地上，灯罩朝 +Z 伸出去。
## 亮着时一圈光晕慢慢一明一暗，白天也看得见；不打真灯，几座据点一起亮也不费。

const _BULB := Vector3(0, 2.31, 0.42)
const _BEATS := 0.45 ## 一秒明暗几回

static var _glow: StandardMaterial3D

var lit := false: set = _set_lit
var _body := MeshInstance3D.new()
var _halo := MeshInstance3D.new()
var _clock := 0.0


func _init(is_lit := false) -> void:
	add_child(_body)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 1.5
	_halo.mesh = quad
	_halo.material_override = _halo_paint()
	_halo.position = _BULB
	_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_halo)
	lit = is_lit


func _set_lit(on: bool) -> void:
	lit = on
	_body.mesh = Sculpts.mesh("yard_job_lamp_on" if on else "yard_job_lamp")
	_halo.visible = on
	set_process(on)


func _process(delta: float) -> void:
	_clock += delta
	_halo.scale = Vector3.ONE * (0.86 + 0.14 * sin(_clock * TAU * _BEATS))


## 朝着镜头的一团黄光，叠加在画面上。所有的灯共用一份。
static func _halo_paint() -> StandardMaterial3D:
	if _glow != null:
		return _glow
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.10, 0.35, 1.0])
	ramp.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0.16), Color(1, 1, 1, 0)])
	var disc := GradientTexture2D.new()
	disc.gradient = ramp
	disc.width = 64
	disc.height = 64
	disc.fill = GradientTexture2D.FILL_RADIAL
	disc.fill_from = Vector2(0.5, 0.5)
	disc.fill_to = Vector2(1.0, 0.5)
	_glow = StandardMaterial3D.new()
	_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_glow.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_glow.billboard_keep_scale = true
	_glow.disable_fog = true
	_glow.albedo_color = Color(1.0, 0.66, 0.16)
	_glow.albedo_texture = disc
	return _glow
