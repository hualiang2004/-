class_name MireRoot
extends Node3D
## 菌母从地下钻出来的菌须：脚下的泥先鼓起来，再猛地蹿出来，停一会儿缩回去。只是画面，打没打中归 MireMother 管。

const _TALL := 2.2
const _OUT := 0.10
const _STAY := 0.55
const _BACK := 0.35
const _GLOW := Shapes.GOOD_GLOW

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
	# 泥包裂开几道缝，里面透出黄绿光，雾里也认得出。
	var mud: Array = [[Vector3.ZERO, Vector3(2.4, 0.8, 2.4), Color(0.17, 0.13, 0.09), Shapes.BALL], [Vector3(0, 0.36, 0), Vector3(0.62, 0.16, 0.62), _GLOW, Shapes.BALL]]
	for i in 7:
		var turn := TAU * i / 7.0 + 0.4 * sin(i * 3.1)
		for step in 3:
			var away := 0.36 + step * 0.30
			var bend := turn + (0.22 if step % 2 else -0.10)
			mud.append([Vector3(sin(bend) * away, 0.405 * sqrt(maxf(0.0, 1.0 - pow(away / 1.2, 2.0))), cos(bend) * away), Vector3(0.11 - step * 0.02, 0.10, 0.36), _GLOW, Shapes.SLAB, Vector3(rad_to_deg(atan(away * 0.32)), rad_to_deg(turn), 0)])
	_mound = Shapes.model(mud)
	add_child(_mound)
	# 占位的外形，等美术的 yard_mire_root。
	var parts: Array = [[Vector3(0, _TALL * 0.5, 0), Vector3(0.7, _TALL, 0.7), Color(0.42, 0.44, 0.24), Shapes.CONE]]
	for i in 5:
		parts.append([Vector3(0.2 * cos(i * 2.4), 0.25 + i * 0.32, 0.2 * sin(i * 2.4)), Vector3.ONE * (0.22 - i * 0.025), Shapes.SOUR_GLOW, Shapes.BALL])
	_root = Shapes.model(parts)
	add_child(_root)
	_root.position.y = -_TALL
	_mound.scale = Vector3(0.7, 0.3, 0.7)


func _ready() -> void:
	Sounds.play_at("stomp", position, 6.0, 0.12)


func _process(delta: float) -> void:
	_clock += delta
	if _clock < _wind:
		var share := _clock / _wind
		_mound.scale = Vector3(0.7 + 0.3 * share, 0.3 + 0.7 * share, 0.7 + 0.3 * share)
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
