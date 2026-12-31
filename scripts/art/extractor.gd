class_name Extractor
extends Node3D
## 生物燃油提取器的样子，三级占地一样大（1.0×1.5），正面朝 +X，原点在地面正中，升级时改 level 就换样。
## fill 是玻璃筒里存了几成油，working 是正在榨，丢进去一具时调一次 gulp()。
## 榨油声按级别循环放 SOUNDS 里的那条，和 working 同时开始，一级的吱嘎声才对得上压杆。

## 丢尸体的大口正中，自身坐标，三级一样。扛着的人站在 +X 那边，离 STAND 半米以内丢最好看。
const MOUTH := Vector3(0, 1.0, -0.28)
const STAND := Vector3(1.05, 0, -0.28)
const SIZE := Vector3(1.0, 2.0, 1.5)
const SOUNDS: Array[String] = ["press1", "press2", "press3"]
## 一级压一下的周期，和 press1.wav 一样长。
const STROKE := 4.0

## 玻璃筒：底在哪、半径、多高，和 tools/art/extractor.py 里的 jug 一样。
const _JARS: Array[Array] = [
	[Vector3(0.20, 0.20, 0.45), 0.150, 0.40], [Vector3(0.26, 0.28, 0.45), 0.115, 0.78], [Vector3(0.22, 0.52, 0.45), 0.135, 0.92],
]
## 吞一具要敞着口多久。
const _GULP := 1.3

var level := 1: set = _set_level
var fill := 0.0
var working := false
## 会动的部分，按模型名字的后半截找。
var _parts: Dictionary[String, MeshInstance3D] = {}
var _shell := MeshInstance3D.new()
var _oil := MeshInstance3D.new()
var _clock := 0.0
var _shown := 0.0 ## 油面慢慢涨落
var _open := 1.0 ## 口敞开几成，没活的时候一直敞着
var _gulping := 0.0


func _init(at_level := 1) -> void:
	add_child(_shell)
	_oil.mesh = Sculpts.mesh("yard_extractor_oil")
	_oil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_oil)
	level = at_level


## 整台停着的样子拆成零件，写法见 Shapes，给图标和蓝光预览。
static func parts(at_level: int) -> Array:
	var one := Extractor.new(at_level)
	var result: Array = []
	for part: MeshInstance3D in one.get_children():
		if part == one._oil:
			continue
		var box := part.mesh.get_aabb()
		var turn := part.basis.orthonormalized()
		var title := part.mesh.resource_path.get_file().get_basename()
		result.append([part.position + turn * box.get_center(), box.size, Color.WHITE, title, turn])
	one.free()
	return result


## 吞下一具：口子敞开，整台一沉一晃。
func gulp() -> void:
	_gulping = _GULP


func _set_level(to: int) -> void:
	level = clampi(to, 1, 3)
	_shell.mesh = Sculpts.mesh("home_extractor" if level == 1 else "home_extractor_%d" % level)
	for title in _parts:
		_parts[title].queue_free()
	_parts.clear()
	match level:
		1:
			_part("beam", Vector3(0, 1.62, -0.70))
			_part("plate", Vector3.ZERO)
			_part("weight", Vector3.ZERO)
		2:
			_part("wheel", Vector3(-0.14, 1.64, 0.235))
			_part("screw", Vector3(0, 2.05, MOUTH.z))
		3:
			_part("lid", Vector3(-0.42, 1.13, MOUTH.z))
			_part("piston", Vector3(-0.32, 0.83, 0.34))
			_part("piston_b", Vector3(-0.10, 0.83, 0.34))
			_part("needle", Vector3(0.224, 1.44, 0.10))
	_shown = fill
	_move(0.0)


func _part(title: String, at: Vector3) -> void:
	var part := MeshInstance3D.new()
	part.mesh = Sculpts.mesh("yard_extractor_" + title.trim_suffix("_b"))
	part.position = at
	add_child(part)
	_parts[title] = part


func _process(delta: float) -> void:
	_move(delta)


func _move(delta: float) -> void:
	_clock = _clock + delta if working else 0.0
	_gulping = maxf(_gulping - delta, 0.0)
	_open = move_toward(_open, 0.0 if working and _gulping <= 0.0 else 1.0, delta * 2.6)
	_shown = move_toward(_shown, clampf(fill, 0.0, 1.0), delta * 0.35)
	var jar := _JARS[level - 1]
	_oil.visible = _shown > 0.005
	_oil.position = jar[0]
	_oil.scale = Vector3(jar[1], maxf(jar[2] * _shown, 0.001), jar[1])
	# 尸体砸进去那一下整台往下一沉，干活时跟着抖。
	var since := _GULP - _gulping
	var thump := sin(minf(since * 16.0, PI * 3.0)) * exp(-since * 4.0) if _gulping > 0.0 else 0.0
	var shiver := (0.0 if level == 1 else 0.004) * sin(_clock * 47.0) * (1.0 - _open)
	_shell.scale = Vector3(1.0 + 0.02 * thump, 1.0 - 0.03 * thump + shiver * 0.6, 1.0 + 0.02 * thump)
	_shell.position.x = shiver
	var ease_open := smoothstep(0.0, 1.0, _open)
	match level:
		1:
			_press(ease_open)
		2:
			_parts["wheel"].rotation.z -= delta * 7.0 * (1.0 - _open)
			# 拧下去、停一停、再拧上来。
			var down := _down(fposmod(_clock / 3.0, 1.0)) * (1.0 - ease_open)
			_parts["screw"].position.y = 2.05 - 0.36 * down
			_parts["screw"].rotation.y = down * TAU * 4.0
		3:
			_parts["lid"].rotation.z = 1.75 * ease_open + 0.03 * maxf(0.0, sin(_clock * 6.0)) * (1.0 - ease_open)
			for i in 2:
				_parts["piston" if i == 0 else "piston_b"].position.y = 0.83 + 0.07 * sin(_clock * 8.0 + PI * i) * (1.0 - _open)
			_parts["needle"].rotation.x = lerpf(2.2, -2.2, _shown) + 0.05 * sin(_clock * 23.0) * (1.0 - _open)


## 一级：石头坠着压杆往下走，一顿一顿地吱嘎，到底歇一下再抬起来。压盘和石头一直竖直吊着。
func _press(raised: float) -> void:
	var t := fposmod(_clock / STROKE, 1.0)
	var steps := floorf(t / 0.62 * 5.0)
	var part := t / 0.62 * 5.0 - steps
	var down := (steps + smoothstep(0.0, 0.45, part)) / 5.0 if t < 0.62 else 1.0 - smoothstep(0.72, 1.0, t)
	var angle := lerpf(lerpf(0.55, -0.16, down), 0.95, raised)
	var beam := _parts["beam"]
	beam.rotation.x = -angle
	var sway := 0.05 * sin(_clock * 5.0) * (1.0 - raised)
	_parts["plate"].position = beam.transform * Vector3(0, -0.05, 0.44)
	_parts["weight"].position = beam.transform * Vector3(0, -0.05, 1.0)
	_parts["weight"].rotation = Vector3(sway, 0, sway * 0.6)


static func _down(t: float) -> float:
	return smoothstep(0.0, 0.55, t) * (1.0 - smoothstep(0.66, 1.0, t))
