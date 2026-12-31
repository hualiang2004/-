class_name Hive
extends Node3D
## 丧尸巢穴的样子：背面贴墙，裂口朝 +X，里头一颗会跳的心。血越少跳得越急；broken 是打破以后灰掉的空壳。
## 每跳一下发一次 beat，心跳声（heart）跟着它放才对得上。

signal beat

const HEART := Vector3(0.62, 1.22, 0) ## 心在哪儿，瞄准和飘字也用这儿
const _CALM := 1.25 ## 满血时几秒一跳
const _PANIC := 0.55

var broken := false: set = _set_broken
var health := 1.0 ## 还剩几成血

var _shell := MeshInstance3D.new()
var _heart := MeshInstance3D.new()
var _phase := 0.0
var _flinch := 0.0


func _init(is_broken := false) -> void:
	add_child(_shell)
	_heart.mesh = Sculpts.mesh("yard_nest_heart")
	_heart.position = HEART
	add_child(_heart)
	broken = is_broken


## 挨了一下，心猛地缩起来。
func hurt() -> void:
	_flinch = 1.0


func _set_broken(gone: bool) -> void:
	broken = gone
	_shell.mesh = Sculpts.mesh("yard_nest_b" if gone else "yard_nest")
	_shell.scale = Vector3.ONE
	_heart.visible = not gone
	set_process(not gone)


func _process(delta: float) -> void:
	_phase += delta / lerpf(_PANIC, _CALM, clampf(health, 0.0, 1.0))
	if _phase >= 1.0:
		_phase = fposmod(_phase, 1.0)
		beat.emit()
	_flinch = move_toward(_flinch, 0.0, delta * 4.0)
	# 咚、嗒两下：第一下鼓得猛，第二下轻，然后歇着。
	var swell := _knock(_phase) + 0.55 * _knock(_phase - 0.26)
	_heart.scale = Vector3(1.0 + 0.16 * swell, 1.0 + 0.09 * swell, 1.0 + 0.16 * swell) * (1.0 - 0.16 * _flinch)
	_heart.rotation.x = 0.05 * swell + 0.12 * _flinch
	_shell.scale = Vector3(1.0 + 0.022 * swell, 1.0 + 0.010 * swell, 1.0 + 0.010 * swell)


static func _knock(since: float) -> float:
	return 0.0 if since < 0.0 else since * 26.0 * exp(1.0 - since * 26.0)
