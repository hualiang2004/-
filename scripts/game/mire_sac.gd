class_name MireSac
extends Zombie
## 菌母周围的菌囊：长在地里不动也不咬人，打破了那边的雾散开一块。只有人亲手打才疼。

## 第几个，和 MireSights.NEST 的 sacs 对得上。
var number := 0

var _mother: MireMother
var _shell: Node3D
var _clock := randf() * 6.0
var _squash := 0.0


func _init(battle: Battle, index: int, mother: MireMother) -> void:
	super(battle, "mire_sac")
	number = index
	_mother = mother
	radius = 0.8
	_model.visible = false
	_shell = husk(false)
	add_child(_shell)


## 占位的外形，等美术的 yard_spore_sac。broken 是打破以后瘪下去的样子。
static func husk(broken: bool) -> MeshInstance3D:
	var skin := Color(0.56, 0.60, 0.32)
	var parts: Array = []
	if broken:
		parts.append([Vector3(0, 0.16, 0), Vector3(1.7, 0.34, 1.6), skin.darkened(0.35), Shapes.BALL])
		for i in 5:
			var way := Vector2.from_angle(TAU * i / 5.0) * 0.6
			parts.append([Vector3(way.x, 0.34, way.y), Vector3(0.42, 0.5, 0.42), skin.darkened(0.2), Shapes.CONE])
		return Shapes.model(parts)
	parts.append([Vector3(0, 0.86, 0), Vector3(1.5, 1.7, 1.5), skin, Shapes.BALL])
	parts.append([Vector3(0, 1.66, 0), Vector3(0.5, 0.34, 0.5), Shapes.SOUR_GLOW, Shapes.BALL])
	for i in 7:
		var way := Vector2.from_angle(TAU * i / 7.0)
		parts.append([Vector3(way.x * 0.62, 0.55 + 0.4 * (i % 3), way.y * 0.62), Vector3.ONE * 0.34, Shapes.SOUR_GLOW, Shapes.BALL])
		parts.append([Vector3(way.x * 0.8, 0.12, way.y * 0.8), Vector3(0.36, 0.3, 0.36), skin.darkened(0.4), Shapes.BALL])
	return Shapes.model(parts)


func tick(delta: float) -> void:
	if not alive:
		return
	hunting = false
	position = home
	hurt_left -= delta
	_clock += delta
	_squash = move_toward(_squash, 0.0, delta * 5.0)
	# 一鼓一瘪往外喷雾，挨打时凹一下。
	var breath := 1.0 + 0.05 * sin(_clock * 2.2)
	_shell.scale = Vector3(breath + _squash * 0.15, 2.0 - breath - _squash * 0.18, breath + _squash * 0.15)
	_battle.keep_out(position, radius)


func amble(delta: float) -> void:
	tick(delta)


func alert() -> void:
	pass


func daze(_seconds: float) -> void:
	pass


func shove(_direction: Vector3, _power: float) -> void:
	pass


func take(amount: float, _from: Vector3, _pierce: bool, mine: bool) -> float:
	if mine and is_instance_valid(_mother):
		_mother.alert()
	return amount if mine else 0.0


func flash(_color: Color) -> void:
	_squash = 1.0
	_battle.effects.burst(chest(), Shapes.SOUR_GLOW, 5, 0.09)


func die() -> void:
	alive = false
	Sounds.play_at("growl4", chest(), 8.0, 0.2)
	_battle.effects.burst(chest(), Shapes.SOUR_GLOW, 18, 0.18)
	_battle.effects.ring(position, 6.0, Shapes.GOOD_GLOW)
	if is_instance_valid(_mother):
		_mother.lose_sac(number)
	queue_free()
