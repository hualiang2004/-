class_name MireRoot
extends Node3D
## 菌母从地下钻出来的菌须：脚下的泥先鼓起来，再猛地蹿出来，停一会儿缩回去。只是画面，打没打中归 MireMother 管。

const _TALL := 2.2
const _OUT := 0.10
const _STAY := 0.55
const _BACK := 0.35

var _effects: Effects
var _wind := 0.9
var _clock := 0.0
var _mound: Node3D
var _root: Node3D
var _burst := false


func _init(effects: Effects, at: Vector3, seconds: float) -> void:
	_effects = effects
	position = at
	_wind = seconds
	_mound = Shapes.model([[Vector3.ZERO, Vector3(2.4, 0.8, 2.4), Color(0.25, 0.21, 0.15), Shapes.BALL]])
	add_child(_mound)
	# 占位的外形，等美术的 yard_mire_root。
	var parts: Array = [[Vector3(0, _TALL * 0.5, 0), Vector3(0.7, _TALL, 0.7), Color(0.42, 0.44, 0.24), Shapes.CONE]]
	for i in 5:
		parts.append([Vector3(0.2 * cos(i * 2.4), 0.25 + i * 0.32, 0.2 * sin(i * 2.4)), Vector3.ONE * (0.22 - i * 0.025), Shapes.SOUR_GLOW, Shapes.BALL])
	_root = Shapes.model(parts)
	add_child(_root)
	_root.position.y = -_TALL
	_mound.scale = Vector3(1, 0.05, 1)


func _process(delta: float) -> void:
	_clock += delta
	if _clock < _wind:
		var share := _clock / _wind
		_mound.scale = Vector3(0.7 + 0.3 * share, 0.05 + 0.95 * share, 0.7 + 0.3 * share)
		if fmod(_clock, 0.18) < delta:
			_effects.burst(position + Vector3.UP * 0.2, Color(0.35, 0.29, 0.20), 4, 0.1)
		return
	if not _burst:
		_burst = true
		Sounds.play_at("car_hit", position, 4.0)
		_effects.ring(position, 1.5, Shapes.SOUR_GLOW)
		_effects.burst(position + Vector3.UP * 0.4, Color(0.35, 0.29, 0.20), 12, 0.15)
	var after := _clock - _wind
	var out := minf(1.0, after / _OUT) * (1.0 - clampf((after - _OUT - _STAY) / _BACK, 0.0, 1.0))
	_root.position.y = -_TALL * (1.0 - out)
	_mound.scale = Vector3(1, maxf(0.05, 1.0 - after / (_OUT + _STAY + _BACK)), 1)
	if after > _OUT + _STAY + _BACK:
		queue_free()
