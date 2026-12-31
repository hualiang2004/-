@tool
class_name SkillKey
extends TouchButton
## 技能键。冷却时图标换成还剩几秒，外面一圈慢慢转满；生效时那一圈是绿的，往回收。
## 暗着也按得下去，由外面说为什么不能用。

const _RING := 6.0

## 转了几成，0 是不画。
var _ratio := 0.0
var _count := ""
var _note := ""
var _running := false
var _waiting := false
## 刚好的那一下，圈亮一亮，从 1 到 0。
var _flash := 0.0


func _ready() -> void:
	super()
	set_process(false)


func _process(delta: float) -> void:
	_flash = maxf(0.0, _flash - delta * 2.5)
	queue_redraw()
	if _flash <= 0.0:
		set_process(false)


func show_skill(skill: UiSkill) -> void:
	glyph = skill.id
	text = skill.title
	var running := skill.running > 0.0
	var waiting := skill.left > 0.0 and not running
	if _waiting and not waiting and not running:
		_flash = 1.0
		set_process(true)
	_waiting = waiting
	tint = UiTheme.GOOD if running else (UiTheme.TEXT if skill.usable and not waiting else Color(UiTheme.TEXT, 0.42))
	# 分成一格一格的才重画，不用每帧都画。
	var ratio := 0.0
	if running:
		ratio = skill.running / maxf(0.01, skill.seconds)
	elif waiting:
		ratio = 1.0 - skill.left / maxf(0.01, skill.wait)
	ratio = snappedf(clampf(ratio, 0.0, 1.0), 0.005)
	var count := _seconds(skill.running if running else (skill.left if waiting else 0.0))
	var note := skill.note if not (running or waiting) else ""
	if ratio == _ratio and count == _count and note == _note and running == _running:
		return
	_ratio = ratio
	_count = count
	_note = note
	_running = running
	# 图标让给数字，位置还占着，字不会跳。
	_mark.self_modulate.a = 1.0 if count == "" else 0.0
	queue_redraw()


## 一分钟以内写秒数，再长写成 4:52。
static func _seconds(left: float) -> String:
	if left <= 0.0:
		return ""
	var whole := ceili(left)
	return str(whole) if whole < 60 else "%d:%02d" % [whole / 60, whole % 60]


func _draw() -> void:
	super()
	var middle := size * 0.5
	var radius := minf(size.x, size.y) * 0.5 - _RING * 0.5
	if _count != "":
		var ink := UiTheme.GOOD if _running else UiTheme.LIT
		draw_arc(middle, radius, -PI * 0.5, -PI * 0.5 + TAU * _ratio, 64, ink, _RING, true)
		UiTheme.draw_text(self, Vector2(0, middle.y + 6.0), _count, 40 if _count.length() < 4 else 34, ink, HORIZONTAL_ALIGNMENT_CENTER, size.x, 0)
	if _flash > 0.0:
		draw_circle(middle, radius, Color(UiTheme.LIT, 0.35 * _flash))
		draw_arc(middle, radius + 10.0 * (1.0 - _flash), 0.0, TAU, 64, Color(UiTheme.LIT, _flash), _RING, true)
	if _note != "":
		UiTheme.draw_text(self, Vector2(-40, -9), _note, 22, UiTheme.DIM, HORIZONTAL_ALIGNMENT_CENTER, size.x + 80.0)
