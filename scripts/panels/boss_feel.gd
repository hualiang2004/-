class_name BossFeel
extends Control
## 打首领时的几层反馈：大血条、飘出来的伤害数字、打中时飞溅的碎片。普通丧尸用不到。
## 只在开打以后出现，它不追了、倒下了或者人走远了就收起来。只读战斗，不改任何状态。
## 做法参考 .claude/skills/game-feel：一个事件按轻重给一组反馈，轻重都从真实伤害来。

## 发现人以后离这么近才亮血条，亮着的时候离这么远才收。
const _NEAR := 18.0
const _FAR := 45.0
const _POP_SECONDS := 0.85
const _MOST_POPS := 10
## 这么短的时间里连着打中的合成一个数，霰弹和加特林不会糊成一片。
const _MERGE := 0.10
## 帧率高、中、低时一下飞几片。
const _CHIPS: Array[int] = [22, 13, 6]
const _POOL := 4
## 每个首领身上飞出来的东西什么颜色，从里面随机挑。
const _SCRAPS: Dictionary[String, Array] = {
	"captain": [Color("2f3d4c"), Color("7e8c98"), Color("8b1f22")],
	"croaker": [Color("7fa04a"), Color("c9d86a"), Color("55702f")],
	"alpha": [Color("4a4a52"), Color("8a8a90"), Color("8b1f22")],
	"oiler": [Color("231d1a"), Color("e8781e"), Color("6b3a1c")],
	"foreman": [Color("e2a11c"), Color("8c8578"), Color("8b1f22")],
	"mire_mother": [Color("8fa24a"), Color("c9d86a"), Color("4a3b28")],
	"zero": [Color("b8d8e8"), Color("e8f2f6"), Color("5d2440")],
}


class Pop:
	var at := Vector3.ZERO
	var amount := 0.0
	var ink := UiTheme.TEXT
	var size := 46.0
	var age := 0.0
	var lean := 0.0
	var minus := false


var bar := BossBar.new()
## 一下飞几片，0 是看帧率定。
var chips := 0

var _battle: Battle
var _camera: Camera3D
var _boss: Boss
var _pops: Array[Pop] = []
var _splashes: Array[CPUParticles3D] = []
var _next := 0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bar)
	bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_KEEP_SIZE)
	bar.position.y = 112


## 每帧叫一次。
func follow(battle: Battle, camera: Camera3D) -> void:
	_camera = camera
	if _battle == null:
		_battle = battle
		battle.boss_hit.connect(_on_boss_hit)
		battle.boss_struck.connect(_on_boss_struck)
	var here := battle.focus()
	if _boss != null and (not is_instance_valid(_boss) or not _boss.alive):
		bar.close(true)
		_boss = null
	elif _boss != null and (not _boss.hunting or not _boss in battle.foes or _boss.position.distance_to(here) > _FAR):
		bar.close()
		_boss = null
	if _boss == null:
		for foe in battle.foes:
			if foe is Boss and foe.alive and foe.hunting and foe.position.distance_to(here) < _NEAR:
				_engage(foe, foe.health)
				break
	if _boss != null:
		bar.set_health(_boss.health)
		bar.exposed = _boss.is_weak()


func _engage(foe: Boss, health: float) -> void:
	_boss = foe
	bar.open(Bosses.info(foe.kind)["name"], Portraits.face(foe.kind), health, foe.max_health)


## 正在和谁打，没有是 null。
func boss() -> Boss:
	return _boss


func _process(delta: float) -> void:
	if _pops.is_empty():
		return
	for pop in _pops:
		pop.age += delta
	_pops = _pops.filter(func(pop: Pop) -> bool: return pop.age < _POP_SECONDS)
	queue_redraw()


# ---- 飘字 ----

func _on_boss_hit(foe: Boss, amount: float, push: Vector3) -> void:
	if _boss == null and foe.position.distance_to(_battle.focus()) < _FAR:
		# 先动手的：血条从这一下以前开始掉。
		_engage(foe, foe.health + amount)
	var last: Pop = _pops[-1] if not _pops.is_empty() else null
	if last != null and not last.minus and last.age < _MERGE:
		last.amount += amount
	else:
		last = _pop(foe.chest() + Vector3.UP * 0.55 * foe.scale.y, amount)
	last.size = lerpf(44.0, 66.0, clampf(last.amount / 120.0, 0.0, 1.0))
	if foe.edge > 1.0:
		last.ink = UiTheme.ACCENT
		last.size += 14.0
	elif foe.edge < 1.0:
		last.ink = UiTheme.DIM
		last.size = 36.0
	else:
		last.ink = UiTheme.TEXT
	if foe.edge >= 1.0:
		_splash(foe, push, foe.edge > 1.0)


func _on_boss_struck(amount: float) -> void:
	var pop := _pop(_battle.player.position + Vector3.UP * 1.5, amount)
	pop.minus = true
	pop.ink = UiTheme.DANGER
	pop.size = 56.0


func _pop(at: Vector3, amount: float) -> Pop:
	if _pops.size() >= _MOST_POPS:
		_pops.pop_front()
	var made := Pop.new()
	made.at = at
	made.amount = amount
	made.lean = randf_range(-46.0, 46.0)
	_pops.append(made)
	return made


func _draw() -> void:
	if _camera == null or not is_instance_valid(_camera):
		return
	for pop in _pops:
		if _camera.is_position_behind(pop.at) or pop.amount < 0.5:
			continue
		var t := pop.age / _POP_SECONDS
		# 蹦出来时大一圈，马上缩回去，再往上飘着淡掉。
		var swell := 1.0 + 0.7 * pow(1.0 - minf(1.0, pop.age / 0.16), 2.0)
		var up := 64.0 * (1.0 - pow(1.0 - t, 3.0))
		var at := _camera.unproject_position(pop.at) + Vector2(pop.lean * t, -up)
		if bar.visible:
			# 首领贴着镜头时头顶很高，数字不能飘到血条后面去。
			at.y = maxf(at.y, bar.position.y + bar.size.y + pop.size)
		var text := ("-%d" if pop.minus else "%d") % roundi(pop.amount)
		var wide := UiTheme.text_width(self, text, roundi(pop.size))
		draw_set_transform(at, 0.0, Vector2.ONE * swell)
		UiTheme.draw_text(self, Vector2(-wide * 0.5, 0), text, roundi(pop.size), Color(pop.ink, 1.0 - smoothstep(0.6, 1.0, t)), HORIZONTAL_ALIGNMENT_LEFT, -1, 12)
	draw_set_transform(Vector2.ZERO)


# ---- 碎片 ----

## 顺着打过去的方向飞出一把碎片。几个发射器轮着用，一把碎片只算一次绘制。
func _splash(foe: Boss, push: Vector3, big: bool) -> void:
	if _splashes.is_empty():
		for i in _POOL:
			_splashes.append(_build_splash())
	var made := _splashes[_next]
	_next = (_next + 1) % _POOL
	var count := chips if chips > 0 else _budget(Engine.get_frames_per_second())
	made.amount = count * 3 / 2 if big else count
	var tones := Gradient.new()
	tones.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	var scraps: Array = _SCRAPS.get(foe.kind, [Shapes.ZOMBIE_SKIN]) + ([Shapes.WARM_GLOW] if big else [])
	tones.offsets = PackedFloat32Array(range(scraps.size()).map(func(i: int) -> float: return float(i) / scraps.size()))
	tones.colors = PackedColorArray(scraps)
	made.color_initial_ramp = tones
	var way := (push * Vector3(1, 0, 1)).normalized()
	made.direction = (way * 0.6 + Vector3.UP).normalized()
	made.global_position = foe.chest() - way * foe.radius * 0.6
	made.restart()


static func _budget(fps: float) -> int:
	return _CHIPS[0] if fps >= 50.0 else (_CHIPS[1] if fps >= 30.0 else _CHIPS[2])


func _build_splash() -> CPUParticles3D:
	var made := CPUParticles3D.new()
	made.emitting = false
	made.one_shot = true
	made.explosiveness = 1.0
	made.lifetime = 0.65
	made.local_coords = false
	made.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	made.emission_sphere_radius = 0.12
	made.spread = 58.0
	made.initial_velocity_min = 2.8
	made.initial_velocity_max = 6.2
	made.gravity = Vector3(0, -13.0, 0)
	made.particle_flag_rotate_y = true
	made.angular_velocity_min = -540.0
	made.angular_velocity_max = 540.0
	made.scale_amount_min = 0.5
	made.scale_amount_max = 1.5
	var shrink := Curve.new()
	shrink.add_point(Vector2(0.0, 1.0))
	shrink.add_point(Vector2(0.65, 0.9))
	shrink.add_point(Vector2(1.0, 0.0))
	made.scale_amount_curve = shrink
	var chip := PrismMesh.new()
	chip.size = Vector3(0.17, 0.13, 0.09)
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.roughness = 0.8
	chip.material = paint
	made.mesh = chip
	made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(made)
	return made
