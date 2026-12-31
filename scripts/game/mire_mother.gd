class_name MireMother
extends Boss
## 沼泽巢穴的菌母：长在原地不会走，人走远了就歇着长血。三个菌囊都破了才打得疼。数值在 Bosses.SIDE。

## 钻出来的那一下打多宽，扫一圈多远。泥柱在六米一圈，扫得比它短，往后退不会被柱子卡在里面。
const _ROOT_REACH := 1.5
const _SWEEP := 5.0

## 还软着几秒：刚破了一个菌囊。
var soft := 0.0

var _husks: Array[Node3D] = []
var _to_call := false


func _init(battle: Battle, id: String, tough := 1.0) -> void:
	super(battle, id, tough)
	radius = 1.5
	# 占位的外形半截埋在土里，等美术的 mire_mother。
	_model.position.y = -0.25
	var parts: Array = [[Vector3(0, 0.12, 0), Vector3(1.9, 0.6, 1.9), Color(0.25, 0.21, 0.15), Shapes.BALL]]
	for i in 9:
		var way := Vector2.from_angle(TAU * i / 9.0 + 0.2)
		parts.append([Vector3(way.x * 0.85, 0.12, way.y * 0.85), Vector3(0.28, 0.34, 0.7), Color(0.42, 0.44, 0.24), Shapes.BALL, Vector3(0, rad_to_deg(PI * 0.5 - way.angle()), 0)])
	add_child(Shapes.model(parts))


## 第 index 个菌囊，已经破了的给空的，留一个瘪掉的壳。
func set_sac(index: int, sac: Zombie) -> void:
	if sac == null:
		_leave_husk(index)


func _leave_husk(index: int) -> void:
	var husk := MireSac.husk(true)
	_battle.add_child(husk)
	husk.position = MireSights.nest("sacs")[index].origin
	husk.position.y = _battle.world.height(husk.position)
	_husks.append(husk)


func _exit_tree() -> void:
	for husk in _husks:
		if is_instance_valid(husk):
			husk.queue_free()


## 破了一个：雾散开一块，自己软下来，缓过来以后叫尸。
func lose_sac(index: int) -> void:
	_battle.state.flags[Bosses.SAC_FLAG + str(index)] = true
	_battle.world.refresh_landmarks()
	_leave_husk(index)
	hunting = true
	soft = Bosses.SOFT
	_to_call = true
	_reel(Bosses.SOFT)


func die() -> void:
	# 它一死，没破的菌囊也跟着瘪了。
	for foe: Zombie in _battle.foes.duplicate():
		if foe is MireSac:
			_battle.drop_out(foe)
	super()


func is_locked() -> bool:
	return Bosses.sacs(_battle.state) > 0 and soft <= 0.0


func is_weak() -> bool:
	return super() and not is_locked()


func take(amount: float, from: Vector3, pierce: bool, mine: bool) -> float:
	if not is_locked():
		return super(amount, from, pierce, mine)
	hunting = hunting or mine
	edge = Bosses.LOCKED
	if mine and randf() < 0.4:
		Sounds.play_at("clank", chest(), -4.0, 0.1)
	return amount * edge * (1.0 if mine else float(_info["guns"]))


func tick(delta: float) -> void:
	if not alive:
		return
	position = home
	soft -= delta
	super(delta)
	_battle.keep_out(position, radius)


func amble(delta: float) -> void:
	tick(delta)


func _think(delta: float) -> void:
	if _windup != "":
		_wind_up(delta)
		return
	var me := _battle.player
	var on_foot := me.is_outside() and not _battle.driving and not _battle.state.is_zombie
	var away := _flat(me.position)
	if not on_foot or away > Bosses.MOTHER_REST:
		hunting = false
		_again = 0
		health = minf(max_health, health + max_health * Bosses.MOTHER_HEALS * delta)
		var now := Bosses.STAGES.filter(func(share: float) -> bool: return health < max_health * share).size()
		if now < stage:
			stage = now
			_model.hurt(stage)
		return
	if not hunting:
		if away > Bosses.MOTHER_SIGHT:
			return
		_notice()
	_rest -= delta
	_face(me.position, delta)
	if _rest > 0.0:
		return
	if _to_call:
		_to_call = false
		_begin("call", me.position, false)
		return
	var move := _choose(away, me.position)
	if move != "":
		_begin(move, me.position, false)


func _choose(gap: float, target: Vector3) -> String:
	var room := maxf(0.0, gap - radius)
	var fits: Array[String] = []
	for move: String in _moves:
		if _moves[move].has("far") and room >= _moves[move]["near"] and room <= _moves[move]["far"]:
			fits.append(move)
	# 地底下钻过去不用看见人，吐孢子得看得见。
	if not _battle.can_see(chest() + Vector3.UP, target + Vector3.UP * 0.9):
		fits.erase("spore")
	if fits.size() > 1:
		fits.erase(_last)
	return fits.pick_random() if not fits.is_empty() else ""


func _begin(move: String, target: Vector3, at_car: bool, quick := 0.0) -> void:
	super(move, target, at_car, quick)
	if move == "burrow":
		_battle.add_child(MireRoot.new(_battle.effects, Vector3(target.x, _battle.world.height(target), target.z), _windup_left))


## 钻出来的地方摆架势时就定下了，走开两步就躲得开。
func _wind_up(delta: float) -> void:
	_windup_left -= delta
	if _windup_left > _LOCK and _windup != "burrow":
		_aim = _battle.player.position
		_face(_aim, delta)
	if fmod(_windup_left, 0.2) < delta:
		_model.flash(Color(1.0, 0.45, 0.1))
	if _windup_left <= 0.0:
		var move := _windup
		_windup = ""
		_land_move(move)


func _land_move(move: String) -> void:
	var amount: float = damage() * _moves[move]["power"]
	_rest = 1.6 * Bosses.PACE[stage]
	match move:
		"sweep":
			Sounds.play_at("swing", chest(), 10.0, 0.02)
			_battle.effects.ring(position, _SWEEP, Shapes.SOUR_GLOW)
			if _battle.sweep(position, _SWEEP, amount, _info["bite"]):
				_rest = 1.2 * Bosses.PACE[stage]
			elif is_locked():
				_rest = _moves[move]["open"]
			else:
				_reel(_moves[move]["open"] * Bosses.GASP[stage])
		"burrow":
			var hit := _battle.sweep(_aim, _ROOT_REACH, amount, _info["bite"])
			if _again > 0 and not hit:
				_again -= 1
				_begin("burrow", _battle.player.position, false, _moves[move]["next"])
		"spore":
			var at := Vector3(_aim.x, _battle.world.height(_aim), _aim.z)
			_battle.throw_at(_model.anchor("mouth"), _aim, Shapes.SOUR_GLOW, 1.8, amount, 0.8, false)
			get_tree().create_timer(0.8, false).timeout.connect(func() -> void:
				if alive and is_inside_tree():
					var cloud := GasCloud.new(Bosses.SPORE_REACH, Bosses.SPORE_SECONDS)
					cloud.position = at
					_battle.add_child(cloud))
			_rest = 2.0 * Bosses.PACE[stage]
		"call":
			Sounds.play_at("snarl1", chest(), 10.0, 0.02)
			_battle.effects.ring(position, 10.0, Shapes.PINK_GLOW)
			var here := _battle.foes.filter(func(foe: Zombie) -> bool: return foe.alive and foe.has_meta("called")).size()
			_battle.call_help(self, "walker", mini(Bosses.MOTHER_CALLS, Bosses.MOTHER_CROWD - here))


## 菌母的外形还没有专门的受伤样子，血掉一层只叫一声。
func _change_looks() -> void:
	var now := Bosses.STAGES.filter(func(share: float) -> bool: return health < max_health * share).size()
	if now > stage and stunned <= 0.0 and _windup == "":
		stage += 1
		_show_stage()
