class_name LogWorks
extends Node3D
## 一垛滚下坡的原木：六根一根跟着一根，边滚边颠，到了坡底停住，过一会儿收走。
## 只管样子和声音，压着谁由 LogYard 管。

const COUNT := 6
const _LONG := 5.0
const _THICK := 0.64
## 后面一根比前面一根晚走多少（占全程的几成），停下来隔多远。
const _GAP := 0.05
const _STAY := 6.0

## 最前面和最后面还在滚的那根到哪儿了，世界坐标的 z。坡是朝北下来的，front 最小。
var front := 0.0
var back := 0.0
var rolling := true

var _world: World
var _from: Vector3
var _to: Vector3
var _clock := 0.0
var _logs: Array[MeshInstance3D] = []
var _aside: Array[float] = []
var _rumble := 0.0


func _init(world: World, from: Vector3, to: Vector3) -> void:
	_world = world
	_from = from
	_to = to
	front = from.z
	back = from.z
	for i in COUNT:
		var one := Shapes.model([[Vector3.ZERO, Vector3(_THICK, _LONG, _THICK), Shapes.WOOD.darkened(0.05 * (i % 3)), Shapes.ROD, Vector3(0, 0, 90)],
			[Vector3.ZERO, Vector3(_THICK * 0.82, _LONG + 0.04, _THICK * 0.82), Shapes.WOOD.lightened(0.25), Shapes.ROD, Vector3(0, 0, 90)]])
		add_child(one)
		_logs.append(one)
		_aside.append(randf_range(-0.8, 0.8))
	_place()


## 从坡顶到坡底走了几成：先慢后快，到平地上又慢下来。
static func along(part: float) -> float:
	return smoothstep(0.0, 1.0, clampf(part, 0.0, 1.0))


func run(delta: float) -> void:
	_clock += delta
	if rolling:
		_place()
		_rumble -= delta
		if _rumble <= 0.0:
			_rumble = 0.22
			Sounds.play_at("clank", Vector3(_from.x, _world.height(Vector3(_from.x, 0, front)) + 0.5, front), 0.0, 0.3)
		rolling = _clock < _whole()


## 滚的这一道在 x 的哪儿。
func lane() -> float:
	return _from.x


func is_over() -> bool:
	return _clock > _whole() + _STAY


static func _whole() -> float:
	return Raiders.ROLL_SECONDS * (1.0 + _GAP * (COUNT - 1))


func _place() -> void:
	front = INF
	back = -INF
	for i in COUNT:
		var part := along(_clock / Raiders.ROLL_SECONDS - _GAP * i)
		var end := _to.z + i * (_THICK + 0.06)
		var z := lerpf(_from.z + (i - 2.5) * 0.3, end, part)
		var x := _from.x + _aside[i] * minf(1.0, part * 3.0)
		var hop := absf(sin(z * 1.1 + i * 1.7)) * 0.35 * sin(PI * part)
		_logs[i].position = Vector3(x, _world.height(Vector3(x, 0, z)) + _THICK * 0.5 + hop, z)
		_logs[i].rotation.x = -(_from.z - z) / (_THICK * 0.5)
		_logs[i].rotation.y = _aside[i] * 0.18 * part
		if part < 0.97:
			front = minf(front, z)
			back = maxf(back, z)
