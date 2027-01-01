class_name Battle
extends Node3D
## 所有打斗：玩家出手、丧尸、炮台、队友和夜里的尸潮。

signal player_down
## 白天车被打得只剩一口气。夜里就是被拆烂了，见上面那个。
signal car_gutted
signal car_destroyed
## 车在 at 这一侧挨了一下，strength 平常是 1。
signal car_struck(at: Vector3, strength: float)
## 这一帧打斗走过了，夜里的动静跟着走，见 Dread。
signal ticked(delta: float)
## at 那儿响了一声，传 distance 米。
signal heard(at: Vector3, distance: float)
signal crystal_found(tier: String)
## 打中首领掉了多少血，和往哪边推的；首领打中人，人掉了多少血。给界面做反馈用。
signal boss_hit(boss: Boss, amount: float, push: Vector3)
signal boss_struck(amount: float)
## 巨尸在附近踩了一脚，strength 越近越大，贴着是 1。
signal stomped(strength: float)
## 打赢了一个首领，things 是掉的特殊晶体、图纸、抗体的图标键。
signal boss_fell(id: String, things: Array[String])

## 弹药打光以后，炮台只能慢慢点射。
const _EMPTY_SLOWDOWN := 3.0
## 挥到几成的时候打中，前面是起手，后面是收招。和 ActorModel 的动作对得上。
const HIT_AT := ActorModel.HIT_AT
## 出手慢了，打晕和电麻也留得久一点。
const _MELEE_DAZE := 1.6
## 榴弹飞多久落地。
const _SHELL_SECONDS := 0.8
## 站在升降架上开枪，伤害和射程多几成。
const _HIGH_POWER := 1.3
const _HIGH_RANGE := 1.3
const _SPAWN_DISTANCE := 27.0
const _MAX_ACTIVE := 32
## 堵炮台那一夜的酸：落在车边这么近，最近的炮台就哑火几秒。
const _JAM_NEAR := 0.8
const _JAM_SECONDS := 4.0
## 大个子那一夜的巨尸只有平常几成的血：路过的少了，剩下的弹药还要够打胖子。
const _HEAVY_BRUTE := 0.5
## 游荡的丧尸：离人这么近才摆出来，走远了就收走，同时最多这么多只。
const _ROAM_NEAR := 62.0
const _ROAM_FAR := 92.0
## 首领在这么近的时候就在那里等着，走远了收走，回来又是满血。
const _BOSS_NEAR := 80.0
const _ROAM_LIMIT := 22
## 还没有小屋的时候，夜里最多几只在外面转悠。
const _STRAYS := 4
## 夜里第一波来的时候夜过了几成，最后一波最晚在几成。
const _FIRST_WAVE := 0.12
const _LAST_WAVE := 0.72
## 每一波来的时间前后差多少，每晚都不同；大半从同一边来，剩下的绕到别处。
const _WAVE_DRIFT := 0.05
const _WAVE_ARC := 0.55
## 一波里每隔几只有一只从别处来。
const _WAVE_STRAY := 4
## 白天弹药剩这么多以下，炮台就省着打，只打这么近的。
const NIGHT_RESERVE := 45
const _SAVING_RANGE := 7.0
## 夜里隔几秒多冒出一只游荡的，头一夜最多多出几只、以后最多几只。
const _TRICKLE_SECONDS := 6.0
## 地上的酸水和火隔几秒烫一下。
## 上下差这么多就不在一层上，急闪撞不着，震开也够不到。
const _LEVEL := 1.5
const _POOL_TICK := 0.5
const _TRICKLE_LIMIT := Vector2i(5, 12)
## 爆炸和酸液伤到车有多重。
const _BURST_DAMAGE := 26.0

## 装上大件时冒出来几只、离多远；拉着它开车时隔几秒来两只、离多远、最多几只一起追。
const _AMBUSH := 6
## 首领盯着人、又在这么近的地方，就算正在打。
const _BOSS_FIGHT := 30.0
const _AMBUSH_DISTANCE := 22.0
const _CHASE_SECONDS := 6.0
const _CHASE_DISTANCE := 34.0
const _CHASE_LIMIT := 10


## 车边帮着开枪的一个人。share 是火力，阿灿是 1。
class Hand:
	var model: ActorModel
	var share := 1.0
	var left := 0.0


@export var player: Player
@export var car: Car
@export var world: World
@export var effects: Effects
@export var shop: Shop
## 在车外干活的伙伴在哪儿，没有返回 Vector3.INF。
var mate_out := Callable()
## 玩家站在浓雾里时，丧尸和掠夺者看得见平时几成远。
var sight_share := 1.0
## 人躲在黑屋子里，at 那儿的丧尸隔着墙看不见，见 Lair。
var screened := Callable()
## 掠夺者的营地。
var holds: Array[Stronghold] = []
## 离这儿最近的那座营地。
var hold: Stronghold:
	get:
		return Stronghold.closest(holds, focus()) if not holds.is_empty() else null
## 掠夺者和丧尸自己打起来了，倒下的不算玩家的，也不掉东西。
var brawling := false
## 过路的大群听见动静了。
var startled := false
## 熄了灯躲着，自动的炮台也先别响。
var hush := false

var state: GameState
## 玩家正在开车，丧尸会朝车跑过来。
var driving := false
var foes: Array[Zombie] = []
## 最后是谁把人放倒的，丧尸或者首领的编号，火和酸水是空的。
var floored_by := ""
## 玩家正守着哪座炮台，空的是没有。
var manned_slot := ""
var camp: Camp:
	get:
		return car.camp

## 今晚的尸潮，每波几只；来过几波记在 GameState 里。
var _waves: Array[int] = []
var _night_on := false
## 各格里游荡的丧尸，编号是格子编号 × 1000 + 第几只：打掉的天亮才回来，摆出来的是哪一只。
var _dead: Dictionary[int, bool] = {}
var _out: Dictionary[int, Zombie] = {}
var _roam_left := 0.0
var _to_spawn: Array[String] = []
var _spawn_left := 0.0
var _trickle_left := 0.0
var _random := RandomNumberGenerator.new()
var _attack_left := 0.0
## 第几下，急闪和震开会把正在挥的那一下作废。
var _swing := 0
var _ammo_debt := 0.0
## 这一下是玩家亲手打的，不是炮台和队友。
var _mine := false
## 这一下是车撞的或者炸的，盾牌挡不住。
var smashing := false
## 正在算玩家打出去的子弹。
var shooting := false
## 地上还没干的酸水和火：[在哪里, 多大, 还剩几秒, 每秒伤多少, 是不是酸]。
var _pools: Array[Array] = []
var _pool_left := 0.0
## 这一波从哪边来，算过就记着。
var _side := 0.0
var _side_key: Array = []
var _turret_left: Dictionary[String, float] = {}
## 被酸堵住的炮台还要哑火几秒。
var _jam_left: Dictionary[String, float] = {}
var _turret_look: Dictionary[String, float] = {}
var _turret_target: Dictionary[String, Variant] = {}
var _spike_left := 0.0
var _chase_left := 0.0
## 站在车边帮着开枪的人。
var _hands: Array[Hand] = []


func is_night() -> bool:
	return state.clock.is_night()


# ---- 场面 ----

## keep_raiders 为真时，已经来了的尸潮留着。
func clear(keep_raiders := false) -> void:
	for foe in foes:
		if not keep_raiders or not foe.raider:
			foe.queue_free()
	foes = foes.filter(func(foe: Zombie) -> bool: return keep_raiders and foe.raider)
	if not keep_raiders:
		_to_spawn.clear()
	_waves.clear()
	_night_on = false
	_out.clear()
	_dead.clear()
	_pools.clear()
	_jam_left.clear()
	effects.clear()
	_send_mate_home()


## 换了进度或者天亮以后，附近重新摆一批。
func populate(keep_raiders := false) -> void:
	clear(keep_raiders)
	_roam(14.0)
	if is_night():
		start_night(not keep_raiders)


## 人或者开着的车在哪里，丧尸围着这里摆。
func focus() -> Vector3:
	return player.position if player.is_outside() and not driving else car.position


## 走近了摆出来，走远了收走。closest 以内不凭空冒出来。
func _roam(closest: float) -> void:
	var here := focus()
	for foe: Zombie in foes.duplicate():
		if foe.position.distance_to(here) > _ROAM_FAR and not foe.raider and not foe.is_marching():
			_remove(foe)
	for cell in world.cells():
		var origin := cell.plan.origin
		if absf(origin.x - here.x) > WorldMap.CELL.x * 0.5 + _ROAM_NEAR or absf(origin.z - here.z) > WorldMap.CELL.y * 0.5 + _ROAM_NEAR:
			continue
		for i in cell.plan.foes.size():
			var id := cell.index * ZonePlan.ID_STEP + i
			var spot := cell.plan.foes[i]
			var away := spot.position.distance_to(here)
			if _dead.has(id) or _out.has(id) or away > _ROAM_NEAR or away < closest or foes.size() >= _ROAM_LIMIT or Mire.is_calm(spot.position) or Nests.is_calm(spot.position):
				continue
			var foe := _spawn(spot.kind, spot.position)
			foe.set_meta("roam", id)
			_out[id] = foe
	for id in Bosses.waiting(state):
		var at := Bosses.place(id)
		var away := at.distance_to(here)
		if away < _BOSS_NEAR and world.is_loaded(WorldMap.index_at(at)) and not foes.any(func(foe: Zombie) -> bool: return foe.kind == id):
			_spawn(id, world.grid.way_out(at))
	_grow_nest(here)
	for foe in foes:
		if foe is Boss and not state.met.has(foe.kind) and foe.position.distance_to(here) < Bosses.MEET and can_see(here + Vector3.UP * 1.2, foe.chest()):
			state.met[foe.kind] = true


## 沼泽巢穴里的菌母和没破的菌囊。打赢以后都没有了。
func _grow_nest(here: Vector3) -> void:
	var at := Bosses.place("mire_mother")
	if Bosses.is_down(state, "mire_mother") or at.distance_to(here) > _BOSS_NEAR or not world.is_loaded(WorldMap.index_at(at)) \
		or foes.any(func(foe: Zombie) -> bool: return foe is MireMother):
		return
	var mother: MireMother = _spawn("mire_mother", at)
	mother.rotation.y = PI
	for i in 3:
		mother.set_sac(i, _add(MireSac.new(self, i, mother), MireSights.nest("sacs")[i].origin) if not state.flags.has(Bosses.SAC_FLAG + str(i)) else null)


## 正盯着人打的首领是谁，没有是空的。
func rival() -> String:
	for foe in foes:
		if foe is Boss and foe.alive and foe.hunting:
			return foe.kind
	return ""


func _remove(foe: Zombie) -> void:
	_out.erase(foe.get_meta("roam", -1))
	foes = foes.filter(func(other: Zombie) -> bool: return other != foe)
	foe.queue_free()


## 尸潮这会儿是冲着车去，还是冲着人去：没有小屋，或者人离车太远，就来找人。
func raids_car() -> bool:
	return driving or state.build.is_home() and (not player.is_outside() or car.distance_to(player.position) < 45.0)


## 白天上车以后丧尸不再追，走开一些，免得一下车就被围住。夜里没这么好的事。
func calm() -> void:
	if is_night():
		return
	for foe in foes:
		if foe is Boss:
			continue
		foe.hunting = false
		if car.distance_to(foe.position) < 12.0 and not foe.is_marching():
			foe.position = foe.home
	_send_away(8.0)


## 离车不到几米的都散掉。
func _send_away(distance: float) -> void:
	for foe: Zombie in foes.duplicate():
		if car.distance_to(foe.position) < distance and not foe is Boss and not foe.is_marching():
			_remove(foe)


## 车撞上丧尸：越快越狠。返回撞倒几只。
func run_over(speed: float) -> int:
	var killed := 0
	for foe in foes:
		if not foe.alive or not car.covers(foe.position, foe.radius):
			continue
		var side := foe.position - car.position
		if absf(speed) > 3.0 and foe is Boss:
			(foe as Boss).rammed(absf(speed))
			hurt_car(2.0)
		elif absf(speed) > 3.0:
			smash(foe, absf(speed) * 14.0 + state.build.thorns(), side.normalized() * 6.0)
			Sounds.play("hit", -2.0)
			effects.burst(foe.chest(), Shapes.ZOMBIE_SKIN, 5)
			killed += int(not foe.alive)
			if not "ram" in state.build.mounted.values():
				hurt_car(1.0)
		# 没撞死的推到车外面。
		foe.position = car.push_out(foe.position, foe.radius)
	return killed


## 装大件的动静引来的一群：在人周围冒出来，直接扑过来。车可能停在二十米外，围着车出来的话，远处那几只看不见人，当场就不追了。
func ambush() -> void:
	for i in _AMBUSH:
		_chaser(TAU * (i + _random.randf_range(-0.3, 0.3)) / _AMBUSH, _AMBUSH_DISTANCE)


## 动静引来的几只，从 distance 米外冲过来，挑人看不见的地方出来。runners 是里头几成跑者，fat 是几只胖子。
func call_in(count: int, distance: float, runners: float, fat := 0) -> void:
	var turn := _random.randf() * TAU
	for i in count:
		for attempt in 12:
			var at := focus() + _way(turn + TAU * (i + attempt * 0.4) / maxi(count, 3)) * distance * (1.0 - attempt * 0.02)
			if world.grid.is_free(at) and (attempt > 8 or not _in_view(at)) and world.grid.path(at, focus()).size() > 3:
				_spawn("fat" if i < fat else ("runner" if _random.randf() < runners else "walker"), at).alert()
				break


func _in_view(at: Vector3) -> bool:
	var camera := get_viewport().get_camera_3d()
	var up := Vector3.UP * (world.height(at) + 1.2)
	return camera != null and camera.is_position_in_frustum(at + up) and can_see(camera.global_position, at + up)


## 车上拉着大件，一路哐哐响，隔一会儿就有几只从前面两边冲出来。
func _run_chase(delta: float) -> void:
	if not driving or Quests.hauling(state) == "" or hunting_count() >= _CHASE_LIMIT:
		return
	_chase_left -= delta
	if _chase_left > 0.0:
		return
	_chase_left = _CHASE_SECONDS
	var ahead := atan2(-car.basis.z.z, -car.basis.z.x)
	for side: float in [-1.0, 1.0]:
		_chaser(ahead + side * _random.randf_range(0.25, 0.6), _CHASE_DISTANCE)


func _chaser(angle: float, distance: float) -> void:
	# 那儿正好有墙有树就近一点出来，免得地方挤时只来一两只。
	for nearer: float in [1.0, 0.85, 0.7]:
		var at := focus() + Vector3(cos(angle), 0, sin(angle)) * distance * nearer
		if world.grid.is_free(at):
			_spawn("runner" if _random.randf() < 0.7 else "walker", at).alert()
			return


## 白天车不会彻底坏掉，只有夜里会被拆烂。by 是谁砸的，自己撞的是空的。
func hurt_car(amount: float, by := "") -> void:
	amount *= 1.0 - state.build.soak()
	state.car_health -= amount
	if state.jobs.now == "patient":
		state.jobs.hurt += amount
	if is_night():
		state.guard.hit(by, amount)
	if state.car_health > 0.0:
		return
	if is_night():
		state.car_health = 0.0
		car_destroyed.emit()
	else:
		state.car_health = 1.0
		car_gutted.emit()


## 天黑了，或者夜里才到这个地方。skip_missed 为真时已经过去的几波不补。
func start_night(skip_missed := true) -> void:
	_night_on = true
	_waves = state.night_waves()
	state.guard.begin(_evening(), state)
	# 最后一夜从干净的院子开始，难度只看尸潮。
	if state.siege and state.waves_done == 0:
		_send_away(42.0)
	while skip_missed and state.waves_done < _waves.size() - (2 if state.siege else 1) and state.clock.night_progress() > _wave_time(state.waves_done) + 0.1:
		state.waves_done += 1
	_trickle_left = 2.0
	if state.flags.has("can_joined") and _hands.is_empty():
		_call_hand("can", Vector3(-car.half_width() - 1.2, 0, 1.0), 1.0)


## 天亮了：尸潮散去，剩下的不再盯着车。
func end_night() -> void:
	_to_spawn.clear()
	_waves.clear()
	_night_on = false
	_dead.clear()
	_jam_left.clear()
	_send_mate_home()
	for foe: Zombie in foes.duplicate():
		foe.raider = false
		if foe.has_meta("night") and not (foe.hunting and player.is_outside() and foe.position.distance_to(player.position) < 14.0):
			_remove(foe)


## 最后一夜守赢了，零号没打倒也跟着机器一起倒下，东西照给：这一夜只有一回。
## 返回这一下有没有让它倒下。
func fell_zero() -> bool:
	if state.felled.has("zero"):
		return false
	for foe in foes:
		if foe.kind == "zero":
			_kill(foe)
			return true
	_drop_treasure("zero", car.position + Vector3.UP * 2.0)
	return true


func _send_mate_home() -> void:
	for hand in _hands:
		hand.model.queue_free()
	_hands.clear()


func _call_hand(look: String, at: Vector3, share: float) -> void:
	var hand := Hand.new()
	hand.model = ActorModel.new(look)
	hand.share = share
	hand.model.pose = ActorModel.Pose.AIM
	add_child(hand.model)
	hand.model.position = car.to_global(at)
	hand.model.hold(Weapon.of(["nailer", "pipe"]))
	_hands.append(hand)


## 车停在据点旁边过夜，住户出来两个帮着打。规则见 Jobs.helpers。
func _call_neighbours() -> void:
	if hold == null or not state.build.is_home() or driving or _hands.any(func(hand: Hand) -> bool: return hand.share < 1.0) or not hold.shelters(car.position):
		return
	for i in state.jobs.helpers(hold.id):
		_call_hand(["folk_woman", "folk_old"][i % 2], Vector3(car.half_width() + 1.2, 0, 2.2 - i * 3.0), Jobs.HELPER_SHARE)


## 正在和首领打：它盯上了人，离得也不远。这时别拿弹窗打断。
func is_boss_near() -> bool:
	return foes.any(func(foe: Zombie) -> bool: return foe is Boss and foe.hunting and foe.position.distance_to(player.position) < _BOSS_FIGHT)


## 夜里还盯着车的有几只，加上马上要来的。
func raiders_left() -> int:
	return foes.filter(func(foe: Zombie) -> bool: return foe.raider).size() + _to_spawn.size()


## 声响把附近的丧尸引过来。
func noise(at: Vector3, distance: float) -> void:
	if state.is_zombie:
		return
	heard.emit(at, distance)
	for foe in foes:
		if foe.position.distance_to(at) < distance:
			if foe.is_marching():
				# 赶路的大群一起被惊动，追上来几只由 Wayside 定。
				startled = true
			else:
				foe.alert()


## 蹚水的哗啦声：丧尸会过来，掠夺者只是转头看。慢慢蹚的话掠夺者离得很近才听见。
func splash(at: Vector3) -> void:
	var quiet := hold != null and hold.pace < Raiders.SLOW
	for foe in foes:
		if foe.position.distance_to(at) < (Miasma.WADE_QUIET if quiet and foe is Raider else Miasma.WADE_NOISE):
			if foe is Raider:
				(foe as Raider).hear(at)
			elif not state.is_zombie:
				foe.alert()


## 一只狼发现了目标，附近的狼都扑过来。
func call_pack(caller: Zombie) -> void:
	for foe in foes:
		if foe.kind == caller.kind and foe.position.distance_to(caller.position) < 18.0:
			foe.alert()


func hunting_count() -> int:
	return foes.filter(func(foe: Zombie) -> bool: return foe.hunting).size()


func tick(delta: float) -> void:
	_attack_left -= delta
	_roam_left -= delta
	if _roam_left <= 0.0:
		_roam_left = 0.4
		_roam(42.0)
	for foe in foes.duplicate():
		if foe.alive:
			foe.tick(delta)
	if camp.is_out():
		_run_spikes(delta)
		camp.swing_gates(player.position if player.is_outside() else Vector3.INF, mate_out.call() if mate_out.is_valid() else Vector3.INF)
	_run_pools(delta)
	_run_turrets(delta)
	_run_mate(delta)
	_run_chase(delta)
	if is_night():
		_run_night(delta)
	ticked.emit(delta)


## 白天停着车坐在里面：窗外的丧尸照样慢慢走，不追人、不打车，也不靠近车门。
func idle(delta: float) -> void:
	_roam_left -= delta
	if _roam_left <= 0.0:
		_roam_left = 0.4
		_roam(42.0)
	for foe in foes:
		if foe.alive and not foe is Boss:
			foe.amble(delta)


## 长在地里的大东西不让人走进去：把人往外推。
func keep_out(at: Vector3, room: float) -> void:
	var away := (player.position - at) * Vector3(1, 0, 1)
	if player.is_outside() and not driving and away.length() < room + 0.3:
		player.position += (away + Vector3(0.001, 0, 0)).normalized() * (room + 0.3 - away.length())


## 让挤在一起的丧尸散开。
func spacing(self_foe: Zombie) -> Vector3:
	var push := Vector3.ZERO
	for other in foes:
		if other == self_foe:
			continue
		var away := self_foe.position - other.position
		var room := self_foe.radius + other.radius + 0.1
		if absf(away.x) < room and absf(away.z) < room:
			var distance := maxf(away.length(), 0.05)
			if distance < room:
				push += away / distance * (room - distance) * 2.0
	return push


# ---- 玩家 ----

## 按住攻击键时每帧调用。有枪有弹药、目标够远就开枪，贴脸就砸。返回这一下出手了没有。
func player_attack() -> bool:
	if _attack_left > 0.0 or not player.is_outside():
		return false
	var weapon := state.weapon()
	var gun := weapon.is_gun() and not state.is_zombie and state.supplies["ammo"] > 0
	var high := player.is_high()
	var close := nearest(player.position, weapon.reach() + 0.4, false) if not high else null
	if gun and close == null:
		var target := nearest(player.position, weapon.fire_range() * (_HIGH_RANGE if high else 1.0), true)
		if target != null:
			_attack_left = weapon.fire_seconds()
			player.face(target.position)
			_shoot(weapon, player.model.hand, target, player.position + Vector3.UP * 0.95, state.gun_power() * (_HIGH_POWER if high else 1.0), true)
			_spend_ammo(weapon.ammo_per_shot())
			if weapon.plan != "toll_bow":
				noise(player.position, 24.0)
			return true
	if high:
		# 在台子上抡不到地上的丧尸。
		return false
	_attack_left = state.swing_seconds()
	player.swing(_attack_left, "", is_boss_near())
	get_tree().create_timer(_attack_left * HIT_AT * 0.6, false).timeout.connect(Sounds.play.bind("swing", -6.0))
	var target := close if close != null else nearest(player.position, weapon.reach() + 1.4, false)
	if target != null:
		player.face(target.position)
	# 等手挥下来再算打中。
	get_tree().create_timer(_attack_left * HIT_AT, false).timeout.connect(_land_swing.bind(_swing))
	return true


## 正在挥的那一下不算了，seconds 秒里也不能再出手。
func break_swing(seconds: float) -> void:
	_swing += 1
	_attack_left = seconds


## 人冲到丧尸跟前就停住，擦着边的滑过去。move 是想走的这一步，返回真正能走的。
func slide_past(from: Vector3, move: Vector3) -> Vector3:
	for foe in foes:
		var way := (foe.position - from) * Vector3(1, 0, 1)
		if not foe.alive or absf(foe.position.y - from.y) > _LEVEL or way.length() < 0.01:
			continue
		var into := move.dot(way.normalized())
		if into > 0.0 and way.length() - foe.radius - 0.3 < into:
			move -= way.normalized() * into
	return move


## 跺一脚：身边的小丧尸退开、晕一会儿，大块头只停一下，首领没反应。声音会把远一点的引来。
func stomp(at: Vector3) -> void:
	var info := Skills.ALL["stomp"]
	noise(at, info["noise"])
	for foe in foes:
		var way := (foe.position - at) * Vector3(1, 0, 1)
		if not foe.alive or foe is Boss or foe is MireSac or foe is NestHeart or foe.kind in Skills.STEADY or absf(foe.position.y - at.y) > _LEVEL:
			continue
		if way.length() - foe.radius > info["reach"] or not can_see(at + Vector3.UP * 1.1, foe.chest()):
			continue
		if foe.kind in Skills.HEAVY:
			foe.daze(info["heavy"])
		else:
			foe.throw_back(way if way.length() > 0.01 else player.facing(), info["push"], info["daze"])


## 枪能不能打到东西，用来决定准星和提示。
func locked_target() -> Zombie:
	var weapon := state.weapon()
	if state.is_zombie or not weapon.is_gun() or state.supplies["ammo"] <= 0:
		return nearest(player.position, state.weapon().reach() + 1.4, false) if not player.is_high() else null
	return nearest(player.position, weapon.fire_range() * (_HIGH_RANGE if player.is_high() else 1.0), true)


func nearest(from: Vector3, distance: float, need_sight: bool) -> Zombie:
	var best: Zombie = null
	var best_distance := distance
	for foe in foes:
		if not foe.alive:
			continue
		var gap := foe.position.distance_to(from) - foe.radius
		if gap < best_distance and (not need_sight or can_see(from + Vector3.UP * 1.2, foe.chest())):
			best = foe
			best_distance = gap
	return best


func can_see(from: Vector3, to: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(from, to, 1)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func damage(foe: Zombie, amount: float, push: Vector3, quiet := false, pierce := false) -> void:
	if not foe.alive:
		return
	amount = foe.take(amount, push, pierce or quiet, _mine)
	foe.health -= amount
	foe.hurt_left = 4.0
	if not quiet:
		foe.flash(Color.WHITE)
		foe.shove(push, push.length())
		if foe is Boss:
			boss_hit.emit(foe, amount, push)
		else:
			effects.number(foe.chest() + Vector3.UP * 0.7, str(roundi(amount)), Color(1, 0.92, 0.55) if amount < 40 else Color(1, 0.5, 0.2))
	elif randf() < 0.2:
		effects.ember(foe.position + Vector3.UP * 0.5)
	if foe.health <= 0.0:
		_kill(foe)


## 车撞、爆炸、重东西砸下来。
func smash(foe: Zombie, amount: float, push: Vector3) -> void:
	smashing = true
	damage(foe, amount, push)
	smashing = false


## 踩着夹子、让木头压着，不算谁打的。
func player_hurt(amount: float) -> void:
	_hurt_player(amount, 0.0)


func player_bitten(foe: Zombie, amount: float, bite: float) -> void:
	_hurt_player(amount, bite, false, foe is Boss, foe.kind)
	if state.health > 0.0 and foe.position.distance_to(player.position) < 0.2:
		foe.shove(foe.position - player.position, 2.0)


func _hurt_player(amount: float, bite: float, acid := false, by_boss := false, by := "") -> void:
	var before := state.health
	state.hurt(amount, bite, acid)
	if by_boss:
		boss_struck.emit(before - state.health)
	player.shake(0.9 if by_boss else 0.5)
	player.model.flash(Color(1, 0.15, 0.1))
	player.model.flinch()
	effects.burst(player.position + Vector3.UP, Shapes.RED, 4, 0.07)
	Sounds.play("hurt", -4.0)
	Sounds.buzz(60)
	if state.health <= 0.0:
		floored_by = by
		player_down.emit()


func car_bitten(foe: Zombie, amount: float) -> void:
	car_struck.emit(car.nearest_point(foe.position) + Vector3.UP * 0.9, amount / 6.0)
	effects.burst(car.nearest_point(foe.position) + Vector3.UP * 0.8, Shapes.STEEL, 3, 0.06)
	var thorns := state.build.thorns()
	if thorns > 0.0:
		damage(foe, thorns, foe.position - car.nearest_point(foe.position))
	var share: float = Foes.info(foe.kind).get("car", 1.0)
	amount *= share
	if share < Foes.WEAK:
		# 小个子只能把外壳啃烂，啃不穿骨架。
		amount = minf(amount, (state.car_health - state.build.durability() * Foes.SHELL) / (1.0 - state.build.soak()))
	if amount > 0.0:
		hurt_car(amount, foe.kind)


## 吐酸者的酸液慢慢飞过来，落点固定，走开就躲得掉。
func spit(foe: Zombie, target: Vector3, amount: float) -> void:
	Sounds.play("flame", -10.0)
	target.y = world.height(target) + 0.1
	# 会堵炮台的酸换个颜色，不然别的夜里炮台不哑火，看着像坏了。
	var sticky: bool = foe.has_meta("sticky")
	var color := Shapes.SOUR_GLOW if sticky else Shapes.GOOD_GLOW
	# 酸落地的时候它可能已经死了，先记下是谁吐的。
	var by := foe.kind
	effects.lob(foe.chest() + Vector3.UP * 0.4, target, color, 0.7, func() -> void:
		effects.burst(target + Vector3.UP * 0.2, color, 6, 0.12)
		if sticky and state != null and car.distance_to(target) < _JAM_NEAR:
			_jam(target)
		_splash(target, 1.3, amount, 6.0, true, false, by))


## 离 at 最近的炮台哑火几秒。正堵着的再挨一口不重算，通了才能再堵，不然一只就能让炮台一直哑着。
func _jam(at: Vector3) -> void:
	var best := ""
	var least := INF
	for slot in state.build.armed_slots():
		var head := car.turret(slot)
		if head != null and head.global_position.distance_to(at) < least:
			least = head.global_position.distance_to(at)
			best = slot
	if best != "" and not is_jammed(best):
		_jam_left[best] = _JAM_SECONDS


func is_jammed(slot: String) -> bool:
	return _jam_left.has(slot)


## 从 at 抛一团东西到 target，落地砸到一片。pool 是地上留几秒，0 是不留。
func throw_at(from: Vector3, target: Vector3, color: Color, reach: float, amount: float, seconds: float, acid: bool, pool := 0.0) -> void:
	target.y = world.height(target) + 0.1
	var by := rival()
	effects.lob(from, target, color, seconds, func() -> void:
		if state == null:
			return
		effects.burst(target + Vector3.UP * 0.2, color, 8, 0.14)
		_splash(target, reach, amount, 5.0, acid, true, by)
		if pool > 0.0:
			add_pool(target, reach, pool, amount * 0.25, acid))


## 地上留一摊酸水或者火，踩着就疼。
func add_pool(at: Vector3, reach: float, seconds: float, amount: float, acid: bool) -> void:
	_pools.append([at, reach, seconds, amount, acid])


func _run_pools(delta: float) -> void:
	_pool_left -= delta
	if _pools.is_empty() or _pool_left > 0.0:
		return
	_pool_left = _POOL_TICK
	var burnt := 0.0
	var acid := false
	for pool in _pools:
		pool[2] -= _POOL_TICK
		var at: Vector3 = pool[0]
		var spread := Vector3(randf_range(-0.6, 0.6), 0.05, randf_range(-0.6, 0.6)) * float(pool[1])
		if pool[4]:
			effects.ring(at, pool[1] * 0.8, Shapes.GOOD_GLOW)
		else:
			effects.ember(at + spread)
			effects.ember(at - spread)
		# 跳起来的那一会儿踩不着。
		if player.is_outside() and not driving and not player.is_high() and not player.is_airborne() and Vector2(player.position.x - at.x, player.position.z - at.z).length() < pool[1]:
			burnt = maxf(burnt, pool[3])
			acid = pool[4]
	_pools = _pools.filter(func(pool: Array) -> bool: return pool[2] > 0.0)
	if burnt > 0.0:
		_hurt_player(burnt * _POOL_TICK, 0.5, acid)


## 首领叫来的帮手，从 caller 四周跑过来。
func call_help(caller: Zombie, kind: String, count: int) -> void:
	for i in count:
		var at := caller.position
		for attempt in 12:
			at = caller.position + _way(randf() * TAU) * randf_range(12.0, 18.0)
			if world.grid.is_free(at) and world.grid.path(at, player.position).size() > 3:
				break
		var foe := _spawn(kind, world.grid.way_out(at))
		foe.set_meta("called", true)
		foe.raider = caller.raider
		foe.alert()


## 首领横扫、砸地：at 周围 reach 米里的人、车和护栏都挨一下。facing 不是零的话只打前面大半圈。
func sweep(at: Vector3, reach: float, amount: float, bite: float, facing := Vector3.ZERO) -> bool:
	var before := state.health
	var away := (player.position - at) * Vector3(1, 0, 1)
	if facing == Vector3.ZERO or away.length() < 0.6 or facing.dot(away.normalized()) > -0.2:
		if player.is_outside() and not driving and not player.is_high() and away.length() < reach:
			_hurt_player(amount, bite, false, true, rival())
	if car.distance_to(at) < reach * 0.6:
		car_struck.emit(car.nearest_point(at) + Vector3.UP * 0.9, amount / 6.0)
		hurt_car(amount * Bosses.CAR, rival())
	camp.splash(at, reach, amount * 1.5)
	return state.health < before


func scream(foe: Zombie) -> void:
	effects.ring(foe.position, 6.0, Shapes.PINK_GLOW)
	effects.number(foe.chest() + Vector3.UP, "尖叫！", Color(1.0, 0.5, 0.7))
	for other in foes:
		if other.position.distance_to(foe.position) < 26.0:
			other.alert()


func slam(foe: Zombie, amount: float) -> void:
	Sounds.play("car_hit", -2.0)
	effects.ring(foe.position, Foes.SLAM_REACH + foe.radius, Shapes.WARM_GLOW)
	_splash(foe.position, Foes.SLAM_REACH + foe.radius, amount, 8.0, false, false, foe.kind)
	camp.splash(foe.position, Foes.SLAM_REACH + foe.radius, amount * 1.5)


## 一片范围里的人和车都受伤。站在升降架上只有酸液溅得到，焊了钢板的再挡掉一半。
func _splash(at: Vector3, reach: float, amount: float, bite: float, acid := false, by_boss := false, by := "") -> void:
	if state == null:
		return
	if player.is_outside() and not driving and Vector2(player.position.x - at.x, player.position.z - at.z).length() < reach:
		if not player.is_high():
			_hurt_player(amount, bite, acid, by_boss, by)
		elif acid:
			_hurt_player(amount * (0.5 if state.build.levels["lift"] >= 2 else 1.0), bite, true, false, by)
	if car.distance_to(at) < reach * 0.6 and (is_night() or driving):
		car_struck.emit(car.nearest_point(at) + Vector3.UP * 0.9, amount / 6.0)
		hurt_car(amount * (Foes.info(by).get("car", 1.0) if by != "" else 1.0), by)


## 爆尸炸开，丧尸也会被炸到，可以拿来清场。
func _explode(at: Vector3, amount: float, hurts_us: bool) -> void:
	Sounds.play("shotgun", -2.0)
	effects.ring(at, Foes.BURST_REACH, Shapes.FIRE_GLOW)
	effects.burst(at + Vector3.UP * 0.8, Shapes.FIRE_GLOW, 12, 0.18)
	for other: Zombie in foes.duplicate():
		if other.alive and other.position.distance_to(at) < Foes.BURST_REACH + other.radius:
			damage(other, amount * 2.0, other.position - at + Vector3(0.01, 0, 0))
	if hurts_us:
		_splash(at, Foes.BURST_REACH, amount, 6.0, false, false, "bomber")
		camp.splash(at, Foes.BURST_REACH, amount * 2.0)


func _land_swing(swing := _swing) -> void:
	if swing != _swing or state == null or not player.is_outside() or player.is_high():
		return
	var weapon := state.weapon()
	var amount := state.melee_damage()
	var reach := 1.7 if state.is_zombie else weapon.reach()
	var forward := player.facing()
	var hits := 0
	for foe in foes:
		var offset := foe.position - player.position
		offset.y = 0.0
		var distance := offset.length() - foe.radius
		if distance > reach or distance > 0.5 and forward.dot(offset.normalized()) < 0.25:
			continue
		if not can_see(player.position + Vector3.UP * 1.1, foe.chest()):
			continue
		if state.is_zombie:
			foe.provoke()
		else:
			_elements(foe, weapon)
		_strike(foe, amount * randf_range(0.9, 1.1), offset.normalized() * (3.0 + weapon.weight() * 0.5), weapon, true)
		if not foe is Boss:
			effects.burst(foe.chest(), Shapes.ZOMBIE_SKIN, 5)
		hits += 1
		if hits >= weapon.targets():
			break
	if hits > 0:
		Sounds.play("hit", -2.0)
		Sounds.buzz(25)
		player.shake(0.12 + minf(amount, 140.0) * 0.0025)
		if weapon.weight() > 3.0:
			Sounds.play("clank", -8.0)


## 武器打中一下：算上暴击、吸血、破甲和爆裂。mine 是玩家自己打的。
func _strike(foe: Zombie, amount: float, push: Vector3, weapon: Weapon, mine: bool) -> void:
	_mine = mine
	_strike_as(foe, amount, push, weapon)
	_mine = false


func _strike_as(foe: Zombie, amount: float, push: Vector3, weapon: Weapon) -> void:
	var mine := _mine
	if state.is_zombie and mine:
		damage(foe, amount, push)
		return
	if weapon.has_perk("crit") and randf() < 0.25:
		amount *= 2.0
	if mine and weapon.has_perk("leech"):
		state.health = minf(state.max_health(), state.health + minf(3.0 * Weapon.HEFT, amount * 0.05))
	damage(foe, amount, push, false, weapon.has_perk("pierce"))
	if not foe.alive and weapon.has_perk("blast"):
		_explode(foe.position, minf(30.0, amount * 0.5 / Weapon.HEFT), false)


## 电、火、震晕三种附加效果。
func _elements(foe: Zombie, weapon: Weapon) -> void:
	if weapon.shock() > 0.0:
		foe.daze((0.25 + weapon.shock() * 0.05) * _MELEE_DAZE)
		effects.arc(foe.chest() + Vector3(0.3, 0.5, 0), foe.position)
		Sounds.play("zap", -8.0)
	if weapon.fire() > 0.0:
		foe.burning = maxf(foe.burning, 1.5 + weapon.fire() * 0.25)
	if weapon.stun() > 0.0:
		foe.daze(weapon.stun() * _MELEE_DAZE)


## 每根枪管各打一次。mine 是玩家自己开枪。hand 是武器所在的节点，枪口位置跟着它走。
func _shoot(weapon: Weapon, holder: Node3D, target: Zombie, fallback: Vector3, power: float, mine := false) -> void:
	power *= weapon.power() * weapon.shot_scale()
	shooting = mine
	for muzzle in weapon.muzzles():
		var core := Components.CORES[muzzle.core]
		var from := holder.global_transform * muzzle.pose.origin if holder != null else fallback
		var aim := target.chest()
		match muzzle.core:
			"flame":
				Sounds.play("flame", -6.0)
				effects.flame(from, aim)
				for foe in foes:
					var offset := foe.position - target.position
					if offset.length() < 1.3:
						foe.burning = maxf(foe.burning, 2.0)
						_mine = mine
						damage(foe, core["damage"] * power, Vector3.ZERO, true)
						_mine = false
			"shock":
				Sounds.play("zap", -4.0)
				var chained := 0
				var before := from
				for foe in _by_distance(target.position):
					if chained >= 3 or foe.position.distance_to(target.position) > 4.5:
						break
					effects.arc(before, foe.chest())
					before = foe.chest()
					foe.daze(0.8)
					_strike(foe, core["damage"] * power * (1.0 - chained * 0.25), Vector3.ZERO, weapon, mine)
					chained += 1
			_:
				Sounds.play("shotgun" if muzzle.core == "shotgun" else "nail", -5.0)
				var shots: int = core["shots"]
				var dealt: Dictionary[Zombie, float] = {}
				for i in shots:
					var spread: float = core["spread"]
					var direction := (aim - from).normalized() \
						.rotated(Vector3.UP, deg_to_rad(randf_range(-spread, spread)))
					var foe := _hit_by_ray(from, direction, weapon.fire_range() if holder != null else 24.0)
					var end := foe.chest() if foe != null else from + direction * 14.0
					if mine and hold != null and hold.shot_through(from, end):
						foe = null
					effects.tracer(from, end, Shapes.WARM_GLOW, 0.03)
					if foe != null:
						dealt[foe] = dealt.get(foe, 0.0) + float(core["damage"]) * power
				for foe in dealt:
					if weapon.fire() > 0.0:
						foe.burning = maxf(foe.burning, 1.5)
					if weapon.has_perk("zap"):
						foe.daze(0.4)
					_strike(foe, dealt[foe], (foe.position - from).normalized() * (4.0 if shots > 1 else 1.2), weapon, mine)
	shooting = false
	player.shake(0.06)


## 子弹沿途第一个碰到的丧尸。
func _hit_by_ray(from: Vector3, direction: Vector3, distance: float) -> Zombie:
	var flat := Vector2(direction.x, direction.z).normalized()
	var best: Zombie = null
	var best_along := distance
	for foe in foes:
		if not foe.alive:
			continue
		var offset := Vector2(foe.position.x - from.x, foe.position.z - from.z)
		var along := offset.dot(flat)
		if along > 0.0 and along < best_along and absf(offset.cross(flat)) < foe.radius + 0.1:
			best = foe
			best_along = along
	return best


func _by_distance(at: Vector3) -> Array[Zombie]:
	var sorted: Array[Zombie] = foes.filter(func(foe: Zombie) -> bool: return foe.alive)
	sorted.sort_custom(func(a: Zombie, b: Zombie) -> bool:
		return a.position.distance_squared_to(at) < b.position.distance_squared_to(at))
	return sorted


func _spend_ammo(amount: float) -> void:
	_ammo_debt += amount
	var whole := floori(_ammo_debt)
	_ammo_debt -= whole
	state.supplies["ammo"] = maxi(0, state.supplies["ammo"] - whole)


func _kill(foe: Zombie) -> void:
	foe.die()
	# 马上从名单里去掉：倒下的模型过一会儿会被释放，留在名单里会让游戏崩溃。
	# 换一个新数组，不影响正在遍历旧数组的地方。
	foes = foes.filter(func(other: Zombie) -> bool: return other != foe)
	if foe.has_meta("roam"):
		_dead[foe.get_meta("roam")] = true
		_out.erase(foe.get_meta("roam"))
	effects.burst(foe.chest(), Shapes.ZOMBIE_SKIN, 9, 0.13)
	if brawling:
		return
	state.kills += 1
	if foe is Boss:
		_drop_treasure(foe.kind, foe.chest())
		return
	if foe is MireSac or foe is NestHeart:
		return
	_drop_crystals(foe)
	if foe.kind == "bomber":
		# 倒下以后过一小会儿才炸，来得及退开。
		var at := foe.position
		get_tree().create_timer(0.35, false).timeout.connect(func() -> void: _explode(at, _BURST_DAMAGE, true))
	# 身上偶尔有能用的东西。
	var luck := randf()
	if luck < 0.22:
		_drop(foe, {"ammo": 4})
	elif luck < 0.30:
		_drop(foe, {"food": 1})
	elif luck < 0.34:
		_drop(foe, {"medkit": 1})


## 首领掉的东西一定给，一样一样弹出来。
func _drop_treasure(id: String, from: Vector3) -> void:
	for other: Zombie in foes.duplicate():
		if other.has_meta("called"):
			_kill(other)
	_pools.clear()
	var target: Node3D = player if player.is_outside() and not driving else car
	var delay := 0.0
	if Bosses.ALL.has(id):
		effects.collect(Shapes.model_mesh(Blood.sample(id)), from, target, 0.3)
	var crystals: Dictionary = Bosses.info(id)["leaves"]["crystals"]
	for tier: String in crystals:
		for i: int in crystals[tier]:
			state.gain_crystal(tier)
			effects.collect(Effects.crystal_mesh(tier), from, target, delay)
			crystal_found.emit(tier)
			delay += 0.08
	boss_fell.emit(id, Bosses.fell(state, id))


## 晶体弹起来，飞到玩家或者车上。
func _drop_crystals(foe: Zombie) -> void:
	var bonus := state.hero.bonus("luck") + (0.5 if state.weapon().has_perk("seeker") and not state.is_zombie else 0.0) \
		+ (Foes.NIGHT["crystal"] - 1.0 if is_night() else 0.0)
	var delay := 0.0
	for tier in Foes.drops(foe.kind, foe.elite, bonus, _random):
		state.gain_crystal(tier)
		effects.collect(Effects.crystal_mesh(tier), foe.chest(), player if player.is_outside() and not driving else car, delay)
		crystal_found.emit(tier)
		delay += 0.15


func _drop(foe: Zombie, amounts: Dictionary) -> void:
	state.gain_supplies(amounts)
	effects.number(foe.chest() + Vector3.UP * 1.1, "+" + GameState.describe_supplies(amounts), Color(0.6, 1.0, 0.7))
	Sounds.play("pickup", -10.0)


# ---- 掠夺者 ----

func enlist(man: Raider, at: Vector3) -> void:
	add_child(man)
	man.position = Vector3(at.x, at.y if man.high else world.height(at), at.z)
	man.home = man.position
	foes.append(man)


func drop_out(man: Zombie) -> void:
	if is_instance_valid(man):
		_remove(man)


## 放走一个，长的经验和打倒一样。
func reward(foe: Zombie) -> void:
	_drop_crystals(foe)


## 离得最近的掠夺者，太远或者没有返回空。丧尸也咬他们。
func raider_near(at: Vector3, reach: float) -> Raider:
	var best: Raider = null
	if hold != null:
		for man in hold.men:
			if is_instance_valid(man) and man.alive and not man.high and man.position.distance_to(at) < reach:
				best = man
				reach = man.position.distance_to(at)
	return best


## 油桶炸了，近处不分敌我。to_foes 是对敌人的伤害，不写就和对自己的一样。
func blow_up(at: Vector3, reach: float, amount: float, to_foes := amount) -> void:
	Sounds.play_at("shotgun", at, 8.0)
	effects.flash(at + Vector3.UP * 0.6, 2.4)
	effects.ring(at, reach, Shapes.FIRE_GLOW)
	effects.burst(at + Vector3.UP * 0.8, Shapes.FIRE_GLOW, 16, 0.2)
	for foe: Zombie in foes.duplicate():
		if foe.alive and foe.position.distance_to(at) < reach + foe.radius:
			smash(foe, to_foes, foe.position - at + Vector3(0.01, 0, 0))
	if player.is_outside() and not driving and player.position.distance_to(at) < reach:
		_hurt_player(amount, 0.0)
	if car.distance_to(at) < reach:
		hurt_car(amount * 0.5)
	player.shake(clampf(1.4 - player.position.distance_to(at) * 0.05, 0.0, 1.0))


## 巢穴里自己造好的一只，放到 at。
func enlist_foe(foe: Zombie, at: Vector3) -> Zombie:
	return _add(foe, at)


## 摆一只在那儿等着，人走近了才追。
func post(kind: String, at: Vector3) -> Zombie:
	return _spawn(kind, at)


func _spawn(kind: String, at: Vector3) -> Zombie:
	var night := is_night()
	var tough := Foes.toughness(state.danger())
	if Bosses.is_boss(kind):
		# 首领不看天数和昼夜，看人物等级；上次没打过，这次带着伤。
		tough = Bosses.health_scale(state, kind)
	elif kind == "brute":
		tough *= 1.0 - state.leniency() * 0.2
	elif night:
		# 刚输过的话，今晚来的也弱一点。
		tough *= Foes.NIGHT["health"] * (1.0 - state.leniency() * 0.12)
	var elite := kind != "brute" and not Bosses.is_boss(kind) and _random.randf() < (Foes.ELITE_NIGHT if night else Foes.ELITE_DAY)
	if kind == "mire_mother":
		return _add(MireMother.new(self, kind, tough), at)
	return _add(Boss.new(self, kind, tough) if Bosses.is_boss(kind) else Zombie.new(self, kind, tough, elite), at)


func _add(foe: Zombie, at: Vector3) -> Zombie:
	add_child(foe)
	foe.position = Vector3(at.x, world.height(at), at.z)
	foe.home = foe.position
	foe.rotation.y = randf() * TAU
	foes.append(foe)
	return foe


# ---- 车和队友 ----

## 车上和营地里的炮台各打各的。玩家正守着的那座归玩家管。
func _run_turrets(delta: float) -> void:
	for slot: String in _jam_left.keys():
		_jam_left[slot] -= delta
		if _jam_left[slot] <= 0.0:
			_jam_left.erase(slot)
	for slot in state.build.armed_slots():
		_turret_left[slot] = _turret_left.get(slot, 0.0) - delta
		var head := car.turret(slot)
		if head == null or slot == manned_slot or is_jammed(slot):
			continue
		# 不用每帧都找目标，隔一会儿看一眼就行。
		_turret_look[slot] = _turret_look.get(slot, 0.0) - delta
		var target: Zombie = _turret_target.get(slot) if is_instance_valid(_turret_target.get(slot)) else null
		if _turret_look[slot] <= 0.0 or target == null or not target.alive:
			_turret_look[slot] = 0.25
			target = _gun_target(slot, head)
			_turret_target[slot] = target
		if target == null or hush:
			continue
		var aim := target.chest() - head.global_position
		_turn_head(head, aim, delta * 9.0)
		if _turret_left[slot] <= 0.0:
			fire_gun(slot, target, target.chest(), 1.0)


## 炮头转过去对着 aim。底座可能是歪的，换算成底座自己的方向。
func _turn_head(head: Node3D, aim: Vector3, amount: float) -> void:
	var local := (head.get_parent() as Node3D).global_basis.inverse() * aim
	head.rotation.y = lerp_angle(head.rotation.y, atan2(-local.x, -local.z), minf(1.0, amount))


func gun_range(slot: String) -> float:
	var weapon := _custom_gun(slot)
	var reach: float = Catalog.MOUNTS[state.build.mounted[slot]]["gun"]["range"]
	if weapon != null:
		reach = maxf(reach, weapon.fire_range())
	return reach + (state.build.camp_value("beacon", "range") if camp.is_out() else 0.0)


## 白天弹药剩得不多时，自动的炮台只打贴到跟前的，给夜里留一点。
func is_saving() -> bool:
	return not is_night() and state.supplies["ammo"] <= NIGHT_RESERVE


func _auto_range(slot: String) -> float:
	var thirsty: bool = Catalog.MOUNTS[state.build.mounted[slot]]["gun"]["ammo"] > 0.0 or _custom_gun(slot) != null
	return minf(gun_range(slot), _SAVING_RANGE) if is_saving() and thirsty else gun_range(slot)


func _custom_gun(slot: String) -> Weapon:
	return state.turret_gun() if slot == state.build.custom_slot() else null


## 自动开火时打谁：最近的；榴弹炮不打贴脸的。
func _gun_target(slot: String, head: Node3D) -> Zombie:
	var too_close := 4.5 if state.build.mounted[slot] == "mortar" else 0.0
	var best: Zombie = null
	var best_distance := _auto_range(slot)
	var from := head.global_position
	for foe in foes:
		var away := Vector2(foe.position.x - from.x, foe.position.z - from.z).length()
		if foe.alive and away < best_distance and away >= too_close and not is_dozing(foe) and gun_sees(from, foe):
			best = foe
			best_distance = away
	return best


## 守在自己地盘上、还没盯上人的首领。炮台和队友都不去招惹它。
static func is_dozing(foe: Zombie) -> bool:
	return (foe is Boss and not foe.raider or foe is Raider or foe is MireSac or foe is NestHeart or foe is Sleeper and (foe as Sleeper).asleep or foe.is_marching()) and not foe.hunting


## 炮台架得高，自己的车身不算挡。
func gun_sees(from: Vector3, foe: Zombie) -> bool:
	var query := PhysicsRayQueryParameters3D.create(from + Vector3.UP * 1.0, foe.chest(), 1, car.rids())
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func gun_ready(slot: String) -> bool:
	return _turret_left.get(slot, 0.0) <= 0.0 and not is_jammed(slot)


## 一座炮台打一次。target 可以是空的，那就朝 at 放空枪。boost 是伤害倍数，玩家自己瞄准更狠。
func fire_gun(slot: String, target: Zombie, at: Vector3, boost: float) -> void:
	var head := car.turret(slot)
	var id := state.build.mounted[slot]
	var info: Dictionary = Catalog.MOUNTS[id]["gun"]
	var racked := state.build.has("ammo")
	var faster := GameState.RACK_SPEED if racked else 1.0
	if state.supplies["ammo"] <= 0 and info["ammo"] > 0.0:
		faster /= _EMPTY_SLOWDOWN
	var thrift := GameState.RACK_THRIFT if racked else 1.0
	var custom := _custom_gun(slot)
	if custom != null and target != null:
		var level: float = Catalog.GUN_POWER[state.build.gun_levels[slot] - 1]
		_turret_left[slot] = custom.fire_seconds() / faster
		_shoot(custom, head.get_node("Gun"), target, head.global_position, 1.35 * level * boost)
		_spend_ammo(custom.ammo_per_shot() * 0.5 * thrift)
		return
	_turret_left[slot] = info["seconds"] / faster
	_spend_ammo(info["ammo"] * thrift)
	var amount := state.build.gun_damage(slot) * boost
	var muzzle: Vector3 = head.global_transform * PartModels.GUNS[id]["muzzle"]
	var way := (at - muzzle).normalized()
	match id:
		"turret":
			effects.tracer(muzzle, at, Shapes.WARM_GLOW, 0.05)
			effects.flash(muzzle, 0.22)
			Sounds.play("nail", -10.0)
			car.kick(slot, 0.05)
			if target != null:
				damage(target, amount, way * info["push"])
		"scatter":
			effects.flash(muzzle, 0.5)
			Sounds.play("shotgun", -6.0)
			car.kick(slot, 0.16)
			var dealt: Dictionary[Zombie, float] = {}
			for i in int(info["shots"]):
				var direction := way.rotated(Vector3.UP, deg_to_rad(randf_range(-11, 11)))
				var foe := _hit_by_ray(muzzle, direction, gun_range(slot))
				effects.tracer(muzzle, foe.chest() if foe != null else muzzle + direction * 9.0, Shapes.WARM_GLOW, 0.04)
				if foe != null:
					dealt[foe] = dealt.get(foe, 0.0) + amount
			for foe in dealt:
				damage(foe, dealt[foe], (foe.position - muzzle).normalized() * info["push"])
		"flamer":
			effects.flame(muzzle, at)
			Sounds.play("flame", -12.0)
			for foe: Zombie in foes.duplicate():
				if foe.alive and foe.position.distance_to(Vector3(at.x, world.height(at), at.z)) < info["blast"] + foe.radius:
					foe.burning = maxf(foe.burning, 2.0)
					damage(foe, amount, Vector3.ZERO, true)
		"mortar":
			effects.flash(muzzle, 0.6)
			Sounds.play("shotgun", -3.0, 0.3)
			car.kick(slot, 0.22)
			# 算好提前量：落地要一会儿，丧尸在走。
			var land := Vector3(at.x, world.height(at) + 0.1, at.z)
			if target != null and target.hunting:
				land += (camp.doorstep(target.position) - target.position).limit_length(target.speed() * _SHELL_SECONDS * 0.8)
			effects.lob(muzzle, land, Shapes.FIRE_GLOW, _SHELL_SECONDS, _shell_lands.bind(land, amount, float(info["blast"]), float(info["push"])))
		"tesla":
			Sounds.play("zap", -5.0)
			var before := muzzle
			var hits := 0
			var center := target.position if target != null else Vector3(at.x, world.height(at), at.z)
			for foe in _by_distance(center):
				if hits >= int(info["chain"]) or foe.position.distance_to(center) > 5.0:
					break
				effects.arc(before, foe.chest())
				before = foe.chest()
				foe.daze(0.5)
				damage(foe, amount * (1.0 - hits * 0.15), Vector3.ZERO, false, true)
				hits += 1
			if hits == 0:
				effects.arc(muzzle, at)


func _shell_lands(at: Vector3, amount: float, blast: float, push: float) -> void:
	if state == null:
		return
	Sounds.play("shotgun", 0.0)
	effects.ring(at, blast, Shapes.FIRE_GLOW)
	effects.burst(at + Vector3.UP * 0.5, Shapes.FIRE_GLOW, 10, 0.2)
	for foe: Zombie in foes.duplicate():
		var away := foe.position.distance_to(Vector3(at.x, world.height(at), at.z))
		if foe.alive and away < blast + foe.radius:
			damage(foe, amount * (1.0 if away < blast * 0.5 else 0.6), (foe.position - at + Vector3(0.01, 0, 0)).normalized() * push)


## 踩在地刺上的走不快，还一直掉血。
func _run_spikes(delta: float) -> void:
	_spike_left -= delta
	var stab := _spike_left <= 0.0
	if stab:
		_spike_left = 0.5
	for foe: Zombie in foes.duplicate():
		foe.spiked = foe.alive and camp.on_spikes(foe.position)
		if stab and foe.spiked:
			damage(foe, state.build.camp_value("spikes", "damage") * 0.5, Vector3.ZERO, false, true)


## 丧尸啃护栏。抬手到咬下来之间营地收起来了，那一片就没了，咬空。
func fence_bitten(foe: Zombie, index: int, amount: float) -> void:
	if not camp.has_panel(index):
		return
	Sounds.play_at("bang%d" % randi_range(1, 3), camp.panel_point(index, foe.position) + Vector3.UP * 0.7, -5.0, 0.2)
	effects.burst(camp.panel_point(index, foe.position) + Vector3.UP * 0.7, Shapes.WOOD if state.build.levels["fence"] == 1 else Shapes.STEEL, 3, 0.06)
	camp.hit_panel(index, amount)


func door_bitten(foe: Zombie, amount: float) -> void:
	Sounds.play_at("nail", Shop.at("door") + Vector3.UP * 1.1, 4.0, 0.2)
	effects.burst(Shop.at("door") + Vector3.UP * 1.1, Shapes.WOOD, 4, 0.08)
	foe.shove(foe.position - Shop.at("door"), 1.2)
	shop.hit_door(amount)


func _run_mate(delta: float) -> void:
	for hand in _hands:
		var model := hand.model
		model.animate(delta, 0.0)
		hand.left -= delta
		var target := nearest(model.position, 16.0, true)
		if target == null or is_dozing(target):
			continue
		var aim := target.position - model.position
		model.rotation.y = lerp_angle(model.rotation.y, atan2(-aim.x, -aim.z), minf(1.0, delta * 8.0))
		if hand.left <= 0.0:
			hand.left = 0.5
			effects.tracer(model.position + Vector3.UP * 0.9, target.chest(), Shapes.WARM_GLOW)
			Sounds.play("nail", -14.0)
			damage(target, 9.0 * hand.share, aim.normalized())


# ---- 夜里 ----

## 第几波在夜过了几成时来。每晚不一样，读档重来还是一样。
func _wave_time(index: int) -> float:
	return lerpf(_FIRST_WAVE, _LAST_WAVE, float(index) / maxi(1, _waves.size() - 1)) + _wave_dice(index, "time") * _WAVE_DRIFT


## 第几波从哪边来，弧度，从正东转向正南。那边被房子堵死的话，顺着转到走得通的一边。
func wave_side(index: int) -> float:
	var center := car.position if raids_car() else player.position
	var key := [_evening(), index, (center / 8.0).round()]
	if _side_key != key:
		_side_key = key
		_side = _wave_dice(index, "side") * TAU
		for turn in 8:
			# 两头夹的那一夜，对面也得走得通。
			if _is_open(center, _side) and (state.night_kind() != "both" or _is_open(center, _side + PI)):
				break
			_side += TAU / 8.0
	return _side


func _is_open(center: Vector3, side: float) -> bool:
	var open := 0
	for lean: float in [-0.5, 0.0, 0.5]:
		open += int(_can_come(center + _way(side + lean * _WAVE_ARC) * _SPAWN_DISTANCE))
	return open >= 2


func wave_size(index: int) -> int:
	return _waves[index] if index >= 0 and index < _waves.size() else 0


## 今晚接下来是第几波，没有了是 -1。
func next_wave() -> int:
	return state.waves_done if _night_on and state.waves_done < _waves.size() else -1


func seconds_to_wave() -> float:
	return (_wave_time(next_wave()) - state.clock.night_progress()) * DayClock.NIGHT_SECONDS if next_wave() >= 0 else INF


## 今晚是哪天天黑的。半夜过了零点还算同一夜，不然听见动静的那边和真来的那边会对不上。
func _evening() -> int:
	return state.clock.day - int(state.clock.hour < DayClock.DUSK)


func _wave_dice(index: int, what: String) -> float:
	var dice := RandomNumberGenerator.new()
	dice.seed = hash([_evening(), index, what])
	return dice.randf()


## 这一波还没打完的都是谁，存档用。
func wave_left() -> Array[String]:
	var result: Array[String] = []
	for foe in foes:
		if foe.raider and foe.alive and foe.has_meta("wave"):
			result.append(foe.kind)
	result.append_array(_to_spawn)
	return result


## 守到一半退出再进来，没打完的那几只重新赶过来。
func bring_back(kinds: Array[String]) -> void:
	if is_night():
		_to_spawn = kinds.duplicate()


## 尸潮按时间来，不等上一波打完；中间不停有游荡的冒出来。
func _run_night(delta: float) -> void:
	if not _night_on:
		start_night()
	var home := state.build.is_home()
	_call_neighbours()
	var night := state.night_kind()
	state.guard.tick(delta, state, camp.is_out(), _jam_left.size())
	var wild: bool = ZonePlan.ZONES[WorldMap.biome(WorldMap.index_at(focus()))].get("wild", false)
	if state.waves_done < _waves.size() and state.clock.night_progress() >= _wave_time(state.waves_done):
		var index := state.waves_done
		state.waves_done += 1
		# 零号跟着倒数第二波来，天亮以前来得及打完。
		_to_spawn.append_array(Foes.wave(state.danger(), index, _waves[index], state.siege and index == _waves.size() - 2, wild, night, state.small_car()))
	_spawn_left -= delta
	if not _to_spawn.is_empty() and _spawn_left <= 0.0 and foes.size() < _MAX_ACTIVE:
		_spawn_left = 0.55
		var side := wave_side(state.waves_done - 1) if _to_spawn.size() % _WAVE_STRAY != 0 else INF
		if night == "both":
			side = wave_side(state.waves_done - 1) + PI * (_to_spawn.size() % 2)
		var kind: String = _to_spawn.pop_front()
		var foe := _spawn(kind, WorldMap.LAIRS[kind] if kind == "zero" and _can_come(WorldMap.LAIRS[kind]) else _spawn_point(car.position if raids_car() else player.position, side))
		foe.raider = not driving
		foe.set_meta("wave", true)
		if night == "guns" and kind == "spitter":
			foe.set_meta("sticky", true)
		elif night == "heavy" and kind == "brute":
			foe.max_health *= _HEAVY_BRUTE
			foe.health = foe.max_health
		foe.set_meta("night", true)
		foe.alert()
	_trickle_left -= delta
	if _trickle_left <= 0.0:
		# 刚输过的那几夜，还有搬进小屋的头一夜，路过的也少一些。
		_trickle_left = _TRICKLE_SECONDS * (1.0 + state.leniency() * 0.5)
		var limit := maxi(mini(_TRICKLE_LIMIT.x + state.danger() * 2 - 2 * int(state.danger() == 0), _TRICKLE_LIMIT.y) - state.leniency() * 3, 2) if home else _STRAYS
		if night == "heavy":
			limit /= 2
		if not (home and hold != null and hold.shelters(car.position)) and not Nests.is_calm(focus()) and foes.size() < _MAX_ACTIVE and foes.filter(func(foe: Zombie) -> bool: return foe.has_meta("night") and not foe.raider).size() < limit:
			# 大个子那一夜路过的也不出防暴尸，弹药留给大个子。
			var stray := _spawn(Foes.pick(mini(state.danger(), 2) if night == "heavy" else state.danger(), wild, _random) if home else "walker", _spawn_point(focus()))
			stray.set_meta("night", true)
			# 头几夜偶尔有一只摸到门口来。
			if not home and not driving and state.nights > 0 and _random.randf() < 0.3 and raiders_left() == 0:
				stray.raider = true


## 从四周的空地冒出来，走得到车边或者人跟前才算数。side 是哪一边，那边没地方就绕到别处。
func _spawn_point(center: Vector3, side := INF) -> Vector3:
	for attempt in 20:
		var angle := side + randf_range(-_WAVE_ARC, _WAVE_ARC) if side != INF and attempt < 12 else randf() * TAU
		var at := center + _way(angle) * _SPAWN_DISTANCE
		if _can_come(at):
			return at
	return world.grid.way_out(center + Vector3(0, 0, _SPAWN_DISTANCE))


static func _way(angle: float) -> Vector3:
	return Vector3(cos(angle), 0, sin(angle))


## 从这儿走得到车边或者人跟前。
func _can_come(at: Vector3) -> bool:
	var goal := camp.doorstep(at) if raids_car() else (Shop.doorstep() if shop.separates(at, player.position) else player.position)
	return world.grid.is_free(at) and world.grid.path(at, goal).size() > 3
