class_name Sounds
extends Node
## 所有声音。音效文件由 tools/make_sounds.py 合成。用法：Sounds.play("hit")。

const _VOICES := 10

static var _instance: Sounds

var _voices: Array[AudioStreamPlayer] = []
var _next := 0
var _loops: Dictionary[String, AudioStreamPlayer] = {}
var _streams: Dictionary[String, AudioStream] = {}
## 同一种声音不在同一瞬间叠很多层。
var _last_played: Dictionary[String, int] = {}


func _ready() -> void:
	_instance = self
	for i in _VOICES:
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		_voices.append(voice)
	for key: String in ["music", "wind", "night", "engine"]:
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
		var player := _instance._loops[key]
		if levels.has(key) and not player.playing:
			player.play()
		var tween := _instance.create_tween()
		tween.tween_property(player, "volume_db", levels.get(key, -60.0), 1.2)


static func buzz(milliseconds: int) -> void:
	if OS.has_feature("mobile"):
		Input.vibrate_handheld(milliseconds)


func _play(key: String, volume: float, vary: float) -> void:
	var now := Time.get_ticks_msec()
	if now - _last_played.get(key, -1000) < 40:
		return
	_last_played[key] = now
	var voice := _voices[_next]
	_next = (_next + 1) % _VOICES
	voice.stream = _stream(key)
	voice.volume_db = volume
	voice.pitch_scale = randf_range(1.0 - vary, 1.0 + vary)
	voice.play()


func _stream(key: String) -> AudioStream:
	if not _streams.has(key):
		_streams[key] = load("res://assets/sounds/%s.wav" % key)
	return _streams[key]
