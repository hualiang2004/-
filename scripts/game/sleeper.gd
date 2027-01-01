class_name Sleeper
extends Zombie
## 巢穴里睡着的丧尸：站着打盹或者蹲在墙根。没醒的时候一下就放倒；跑近了、照着脸、听见枪声会醒。什么时候醒由 Lair 定。

var asleep := true

var _lit := 0.0


func _init(battle: Battle, foe_kind: String, tough: float, doze: ActorModel.Pose) -> void:
	super(battle, foe_kind, tough)
	_model.pose = doze


func tick(delta: float) -> void:
	if asleep:
		_doze(delta)
	else:
		super(delta)


func amble(delta: float) -> void:
	if asleep:
		_doze(delta)
	else:
		super(delta)


func _doze(delta: float) -> void:
	hurt_left -= delta
	if burning > 0.0:
		wake()
		return
	_model.animate(delta, 0.0)


## 手电照在脸上没有。照久了会醒，照到一半先哼一声，来得及挪开。
func shine(delta: float, lit: bool) -> void:
	if not asleep:
		return
	var before := _lit
	_lit = maxf(0.0, _lit + (delta if lit else -delta * 0.7))
	if before < NestRules.LIGHT_SECONDS * 0.4 and _lit >= NestRules.LIGHT_SECONDS * 0.4:
		_model.flinch()
		Sounds.play_at("growl%d" % randi_range(1, 4), chest(), -10.0, 0.2)
	if _lit >= NestRules.LIGHT_SECONDS:
		wake()


func wake() -> void:
	if not asleep:
		return
	asleep = false
	hunting = true
	_model.pose = ActorModel.Pose.REACH
	daze(NestRules.RISE)
	_groan()


func alert() -> void:
	wake()
	super()


func take(amount: float, from: Vector3, pierce: bool, mine: bool) -> float:
	if asleep and mine and not _battle.shooting:
		return health + 1.0
	wake()
	return super(amount, from, pierce, mine)


func throw_back(way: Vector3, meters: float, seconds: float) -> void:
	wake()
	super(way, meters, seconds)
