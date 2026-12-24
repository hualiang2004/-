class_name Sounds
extends Node
## 所有声音。合成的音效出自 tools/make_sounds.py，录音出自 tools/mix_sounds.py。用法：Sounds.play("hit")。

const _VOICES := 10

static var _instance: Sounds

var _voices: Array[AudioStreamPlayer] = []
var _next := 0
var _loops: Dictionary[String, AudioStreamPlayer] = {}
## 有方向的声音，和每条背景声现在要多响、正在淡变的动画。
var _spots: Array[AudioStreamPlayer3D] = []
var _next_spot := 0
var _targets: Dictionary[String, float] = {}
var _fades: Dictionary[String, Tween] = {}
var _streams: Dictionary[String, AudioStream] = {}
## 同一种声音不在同一瞬间叠很多层。
var _last_played: Dictionary[String, int] = {}


func _ready() -> void:
	_instance = self
	for i in _VOICES:
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		_voices.append(voice)
		var spot := AudioStreamPlayer3D.new()
		spot.unit_size = 14.0
		spot.max_distance = 110.0
		add_child(spot)
		_spots.append(spot)
	for key: String in ["music", "wind", "night", "crickets", "engine"]:
		var stream: AudioStreamWAV = _stream(key).duplicate()
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
		var player := AudioStreamPlayer.new()
		player.stream = stream
		player.volume_db = -60.0
		add_child(player)
		_loops[key] = player


func _exit_tree() -> void:
	if _instance == self:
		_instance = null


## volume 是分贝，0 是原始音量；音调每次略有不同。
static func play(key: String, volume := 0.0, vary := 0.08) -> void:
	if _instance != null:
		_instance._play(key, volume, vary)


## 背景声淡入淡出，没列出来的都关掉。例如 {"music": -8.0, "night": -4.0}。
static func ambience(levels: Dictionary) -> void:
	if _instance == null:
		return
	for key in _instance._loops:
		fade(key, levels.get(key, -60.0))


## 只调一条背景声，-60 是关掉。
static func fade(key: String, volume: float) -> void:
	if _instance == null or _instance._targets.get(key, -60.0) == volume:
		return
	_instance._targets[key] = volume
	var player := _instance._loops[key]
	if not player.playing:
		player.play()
	if _instance._fades.has(key):
		_instance._fades[key].kill()
	_instance._fades[key] = _instance.create_tween()
	_instance._fades[key].tween_property(player, "volume_db", volume, 1.2)


## 从世界里的一个地方传来，听得出在哪边、多远。
static func play_at(key: String, at: Vector3, volume := 0.0, vary := 0.08) -> void:
	if _instance == null or _instance._is_repeat(key):
		return
	var spot := _instance._spots[_instance._next_spot]
	_instance._next_spot = (_instance._next_spot + 1) % _VOICES
	spot.stream = _instance._stream(key)
	spot.volume_db = volume
	spot.pitch_scale = randf_range(1.0 - vary, 1.0 + vary)
	spot.position = at
	spot.play()


static func buzz(milliseconds: int) -> void:
	if OS.has_feature("mobile"):
		Input.vibrate_handheld(milliseconds)


func _play(key: String, volume: float, vary: float) -> void:
	if _is_repeat(key):
		return
	var voice := _voices[_next]
	_next = (_next + 1) % _VOICES
	voice.stream = _stream(key)
	voice.volume_db = volume
	voice.pitch_scale = randf_range(1.0 - vary, 1.0 + vary)
	voice.play()


func _is_repeat(key: String) -> bool:
	var now := Time.get_ticks_msec()
	if now - _last_played.get(key, -1000) < 40:
		return true
	_last_played[key] = now
	return false


func _stream(key: String) -> AudioStream:
	if not _streams.has(key):
		_streams[key] = load("res://assets/sounds/%s.wav" % key)
	return _streams[key]
