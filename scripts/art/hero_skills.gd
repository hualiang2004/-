class_name HeroSkills
extends RefCounted
## 主角三个技能的动作和硬撑的绿光，动作在 tools/art/hero/skills.py 里做。ActorModel 出手时把它叠在走路和挥武器上面。
## 规则那边只看时间：急闪 0.40 秒冲完、之后收脚；震开 0.30 秒脚落地；硬撑 0.35 秒绿光亮起。

## 动作多长；力气使在哪一刻；最后多少秒让给别的动作。
const MOVES: Dictionary[String, Dictionary] = {
	"dash": {"seconds": 0.65, "land": 0.0, "fade": 0.20},
	"stomp": {"seconds": 0.80, "land": 0.30, "fade": 0.22},
	"brace": {"seconds": 0.90, "land": 0.35, "fade": 0.24},
}
## 冲多久。动作里的脚步照 1 - (1 - t)² 这样先快后慢配的。
const DASH_SECONDS := 0.40
const GREEN := Color(0.45, 1.0, 0.22)

var _title := ""
var _time := 0.0
var _way := Vector2.ZERO ## 往哪冲，照人自己的方向：x 是右，y 是前
var _rage := 0.0
var _motes: CPUParticles3D


func start(model: ActorModel, title: String, way: Vector3) -> void:
	_title = title
	_time = 0.0
	var own := model.global_basis.orthonormalized().inverse() * way if model.is_inside_tree() else model.basis.inverse() * way
	_way = Vector2(own.x, -own.z).normalized() if Vector2(own.x, own.z).length() > 0.01 else Vector2(0, -1)


## 坐下、躺下、藏起来时就不放了。
func stop() -> void:
	_title = ""


## 急闪正在冲的时候，身子的惯性由动作自己管。
func is_dashing() -> bool:
	return _title == "dash" and _time < DASH_SECONDS + 0.08


func is_playing() -> bool:
	return _title != ""


## 叠到 model 正在算的姿势上。moving 是走动几成，走着的时候腿不停。
func play(model: ActorModel, delta: float, moving: float) -> void:
	if _title == "":
		return
	_time += delta
	var move := MOVES[_title]
	var seconds: float = move["seconds"]
	if _time >= seconds:
		_title = ""
		return
	var weight := smoothstep(0.0, 0.05 if _title == "dash" else 0.08, _time) * (1.0 - smoothstep(seconds - move["fade"], seconds, _time))
	match _title:
		"dash":
			# 收脚时要是接着走，就让腿早点去走路。
			var legs := weight * (1.0 - moving * smoothstep(DASH_SECONDS, DASH_SECONDS + 0.12, _time))
			_dash(model, weight, legs)
		"stomp":
			model.play_split("h_stomp", _time, weight, weight * (1.0 - moving * smoothstep(0.36, 0.55, _time)))
		"brace":
			model.play_split("h_brace", _time, weight, weight * (1.0 - moving))


## 前后左右四个方向各有一套步子，斜着冲时混两套。
func _dash(model: ActorModel, weight: float, legs: float) -> void:
	var ahead := absf(_way.y)
	var side := absf(_way.x)
	var straight := "h_dash" if _way.y >= 0.0 else "h_dash_b"
	var across := "h_dash_r" if _way.x >= 0.0 else "h_dash_l"
	var share := smoothstep(0.0, 1.0, atan2(side, ahead) / (PI * 0.5))
	if share < 0.98:
		model.play_split(straight, _time, weight, legs)
	if share > 0.02:
		var over := 1.0 if share >= 0.98 else share
		model.play_split(across, _time, weight * over, legs * over)


## 眼睛和血管的绿光亮到几成，身上冒几粒绿孢子。
func rage(model: ActorModel, paint: ShaderMaterial, amount: float) -> void:
	amount = clampf(amount, 0.0, 1.0)
	if is_equal_approx(amount, _rage):
		return
	_rage = amount
	paint.set_shader_parameter("rage", amount)
	if amount > 0.0 and _motes == null:
		_motes = _spores()
		model.add_child(_motes)
	if _motes != null:
		_motes.emitting = amount > 0.25


func raging() -> float:
	return _rage


## 硬撑时喘得又深又急：胸口一起一伏，肩膀跟着耸，身子压低一点。
func pant(turns: Array[Quaternion], clock: float) -> void:
	if _rage <= 0.0:
		return
	var breath := sin(clock * TAU * 1.15)
	var chest := _rage * (-0.10 + 0.055 * breath)
	turns[1] *= Quaternion(Vector3.RIGHT, _rage * -0.06)
	turns[2] *= Quaternion(Vector3.RIGHT, chest)
	turns[3] *= Quaternion(Vector3.RIGHT, _rage * (0.12 - 0.035 * breath))
	turns[4] = Quaternion(Vector3.BACK, _rage * (-0.10 - 0.03 * breath)) * turns[4]
	turns[10] = Quaternion(Vector3.BACK, _rage * (0.10 + 0.03 * breath)) * turns[10]


static func _spores() -> CPUParticles3D:
	var motes := CPUParticles3D.new()
	var bit := SphereMesh.new()
	bit.radius = 0.022
	bit.height = 0.044
	bit.radial_segments = 5
	bit.rings = 2
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = GREEN
	bit.material = glow
	motes.mesh = bit
	motes.amount = 20
	motes.lifetime = 1.1
	motes.local_coords = false
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	motes.emission_box_extents = Vector3(0.30, 0.45, 0.20)
	motes.position.y = 0.95
	motes.direction = Vector3.UP
	motes.spread = 25.0
	motes.gravity = Vector3(0, 0.5, 0)
	motes.initial_velocity_min = 0.15
	motes.initial_velocity_max = 0.45
	var shrink := Curve.new()
	shrink.add_point(Vector2(0, 0.2))
	shrink.add_point(Vector2(0.25, 1.0))
	shrink.add_point(Vector2(1, 0.0))
	motes.scale_amount_curve = shrink
	motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	motes.emitting = false
	return motes
