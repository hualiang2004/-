class_name PitWorks
extends Node3D
## 占矿营地里会动会响的东西：钻机的钻杆、坑边的柴油机、灯泡、吊着的矿石斗。
## 只管样子和声音；什么时候响、砸着谁由 Quarry 管。位置见 RaiderCamps 的 yard。

## 斗从吊着的地方砸到地上要多久。
const FALL := 0.65
## 停之前先低下去这么久，听得出来要停了。
const WIND_DOWN := 0.9
const _SMOKE := Color(0.10, 0.09, 0.08, 0.55)

## 钻机转得多猛，0 是停着。
var power := 0.0
var _on := true
var _clock := 0.0
var _knock := 0.0
var _bit: Node3D
var _bit_at := Vector3.ZERO
var _diesel: MeshInstance3D
var _bulbs: Node3D
var _hook: Node3D
var _floor := Vector3.ZERO
var _roar: AudioStreamPlayer3D
var _hum: AudioStreamPlayer3D
var _smokes: Array[CPUParticles3D] = []


func _init(world: World, bucket_down: bool) -> void:
	var rig := _place(world, "rig")
	_bit = Shapes.add_mesh(self, Sculpts.mesh("yard_rig_bit"))
	_bit.transform = rig * Transform3D(Basis.IDENTITY, Vector3(1.05, 2.9, 0))
	_bit_at = _bit.position
	var diesel := _place(world, "diesel")
	_diesel = Shapes.add_mesh(self, Sculpts.mesh("yard_diesel"))
	_diesel.transform = diesel
	var parts: Array = []
	for lamp in YardSights.LAMPS:
		var at := Vector3(Yard.MIDDLE.x + lamp.x, 0, Yard.MIDDLE.y + lamp.z)
		parts.append([Vector3(at.x, world.height(at) + 3.7, at.z) - diesel.origin, Vector3(0.24, 0.26, 0.24), Shapes.EYE_GLOW, Shapes.BALL])
	_bulbs = Shapes.model(parts)
	_bulbs.position = diesel.origin
	add_child(_bulbs)
	_floor = _place(world, "bucket").origin
	if bucket_down:
		_spill()
	else:
		_hook = Shapes.add_mesh(self, Sculpts.mesh("yard_ore_bucket"))
		_hook.transform = _place(world, "crane") * Transform3D(Basis.IDENTITY, Vector3(3.0, 3.35, 0))
	_roar = _loop(rig.origin + Vector3.UP * 1.5, 0.82, 2.0)
	_hum = _loop(diesel.origin + Vector3.UP, 0.55, -8.0)
	for at: Vector3 in [rig * Vector3(-1.23, 2.5, -0.25), diesel * Vector3(-0.32, 1.8, -0.44)]:
		var smoke := Dread.plume(_SMOKE, 14, 2.2, 0.9)
		smoke.position = at
		add_child(smoke)
		_smokes.append(smoke)


## 机关所在的地方，高低照地面。
static func _place(world: World, kind: String) -> Transform3D:
	var spot := RaiderCamps.points("yard", kind)[0]
	spot.origin.y = world.height(spot.origin)
	return spot


func _loop(at: Vector3, pitch: float, volume: float) -> AudioStreamPlayer3D:
	var stream: AudioStreamWAV = preload("res://assets/sounds/engine.wav").duplicate()
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
	var voice := AudioStreamPlayer3D.new()
	voice.stream = stream
	voice.pitch_scale = pitch
	voice.volume_db = volume
	voice.unit_size = 12.0
	voice.max_distance = 95.0
	voice.bus = "Outside"
	add_child(voice)
	voice.position = at
	return voice


## on 是柴油机开着，drilling 是钻机这会儿在钻。
func run(on: bool, drilling: bool, delta: float) -> void:
	if on != _on:
		_on = on
		_diesel.mesh = Sculpts.mesh("yard_diesel" if on else "yard_diesel_off")
		_bulbs.visible = on
	power = move_toward(power, 1.0 if drilling else 0.0, delta / WIND_DOWN)
	_clock += delta * power
	_bit.rotation.y = _clock * 9.0
	_bit.position.y = _bit_at.y - 0.25 + 0.25 * cos(_clock * 2.6)
	if _hook != null:
		var sway := sin(Time.get_ticks_msec() * 0.0009) * 0.05
		_hook.rotation.z = sway
	_smokes[0].emitting = power > 0.3
	_smokes[1].emitting = on
	_keep(_roar, power > 0.02)
	_roar.pitch_scale = lerpf(0.40, 0.82, power)
	_roar.volume_db = lerpf(-22.0, 2.0, sqrt(power))
	_keep(_hum, on)
	_knock -= delta * power
	if power > 0.8 and _knock <= 0.0:
		_knock = 0.62
		Sounds.play_at("clank", _bit_at + Vector3.DOWN * 2.6, -6.0, 0.2)


func _keep(voice: AudioStreamPlayer3D, playing: bool) -> void:
	if playing != voice.playing and voice.is_inside_tree():
		voice.playing = playing


## 灯泡亮不亮，验收用。
func is_lit() -> bool:
	return _bulbs.visible


## 绳子断了，斗砸下来，落地时叫 landed。
func fall(landed: Callable) -> void:
	if _hook == null:
		return
	var hook := _hook
	_hook = null
	var tween := hook.create_tween()
	tween.tween_property(hook, "position:y", _floor.y + 2.2, FALL).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void:
		hook.queue_free()
		_spill()
		landed.call())


func _spill() -> void:
	var heap := Shapes.add_mesh(self, Sculpts.mesh("yard_ore_spill"))
	heap.position = _floor
