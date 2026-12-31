class_name LogYard
extends Stronghold
## 木料堆：看着没人的营地。七个人躲在木料垛后面，人走到火堆边上，或者动了他们摆出来的箱子，头目一吹哨三面一起出来。
## 地上有捕兽夹，谁踩着夹谁；坡顶三垛滚木，砍断绳子就滚下去，谁挡着压谁。数值见 Raiders，摆设见 TimberSights。

## 摆出来引人动手的东西。
const _BAIT: Array[String] = ["gun_crate", "toolbox", "backpack"]

## 丧尸离哪个人这么近，就算缠上他了。
const _BESET := 7.0

## 哨子吹响以后还剩几秒出来，没吹是负的。
var _whistled := -1.0
var _traps: Array[int] = []
var _racks: Array[int] = []
var _known := false
## 藏着的时候有丧尸摸到跟前了，隔半秒看一次。
var _beset := false
var _beset_look := 0.0
## 夹上了的夹子剩下的样子。
var _shut: Array[Node3D] = []
var _runs: Array[LogWorks] = []
## 这一趟滚木已经压过谁：LogWorks -> [Node3D]。
var _crushed: Dictionary[LogWorks, Array] = {}


func _init() -> void:
	super("timber")
	_center = _points("fire")[0].origin


func _forget() -> void:
	super()
	_drop_works()


func _send_off() -> void:
	super()
	_whistled = -1.0


func _drop_works() -> void:
	_whistled = -1.0
	_known = false
	_traps.clear()
	_racks.clear()
	for one in _shut:
		one.queue_free()
	_shut.clear()
	for run in _runs:
		run.queue_free()
	_runs.clear()
	_crushed.clear()


func is_lurking() -> bool:
	return not alarmed


## 有一个被丧尸缠上，藏在旁边的都跳出来帮忙。
func prey_near() -> float:
	return Raiders.AMBUSH_HELP if _beset else super()


func eyesight() -> float:
	return Raiders.AMBUSH_SIGHT if is_lurking() else 1.0


func tick(delta: float) -> void:
	super(delta)
	if is_home() or _here().distance_to(center()) > _LEAVE or not world.is_loaded(WorldMap.index_at(center())):
		_drop_works()
		return
	if not _known:
		_known = true
		_traps = _spots("bear_trap")
		_racks = _spots("log_rack")
	_run_logs(delta)
	_watch_traps()
	_beset_look -= delta
	if _beset_look <= 0.0:
		_beset_look = 0.5
		_beset = not alarmed and men.any(func(man: Raider) -> bool: return battle.foes.any(func(foe: Zombie) -> bool:
			return foe.alive and not foe is Raider and not foe is Boss and foe.position.distance_to(man.position) < _BESET))
	if men.is_empty() or alarmed:
		_whistled = -1.0
		return
	if _whistled >= 0.0:
		_whistled -= delta
		if _whistled < 0.0:
			rally()
	elif _is_inside():
		_spring()


# ---- 埋伏 ----

## 人走到火堆边上了，或者车开进来了。
func _is_inside() -> bool:
	if battle.driving:
		return not state.is_zombie and car.position.distance_to(center()) < Raiders.AMBUSH_CAR
	return can_be_seen() and Vector2(battle.player.position.x - center().x, battle.player.position.z - center().z).length() < Raiders.AMBUSH_NEAR


func touched(spot: ZonePlan.Spot) -> void:
	if not alarmed and _whistled < 0.0 and not men.is_empty() and can_be_seen() and spot.prop in _BAIT and spot.position.distance_to(center()) < 14.0:
		_spring()


## 从背后放倒一个，边上的同伙听得见人倒地。只有落了单的才能悄悄收拾。
func fell(man: Raider) -> void:
	var at := man.position
	super(man)
	if not alarmed and _whistled < 0.0 and _runs.is_empty() and not battle.shooting and not battle.brawling \
			and men.any(func(other: Raider) -> bool: return other != man and other.alive and other.position.distance_to(at) < Raiders.AMBUSH_THUD):
		_spring()


## 头目吹哨，哨声一停全出来。头目已经倒了就没有哨子，直接喊。
func _spring() -> void:
	_whistled = 0.05
	for man in men:
		if man.is_chief() and man.whistle(Raiders.AMBUSH_WHISTLE):
			_whistled = Raiders.AMBUSH_WHISTLE


# ---- 捕兽夹 ----

func _watch_traps() -> void:
	for trap: int in _traps.duplicate():
		if not world.has_spot(trap):
			_traps.erase(trap)
			continue
		var at := world.spot(trap).position
		if battle.driving and car.distance_to(at) < 0.1:
			_snap(trap)
			continue
		var player := battle.player
		if player.is_outside() and not battle.driving and player.is_on_floor() and _is_on(player.position, at):
			_snap(trap)
			player.stand_still(Raiders.TRAP_HOLD)
			battle.player_hurt(Raiders.TRAP_DAMAGE)
			continue
		for foe in battle.foes:
			if foe.alive and not foe is Boss and _is_on(foe.position, at):
				_snap(trap)
				battle.damage(foe, Raiders.TRAP_DAMAGE, Vector3.ZERO, false, true)
				if foe.alive:
					foe.stunned = maxf(foe.stunned, Raiders.TRAP_HOLD)
				break


func _is_on(at: Vector3, trap: Vector3) -> bool:
	return Vector2(at.x - trap.x, at.z - trap.z).length() < Raiders.TRAP_REACH and absf(at.y - trap.y) < 0.6


func _snap(trap: int) -> void:
	var spot := world.spot(trap)
	var at := spot.position
	world.remove_spot(trap)
	_traps.erase(trap)
	var jaws := Shapes.add_mesh(self, Sculpts.mesh("yard_bear_trap_b"))
	jaws.position = Vector3(at.x, world.height(at), at.z)
	jaws.rotation_degrees.y = spot.yaw
	_shut.append(jaws)
	Sounds.play_at("bang3", at, 2.0, 0.05)
	Sounds.play_at("clank", at, 0.0)
	effects.burst(at + Vector3.UP * 0.3, Shapes.STEEL, 6, 0.06)
	battle.noise(at, Raiders.TRAP_NOISE)


# ---- 滚木 ----

func handy(at: Vector3) -> String:
	return "砍绳子" if not is_home() and _rope_by(at) >= 0 else ""


func use(at: Vector3) -> void:
	var rack := _rope_by(at)
	if rack >= 0:
		light(rack)


## 跟前的绳子勒着哪一垛，没有是 -1。
func _rope_by(at: Vector3) -> int:
	for i in 3:
		if _is_by(at, "rope", 1.8, i):
			var middle := _points("roll")[i].origin
			for rack in _racks:
				if world.has_spot(rack) and absf(world.spot(rack).position.x - middle.x) < 1.0:
					return rack
	return -1


func light(spot: int) -> void:
	if world.spot(spot).prop == "log_rack":
		_release(spot)
	else:
		super(spot)


func _release(rack: int) -> void:
	if not world.has_spot(rack):
		return
	var from := world.spot(rack).position
	world.remove_spot(rack)
	_racks.erase(rack)
	var stops := _points("stop")
	var run := LogWorks.new(world, from, stops.reduce(func(best: Transform3D, other: Transform3D) -> Transform3D:
		return other if absf(other.origin.x - from.x) < absf(best.origin.x - from.x) else best).origin)
	add_child(run)
	_runs.append(run)
	_crushed[run] = []
	Sounds.play_at("swing", from, 0.0)
	Sounds.play_at("break", from, 2.0)


func _run_logs(delta: float) -> void:
	for run: LogWorks in _runs.duplicate():
		var before := run.rolling
		run.run(delta)
		if run.rolling:
			_crush(run)
		elif before:
			# 停下来那一声才把整座营地都吵起来：压着谁，谁都还没来得及回头。
			battle.noise(center(), Raiders.ROLL_NOISE)
			Sounds.play_at("bang2", center(), 2.0)
		if run.is_over():
			_runs.erase(run)
			_crushed.erase(run)
			run.queue_free()


func _crush(run: LogWorks) -> void:
	if run.front == INF:
		return
	var hit := _crushed[run]
	for foe: Zombie in battle.foes.duplicate():
		if not foe.alive or foe in hit or not _is_under(run, foe.position, foe.position.y):
			continue
		hit.append(foe)
		_flatten(foe)
	var player := battle.player
	if player.is_outside() and not battle.driving and not player in hit and _is_under(run, player.position, player.position.y):
		hit.append(player)
		player.push_back(Vector3.FORWARD, 3.0)
		player.stand_still(0.6)
		battle.player_hurt(Raiders.ROLL_DAMAGE)
	if not car in hit and absf(car.position.x - run.lane()) < Raiders.ROLL_HALF + car.half_width() and car.position.z > run.front - 2.0 and car.position.z < run.back + 2.0:
		hit.append(car)
		battle.car_struck.emit(car.position, 6.0)
		battle.hurt_car(Raiders.ROLL_CAR, "")


func _is_under(run: LogWorks, at: Vector3, high: float) -> bool:
	return absf(at.x - run.lane()) < Raiders.ROLL_HALF and at.z > run.front - 0.8 and at.z < run.back + 0.8 and high - world.height(at) < 1.6


func _flatten(foe: Zombie) -> void:
	var man := foe as Raider
	var caught := man != null and not man.awake and not man.is_chief() and not man.is_out()
	battle.smash(foe, foe.health + 1.0 if caught else Raiders.ROLL_DAMAGE, Vector3.FORWARD)
	if foe.alive:
		foe.throw_back(Vector3.FORWARD, 2.0, Raiders.ROLL_DAZE)
