class_name GasCloud
extends MultiMeshInstance3D
## 打破的毒气桶冒出来的一团毒雾：盖多大一片、冒几秒，到时间自己散掉。浓度记在 Mire.puffs 里。

const _PUFFS := 16
static var _paint: StandardMaterial3D

var _reach := 5.0
var _left := 12.0
var _clock := 0.0
var _seconds := 12.0
var _mark := Vector3.INF


func _init(reach: float, seconds: float) -> void:
	_reach = reach
	_left = seconds
	_seconds = seconds
	if _paint == null:
		_paint = StandardMaterial3D.new()
		_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_paint.albedo_color = Color(0.66, 0.72, 0.30, 0.20)
		_paint.proximity_fade_enabled = true
		_paint.proximity_fade_distance = 0.8
	var ball := SphereMesh.new()
	ball.radial_segments = 14
	ball.rings = 7
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = ball
	multimesh.instance_count = _PUFFS
	material_override = _paint
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-reach - 2, -1, -reach - 2), Vector3(reach * 2 + 4, 6, reach * 2 + 4))


func _ready() -> void:
	_mark = Vector3(position.x, position.z, _reach)
	Mire.puffs.append(_mark)


func _exit_tree() -> void:
	Mire.puffs.erase(_mark)


func _process(delta: float) -> void:
	_clock += delta
	_left -= delta
	if _left <= 0.0:
		queue_free()
		return
	# 一秒铺开，最后两秒淡下去。
	var grown := smoothstep(0.0, 1.0, _clock) * smoothstep(0.0, 2.0, _left)
	for i in _PUFFS:
		var way := Vector2.from_angle(i * 2.39996 + _clock * 0.12) * _reach * 0.86 * sqrt((i + 0.5) / _PUFFS) * grown
		var size := (1.9 + 0.7 * sin(i * 1.7) + 0.25 * sin(_clock * 0.9 + i)) * maxf(0.05, grown)
		multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(size, size * 0.72, size) * 1.25), Vector3(way.x, 0.7 + 0.35 * sin(i * 2.3 + _clock * 0.6), way.y)))
