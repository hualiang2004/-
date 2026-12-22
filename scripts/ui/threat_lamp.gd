@tool
class_name ThreatLamp
extends PanelContainer
## 右上角的灾害和威胁警示灯。有威胁时一亮一灭，没有时安静待着。

const _GLYPHS: Dictionary[int, String] = {0: "safe", 1: "zombie", 2: "storm", 3: "raider"}
const _COLORS: Dictionary[int, Color] = {0: UiTheme.DIM, 1: UiTheme.DANGER, 2: UiTheme.WARN, 3: UiTheme.DANGER}

var level := UiData.ThreatLevel.NONE:
	set(value):
		level = value
		if is_node_ready():
			_refresh()


func _ready() -> void:
	_refresh()


func _process(_delta: float) -> void:
	var glow := UiTheme.pulse(7.0)
	var ink := _COLORS[level]
	add_theme_stylebox_override("panel", _box(Color(UiTheme.PANEL.lerp(ink, glow * 0.45), 0.85), ink))


func _refresh() -> void:
	var ink := _COLORS[level]
	$Row/Glyph.glyph = _GLYPHS[level]
	$Row/Glyph.color = ink if level == UiData.ThreatLevel.NONE else UiTheme.TEXT
	$Row/Text.text = UiData.THREAT_NAMES[level]
	$Row/Text.add_theme_color_override("font_color", $Row/Glyph.color)
	add_theme_stylebox_override("panel", _box(UiTheme.PANEL, UiTheme.BORDER))
	set_process(level != UiData.ThreatLevel.NONE and not Engine.is_editor_hint())


static func _box(back: Color, line: Color) -> StyleBoxFlat:
	var style := UiTheme.box(back, line)
	style.set_content_margin_all(6)
	style.content_margin_left = 12
	style.content_margin_right = 14
	return style
