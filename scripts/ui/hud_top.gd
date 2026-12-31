@tool
class_name HudTop
extends Control
## 三个 HUD 共用的上半部分。左上：人物等级、生命、饱食、感染，下面是主线任务和正在攒的东西；右上：菜单、车的等级和耐久、时间。
## 只读 UiData。铺满整个 HUD，自己不接手指，接手指的只有菜单按钮。

const LEFT := 440.0
const RIGHT := 390.0
## “正在攒”出现多久以后淡掉。数字一变又会出来。
const _TRACK_SECONDS := 7.0

var data: UiData
## 右上角的菜单，按钮由 HudBase.set_actions 往里放。
var menu := HBoxContainer.new()
## 一直显示“正在攒”，不淡出。站在车里时打开。
var keep_track := false

var _left := VBoxContainer.new()
var _right := VBoxContainer.new()
var _me := Control.new()
var _hp := _bar(&"hp", Rect2(118, 8, 376, 42))
var _quest := PanelContainer.new()
var _quest_text := Label.new()
var _quest_away := Label.new()
var _side_note := Label.new()
var _track := PanelContainer.new()
var _track_title := Label.new()
var _needs := HBoxContainer.new()
var _supplies := Label.new()
var _car := PanelContainer.new()
var _car_face := Control.new()
var _clock := PanelContainer.new()
var _clock_face := Control.new()
var _track_left := 0.0
## 车刚挨了打：耐久条抖一下、变红，从 1 降到 0。
var _jolt := 0.0
var _last_hull := -1.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_left()
	_build_right()


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or data == null:
		return
	_track_left = maxf(0.0, _track_left - delta)
	var clear := 1.0 if keep_track else clampf(_track_left, 0.0, 1.0)
	_track.visible = data.track_title != "" and clear > 0.0
	_track.modulate.a = clear
	if _jolt > 0.0:
		_jolt = maxf(0.0, _jolt - delta * 2.5)
		_car_face.queue_redraw()


## 让“正在攒”再出来一会儿。
func show_track() -> void:
	_track_left = _TRACK_SECONDS


func objective_label() -> Label:
	return _quest_text


## 左边这一列现在排到多低。支线有两行时会长下来，下面的东西要让开。
func left_bottom() -> float:
	return _left.position.y + _left.get_combined_minimum_size().y


func show_field(field: StringName) -> void:
	match field:
		&"level", &"xp", &"xp_need":
			_me.queue_redraw()
		&"hp_max":
			_hp.most = data.hp_max
		&"objective", &"objective_distance":
			_quest.visible = data.objective != ""
			_quest_text.text = data.objective
			_quest_away.text = "%d 米" % data.objective_distance if data.objective_distance >= 0 else ""
		&"side_note":
			_side_note.text = data.side_note
			_side_note.visible = data.side_note != ""
		&"track_title", &"track_needs":
			_show_needs()
		&"supplies":
			_supplies.text = data.supplies
			_supplies.visible = data.supplies != ""
		&"car_name", &"car_level", &"car_distance", &"hull", &"fuel":
			if field == &"hull":
				if data.hull < _last_hull:
					_jolt = 1.0
				_last_hull = data.hull
			_car.visible = data.car_name != ""
			_car_face.queue_redraw()
		&"clock", &"night":
			_clock.visible = data.clock != ""
			_clock_face.queue_redraw()


func _show_needs() -> void:
	_track_title.text = "正在攒：" + data.track_title
	while _needs.get_child_count() < data.track_needs.size():
		var need := Control.new()
		need.custom_minimum_size = Vector2(124, 48)
		need.mouse_filter = Control.MOUSE_FILTER_IGNORE
		need.draw.connect(_draw_need.bind(need))
		_needs.add_child(need)
	for i in _needs.get_child_count():
		_needs.get_child(i).visible = i < data.track_needs.size()
		_needs.get_child(i).queue_redraw()
	show_track()


func _draw_need(need: Control) -> void:
	if need.get_index() >= data.track_needs.size():
		return
	var row: Array = data.track_needs[need.get_index()]
	if row[0] != null:
		need.draw_texture_rect(row[0], Rect2(0, 0, 48, 48), false)
	var enough: bool = row[1] >= row[2]
	UiTheme.draw_text(need, Vector2(50, 35), str(row[1]), 32, UiTheme.GOOD if enough else UiTheme.BAD_TEXT)
	UiTheme.draw_text(need, Vector2(52 + UiTheme.text_width(need, str(row[1]), 32), 35), "/%d" % row[2], 26, UiTheme.TEXT)


## 螺母里写等级，外圈的亮边是这一级攒了几成经验。
func _draw_me() -> void:
	var middle := Vector2(52, 54)
	UiTheme.draw_nut(_me, middle, 50.0, str(maxi(1, data.level)))
	var share := 1.0 if data.xp_need <= 0 else clampf(float(data.xp) / data.xp_need, 0.0, 1.0)
	var line := PackedVector2Array([middle + Vector2.UP * 50.0])
	for i in 6:
		var part := clampf(share * 6.0 - i, 0.0, 1.0)
		if part > 0.0:
			var from := middle + Vector2.UP.rotated(TAU * i / 6.0) * 50.0
			line.append(from.lerp(middle + Vector2.UP.rotated(TAU * (i + 1) / 6.0) * 50.0, part))
	if line.size() > 1:
		_me.draw_polyline(line, UiTheme.XP, 7.0, true)


func _draw_car() -> void:
	var x := 0.0
	if data.car_level > 0:
		UiTheme.draw_nut(_car_face, Vector2(32, 37), 32.0, str(data.car_level))
		x = 78.0
	var wide := _car_face.size.x - x
	UiTheme.draw_text(_car_face, Vector2(x, 27), data.car_name, 28, UiTheme.TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, 0)
	if data.car_distance >= 0:
		UiTheme.draw_text(_car_face, Vector2(x, 27), "%d 米" % data.car_distance, 28, UiTheme.TAG, HORIZONTAL_ALIGNMENT_RIGHT, wide, 0)
	var pairs: Array[Array] = [["hull", data.hull, Color("3fbf83")], ["fuel", data.fuel, UiTheme.XP]]
	for i in 2:
		var hit := _jolt if i == 0 else 0.0
		var ink: Color = (pairs[i][2] if pairs[i][1] >= 25.0 else UiTheme.DANGER).lerp(UiTheme.DANGER, hit)
		var at := Vector2(x + i * wide * 0.5 + sin(hit * 26.0) * hit * 7.0, 42)
		UiGlyph.paint(_car_face, pairs[i][0], Rect2(at, Vector2(28, 28)), UiTheme.TEXT if pairs[i][1] >= 25.0 else UiTheme.DANGER)
		UiTheme.draw_bar(_car_face, Rect2(at + Vector2(36, 8), Vector2(wide * 0.5 - 50, 13)), pairs[i][1] / 100.0, ink)


func _draw_clock() -> void:
	var right := _clock_face.size.x
	var left := right - UiTheme.text_width(_clock_face, data.clock, 26) - 40.0
	UiGlyph.paint(_clock_face, "night" if data.night else "day", Rect2(left, 2, 30, 30), UiTheme.TAG if data.night else UiTheme.ACCENT)
	UiTheme.draw_text(_clock_face, Vector2(0, 27), data.clock, 26, UiTheme.TEXT, HORIZONTAL_ALIGNMENT_RIGHT, right, 5)


# ---- 搭界面 ----

func _build_left() -> void:
	add_child(_left)
	_left.custom_minimum_size.x = LEFT
	_left.add_theme_constant_override("separation", 10)
	_left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_me.custom_minimum_size = Vector2(496, 112)
	_me.draw.connect(_draw_me)
	_left.add_child(_me)
	_me.add_child(_hp)
	_hp.main = true
	_me.add_child(_bar(&"hunger", Rect2(120, 64, 180, 34)))
	_me.add_child(_bar(&"infection", Rect2(314, 64, 180, 34)))

	_left.add_child(_quest)
	_quest.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_quest.custom_minimum_size.x = LEFT
	_quest.add_theme_stylebox_override("panel", UiTheme.strip())
	var column := _column(_quest)
	var head := HBoxContainer.new()
	column.add_child(head)
	head.add_theme_constant_override("separation", 8)
	_mark(head, "place", UiTheme.ACCENT)
	_label(head, "主线", 25, UiTheme.ACCENT)
	_quest_away.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_quest_away.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_style(_quest_away, 25, UiTheme.ACCENT)
	head.add_child(_quest_away)
	_style(_quest_text, 28, UiTheme.TEXT)
	_quest_text.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_quest_text.custom_minimum_size.x = LEFT - 60.0
	_quest_text.add_theme_constant_override("line_spacing", -4)
	column.add_child(_quest_text)
	_style(_side_note, 24, Color("ffe3a0"))
	_side_note.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_side_note.custom_minimum_size.x = LEFT - 60.0
	column.add_child(_side_note)

	_left.add_child(_track)
	_track.add_theme_stylebox_override("panel", UiTheme.strip(UiTheme.XP))
	column = _column(_track)
	head = HBoxContainer.new()
	column.add_child(head)
	head.add_theme_constant_override("separation", 8)
	_mark(head, "build", UiTheme.TAG)
	_style(_track_title, 25, UiTheme.TAG)
	head.add_child(_track_title)
	column.add_child(_needs)
	_style(_supplies, 22, UiTheme.DIM)
	_left.add_child(_supplies)


func _build_right() -> void:
	add_child(_right)
	_right.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_right.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_right.add_theme_constant_override("separation", 10)
	menu.alignment = BoxContainer.ALIGNMENT_END
	menu.add_theme_constant_override("separation", 8)
	_right.add_child(menu)
	var back := Plate.make(Color(UiTheme.INK, 0.44), Color(UiTheme.INK, 0.78), Plate.Flow.RIGHT).pad(16, 6)
	for pair: Array in [[_car, _car_face, RIGHT - 32.0, 74.0, back, _draw_car],
			[_clock, _clock_face, 200.0, 34.0, Plate.make(Color(UiTheme.INK, 0.0), Color(UiTheme.INK, 0.7), Plate.Flow.RIGHT).pad(16, 4), _draw_clock]]:
		_right.add_child(pair[0])
		pair[0].size_flags_horizontal = Control.SIZE_SHRINK_END
		pair[0].add_theme_stylebox_override("panel", pair[4])
		pair[0].add_child(pair[1])
		pair[1].custom_minimum_size = Vector2(pair[2], pair[3])
		pair[1].draw.connect(pair[5])
	for node: Control in find_children("*", "Control", true, false):
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE


static func _column(parent: Control) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	parent.add_child(column)
	return column


static func _mark(parent: Control, glyph: String, ink: Color) -> void:
	var mark := UiGlyph.new()
	mark.glyph = glyph
	mark.color = ink
	mark.custom_minimum_size = Vector2(28, 28)
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(mark)


static func _label(parent: Control, text: String, font_size: int, ink: Color) -> void:
	var label := Label.new()
	label.text = text
	_style(label, font_size, ink)
	parent.add_child(label)


static func _style(label: Label, font_size: int, ink: Color) -> void:
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", ink)
	label.add_theme_constant_override("outline_size", 6)
	label.add_theme_color_override("font_outline_color", UiTheme.SHADOW)


static func _bar(field: StringName, area: Rect2) -> StatBar:
	var bar := StatBar.new()
	bar.name = String(field).capitalize()
	bar.field = field
	bar.inverted = field == &"infection"
	bar.position = area.position
	bar.size = area.size
	return bar
