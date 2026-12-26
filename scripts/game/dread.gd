class_name Dread
extends Node3D
## 夜里的动静：不弹字预告，全靠听和看。虫鸣忽然停下、远处的嚎叫和狗叫、黑暗里一双双发亮的眼睛，说明要来了，
## 声音和眼睛在哪边，尸潮就从哪边来。跑近了有脚步和低吼，砸车时车身往另一边晃、灯忽明忽暗。
## 提前多久、先响哪一样，每波都不同，但同一夜读档重来还是一样。

## 尸潮来之前几秒虫子不叫了，最短和最长。
const _LEAD := Vector2(9.0, 24.0)
## 静下来以后几秒内出现第一声嚎叫、狗叫和眼睛。
const _HOWL_AFTER := Vector2(0.6, 4.0)
const _DOG_AFTER := Vector2(2.0, 8.0)
const _EYES_AFTER := Vector2(1.0, 6.0)
const _DOG_CHANCE := 0.65
## 声音从多远传来；眼睛在多远的地方亮。
const _HOWL_FROM := 34.0
const _EYES_FROM := Vector2(30.0, 40.0)
const _PAIRS := 8
## 这么远以内眼睛按真实大小画。
const _EYES_REAL := 13.0
## 这么近的丧尸才听得见脚步和低吼。
const _HEAR := 30.0
const _CRICKETS := -9.0
## 被砸一下车身歪几度，多快晃回来，灯闪几秒。
const _ROLL := 2.6
const _STIFF := 190.0
const _DAMP := 7.5
const _FLICKER := 0.55
## 车体剩这么多以下开始冒烟，越少越浓；一半以后带火星，挨打时晃得更狠、灯灭得更久。
const _HURT_FROM := 0.55
## 大个子那一夜：不嚎，只有一双眼睛，离地这么高、有平常几倍大；每隔几秒一脚。
const _TALL := 2.5
const _BIG_EYES := 1.9
const _STOMP_SECONDS := 1.25
## 巨尸走到这么近，镜头跟着它的脚步震。
const _STOMP_NEAR := 18.0
## 炮台哑火时炮头垂下多少弧度，恢复时几秒弹回来。
const _DROOP := -0.42
const _SPRING := 0.7

@export var battle: Battle
@export var car: Car
@export var player: Player
@export var sky: SkyLight

## 车厢现在歪了几度：x 是前后，y 是左右。人坐在里面时镜头跟着歪。
var tilt := Vector2.ZERO

var _push := Vector2.ZERO
var _hit_wagon := -1
var _flicker_left := 0.0
var _feet_left := 0.0
var _growl_left := 0.0
## 正在预告第几波，-1 是没有；预告开始了几秒，还没出的几样各在第几秒。
var _omen := -1
var _omen_time := 0.0
var _cues: Dictionary[String, float] = {}
var _side := 0.0
var _eyes := MultiMeshInstance3D.new()
var _pairs: Array[Dictionary] = []
var _eyes_shown := 0.0
var _random := RandomNumberGenerator.new()
var _smoke := _plume(Color(0.20, 0.19, 0.18, 0.55), 26, 3.0, 1.1)
var _sparks := _plume(Color(2.4, 0.9, 0.2), 14, 0.9, 0.07)
var _groan_left := 0.0
var _stomp_left := 0.0
## 正冒烟的炮台。
var _jams: Dictionary[String, CPUParticles3D] = {}
## 刚通的炮台弹回来几秒了。
var _springs: Dictionary[String, float] = {}


func _ready() -> void:
	var ball := SphereMesh.new()
	ball.radius = 0.055
	ball.height = 0.11
	ball.radial_segments = 6
	ball.rings = 3
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(1.9, 0.8, 0.16)
	glow.disable_fog = true
	ball.material = glow
	_eyes.multimesh = MultiMesh.new()
	_eyes.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_eyes.multimesh.mesh = ball
	_eyes.multimesh.instance_count = _PAIRS * 2
	_eyes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# 眼睛的位置是世界坐标，范围要盖住整张地图，不然离原点远了就被当成看不见。
	_eyes.custom_aabb = AABB(Vector3.ONE * -4000.0, Vector3.ONE * 8000.0)
	_eyes.visible = false
	top_level = true
	add_child(_eyes)
	add_child(_smoke)
	add_child(_sparks)
	battle.car_struck.connect(_on_car_struck)
	battle.ticked.connect(tick)


## 人在车里时镜头跟着车歪：x 是抬头低头，y 是左右歪。view 是朝哪边看，弧度。
func view_tilt(view: float) -> Vector2:
	var lean := Basis(Vector3.UP, view).inverse() * (car.basis * Vector3(tilt.x, 0, tilt.y))
	return -Vector2(lean.x, lean.z)


## 换了进度，或者天亮了：什么都不剩。
func reset() -> void:
	_omen = -1
	_pairs.clear()
	_eyes.visible = false
	_eyes_shown = 0.0
	_stomp_left = 0.0


## 战斗在走的时候每帧调用。
func tick(delta: float) -> void:
	if not battle.is_night():
		reset()
		return
	_run_omen(delta)
	_run_eyes(delta)
	_run_steps(delta)
	_run_stomps(delta)
	Sounds.fade("crickets", -60.0 if is_quiet() else _CRICKETS - (8.0 if not player.is_outside() else 0.0))


## 虫子不叫了：要么有东西正在靠近，要么已经到了。
func is_quiet() -> bool:
	return _omen >= 0 or battle.raiders_left() > 0


# ---- 来之前 ----

func _run_omen(delta: float) -> void:
	var index := battle.next_wave()
	if index < 0:
		_omen = -1
		return
	if _omen != index:
		_random.seed = hash([battle.state.clock.day, index, "omen"])
		if battle.seconds_to_wave() > _random.randf_range(_LEAD.x, _LEAD.y):
			_omen = -1
			return
		_begin_omen(index)
	_omen_time += delta
	for cue: String in _cues.keys():
		if _omen_time < _cues[cue]:
			continue
		_cues.erase(cue)
		match cue:
			"howl":
				Sounds.play_at("howl%d" % _random.randi_range(1, 2), _far_off(_side), 4.0, 0.06)
			"answer":
				Sounds.play_at("howl%d" % _random.randi_range(1, 2), _far_off(_side + PI), 4.0, 0.06)
			"dog":
				# 狗不一定和丧尸在同一个方向，它只是先听见了。
				Sounds.play_at("dog%d" % _random.randi_range(1, 2), battle.focus() + Vector3.FORWARD.rotated(Vector3.UP, _random.randf() * TAU) * _HOWL_FROM, 0.0, 0.05)
			"eyes":
				_open_eyes()


func _begin_omen(index: int) -> void:
	_omen = index
	_omen_time = 0.0
	_side = battle.wave_side(index)
	_cues = {"howl": _random.randf_range(_HOWL_AFTER.x, _HOWL_AFTER.y), "eyes": _random.randf_range(_EYES_AFTER.x, _EYES_AFTER.y)}
	if _random.randf() < _DOG_CHANCE:
		_cues["dog"] = _random.randf_range(_DOG_AFTER.x, _DOG_AFTER.y)
	match battle.state.night_kind():
		"both":
			# 这边嚎完，对面应一声。
			_cues["answer"] = _cues["howl"] + _random.randf_range(1.2, 2.6)
		"heavy":
			_cues.erase("howl")
			_stomp_left = 0.0


func _far_off(side: float) -> Vector3:
	return battle.focus() + Vector3(cos(side), 0.05, sin(side)) * _HOWL_FROM


func _open_eyes() -> void:
	_pairs.clear()
	var night := battle.state.night_kind()
	var tall := night == "heavy"
	for i in 1 if tall else clampi(battle.wave_size(_omen), 4 if night == "both" else 3, _PAIRS):
		# 两头夹的那一夜，一半在对面。
		var angle := _side + _random.randf_range(-0.45, 0.45) + (PI * (i % 2) if night == "both" else 0.0)
		var away := _random.randf_range(_EYES_FROM.x, _EYES_FROM.y)
		_pairs.append({"at": battle.focus() + Vector3(cos(angle), 0, sin(angle)) * away + Vector3.UP * (_TALL if tall else _random.randf_range(0.95, 1.45)), "big": _BIG_EYES if tall else 1.0,
			"blink": _random.randf_range(0.5, 4.0), "speed": _random.randf_range(0.25, 0.7), "phase": _random.randf() * TAU})
	_eyes_shown = 0.0
	_eyes.visible = true


## 眼睛慢慢往这边挪，偶尔眨一下，尸潮真的跑出来以后就灭了。
func _run_eyes(delta: float) -> void:
	if _pairs.is_empty():
		return
	_eyes_shown = clampf(_eyes_shown + (delta if _omen >= 0 else -delta), 0.0, 1.5)
	if _eyes_shown <= 0.0 and _omen < 0:
		_pairs.clear()
		_eyes.visible = false
		return
	var here := battle.focus()
	var open := minf(1.0, _eyes_shown / 0.8)
	for i in _PAIRS:
		var size := 0.0
		var big := 1.0
		var pose := Transform3D.IDENTITY
		if i < _pairs.size():
			var pair := _pairs[i]
			var way: Vector3 = (here - pair["at"]) * Vector3(1, 0, 1)
			if way.length() > 24.0:
				pair["at"] += way.normalized() * pair["speed"] * delta
			big = pair["big"]
			pair["blink"] -= delta
			if pair["blink"] < -0.14:
				pair["blink"] = randf_range(1.2, 5.0)
			# 按真实大小，三十米外不到两个像素，远了就画大些，两只眼的间距跟着放，不然糊成一团。
			size = open * maxf(1.0, way.length() / _EYES_REAL) if pair["blink"] >= 0.0 else 0.0
			pose = Transform3D(Basis.looking_at(way.normalized()), pair["at"] + Vector3.UP * sin(_eyes_shown + pair["phase"] + Time.get_ticks_msec() * 0.0015) * 0.05)
		for side in 2:
			_eyes.multimesh.set_instance_transform(i * 2 + side, pose.translated_local(Vector3(-0.09 + side * 0.18, 0, 0) * maxf(size, 1.0) * big).scaled_local(Vector3.ONE * maxf(size * big, 0.001)))


# ---- 跑近了 ----

func _run_steps(delta: float) -> void:
	_feet_left -= delta
	_growl_left -= delta
	if _feet_left > 0.0 and _growl_left > 0.0:
		return
	var here := battle.focus()
	var near := battle.foes.filter(func(foe: Zombie) -> bool: return foe.alive and foe.hunting and foe.position.distance_to(here) < _HEAR)
	if near.is_empty():
		return
	near.sort_custom(func(a: Zombie, b: Zombie) -> bool: return a.position.distance_squared_to(here) < b.position.distance_squared_to(here))
	if _feet_left <= 0.0:
		_feet_left = randf_range(0.9, 1.5)
		Sounds.play_at("feet%d" % randi_range(1, 3), near[0].position, minf(4.0, near.size() * 0.8 - 4.0), 0.1)
	if _growl_left <= 0.0:
		_growl_left = randf_range(1.6, 4.5)
		var foe: Zombie = near.pick_random()
		var close := foe.position.distance_to(here) < 9.0
		Sounds.play_at("snarl%d" % randi_range(1, 3) if close else "growl%d" % randi_range(1, 4), foe.chest(), -1.0 if close else 2.0, 0.12)


## 大个子那一夜，来之前远处一脚一脚越走越近；巨尸真到了，听得见也感觉得到它在哪儿。
func _run_stomps(delta: float) -> void:
	var brute := _brute()
	if brute == null and (_omen < 0 or battle.state.night_kind() != "heavy"):
		return
	_stomp_left -= delta
	if _stomp_left > 0.0:
		return
	_stomp_left = _STOMP_SECONDS
	if brute == null:
		Sounds.play_at("stomp", _far_off(_side), lerpf(0.0, 9.0, clampf(_omen_time / _LEAD.y, 0.0, 1.0)), 0.05)
		return
	Sounds.play_at("stomp", brute.position, 6.0, 0.05)
	var close := 1.0 - brute.position.distance_to(battle.focus()) / _STOMP_NEAR
	if close > 0.0:
		player.shake(0.3 * close)
		battle.stomped.emit(close)


## 正冲过来的巨尸里最近的一只。
func _brute() -> Zombie:
	var here := battle.focus()
	var best: Zombie = null
	for foe in battle.foes:
		if foe.kind == "brute" and foe.alive and foe.hunting and foe.position.distance_to(here) < _HOWL_FROM \
				and (best == null or foe.position.distance_to(here) < best.position.distance_to(here)):
			best = foe
	return best


# ---- 炮台哑火 ----

## 被酸堵住的炮台冒烟、炮头垂下来，通了弹回去。
func _run_jams(delta: float) -> void:
	if battle.state == null:
		return
	for slot in battle.state.build.armed_slots():
		var head := car.turret(slot)
		if head == null:
			continue
		if battle.is_jammed(slot):
			# 每帧都压着：车中途重搭，换了新炮头也照样垂着。
			head.rotation.x = move_toward(head.rotation.x, _DROOP, delta * 2.4)
			if _jams.has(slot):
				continue
			Sounds.play_at("clank", head.global_position, 0.0, 0.2)
			var smoke := _plume(Color(0.62, 0.50, 0.22, 0.6), 14, 1.3, 0.55)
			add_child(smoke)
			smoke.global_position = head.global_position + Vector3.UP * 0.3
			smoke.emitting = true
			_jams[slot] = smoke
			_springs.erase(slot)
			continue
		if _jams.has(slot):
			_springs[slot] = 0.0
		if _springs.has(slot):
			# 自己算，不用补间：人在车里时车外壳是停着的，挂在上面的补间不走。
			_springs[slot] += delta
			var left := 1.0 - _springs[slot] / _SPRING
			head.rotation.x = _DROOP * left * left * cos(_springs[slot] * 22.0) if left > 0.0 else 0.0
			if left <= 0.0:
				_springs.erase(slot)
	for slot: String in _jams.keys():
		if not battle.is_jammed(slot):
			_jams[slot].emitting = false
			get_tree().create_timer(_jams[slot].lifetime, false).timeout.connect(_jams[slot].queue_free)
			_jams.erase(slot)


# ---- 砸车 ----

## 从 at 那边砸过来一下：铁皮响，车身往另一边歪，灯跟着闪。
func _on_car_struck(at: Vector3, strength: float) -> void:
	Sounds.play_at("bang%d" % randi_range(1, 3), at, linear_to_db(clampf(strength, 0.4, 1.6)), 0.1)
	_hit_wagon = car.tow.nearest(at) if car.tow.is_hitched() else -1
	var pose := car.transform if _hit_wagon < 0 else car.tow.bodies[_hit_wagon].transform
	var way := pose.basis.inverse() * (at - pose.origin)
	var side := Vector2(-way.z / maxf(1.0, car.outline_box().size.z * 0.5), way.x / maxf(1.0, car.half_width())).limit_length(1.0)
	var worse := 1.0 + wound() * 1.2
	_push += side * _ROLL * clampf(strength, 0.4, 1.6) * worse * sqrt(_STIFF)
	_push = _push.limit_length(_ROLL * 2.0 * worse * sqrt(_STIFF))
	_flicker_left = _FLICKER * worse
	if wound() > 0.0:
		# 铁皮撕开的声音，越烂越响。
		Sounds.play_at("break", at, lerpf(-14.0, 0.0, wound()), 0.2)
		battle.effects.burst(at, Shapes.WARM_GLOW, 2 + roundi(wound() * 6.0), 0.05)
	if not player.is_outside():
		player.shake(0.35 * strength * worse)
		Sounds.buzz(25 + roundi(wound() * 45.0))


## 车有多惨：0 是没事，1 是下一口就散架。
func wound() -> float:
	if battle.state == null or battle.state.build.stage == CarBuild.Stage.PARTS:
		return 0.0
	return clampf(1.0 - battle.state.car_health / (battle.state.build.durability() * _HURT_FROM), 0.0, 1.0)


## 车头冒烟、掉火星，隔一会儿呻吟一声。修好了就停。
func _run_wound(delta: float) -> void:
	var bad := wound()
	_smoke.emitting = bad > 0.0
	_sparks.emitting = bad > 0.5
	if bad <= 0.0:
		return
	var box := car.outline_box()
	_smoke.global_position = car.to_global(Vector3(box.get_center().x + car.half_width() * 0.5, 1.1, box.position.z + 0.4))
	_sparks.global_position = _smoke.global_position
	_smoke.color.a = lerpf(0.2, 0.75, bad)
	_smoke.scale_amount_max = lerpf(0.8, 1.7, bad)
	_groan_left -= delta
	if _groan_left <= 0.0:
		_groan_left = randf_range(3.0, 6.0) * lerpf(1.6, 0.6, bad)
		if bad > 0.4 and battle.is_night():
			Sounds.play_at("clank", _smoke.global_position, lerpf(-14.0, -4.0, bad), 0.35)
			_flicker_left = maxf(_flicker_left, 0.25)


## 一股往上飘的烟或者火星。
static func _plume(color: Color, amount: int, seconds: float, size: float) -> CPUParticles3D:
	var fade := Gradient.new()
	fade.set_color(0, Color.WHITE)
	fade.set_color(1, Color(1, 1, 1, 0))
	var dot := GradientTexture2D.new()
	dot.gradient = fade
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(0.5, 0.5)
	dot.fill_to = Vector2(0.5, 0.0)
	dot.width = 32
	dot.height = 32
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.vertex_color_use_as_albedo = true
	paint.albedo_texture = dot
	paint.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	var card := QuadMesh.new()
	card.size = Vector2.ONE * size
	card.material = paint
	var plume := CPUParticles3D.new()
	plume.mesh = card
	plume.amount = amount
	plume.lifetime = seconds
	plume.emitting = false
	plume.color = color
	plume.color_ramp = fade
	plume.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	plume.emission_sphere_radius = 0.25
	plume.direction = Vector3.UP
	plume.spread = 16.0
	plume.gravity = Vector3(0.25, 0.5, 0.1)
	plume.initial_velocity_min = 1.2
	plume.initial_velocity_max = 2.4
	plume.scale_amount_min = 0.5
	plume.scale_amount_max = 1.2
	plume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return plume


## 每帧把车晃回来，车开着的时候不晃。
func _process(delta: float) -> void:
	_run_wound(delta)
	_run_jams(delta)
	_push -= (tilt * _STIFF + _push * _DAMP) * minf(delta, 0.03)
	tilt += _push * minf(delta, 0.03)
	if tilt.length_squared() + _push.length_squared() * 0.001 < 0.0004:
		tilt = Vector2.ZERO
		_push = Vector2.ZERO
	car.lean(tilt, _hit_wagon)
	if _flicker_left > 0.0:
		_flicker_left -= delta
		var dim := randf_range(0.1, 0.9) if _flicker_left > 0.0 and randf() < 0.6 else 1.0
		sky.dim_lamp(dim)
		car.dim_lights(dim)
