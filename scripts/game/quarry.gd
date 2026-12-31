class_name Quarry
extends Stronghold
## 占矿的营地：一座矿坑，跟着钻机的响声往里摸。
## 钻机响一阵停一阵，响着的时候脚步、打斗、从台阶上跳下来都没人听见；停下来头目会走到矿石斗底下看看。
## 关掉坑边的柴油机，钻机和灯都停了，有人过来看；砍断吊臂上的绳子，矿石斗砸下来。
## 开车进坡道他们老远听得见。数值见 Raiders，会动的东西见 PitWorks。

## 斗已经砸下来了。
const BUCKET_FLAG := "yard_bucket"
const _CYCLE := Raiders.RIG_ON + Raiders.RIG_OFF
## 开着车离他们多近被听见，钻机响着时近得多。
const _CAR_EARS := 26.0
const _CAR_EARS_LOUD := 15.0

## 柴油机关了。人走远了他们会修好。
var off := false
## 钻机这一轮转到第几秒。
var clock := 0.0

var _works: PitWorks
var _drilling := true
var _checks := 0
var _check_left := 0.0
var _checker: Raider
## 从高处跳下来：离地多久、最高到哪儿。
var _air := 0.0
var _top := 0.0


func _init() -> void:
	super("yard")


func _forget() -> void:
	super()
	_mend()
	_drop_works()


func _send_off() -> void:
	super()
	_mend()


## 柴油机修好了，一切从头来。
func _mend() -> void:
	off = false
	clock = 0.0
	_checks = 0
	_check_left = Raiders.CHECK_EVERY
	_checker = null


func _drop_works() -> void:
	if _works != null:
		_works.queue_free()
		_works = null


func is_loud() -> bool:
	return not off and not is_cleared() and not is_home() and clock < Raiders.RIG_ON


func eyesight() -> float:
	return Raiders.DARK_SIGHT if off and battle.is_night() else 1.0


func tick(delta: float) -> void:
	super(delta)
	if is_home() or _here().distance_to(center()) > _LEAVE or not world.is_loaded(WorldMap.index_at(center())):
		_drop_works()
		return
	if _works == null:
		_works = PitWorks.new(world, state.flags.has(BUCKET_FLAG))
		add_child(_works)
	clock = fposmod(clock + delta, _CYCLE)
	var loud := is_loud()
	_works.run(not off, loud and clock < Raiders.RIG_ON - PitWorks.WIND_DOWN, delta)
	if _drilling and not loud:
		_look_up()
	_drilling = loud
	if men.is_empty() or is_cleared():
		return
	_watch_drop(delta)
	_watch_car()
	_send_checker(delta)


## 钻机一停，头目走到矿石斗底下看两眼。
## 正打着的话，这时候喊一嗓子全都听得见了。
func _look_up() -> void:
	if alarmed:
		for man in men:
			if man.awake and not man.is_out():
				shout(man)
				return
	for man in men:
		if man.is_chief() and man.role == Raider.Role.GUARD and not man.awake:
			man.send_to(world.grid.way_out(_points("bucket")[0].origin), _points("crane")[0].origin, Raiders.RIG_OFF - 2.0, Raiders.STROLL)


## 从台阶上跳下来落地有一声响，近的听见就喊，远一点的转过来看。
func _watch_drop(delta: float) -> void:
	var player := battle.player
	if not can_be_seen():
		_air = 0.0
		return
	if not player.is_on_floor():
		_top = maxf(_top, player.position.y) if _air > 0.0 else player.position.y
		_air += delta
		return
	if _air > 0.15 and _top - player.position.y > Raiders.DROP_HIGH and not is_loud():
		Sounds.play_at("stomp", player.position, -8.0)
		for man in men:
			var away := man.position.distance_to(player.position)
			if away < Raiders.EARS_CLOSE and not man.awake:
				shout(man)
				break
			if away < Raiders.DROP_NOISE:
				man.hear(player.position)
	_air = 0.0


func _watch_car() -> void:
	if not battle.driving or alarmed or state.is_zombie or _car_pace.length() < 1.0:
		return
	for man in men:
		if man.position.distance_to(car.position) < (_CAR_EARS_LOUD if is_loud() else _CAR_EARS):
			shout(man)
			return


# ---- 柴油机 ----

## 隔一阵来一个人看，看完没修好再来一个。
func _send_checker(delta: float) -> void:
	if not off or alarmed or _checks >= Raiders.CHECK_MOST:
		return
	if _checker != null and is_instance_valid(_checker) and _checker.alive and _checker.role == Raider.Role.CHECK:
		return
	_check_left -= delta
	if _check_left > 0.0:
		return
	_check_left = Raiders.CHECK_EVERY
	var engine := _points("diesel")[0].origin
	var best := INF
	_checker = null
	for man in men:
		if man.is_blade() and not man.is_chief() and man.role == Raider.Role.GUARD and man.position.distance_to(engine) < best:
			best = man.position.distance_to(engine)
			_checker = man
	if _checker != null:
		_checks += 1
		_checker.send_to(world.grid.way_out(engine + Vector3(0, 0, -1.9)), engine, Raiders.CHECK_SECONDS)


# ---- 伸手能动的 ----

func handy(at: Vector3) -> String:
	if is_cleared() or is_home():
		return ""
	if not off and _is_by(at, "diesel", 2.1):
		return "关柴油机"
	if not state.flags.has(BUCKET_FLAG) and _is_by(at, "rope", 1.8):
		return "砍绳子"
	return ""


func use(at: Vector3) -> void:
	match handy(at):
		"关柴油机":
			off = true
			_check_left = Raiders.CHECK_EVERY
			Sounds.play_at("clank", _points("diesel")[0].origin + Vector3.UP * 3.4, 0.0)
		"砍绳子":
			state.flags[BUCKET_FLAG] = true
			Sounds.play_at("swing", at, 0.0)
			_works.fall(_crash)


func _is_by(at: Vector3, kind: String, reach: float) -> bool:
	var spot := _points(kind)[0].origin
	return Vector2(at.x - spot.x, at.z - spot.z).length() < reach and absf(at.y - world.height(spot)) < 1.4


## 斗落地：三米里的都挨一下，晕两秒。钻机响着时远处的人听不见。
func _crash() -> void:
	var at := _points("bucket")[0].origin
	at.y = world.height(at)
	Sounds.play_at("bang2", at, 6.0)
	Sounds.play_at("clank", at, 4.0)
	effects.shock(at, Raiders.BUCKET_REACH)
	effects.burst(at + Vector3.UP * 0.6, Shapes.RUST, 14, 0.18)
	battle.player.shake(clampf(1.2 - battle.player.position.distance_to(at) * 0.05, 0.0, 0.8))
	battle.noise(at, Raiders.BUCKET_NOISE_LOUD if is_loud() else Raiders.BUCKET_NOISE)
	for foe: Zombie in battle.foes.duplicate():
		if foe.alive and Vector2(foe.position.x - at.x, foe.position.z - at.z).length() < Raiders.BUCKET_REACH and absf(foe.position.y - at.y) < 1.6:
			battle.smash(foe, Raiders.BUCKET_DAMAGE, foe.position - at + Vector3(0.01, 0, 0))
			if foe.alive:
				foe.daze(Raiders.BUCKET_DAZE)
