class_name Sounds
extends Node
## 所有声音。合成的音效出自 tools/make_sounds.py，录音出自 tools/mix_sounds.py。用法：Sounds.play("hit")。

const _VOICES := 10
## 外面的声音走单独一路，人在车里时隔着车壁变闷。
const _OUTSIDE := "Outside"
const _OPEN := 20000.0
const _MUFFLED := 620.0
## 雨和炉火由下面几个函数管，不归 ambience 管。
const _OWN: Array[String] = ["rain", "roof", "fire"]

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
var _muffle := AudioEffectLowPassFilter.new()
var _muffling: Tween
static var _inside := false
static var _raining := 0.0
static var _burning := false


func _ready() -> void:
	_instance = self
	if AudioServer.get_bus_index(_OUTSIDE) < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, _OUTSIDE)
	var bus := AudioServer.get_bus_index(_OUTSIDE)
	while AudioServer.get_bus_effect_count(bus) > 0:
		AudioServer.remove_bus_effect(bus, 0)
	_muffle.cutoff_hz = _OPEN
	AudioServer.add_bus_effect(bus, _muffle)
	for i in _VOICES:
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		_voices.append(voice)
		var spot := AudioStreamPlayer3D.new()
		spot.unit_size = 14.0
		spot.max_distance = 110.0
		spot.bus = _OUTSIDE
		add_child(spot)
		_spots.append(spot)
	for key: String in ["music", "wind", "night", "crickets", "engine"] + _OWN:
		var stream := _stream(key).duplicate()
		if stream is AudioStreamWAV:
			stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
			stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
		else:
			(stream as AudioStreamOggVorbis).loop = true
		var player := AudioStreamPlayer.new()
		player.stream = stream
		player.volume_db = -60.0
		player.bus = _OUTSIDE if key in ["wind", "night", "crickets", "rain"] else &"Master"
		add_child(player)
		_loops[key] = player
	_settle()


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
		if not key in _OWN:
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


## 人进了车里还是在外面。进去以后外面的声音发闷，雨打在铁皮车顶上。
static func shut_in(inside: bool) -> void:
	if inside != _inside:
		_inside = inside
		_settle()


## 雨下多大，0 到 1。
static func rain(share: float) -> void:
	if absf(share - _raining) > 0.1 or (share == 0.0) != (_raining == 0.0):
		_raining = share
		_settle()


## 车里有没有生着炉子。
static func hearth(burning: bool) -> void:
	if burning != _burning:
		_burning = burning
		_settle()


static func _settle() -> void:
	if _instance == null:
		return
	var wet := linear_to_db(maxf(_raining, 0.001))
	fade("rain", -60.0 if _raining <= 0.0 else -9.0 + wet)
	fade("roof", -60.0 if _raining <= 0.0 or not _inside else -11.0 + wet)
	fade("fire", -15.0 if _burning and _inside else -60.0)
	if _instance._muffling != null:
		_instance._muffling.kill()
	_instance._muffling = _instance.create_tween()
	_instance._muffling.tween_property(_instance._muffle, "cutoff_hz", _MUFFLED if _inside else _OPEN, 0.5).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT if _inside else Tween.EASE_IN)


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
		var path := "res://assets/sounds/%s.wav" % key
		_streams[key] = load(path if ResourceLoader.exists(path) else path.replace(".wav", ".ogg"))
	return _streams[key]
