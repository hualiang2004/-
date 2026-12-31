class_name Boss
extends Zombie
## 首领。守着自己的地盘，出招前摆足架势，出完招露破绽。数值在 scripts/core/bosses.gd，这里管怎么走、怎么出招。
## 每个首领会什么写在 _choose()，每一招打中的那一刻写在 _land_move()。

## 冲出去多快，每一小步多长。
const _RUSH_SPEED := 13.0
const _RUSH_STEP := 0.2
## 摆架势的最后这一会儿不再跟着人转，看准了就躲得开。
const _LOCK := 0.25
## 没撞见人的时候，隔这么久弄出一点动静。
const _IDLE_NOISE := Vector2(9.0, 15.0)
## 平时的动静：声音和音量。
const _VOICES := {"captain": ["bang2", 4.0], "croaker": ["growl4", 4.0], "alpha": ["howl1", 2.0], "oiler": ["growl3", 4.0], "foreman": ["bang1", 6.0], "zero": ["growl2", 8.0]}

## 镜头离它多近算贴着，变稀以后剩几成。
const _LENS_GAP := 1.2
const _THIN := 0.35

## 刚才那一下打在哪里，算几倍：盾上不到一，破绽和气罐大于一。
var edge := 1.0
## 身上破到第几档，0 是完好。
var stage := 0

var _moves: Dictionary
## 出完招喘口气，还要多久才出下一招。
var _rest := 1.0
## 冲刺：往哪边、还剩多少米、是哪一招。
var _rush := Vector3.ZERO
var _rush_left := 0.0
var _rush_length := 1.0
var _rush_move := ""
## 一招接着还要再来几次。
var _again := 0
var _circle := 1.0
var _noise_left := 2.0
var _ram_left := 0.0
## 撞车、砸空以后露着破绽。
var _weak := false
## 火油尸身上的光亮到几成；零号撕没撕掉防护服；吐酸前这一下挨了多少。
var _heat := 0.0
var _torn := false
var _choked := 0.0
var _trail_left := 0.0
var _burn_left := 0.0
var _last := ""
var _solid := 1.0
## 正摆的是头一下，不是接着的那几下。
var _fresh := true
## 人躲在远处多久了。
var _away_for := 0.0
## 冲过的路上，再走多远留一摊。
var _drip := 0.0


func _init(battle: Battle, id: String, tough := 1.0) -> void:
	super(battle, id, tough)
	_moves = _info["moves"]


func is_weak() -> bool:
	return _weak and stunned > 0.0


func damage() -> float:
	return _info["damage"]


func speed() -> float:
	var pace: float = _info["speed"] * (1.5 if _torn else 1.0)
	pace = maxf(pace, minf(Bosses.CHASE, pace + _away_for * 0.6))
	return pace * (0.6 if spiked else 1.0)


## 电棍、锤子这些麻不倒它，只有自己露出破绽才会晕。
func daze(_seconds: float) -> void:
	pass


func shove(_direction: Vector3, _power: float) -> void:
	pass


func rammed(amount: float) -> void:
	if _ram_left <= 0.0:
		_ram_left = 1.5
		_battle.damage(self, amount * 6.0, Vector3.ZERO)


## 正面有盾、背后有气罐、露着破绽，都算在这里。
func take(amount: float, from: Vector3, _pierce: bool, mine: bool) -> float:
	# 炮台、陷阱惹不醒它，人动手才算。
	hunting = hunting or mine
	_grudge = 8.0
	edge = 1.0
	if not mine:
		amount *= _info["guns"]
	if is_weak():
		edge = Bosses.WEAK_SHOT if mine and _battle.shooting else Bosses.WEAK
		return amount * edge
	var way := (from * Vector3(1, 0, 1)).normalized()
	var facing := -basis.z.normalized()
	match kind:
		"captain":
			if stunned <= 0.0 and way != Vector3.ZERO and way.dot(facing) < -0.35:
				Sounds.play_at("clank", chest(), 0.0, 0.1)
				_battle.effects.burst(_model.anchor("shield"), Shapes.WARM_GLOW, 4, 0.06)
				edge = Bosses.SHIELD
				return amount * edge
			if mine and way != Vector3.ZERO and way.dot(facing) > 0.35:
				return amount * Bosses.BACK
		"zero":
			if way.dot(facing) > 0.35:
				_battle.effects.burst(_model.anchor("back"), Shapes.BLUE_GLOW, 5, 0.08)
				edge = Bosses.TANKS
				return amount * edge
		"croaker":
			if mine and _windup == "spit" and _fresh:
				_choked += amount
				if _choked >= Bosses.CHOKE:
					Sounds.play_at("growl4", chest(), 6.0, 0.3)
					_battle.effects.burst(_model.anchor("mouth"), Shapes.GOOD_GLOW, 12, 0.14)
					_reel(Bosses.DAZE)
	if mine:
		edge = Bosses.HIDE_ZERO if kind == "zero" else Bosses.HIDE
		amount *= edge
	return amount


## 露出破绽，晕上一会儿，这时打得更疼。
func _reel(seconds: float) -> void:
	_drop_move()
	_weak = true
	stunned = seconds
	_rest = 0.8
	_again = 0
	_model.stun(seconds)
	Sounds.play_at("open", chest(), 8.0)


func tick(delta: float) -> void:
	if not alive:
		return
	_ram_left -= delta
	_noise_left -= delta
	_make_noise()
	_change_looks()
	if stunned <= 0.0:
		_weak = false
	elif fmod(stunned, 0.5) < delta:
		_battle.effects.burst(chest() + Vector3.UP * 0.7 * scale.y, Shapes.WARM_GLOW, 3, 0.07)
	if kind == "oiler":
		_smoulder(delta)
	_step_aside(delta)
	super(delta)


## 挡在镜头和人中间，或者贴到镜头跟前，就变稀，看得见人和它背后。
func _step_aside(delta: float) -> void:
	var eye := get_viewport().get_camera_3d()
	if eye == null:
		return
	var from := Vector2(eye.global_position.x, eye.global_position.z)
	var me := Vector2(position.x, position.z)
	var near := from.distance_to(me) < radius + _LENS_GAP
	if not near and _battle.player.is_outside() and not _battle.driving:
		var to := Vector2(_battle.player.position.x, _battle.player.position.z)
		var on_line := Geometry2D.get_closest_point_to_segment(me, from, to)
		near = me.distance_to(on_line) < radius + 0.2 and on_line.distance_to(to) > 0.2
	var wanted := _THIN if near else 1.0
	if _solid != wanted:
		_solid = move_toward(_solid, wanted, delta * 4.0)
		_model.thin(_solid)


func _make_noise() -> void:
	if _noise_left > 0.0:
		return
	_noise_left = randf_range(_IDLE_NOISE.x, _IDLE_NOISE.y)
	if not hunting:
		var voice: Array = _VOICES.get(kind, _VOICES["croaker"])
		Sounds.play_at(voice[0], chest(), voice[1], 0.05)


## 血掉到三分之二、三分之一，身上破一层，狼王和零号还会换招。
func _change_looks() -> void:
	var now := Bosses.STAGES.filter(func(share: float) -> bool: return health < max_health * share).size()
	if now > stage and stunned <= 0.0 and _windup == "" and _rush_left <= 0.0:
		stage += 1
		_show_stage()
		if kind == "alpha":
			_again = 0
			_begin("howl", position - basis.z * 3.0, false)
	if kind == "zero" and not _torn and health < max_health * 0.5 and _windup == "":
		_torn = true
		_begin("rip", position - basis.z * 3.0, false)


func _show_stage() -> void:
	_model.hurt(stage)
	Sounds.play_at("snarl%d" % randi_range(1, 3), chest(), 4.0)


# ---- 追谁、什么时候收手 ----

func _think(delta: float) -> void:
	if _rush_left > 0.0:
		_run_rush(delta)
		return
	if _windup != "":
		_wind_up(delta)
		return
	var me := _battle.player
	var on_foot := me.is_outside() and not _battle.driving and not me.is_high() and (not _battle.state.is_zombie or _grudge > 0.0)
	var away := _flat(me.position)
	var car_away := _battle.car.distance_to(position)
	_away_for = _away_for + delta if hunting and away > 6.0 else maxf(0.0, _away_for - delta * 3.0)
	# 地盘上的首领只盯着人，人躲进车里才去拆车。夜里跟着尸潮来的先拆车，人在跟前才打人。
	var at_car := not on_foot or raider and _battle.raids_car() and away > 5.0
	var target := _battle.car.nearest_point(position) if at_car else me.position
	if on_foot and away < radius + 0.4:
		# 不让人钻进身子里面打。
		_step((position - me.position + Vector3(0.01, 0, 0)).normalized() * Vector3(1, 0, 1) * 5.0 * delta)
	var gap := car_away if at_car else away
	# 天黑以后人进了车，它就回去，不掺和守夜。
	if not raider and (at_car and _battle.is_night() or Vector2(target.x - home.x, target.z - home.z).length() > Bosses.LEASH or at_car and car_away > 24.0 or not hunting and not _notices(on_foot, away)):
		_go_home(delta)
		return
	if not hunting:
		_notice()
	_rest -= delta
	if _battle.camp.separates(position, target):
		if kind == "zero" and _shove_fence(delta):
			return
		_break_in(target, gap, at_car, delta)
		return
	if _rest <= 0.0:
		var move := _choose(gap, target)
		if move != "":
			_begin(move, target, at_car)
			return
	_move_about(target, gap, delta)


func _notices(on_foot: bool, away: float) -> bool:
	return on_foot and away < Bosses.SIGHT and _battle.can_see(chest(), _battle.player.position + Vector3.UP * 0.9)


func _notice() -> void:
	hunting = true
	_rest = 0.6
	Sounds.play_at("howl2" if kind == "alpha" else "snarl2", chest(), 4.0)


## 人跑远了：走回去，到了地方血就回满，身上还是好的。
func _go_home(delta: float) -> void:
	hunting = false
	_again = 0
	if _flat(home) > 1.5:
		_walk_to(home, _flat(home), delta)
		return
	if health < max_health and _battle.focus().distance_to(position) > Bosses.SIGHT:
		health = max_health
		stage = 0
		_model.hurt(0)


func _skill_ready(_target: Vector3, _distance: float, _at_car: bool) -> bool:
	return false


## 出招之间怎么走：狼王绕着圈找机会，别的慢慢逼上来。
func _move_about(target: Vector3, gap: float, delta: float) -> void:
	if kind == "alpha" and gap < 9.0 and _battle.can_see(chest(), target + Vector3.UP * 0.9):
		var out := (position - target) * Vector3(1, 0, 1)
		var around := out.normalized().rotated(Vector3.UP, _circle * PI * 0.5)
		# 圈子保持在七米上下，追着它打追不上，只能等它扑过来。
		var way := (around + out.normalized() * clampf((7.0 - gap) * 0.5, -0.8, 1.6)).normalized()
		if not _is_open(way):
			_circle = -_circle
			# 前面有东西就往两边找空当，不会被人堵在树底下打。
			for turn: float in [-0.6, 0.6, -1.2, 1.2, -1.9, 1.9, PI]:
				if _is_open(way.rotated(Vector3.UP, turn)):
					way = way.rotated(Vector3.UP, turn)
					break
		_step(way * speed() * delta)
		_face(position + way, delta)
		return
	if gap > radius + 0.9:
		_walk_to(target, gap, delta)
	else:
		_face(target, delta)


func _is_open(way: Vector3) -> bool:
	var grid := _battle.world.grid
	return grid.is_free(position + way * 0.6) and grid.is_free(position + way * 1.4) and _flat_between(position + way * 1.4, _battle.player.position) > radius + 0.8


static func _flat_between(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _face(target: Vector3, delta: float) -> void:
	var facing := atan2(position.x - target.x, position.z - target.z)
	rotation.y = rotate_toward(rotation.y, facing, _info["turn"] * delta)


# ---- 出招 ----

## 现在该出哪一招，都用不上就是空的。
func _choose(gap: float, target: Vector3) -> String:
	var fits: Array[String] = []
	# 人贴到身上也照样打得到。
	var room := maxf(0.0, gap - radius)
	for move: String in _moves:
		if _moves[move].has("far") and room >= _moves[move]["near"] and room <= _moves[move]["far"]:
			fits.append(move)
	if not _battle.can_see(chest(), target + Vector3.UP * 0.9):
		fits = fits.filter(func(move: String) -> bool: return _moves[move]["far"] < 4.0)
	# 能换一招就不连着用同一招。
	if fits.size() > 1:
		fits.erase(_last)
	return fits.pick_random() if not fits.is_empty() else ""


func _begin(move: String, target: Vector3, at_car: bool, quick := 0.0) -> void:
	var seconds: float = quick if quick > 0.0 else _moves[move]["wind"] * randf_range(1.0, 1.0 + Bosses.STALL[stage])
	_fresh = quick == 0.0
	if _fresh:
		_last = move
		_choked = 0.0
		_again = 2 if move == "spit" else _moves[move].get("more", [0, 0, 0])[stage]
	_start_windup(move, target, at_car, seconds)
	match move:
		"howl":
			Sounds.play_at("howl1", chest(), 8.0, 0.02)
		"rip":
			Sounds.play_at("snarl1", chest(), 10.0, 0.02)
		_:
			Sounds.play_at("snarl%d" % randi_range(1, 3), chest(), 2.0)


func _start_windup(move: String, target: Vector3, at_car: bool, seconds: float) -> void:
	super(move, target, at_car, seconds)
	if _moves.has(move):
		_model.act(_moves[move].get("act", move), seconds)


func _wind_up(delta: float) -> void:
	_windup_left -= delta
	if _windup_left > _LOCK:
		if not _aims_car and _aims_panel < 0 and _windup in ["pounce", "charge", "hop", "dash", "spit", "throw", "bite"] or not _fresh and not _aims_car and _aims_panel < 0:
			_aim = _battle.player.position
		_face(_aim, delta)
		if not _fresh and _moves[_windup]["near"] == 0.0 and _flat(_aim) > radius + 0.9:
			# 接着的那几下边走边抡，退一步躲不开。
			_step((_aim - position) * Vector3(1, 0, 1) / maxf(0.1, _flat(_aim)) * 3.0 * delta)
	if fmod(_windup_left, 0.2) < delta and _windup != "bite":
		_model.flash(Color(1.0, 0.45, 0.1))
	if _windup_left > 0.0:
		return
	var move := _windup
	_windup = ""
	if not _moves.has(move):
		_bite()
		return
	_land_move(move)


## 架势摆完，这一招真的打出去。
func _land_move(move: String) -> void:
	var amount: float = damage() * _moves[move]["power"]
	var facing := -basis.z.normalized()
	_rest = 1.6 * Bosses.PACE[stage]
	match move:
		"bite", "claw":
			_model.swing(0.4)
			_follow(move, _battle.sweep(position + facing * 0.8, radius + 1.3, amount, _info["bite"], facing))
		"pounce", "charge", "hop", "dash":
			var gap := _flat(_aim)
			_rush_move = move
			_rush = facing
			_rush_left = clampf(gap, 2.0, 12.0) if move == "hop" else clampf(gap + 4.0, 5.0, 14.0)
			_rush_length = _rush_left
			_drip = 0.0
			Sounds.play_at("swing", chest(), 6.0)
		"howl":
			_battle.effects.ring(position, 6.0, Shapes.PINK_GLOW)
			_battle.call_help(self, "wolf", 2)
		"smash":
			_follow(move, _smash(position + facing * (1.6 if kind == "foreman" else 1.0), 2.4, amount))
		"slam":
			_follow(move, _smash(position, radius + 2.4, amount))
		"spit":
			_battle.throw_at(_model.anchor("mouth"), _aim, Shapes.GOOD_GLOW, 1.4, amount, 0.7, true, [6.0, 9.0, 12.0][stage])
			if _again > 0:
				_again -= 1
				_begin("spit", _aim, _aims_car, 0.35)
			else:
				_rest = 2.0 * Bosses.PACE[stage]
		"blast":
			Sounds.play_at("shotgun", chest(), 8.0, 0.02)
			_battle.effects.burst(chest(), Shapes.FIRE_GLOW, 16, 0.2)
			_battle.effects.ring(position, 4.6, Shapes.FIRE_GLOW)
			var hit := _battle.sweep(position, 4.6, amount, 4.0)
			_heat = 0.0
			_glow()
			_follow(move, hit)
		"sweep":
			Sounds.play_at("swing", chest(), 8.0, 0.02)
			_follow(move, _battle.sweep(position, radius + 3.4, amount, 4.0, facing))
		"throw":
			for side: float in [-1.0, 0.0, 1.0]:
				_battle.throw_at(chest() + Vector3.UP, _aim + facing.cross(Vector3.UP) * side * 1.6, Shapes.RED, 1.1, amount, 0.9, false)
			_rest = 2.0 * Bosses.PACE[stage]
		"shove":
			_battle.camp.hit_panel(_aims_panel, 260.0)
			_smash(position + facing, 2.0, amount * 0.6)
		"rip":
			_show_stage()
			_battle.effects.burst(chest(), Shapes.WARM_GLOW, 14, 0.2)
			_battle.call_help(self, "walker", 4)
			_battle.scream(self)


## 一下打完：还有后招就接着来；打中了人，歇一口气再说；最后一下打空了才露破绽。去拆车的不算打空。
func _follow(move: String, hit: bool) -> void:
	if not alive:
		return
	if hit:
		_again = 0
		_rest = 1.2 * Bosses.PACE[stage]
		return
	var then := move
	if _again > 0:
		_again -= 1
	elif _moves[move].has("then") and stage > 0:
		then = _moves[move]["then"]
	else:
		if not _aims_car:
			_reel(_moves[move].get("open", 0.0) * Bosses.GASP[stage])
		return
	_begin(then, _battle.player.position if not _aims_car else _battle.car.nearest_point(position), _aims_car, _moves[then]["next"])


## 返回砸没砸到人。
func _smash(at: Vector3, reach: float, amount: float) -> bool:
	Sounds.play_at("car_hit", at, 6.0)
	_battle.effects.ring(at, reach, Shapes.WARM_GLOW)
	_battle.effects.burst(at, Shapes.ROCK, 8, 0.14)
	var hit := _battle.sweep(at, reach, amount, 4.0)
	if _flat(_battle.player.position) < 14.0:
		_battle.player.shake(0.3)
	return hit


## 冲出去：路上碰到人就伤人；碰到车、树、墙就一头撞晕。
func _run_rush(delta: float) -> void:
	var left := minf(_RUSH_SPEED * delta, _rush_left)
	_rush_left -= left
	var amount: float = damage() * _moves[_rush_move]["power"]
	while left > 0.0:
		var next := position + _rush * minf(left, _RUSH_STEP)
		left -= _RUSH_STEP
		var me := _battle.player
		if me.is_outside() and not _battle.driving and not me.is_high() and _flat(me.position) < radius + 0.7:
			_battle.player_bitten(self, amount, _info["bite"])
			# 扑中了就不再接第二下，不会还没回过神又挨一次。
			_drop_move()
			_follow(_rush_move, true)
			return
		if _battle.car.covers(next, radius + 0.1):
			_battle.car_bitten(self, amount)
			_crash()
			return
		if not _battle.world.grid.is_free(next):
			_crash()
			return
		position = next
	if _rush_move == "pounce":
		_model.position.y = sin(clampf(_rush_left / 6.0, 0.0, 1.0) * PI) * 0.5
	elif _rush_move == "hop":
		_model.position.y = sin(clampf(_rush_left / _rush_length, 0.0, 1.0) * PI) * 1.4
	elif _rush_move == "dash":
		_drip -= _RUSH_SPEED * delta
		if _drip <= 0.0:
			_drip = 1.4
			_battle.add_pool(position, 0.9, [4.0, 6.0, 8.0][stage], 9.0, false)
	if _rush_left <= 0.0:
		_end_rush()


func _end_rush() -> void:
	_drop_move()
	var hit := false
	if _rush_move == "hop":
		hit = _smash(position, radius + 1.8, damage() * _moves["hop"]["power"])
		if stage > 0:
			_battle.add_pool(position, 1.8, 6.0, damage() * 0.15, true)
	_follow(_rush_move, hit)


func _crash() -> void:
	Sounds.play_at("car_hit", chest(), 8.0, 0.05)
	var world := _battle.world
	var spot := world.nearest_spot(position)
	var leafy := spot >= 0 and world.spot(spot).prop in ["tree", "pine", "birch"]
	_battle.effects.burst(chest() - basis.z * 0.6, Shapes.LEAF if leafy else Shapes.WOOD, 14, 0.13)
	if _flat(_battle.player.position) < 14.0:
		_battle.player.shake(0.25)
	_battle.camp.splash(position, 1.6, damage())
	_reel(Bosses.DAZE)


func _drop_move() -> void:
	_windup = ""
	_rush_left = 0.0
	_model.position.y = 0.0


# ---- 各自的本事 ----

## 护栏挡着，零号走到跟前一把推倒。
func _shove_fence(delta: float) -> bool:
	var index := _battle.camp.nearest_panel(position)
	if index < 0:
		return false
	var edge := _battle.camp.panel_point(index, position)
	if _flat(edge) > radius + 1.3:
		_walk_to(edge + (position - edge).normalized() * (radius + 0.5), _flat(edge), delta)
		return true
	_face(edge, delta)
	if _rest <= 0.0:
		_begin("shove", edge, true)
		_aims_panel = index
	return true


## 火油尸越来越亮，全亮了就炸；亮着的时候走过哪里烧到哪里，靠近也烫。
func _smoulder(delta: float) -> void:
	if not hunting or stunned > 0.0:
		return
	_heat = minf(1.0, _heat + delta / 8.0)
	_glow()
	_trail_left -= delta
	if _trail_left <= 0.0:
		_trail_left = 0.7
		_battle.add_pool(position, 0.9, 4.0, 9.0, false)
	if _heat >= 1.0 and _windup == "" and _flat(_battle.player.position) < 9.0:
		_begin("blast", _battle.player.position, false)


func _glow() -> void:
	_model.glow(_heat)


func die() -> void:
	_drop_move()
	_model.thin(1.0)
	super()
