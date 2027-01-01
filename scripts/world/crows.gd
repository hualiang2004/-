class_name Crows
extends Node3D
## 巢穴上头绕圈的乌鸦，隔着几条街看得见。巢穴打掉以后一只只往高处飞走，不再回来。

const _COUNT := 9
const _HIGH := 21.0
const _WIDE := 13.0
const _SIGHT := 320.0
const _LEAVE := 9.0 ## 几秒飞没影

## 巢穴没了就设成真。
var gone := false
var _left := 0.0
var _clock := 0.0
var _flock := MultiMeshInstance3D.new()


func _ready() -> void:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = _bird()
	many.instance_count = _COUNT
	_flock.multimesh = many
	_flock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flock.custom_aabb = AABB(Vector3(-90, 0, -90), Vector3(180, 90, 180))
	_flock.visibility_range_end = _SIGHT
	add_child(_flock)


## 换了进度：早就打掉的，一只也不剩，不再演一遍飞走。
func start(cleared: bool) -> void:
	gone = cleared
	_left = 1.0 if cleared else 0.0


func _process(delta: float) -> void:
	_left = move_toward(_left, 1.0, delta / _LEAVE) if gone else 0.0
	_flock.visible = _left < 1.0
	if not _flock.visible:
		return
	_clock += delta
	for i in _COUNT:
		var own := i * 2.39996
		var speed := 0.34 + 0.05 * sin(own * 3.0)
		var angle := _clock * speed + own
		var wide := _WIDE * (0.55 + 0.45 * absf(sin(own * 1.7))) + 1.6 * sin(_clock * 0.31 + own)
		var at := Vector3(cos(angle) * wide, _HIGH + 5.0 * sin(own * 2.3) + 0.8 * sin(_clock * 0.7 + own), sin(angle) * wide)
		var way := Vector3(-sin(angle), 0, cos(angle))
		if _left > 0.0:
			# 一只接一只散开。
			var off := maxf(0.0, _left * 1.35 - 0.35 * i / _COUNT)
			at += Vector3(cos(own), 0.55, sin(own)) * off * off * 70.0
			way = way.lerp(Vector3(cos(own), 0, sin(own)), minf(1.0, off * 3.0)).normalized()
		# 扑几下翅膀，再平着滑一段。
		var beat := sin(_clock * 9.0 + own * 5.0) if sin(_clock * 0.9 + own * 4.0) > -0.2 or gone else 0.35
		var turn := Basis.looking_at(way, Vector3.UP) * Basis(Vector3.BACK, 0.25)
		_flock.multimesh.set_instance_transform(i, Transform3D(turn * Basis.from_scale(Vector3(1.0, beat if absf(beat) > 0.05 else 0.05, 1.0)), at))


## 一只乌鸦，头朝 -Z，翅膀尖翘着；上下压扁再翻过来就是扑翅膀。
static func _bird() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tail := Vector3(0, 0, 0.55)
	for side: float in [-1.0, 1.0]:
		var bend := Vector3(side * 0.52, 0.20, -0.02)
		for point: Vector3 in [Vector3(0, 0, -0.26), bend + Vector3(0, 0, -0.14), Vector3(0, 0, 0.18), bend + Vector3(0, 0, -0.14), bend + Vector3(0, 0, 0.20), Vector3(0, 0, 0.18),
				bend + Vector3(0, 0, -0.14), Vector3(side * 1.05, 0.34, 0.22), bend + Vector3(0, 0, 0.20),
				Vector3(0, 0, -0.52), Vector3(side * 0.09, 0, -0.20), Vector3(0, 0, 0.2), Vector3(side * 0.09, 0, -0.20), Vector3(side * 0.07, 0, 0.2), Vector3(0, 0, 0.2),
				Vector3(0, 0, 0.12), tail + Vector3(side * 0.17, 0, 0), tail]:
			tool.add_vertex(point)
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = Color(0.055, 0.05, 0.06)
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	tool.set_material(paint)
	return tool.commit()
