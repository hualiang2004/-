@tool
class_name BossBar
extends Control
## 首领的大血条：左边头像，金边，十格刻度，写着当前和总血量。掉血时红的一下子退到位，后面一层浅色的慢慢追上来，看得清这一下掉了多少。
## 只负责画，血量和头像由外面给。

const SPACE := Vector2(940, 130)
const _FACE := Vector2(64, 66)
const _RADIUS := 60.0
const _BAR := Rect2(118, 54, 810, 40)
const _LEAN := 14.0
const _GOLD := Color("ffd766")
const _GOLD_DEEP := Color("a86c12")
const _BRIGHT := Color("fff83a")
const _LOST := Color("ffe7ae")
## 挨完打等这么久，后面那层才开始追；每秒至少追上总血量的几成。
const _HOLD := 0.45
const _CHASE := 0.12
## 打完以后空血条再留一会儿。
const _LINGER := 1.1

## 正露着破绽：外框变成一闪一闪的亮黄，叫人赶紧上。
var exposed := false
var _name := ""
var _face: Texture2D
var _now := 0.0
var _most := 1.0
## 后面那层停在多少血。
var _trail := 0.0
var _hold := 0.0
var _jolt := 0.0
var _shown := 0.0
var _open := false
var _linger := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = SPACE
	size = SPACE
	visible = false


## 换上一个新对手。
func open(title: String, face: Texture2D, now: float, most: float) -> void:
	_name = title
	_face = face
	_most = maxf(1.0, most)
	_now = clampf(now, 0.0, _most)
	_trail = _now
	_hold = 0.0
	_linger = 0.0
	exposed = false
	_open = true
	visible = true


## 每帧告诉它现在多少血。
func set_health(now: float) -> void:
	now = clampf(now, 0.0, _most)
	if now < _now:
		_hold = _HOLD
		_jolt = minf(1.0, _jolt + 0.35 + (_now - now) / _most * 6.0)
	elif now > _now:
		_trail = maxf(_trail, now)
	_now = now


## 收起来。beaten 是打赢了，血条先空着停一会儿。
func close(beaten := false) -> void:
	if not _open:
		return
	_open = false
	exposed = false
	if beaten:
		set_health(0.0)
		_linger = _LINGER


func is_open() -> bool:
	return _open


## 后面那层还比真实血量多多少。
func lost() -> float:
	return maxf(0.0, _trail - _now)


func _process(delta: float) -> void:
	if not visible or Engine.is_editor_hint():
		return
	_hold -= delta
	if _hold <= 0.0:
		_trail = move_toward(_trail, _now, delta * maxf(_most * _CHASE, lost() * 4.0))
	_jolt = move_toward(_jolt, 0.0, delta * 4.0)
	_linger -= delta
	_shown = move_toward(_shown, 1.0 if _open or _linger > 0.0 else 0.0, delta * 4.0)
	if _shown <= 0.0:
		visible = false
	queue_redraw()


func _draw() -> void:
	var ease_in := 1.0 - pow(1.0 - _shown, 3.0)
	modulate.a = ease_in
	var sway := sin(Time.get_ticks_msec() * 0.09) * 7.0 * _jolt * _jolt if Comfort.shaking else 0.0
	draw_set_transform(Vector2(sway, (ease_in - 1.0) * 60.0))
	if exposed:
		_draw_glow()
	_draw_bar()
	_draw_face()
	UiTheme.draw_text(self, Vector2(140, 40), _name, 34, UiTheme.TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, 8)
	if lost() >= 1.0:
		UiTheme.draw_text(self, Vector2(_BAR.position.x, 40), "-%d" % ceili(lost()), 36, _LOST, HORIZONTAL_ALIGNMENT_RIGHT, _BAR.size.x - 18, 8)
	UiTheme.draw_text(self, Vector2(_BAR.position.x, _BAR.position.y + 31), "%d / %d" % [ceili(_now), roundi(_most)], 30, UiTheme.TEXT, HORIZONTAL_ALIGNMENT_CENTER, _BAR.size.x, 8)


func _draw_glow() -> void:
	var beat := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.018)
	draw_colored_polygon(UiTheme.slab(_BAR.grow(16.0 + 5.0 * beat), _LEAN + 8.0), Color(_BRIGHT, 0.55 + 0.35 * beat))
	draw_colored_polygon(_hexagon(_RADIUS + 11.0 + 3.0 * beat), _BRIGHT)


func _draw_bar() -> void:
	# 金边：外面一圈深的，里面一圈亮的，再是深色底。
	draw_colored_polygon(UiTheme.slab(_BAR.grow(9.0), _LEAN + 4.0), Color(UiTheme.INK, 0.86))
	var edge := UiTheme.slab(_BAR.grow(7.0), _LEAN + 3.0)
	draw_polygon(edge, PackedColorArray([_BRIGHT, _BRIGHT, _BRIGHT, _BRIGHT] if exposed else [_GOLD, _GOLD, _GOLD_DEEP, _GOLD_DEEP]))
	draw_colored_polygon(UiTheme.slab(_BAR.grow(2.0), _LEAN), UiTheme.INK)
	if _trail > _now:
		_draw_fill(_trail / _most, _LOST, _LOST.darkened(0.12))
	if _now > 0.0:
		_draw_fill(_now / _most, Color("ff7a5c"), Color("b9202a"))
		# 上沿一道亮光。
		var shine := Rect2(_BAR.position + Vector2(_LEAN, 4), Vector2(maxf(0.0, _BAR.size.x * _now / _most - _LEAN * 2.0), 6))
		draw_rect(shine, Color(1, 1, 1, 0.22))
	for i in range(1, 10):
		var x := _BAR.position.x + _BAR.size.x * i / 10.0
		var tall := _BAR.size.y * (0.62 if i == 5 else 0.36)
		draw_line(Vector2(x - _LEAN * 0.5 * (1.0 - tall / _BAR.size.y), _BAR.end.y - tall), Vector2(x - _LEAN * 0.5, _BAR.end.y), Color(UiTheme.INK, 0.75), 3.0)


func _draw_fill(share: float, above: Color, below: Color) -> void:
	var area := Rect2(_BAR.position, Vector2(maxf(_LEAN * 2.0 + 2.0, _BAR.size.x * share), _BAR.size.y))
	draw_polygon(UiTheme.slab(area, _LEAN), PackedColorArray([above, above, below, below]))


func _draw_face() -> void:
	draw_colored_polygon(_hexagon(_RADIUS + 5.0), UiTheme.INK)
	draw_polygon(_hexagon(_RADIUS), PackedColorArray([_GOLD, _GOLD, _GOLD_DEEP, _GOLD_DEEP, _GOLD_DEEP, _GOLD]))
	var inner := _hexagon(_RADIUS - 6.0)
	draw_polygon(inner, PackedColorArray([Color("d9604a"), Color("a83a34"), Color("5a1620"), Color("3a0f18"), Color("5a1620"), Color("a83a34")]))
	if _face == null:
		UiGlyph.paint(self, "boss", Rect2(_FACE - Vector2.ONE * 34.0, Vector2.ONE * 68.0), UiTheme.TEXT)
		return
	var spots := PackedVector2Array()
	for point in inner:
		spots.append((point - _FACE) / (_RADIUS - 6.0) * 0.5 + Vector2(0.5, 0.5))
	draw_colored_polygon(inner, Color.WHITE, spots, _face)


static func _hexagon(radius: float) -> PackedVector2Array:
	var result := PackedVector2Array()
	for i in 6:
		result.append(_FACE + Vector2.UP.rotated(TAU * i / 6.0) * radius)
	return result
