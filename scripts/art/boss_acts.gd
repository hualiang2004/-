class_name BossActs
extends RefCounted
## 首领的招式、晕倒、破损、发光和手里的大件，由 ActorModel 转交过来。
## 每招有名字，摆多久架势由外面定，打中那一刻准时到。

## 每招用哪个动作。land 是动作里打中的时刻（秒），不写就用动作自带的；pace 是打中以后收得多快；
## hold 是打中以后停在这个循环动作里，直到晕倒、另出一招或者停住不动；bright 是摆架势时光亮到几倍；
## lean 是架势和打中以后上身各往前倾多少；puff 是喉囊鼓多大；stuck 是手里的大件砸到地上；hop 是跳起来只留几成高。
const ACTS: Dictionary[String, Dictionary] = {
	"captain": {"charge": {"clip": "guard", "land": 0.5, "hold": "run", "lean": Vector2(-0.30, 0.55)},
		"smash": {"clip": "crash", "hop": 0.3, "pace": 0.8, "lean": Vector2(-0.10, 0.25), "stuck": true}},
	"croaker": {"spit": {"clip": "raise", "land": 0.35, "pace": 1.6, "bright": 2.2, "lean": Vector2(-0.45, 0.50), "puff": 0.42},
		"slam": {"clip": "heavy", "lean": Vector2(-0.10, 0.20)}},
	"alpha": {"bite": {"clip": "wolf_bite"}, "pounce": {"clip": "wolf_pounce", "bright": 1.6}, "howl": {"clip": "wolf_howl", "bright": 2.4}},
	"oiler": {"claw": {"clip": "claw"}, "blast": {"clip": "raise", "land": 0.9, "bright": 3.0, "lean": Vector2(0.45, -0.40), "flicker": true}},
	"foreman": {"sweep": {"clip": "reap", "pace": 0.8, "lean": Vector2(0.0, 0.15)}, "smash": {"clip": "heavy", "lean": Vector2(-0.12, 0.35), "stuck": true}, "throw": {"clip": "toss", "free": true}},
	"zero": {"slam": {"clip": "heavy", "lean": Vector2(-0.10, 0.30)}, "shove": {"clip": "bash", "pace": 0.8, "lean": Vector2(-0.15, 0.25)},
		"rip": {"clip": "rend", "bright": 2.5, "tear": true}},
	"mire_mother": {"sweep": {"clip": "reap", "pace": 0.8, "lean": Vector2(-0.05, 0.30)}, "burrow": {"clip": "heavy", "lean": Vector2(-0.10, 0.45)},
		"spit": {"clip": "raise", "land": 0.35, "pace": 1.4, "bright": 2.4, "lean": Vector2(-0.40, 0.45), "puff": 0.45},
		"call": {"clip": "z_scream", "bright": 2.2, "lean": Vector2(0.30, -0.35), "puff": 0.25, "flicker": true}},
}
## 三档破损：完好、血剩三分之二、剩三分之一。off 是那一档藏起来的块，hurt 是伤口多少，glow 是平时多亮。
const STAGES: Dictionary[String, Array] = {
	"captain": [
		{"off": ["shield_1", "shield_2"], "hurt": 0.0, "glow": 1.0},
		{"off": ["shield_0", "shield_2"], "hurt": 0.45, "glow": 1.0},
		{"off": ["shield_0", "shield_1", "visor"], "hurt": 1.0, "glow": 1.0}],
	"croaker": [
		{"off": ["sac_2"], "hurt": 0.0, "glow": 1.0},
		{"off": ["sac_2", "cap"], "hurt": 0.45, "glow": 0.8},
		{"off": ["sac_0", "cap", "weed"], "hurt": 1.0, "glow": 0.6}],
	"alpha": [
		{"off": ["stubs_a", "stubs_b"], "hurt": 0.0, "glow": 1.0},
		{"off": ["spikes_a", "stubs_b"], "hurt": 0.45, "glow": 0.75},
		{"off": ["spikes_a", "spikes_b"], "hurt": 1.0, "glow": 0.45}],
	"oiler": [
		{"off": [], "hurt": 0.0, "glow": 1.0}, {"off": [], "hurt": 0.45, "glow": 0.9}, {"off": ["drum"], "hurt": 1.0, "glow": 0.8}],
	"foreman": [
		{"off": [], "hurt": 0.0, "glow": 1.0}, {"off": ["hat"], "hurt": 0.45, "glow": 1.0}, {"off": ["hat", "rods"], "hurt": 1.0, "glow": 1.0}],
	"zero": [
		{"off": ["jugs_1"], "hurt": 0.0, "glow": 1.0}, {"off": ["jugs_0"], "hurt": 0.45, "glow": 1.1}, {"off": ["jugs_0"], "hurt": 1.0, "glow": 1.3}],
	"mire_mother": [
		{"off": ["cap_1", "cap_2"], "hurt": 0.0, "glow": 1.0}, {"off": ["cap_0", "cap_2"], "hurt": 0.45, "glow": 0.9}, {"off": ["cap_0", "cap_1", "shelf"], "hurt": 1.0, "glow": 0.75}],
}
## 零号撕掉防护服以前和以后各藏哪几块。
const _SUIT := {false: ["bare", "skull"], true: ["shirt", "hood", "mask"]}

const _EASE_IN := 0.12
const _EASE_OUT := 0.28
## 菌母右手那根菌须一共几节，每节多长，摆正时朝哪边。
const _WHIP := 6
const _LINK := 0.14705
const _WHIP_OUT := Vector3(0.6157, -0.7880, 0)
## 工字钢露在手外面有多长。
const _BEAM := 1.08

var stage := 0
var torn := false

var _kind := ""
var _act: Dictionary = {}
var _windup := 1.0
var _time := 0.0
var _weight := 0.0
var _daze_left := 0.0
var _daze := 0.0
## 手里的大件砸在地上了几成。
var _stuck := 0.0
var _clock := 0.0
var _glow := 1.0
var _puff := 0.0
## 外面定的亮度，负数是没定，自己随招式变。
var _asked := -1.0
## 菌须各节现在和上一刻的位置，骨架里的坐标。
var _lash := PackedVector3Array()
var _lash_was := PackedVector3Array()
var _step := 0.0
var _dead := 0.0


func _init(kind: String) -> void:
	_kind = kind


func start(title: String, windup: float) -> void:
	if title == "":
		_time = maxf(_time, _windup)
		_act = _act.duplicate()
		_act.erase("hold")
		return
	if not ACTS[_kind].has(title):
		return
	_act = ACTS[_kind][title]
	_windup = maxf(windup, 0.1)
	_time = 0.0
	_asked = -1.0


func daze(seconds: float) -> void:
	_daze_left = seconds
	if seconds > 0.0:
		_act = {}


func ask_glow(amount: float) -> void:
	_asked = amount


## 正在出招，普通挥打不用再演一遍。
func is_busy() -> bool:
	return not _act.is_empty()


## 现在该藏哪几块。
func hidden() -> Array[String]:
	var off: Array[String] = []
	off.assign(STAGES[_kind][stage]["off"])
	if _kind == "zero":
		off.append_array(_SUIT[torn])
	return off


## 把招式混进 actor 正在算的姿势里。
func play(actor: ActorModel, delta: float) -> void:
	_clock += delta
	var bright: float = STAGES[_kind][stage]["glow"]
	var puff := sin(_clock * 2.3) * 0.04
	if _kind == "captain":
		_guard(actor, 1.0 - _weight if _act.get("hold", "") == "" else 1.0)
	if not _act.is_empty():
		_time += delta
		var clip := ActorModel._move(_act["clip"])
		var land: float = _act.get("land", clip["land"] * clip["seconds"])
		var ready := clampf(_time / _windup, 0.0, 1.0)
		var after := maxf(_time - _windup, 0.0)
		var at := pow(ready, 1.15) * land + after * float(_act.get("pace", 1.0))
		var ended: bool = after > 0.0 and at >= clip["seconds"] - _EASE_OUT and not _act.has("hold")
		_weight = move_toward(_weight, 0.0 if ended else 1.0, delta / (_EASE_OUT if ended else _EASE_IN))
		actor._play(clip["name"], at, _weight)
		if _act.has("hop"):
			actor._hips.y = minf(actor._hips.y, actor._hips.y * float(_act["hop"]))
		if _act.has("hold"):
			actor._play(_act["hold"], _clock, smoothstep(0.0, 0.15, after))
			_guard(actor, 1.0)
			if after > 0.4 and actor._speed < 0.8:
				start("", 0.0)
		var lean: Vector2 = _act.get("lean", Vector2.ZERO)
		var hit := smoothstep(0.0, 0.10, after)
		_bow(actor, lerpf(lean.x * smoothstep(0.0, 0.8, ready), lean.y, hit) * _weight)
		var strain := smoothstep(0.0, 0.9, ready) * (1.0 - hit)
		bright = lerpf(bright, _act.get("bright", 1.0), strain)
		if _act.has("flicker"):
			# 越来越快地一闪一闪，最后全亮。
			bright *= lerpf(1.0, 0.45 + 0.55 * signf(sin(pow(ready, 2.0) * 44.0)), strain * (1.0 - smoothstep(0.8, 0.95, ready)))
		puff += float(_act.get("puff", 0.0)) * (strain - 0.5 * hit * (1.0 - smoothstep(0.1, 0.5, after)))
		if _act.has("tear") and after > 0.0 and not torn:
			torn = true
			actor._undress_boss()
		if ended and _weight <= 0.0:
			_act = {}
	else:
		_weight = 0.0
	_daze_left = maxf(_daze_left - delta, 0.0)
	_daze = move_toward(_daze, 1.0 if _daze_left > 0.0 else 0.0, delta / 0.2)
	if _daze > 0.0:
		_reel(actor, smoothstep(0.0, 1.0, _daze))
		bright *= 1.0 - 0.6 * _daze
	var down := _act.has("stuck") and _time > _windup - 0.05 and _time < _windup + 0.7 or _kind == "foreman" and _daze > 0.5
	_stuck = move_toward(_stuck, 1.0 if down else 0.0, delta / (0.05 if down else 0.3))
	if _kind == "mire_mother":
		_root_in(actor)
		_step += delta
	_puff = lerpf(_puff, puff, 1.0 - exp(-delta * 14.0))
	_glow = lerpf(_glow, _glow_now(bright), 1.0 - exp(-delta * 14.0))
	actor._paint_boss(_glow, STAGES[_kind][stage]["hurt"])


## 外面定了亮度就听外面的，摆架势时该更亮还是更亮。
func _glow_now(bright: float) -> float:
	if _asked < 0.0:
		return bright
	return maxf(_asked, bright) if _act.has("bright") and _time < _windup else _asked


## 上身往前弯，负的是往后仰，头尽量抬着看人。
func _bow(actor: ActorModel, by: float) -> void:
	actor._turns[ActorModel._SPINE] *= Quaternion(Vector3.RIGHT, -by * 0.5)
	actor._turns[ActorModel._CHEST] *= Quaternion(Vector3.RIGHT, -by * 0.5)
	actor._turns[ActorModel._HEAD] *= Quaternion(Vector3.RIGHT, by * 0.6)


## 左手把盾端在身前。
func _guard(actor: ActorModel, weight: float) -> void:
	actor._point_arm(0, weight, Vector3(0.10, -0.55, -1.0), 0.55)


## 晕倒：垂着头打晃。工头不一样，他是在使劲拔卡住的工字钢。
func _reel(actor: ActorModel, weight: float) -> void:
	if _kind == "alpha":
		actor._play("wolf_dazed", _clock, weight)
		return
	if _kind == "foreman":
		var heave := ActorModel._move("heavy")
		var tug := maxf(sin(_clock * 5.2), 0.0)
		actor._play("heavy", heave["land"] * heave["seconds"] * 1.02, weight)
		_bow(actor, (0.35 - 0.40 * tug) * weight)
		return
	actor._play("land", 0.17, weight)
	if _kind == "mire_mother":
		# 菌伞大，头垂得太低就看不见脸了。
		_bow(actor, -0.55 * weight)
	var sway := _clock * 3.4
	actor._turns[ActorModel._SPINE] *= Quaternion(Vector3.BACK, sin(sway) * 0.14 * weight) * Quaternion(Vector3.RIGHT, -0.20 * weight)
	actor._turns[ActorModel._CHEST] *= Quaternion(Vector3.UP, cos(sway) * 0.16 * weight) * Quaternion(Vector3.RIGHT, -0.18 * weight)
	actor._turns[ActorModel._HEAD] *= Quaternion(Vector3.BACK, cos(sway + 0.6) * 0.30 * weight) * Quaternion(Vector3.RIGHT, (-0.45 + sin(sway) * 0.12) * weight)
	for i in 2:
		actor._point_arm(i, weight * 0.9, Vector3((-0.30 if i == 0 else 0.30) + sin(sway + i) * 0.12, -1.0, -0.30 + cos(sway) * 0.10), 0.12)


## 菌母的下半身长在泥里：胯几乎不动，平时左手搭在身前，右边的菌须拖在地上。
func _root_in(actor: ActorModel) -> void:
	actor._hips *= Vector3(0.15, 0.10, 0.15)
	actor._turns[ActorModel._HIPS] = actor._turns[ActorModel._HIPS].slerp(Quaternion.IDENTITY, 0.8)
	var calm := (1.0 - _weight) * (1.0 - _daze)
	actor._point_arm(0, calm, Vector3(-0.85, -0.50 + 0.06 * sin(_clock * 1.1), -0.95), -0.35)
	actor._point_arm(1, calm, Vector3(1.0, -0.62 + 0.05 * sin(_clock * 0.9 + 1.0), -0.55), 0.35)
	actor._turns[ActorModel._CHEST] *= Quaternion(Vector3.UP, 0.08 * sin(_clock * 0.7) * calm)
	actor._turns[ActorModel._HEAD] *= Quaternion(Vector3.BACK, 0.10 * sin(_clock * 0.8 + 0.5) * calm)


## 断气：身子往前瘫下去，光灭掉。t 从 0 到 1。
func topple(actor: ActorModel, t: float) -> void:
	if _kind != "mire_mother":
		return
	_dead = t
	_step += 0.016
	actor._play("breathe", 0.0)
	actor._hips = Vector3.ZERO
	_bow(actor, 1.5 * smoothstep(0.0, 1.0, t) - 0.5 * sin(minf(t * 2.0, 1.0) * PI))
	for i in 2:
		actor._point_arm(i, 1.0, Vector3(-0.7 if i == 0 else 0.7, -0.6, -0.8 * t), 0.1)
	_glow = 1.0 - 0.92 * t
	actor._paint_boss(_glow, 1.0)


## 菌须自己甩：跟着手腕走，搭在泥堆和地上不穿过去；横扫时甩直，钻地时扎进土里。
func _whip(actor: ActorModel) -> void:
	var bones := actor._skeleton
	var wrist := bones.get_bone_global_pose(ActorModel._HAND[1]).origin
	var arm := (bones.get_bone_global_pose(ActorModel._FORE[1]).basis * _WHIP_OUT).normalized()
	if _lash.is_empty():
		for i in _WHIP + 1:
			_lash.append(wrist + Vector3(1, 0, 0) * _LINK * i)
		_lash_was = _lash.duplicate()
		_step = 0.6
	var clip: String = _act.get("clip", "")
	var after := _time - _windup
	# 甩直的方向和力道。
	var out := (wrist * Vector3(1, 0, 1)).normalized()
	var pull := 0.0
	var aim := out
	var digging := false
	if clip == "reap" and _weight > 0.0:
		pull = smoothstep(-0.30, -0.12, after) * (1.0 - smoothstep(0.35, 0.8, after))
		aim = (out + Vector3(0, -0.10, 0)).normalized()
	elif clip == "heavy" and _weight > 0.0:
		digging = after > -0.06 and after < 0.9
		pull = 1.0 if digging else smoothstep(0.1, 0.6, _time / _windup) * 0.5 * (1.0 - smoothstep(0.9, 1.2, after))
		aim = Vector3(0.10, -1.0, -0.25).normalized() if digging else Vector3(0.35, 0.9, 0.3).normalized()
	var left := minf(_step, 0.6)
	_step = 0.0
	while left > 0.0:
		var dt := minf(left, 0.02)
		left -= dt
		for i in range(1, _WHIP + 1):
			var now := _lash[i]
			var speed := (now - _lash_was[i]) * 0.94
			_lash_was[i] = now
			now += speed.limit_length(0.12) + Vector3.DOWN * 7.0 * dt * dt
			var want := wrist + aim * _LINK * i * (1.08 if pull > 0.0 else 1.0)
			_lash[i] = now.lerp(want, pull * (1.0 - exp(-dt * (34.0 - 3.0 * i))))
		for again in 5:
			_lash[0] = wrist
			for i in range(1, _WHIP + 1):
				var gap := _lash[i] - _lash[i - 1]
				var over := gap * (1.0 - _LINK / maxf(gap.length(), 0.001))
				if i == 1:
					_lash[i] -= over
				else:
					_lash[i] -= over * 0.5
					_lash[i - 1] += over * 0.5
				# 有点硬度，拐弯是圆的。
				var straight := _lash[i - 1] + (arm if i == 1 else (_lash[i - 1] - _lash[i - 2]).normalized()) * _LINK
				_lash[i] = _lash[i].lerp(straight, (0.14 if i == 1 else 0.025) * (1.0 - pull))
				if not digging:
					_lash[i] = _off_mud(_lash[i])
	# 一节接一节地拐，不会自己拧成麻花。
	var before := arm
	var turn := bones.get_bone_global_pose(ActorModel._FORE[1]).basis.get_rotation_quaternion()
	for i in _WHIP + 1:
		var way := arm if i == 0 else _lash[i] - _lash[i - 1]
		if i < _WHIP:
			way = way.normalized() + (_lash[i + 1] - _lash[i]).normalized()
		if way.length() > 0.01:
			way = way.normalized()
			turn = Quaternion(before, way) * turn
			before = way
		var bone := bones.find_bone("whip%d" % i)
		bones.set_bone_pose_position(bone, wrist if i == 0 else _lash[i])
		bones.set_bone_pose_rotation(bone, turn.normalized())


## 推到地面和泥堆外面。泥堆像个圆锥，底下宽上头窄。
func _off_mud(at: Vector3) -> Vector3:
	at.y = maxf(at.y, 0.035)
	var wide := lerpf(0.70, 0.17, clampf(at.y / 0.42, 0.0, 1.0)) if at.y < 0.5 else 0.0
	var flat := Vector2(at.x, at.z)
	if flat.length() < wide and flat.length() > 0.01:
		flat = flat.normalized() * wide
	return Vector3(flat.x, at.y, flat.y)


## 身体摆好以后，把盾、工字钢和喉囊放到位。它们各是一根单独的骨头。
func carry(actor: ActorModel) -> void:
	var bones := actor._skeleton
	match _kind:
		"croaker":
			bones.set_bone_pose_scale(bones.find_bone("sac"), Vector3.ONE * (1.0 + _puff))
		"mire_mother":
			bones.set_bone_pose_scale(bones.find_bone("sac"), Vector3.ONE * (1.0 + _puff) * (1.0 - 0.35 * _dead))
			# 泥堆跟着喘气一鼓一瘪。
			var swell := 0.012 * sin(_clock * 1.6)
			bones.set_bone_pose_scale(bones.find_bone("mound"), Vector3(1.0 + swell, 1.0 - swell, 1.0 + swell))
			_whip(actor)
		"captain":
			# 盾跟着胳膊抬高放低，胳膊往前平伸时是竖直的。
			var wrist := bones.get_bone_global_pose(ActorModel._HAND[0]).origin
			var arm := wrist - bones.get_bone_global_pose(ActorModel._ARM[0]).origin
			var pitch := atan2(arm.y, Vector2(arm.x, arm.z).length() * (1.0 if arm.z < 0.0 else -1.0)) + 0.45
			# 举过头顶才翻过去；放低、冲撞、晕倒时盾都是立着的。
			pitch = maxf(pitch * 0.4 if absf(pitch) < 0.5 else pitch, -0.12) if not _act.has("hold") else -0.10
			var turn := Basis(Vector3.RIGHT, pitch)
			var shield := bones.find_bone("shield")
			bones.set_bone_pose_position(shield, wrist + turn * Vector3(0.10, 0.10 - 0.16 * _stuck, -0.10))
			bones.set_bone_pose_rotation(shield, turn.get_rotation_quaternion())
		"foreman":
			var grip := actor._grip()
			# 平时拖在身后，头朝后搭在地上；出招时抡起来，扔砖时接着拖。
			var drop := clampf((0.07 - grip.origin.y) / _BEAM, -0.9, 0.0)
			var back := Vector3(0.22, drop, sqrt(maxf(1.0 - drop * drop - 0.05, 0.05))).normalized()
			var drag := Basis.looking_at(back, Vector3.UP)
			var lift := 0.0 if _act.has("free") else maxf(_weight, _daze)
			var beam := bones.find_bone("beam")
			var swung := grip.basis * Basis(Vector3.UP, PI)
			if _stuck > 0.0:
				# 砸下去以后头扎在身前的地上，拔的时候跟着一翘一翘。
				var deep := clampf((grip.origin.y - 0.03) / _BEAM, 0.0, 0.95)
				var struck := Basis.looking_at(Vector3(0, -deep, -sqrt(1.0 - deep * deep)), Vector3.UP)
				swung = Basis(swung.get_rotation_quaternion().slerp(struck.get_rotation_quaternion(), _stuck))
			elif swung.z.y > 0.0 and grip.origin.y - swung.z.y * _BEAM < 0.06:
				# 砸到地面就停住，不往土里扎。
				var flat := Vector3(-swung.z.x, 0, -swung.z.z).normalized()
				var dip := clampf((grip.origin.y - 0.06) / _BEAM, 0.0, 0.95)
				swung = Basis.looking_at(flat * sqrt(1.0 - dip * dip) - Vector3.UP * dip, swung.y)
			bones.set_bone_pose_position(beam, grip.origin)
			bones.set_bone_pose_rotation(beam, drag.get_rotation_quaternion().slerp(swung.get_rotation_quaternion(), smoothstep(0.0, 1.0, lift)))


## 首领身上要害的位置，用骨骼坐标：mouth 喉囊，back 气罐，shield 盾，别的都算胸口。
func anchor(bones: Skeleton3D, title: String) -> Vector3:
	match title:
		"mouth":
			if _kind in ["croaker", "mire_mother"]:
				return bones.get_bone_global_pose(bones.find_bone("sac")).origin
			return bones.get_bone_global_pose(ActorModel._HEAD) * Vector3(0, 0.10, -0.16)
		"back":
			return bones.get_bone_global_pose(ActorModel._CHEST) * Vector3(0, 0.10, 0.26)
		"shield":
			if _kind == "captain":
				return bones.get_bone_global_pose(bones.find_bone("shield")) * Vector3(0, -0.10, -0.04)
	return bones.get_bone_global_pose(ActorModel._CHEST).origin
