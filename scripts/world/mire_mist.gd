class_name MireMist
extends Node3D
## 从远处看得见的毒雾：每片毒雾一堆立着的雾片，一次画完。走进去变浓是 SkyLight 的事，哪儿有多浓见 Mire.poison。

const _PUFFS := 30
const _SIGHT := 280.0

static var _paint: ShaderMaterial
var _cleared := Vector3.ZERO


static func paint() -> ShaderMaterial:
	if _paint == null:
		_paint = ShaderMaterial.new()
		_paint.shader = preload("res://scripts/shaders/mist.gdshader")
		_paint.set_shader_parameter("noise", preload("res://assets/paint/noise.png"))
	return _paint


## 天色变了，雾跟着变：夜里只剩一点微光。
static func show_light(haze: Color, night: float) -> void:
	paint().set_shader_parameter("tone", Color(0.66, 0.72, 0.38).lerp(haze, 0.30).darkened(0.62 * night))
	paint().set_shader_parameter("haze", haze)


## 巢穴的首领打赢以后，那片雾几秒里矮下去、散掉。
func _process(delta: float) -> void:
	for index: int in [Mire.NEST_CLOUD, Mire.MIASMA.size() + Mire.NEST_DRIFT]:
		var part := get_child(index) as Node3D
		part.scale.y = move_toward(part.scale.y, 0.01 if Mire.nest_clear else 1.0, delta / 6.0)
		part.visible = part.scale.y > 0.02
	if _cleared != Mire.cleared:
		# 净化塔一开，雾往外退；关了又合上。
		_cleared = _cleared.move_toward(Mire.cleared, delta * 20.0) if _cleared.z > 0.0 and Mire.cleared.z > 0.0 else Vector3(Mire.cleared.x, Mire.cleared.y, 0.1) if Mire.cleared.z > 0.0 else Vector3.ZERO
		paint().set_shader_parameter("cleared", _cleared)


func _ready() -> void:
	var dice := RandomNumberGenerator.new()
	var card := QuadMesh.new()
	card.size = Vector2.ONE
	for cloud: Vector3 in Mire.MIASMA + Mire.DRIFTS:
		dice.seed = int(cloud.x * 7.0 + cloud.y)
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = card
		many.instance_count = _PUFFS
		for i in _PUFFS:
			# 多半在边上，围成一圈，从外面看才厚。
			var way := Vector2.from_angle(i * 2.39996) * cloud.z * sqrt(dice.randf_range(0.12, 0.92))
			var tall := dice.randf_range(7.0, 12.5)
			many.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(dice.randf_range(22.0, 38.0), tall, 1.0)), Vector3(way.x, tall * 0.40, way.y)))
		var part := MultiMeshInstance3D.new()
		part.multimesh = many
		part.material_override = paint()
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.position = Vector3(cloud.x, 0, cloud.y)
		part.custom_aabb = AABB(Vector3(-cloud.z - 22, -1, -cloud.z - 22), Vector3(cloud.z * 2.0 + 44, 16, cloud.z * 2.0 + 44))
		part.visibility_range_end = _SIGHT + cloud.z
		add_child(part)
