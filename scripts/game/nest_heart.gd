class_name NestHeart
extends Zombie
## 巢穴本身：长在墙上不动，只有人亲手打和倒油烧才疼。样子见 Hive，吐不吐丧尸由 Lair 定。

## 这一下是油在烧。
var scorched := false

var _lair: Lair
var _hive := Hive.new()


func _init(battle: Battle, lair: Lair) -> void:
	super(battle, "nest")
	_lair = lair
	radius = 0.9
	_model.visible = false
	add_child(_hive)
	# 自己站在心正下方，壳往后退回墙上。
	_hive.position = Vector3(-Hive.HEART.x, 0, 0)
	_hive.beat.connect(_on_beat)


## 心跳传到 Nests.HEARD 米，越近越响，血越少越急。
func _on_beat() -> void:
	var away := _battle.focus().distance_to(position)
	if alive and away < Nests.HEARD:
		Sounds.play_at("heart", chest(), lerpf(4.0, -8.0, away / Nests.HEARD), 0.02)


func chest() -> Vector3:
	return position + Vector3.UP * Hive.HEART.y


func tick(delta: float) -> void:
	if not alive:
		return
	hunting = false
	position = home
	burning = 0.0
	hurt_left -= delta
	_hive.health = health / max_health
	_battle.keep_out(position, radius)


func amble(delta: float) -> void:
	tick(delta)


func alert() -> void:
	pass


func daze(_seconds: float) -> void:
	pass


func shove(_direction: Vector3, _power: float) -> void:
	pass


func throw_back(_way: Vector3, _meters: float, _seconds: float) -> void:
	pass


func take(amount: float, _from: Vector3, _pierce: bool, mine: bool) -> float:
	if not mine and not scorched:
		return 0.0
	_lair.anger(mine)
	return amount


func flash(_color: Color) -> void:
	_hive.hurt()
	_battle.effects.burst(chest(), Shapes.RED, 5, 0.09)


func die() -> void:
	alive = false
	Sounds.play_at("growl4", chest(), 8.0, 0.2)
	Sounds.play_at("stomp", chest(), 4.0)
	_battle.effects.burst(chest(), Shapes.RED, 20, 0.18)
	_battle.effects.ring(position, 6.0, Shapes.RED)
	_lair.fall()
	queue_free()
