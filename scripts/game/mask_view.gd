class_name MaskView
extends CanvasLayer
## 人在毒雾里的感觉：戴着面罩时听得见自己喘气，罐子快空了越喘越急、镜片边上起雾；没戴面罩就咳。不写字，不加条。

const _SHADER := preload("res://scripts/shaders/mask.gdshader")
const _FOGGED := Color(0.90, 0.95, 0.93)
const _SICKLY := Color(0.24, 0.30, 0.06)

var _glass := ColorRect.new()
var _paint := ShaderMaterial.new()
var _left := 0.0
var _breath := 0.0
var _shown := 0.0
var _choke := 0.0


func _ready() -> void:
	# 在三维画面上面，在界面下面。
	layer = -1
	_paint.shader = _SHADER
	var noise := FastNoiseLite.new()
	noise.frequency = 0.02
	var cloud := NoiseTexture2D.new()
	cloud.noise = noise
	cloud.seamless = true
	_paint.set_shader_parameter("grain", cloud)
	_glass.material = _paint
	_glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glass.visible = false
	add_child(_glass)
	_glass.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## thick 是这儿的雾多浓，strain 是罐子空到什么地步，choking 是正往肺里吸。
func tick(delta: float, thick: float, strain: float, masked: bool, choking: bool) -> void:
	var foggy := thick >= Miasma.FAINT
	_choke = move_toward(_choke, thick if choking and not masked else 0.0, delta * 0.5)
	_shown = move_toward(_shown, strain, delta * 0.4)
	_breath = move_toward(_breath, 0.0, delta * 0.9)
	_left -= delta
	if foggy and masked and _left <= 0.0:
		_left = lerpf(3.4, 1.25, strain)
		_breath = 1.0
		Sounds.play("breath", lerpf(-19.0, -4.0, strain), 0.05)
	elif choking and not masked and _left <= 0.0:
		_left = lerpf(6.0, 2.6, thick)
		_breath = 1.0
		Sounds.play("cough", lerpf(-14.0, -7.0, thick), 0.12)
	var much := maxf(_shown, _choke * 0.55)
	_glass.visible = much > 0.01
	if _glass.visible:
		_paint.set_shader_parameter("strain", much)
		_paint.set_shader_parameter("breath", _breath)
		_paint.set_shader_parameter("tone", _SICKLY if _choke * 0.55 > _shown else _FOGGED)
