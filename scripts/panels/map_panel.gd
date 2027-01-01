class_name MapPanel
extends Page
## 整屏地图，照《旷野之息》的排法：地图铺满整屏，拖着走、两指缩放；去过的地方露出等高线地形，没去过的只有深蓝格线上的路和山脊。
## 点一下选目的地，说明直接浮在那个点旁边，车能自己沿路开过去。只负责画和转发点击。

## 让车自动开过去，或者只在方位条上标出来。
signal go_pressed(at: Vector3)
signal pin_pressed(at: Vector3)

## 一米画多大，屏幕高按 1080 算。
const _NEAR := 3.4
const _FAR := 0.8
const _USUAL := 1.75
## 浮着的说明最宽多少。
const _NOTE := 560.0
const _GLOW := Color("7cc4ff")
const _SAND := Color("d8c48c")

## 整张地图的边长，米。
static var _span := maxf(WorldMap.bounds().size.x, WorldMap.bounds().size.y)
## 图标后面那团光。
static var _halo: GradientTexture2D

var _canvas := MapCanvas.new()
var _picture := ColorRect.new()
var _paint := ShaderMaterial.new()
## 浮着的说明：名字、一行小字、一段话、按钮。
var _note := VBoxContainer.new()
var _title_line := Label.new()
var _small := Label.new()
var _words := Label.new()
var _go: TouchButton
var _pin: TouchButton
## 左下角：现在的目标。
var _quest := Label.new()
var _tools := VBoxContainer.new()
var _places: Array[int] = []
var _state: GameState
var _here := Vector3.ZERO
var _heading := 0.0
var _car := Vector3.INF
var _in_car := false
var _chosen := Vector3.INF
## 屏幕正中间是世界里的哪一点，正往哪一点滑过去。
var _middle := Vector2.ZERO
var _goal := Vector2.ZERO
var _zoom := _USUAL
var _zoom_goal := _USUAL


## 整屏的地图。一根手指拖，两根手指缩放，没挪动就松手算点了一下。
class MapCanvas extends UiTouchable:
	signal tapped(at: Vector2)
	signal dragged(step: Vector2)
	signal pinched(scale: float, at: Vector2)

	const _TAP := 16.0

	var _fingers: Dictionary[int, Vector2] = {}
	var _from := Vector2.ZERO
	var _moved := false

	func _init() -> void:
		super()
		add_theme_stylebox_override("panel", StyleBoxEmpty.new())

	func touch_began(finger: int, at: Vector2) -> void:
		_moved = not _fingers.is_empty()
		_from = at
		_fingers[finger] = at

	func touch_moved(finger: int, at: Vector2, _relative: Vector2) -> void:
		if not _fingers.has(finger):
			return
		var before := _fingers[finger]
		_moved = _moved or at.distance_to(_from) > _TAP
		_fingers[finger] = at
		if _fingers.size() == 1:
			if _moved:
				dragged.emit(at - before)
			return
		var other := _fingers[_fingers.keys().filter(func(id: int) -> bool: return id != finger)[0]]
		dragged.emit((at - before) * 0.5)
		pinched.emit(at.distance_to(other) / maxf(1.0, before.distance_to(other)), (at + other) * 0.5)

	func touch_ended(finger: int, cancelled: bool) -> void:
		if _fingers.erase(finger) and _fingers.is_empty() and not _moved and not cancelled:
			tapped.emit(_from)


func _ready() -> void:
	super()
	# 地图垫在顶栏后面，铺满整屏，不用虚化的底。
	_back.visible = false
	add_child(_canvas)
	move_child(_canvas, 1)
	_paint.shader = preload("map.gdshader")
	_paint.set_shader_parameter("ground", load("res://assets/ui/map.webp"))
	_paint.set_shader_parameter("lines", load("res://assets/ui/map_lines.webp"))
	_picture.material = _paint
	_picture.show_behind_parent = true
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.add_child(_picture)
	_canvas.draw.connect(_draw_map)
	_canvas.resized.connect(_place)
	_canvas.tapped.connect(func(at: Vector2) -> void:
		Sounds.play("tap", -12.0)
		choose(to_world(_canvas.get_global_transform().affine_inverse() * at)))
	_canvas.dragged.connect(func(step: Vector2) -> void:
		_middle -= step / _zoom
		_goal = _middle
		_place())
	_canvas.pinched.connect(func(ratio: float, at: Vector2) -> void: _set_zoom(_zoom * ratio, at))
	# 画布是容器，会把孩子撑满，所以中间隔一层。
	var over := Control.new()
	over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.add_child(over)
	over.add_child(_note)
	_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_note.add_theme_constant_override("separation", 6)
	_note.draw.connect(_draw_shade)
	_note.minimum_size_changed.connect(_place_note, CONNECT_DEFERRED)
	for row: Array in [[_title_line, 54, UiTheme.LIT, 12], [_small, 31, Color("cfe8ff"), 9], [_words, 29, _SAND.lightened(0.35), 9]]:
		_style(row[0], row[1], row[2], row[3])
		_note.add_child(row[0])
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 14)
	_note.add_child(row)
	_go = _button(row, "沿路自动开过去", Vector2(292, 84), 33, TouchButton.Shape.BAR, TouchButton.Look.PRIMARY)
	_go.pressed.connect(func() -> void: go_pressed.emit(_chosen))
	_pin = _button(row, "", Vector2(232, 84), 33)
	_pin.pressed.connect(_press_pin)
	var sides := SafeArea.new()
	sides.margin = Vector2(96, 48)
	over.add_child(sides)
	_style(_quest, 32, UiTheme.TEXT, 9)
	sides.add_child(_quest)
	_quest.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_quest.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_quest.autowrap_mode = TextServer.AUTOWRAP_OFF
	sides.add_child(_tools)
	_tools.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tools.add_theme_constant_override("separation", 16)
	for pair: Array in [["place", _go_home], ["up", func() -> void: _step_zoom(1.5)], ["down", func() -> void: _step_zoom(1.0 / 1.5)]]:
		var tool := _button(_tools, "", Vector2(92, 92), 30, TouchButton.Shape.ROUND)
		tool.glyph = {"place": "place", "up": "plus", "down": "minus"}[pair[0]]
		tool.icon_size = 46
		tool.pressed.connect(pair[1])
	_tools.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_tools.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_tools.grow_vertical = Control.GROW_DIRECTION_BEGIN


static func _style(label: Label, font_size: int, ink: Color, edge: int) -> void:
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", ink)
	label.add_theme_constant_override("outline_size", edge)
	label.add_theme_color_override("font_outline_color", Color(0.01, 0.03, 0.07, 0.8))
	label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	label.custom_minimum_size.x = 0


## in_car 是人在能开的车上，可以让它自己开过去。
func open(state: GameState, here: Vector3, heading: float, in_car: bool) -> void:
	_state = state
	_here = here
	_heading = heading
	_in_car = in_car
	_car = state.car_pose.origin if state.build.stage != CarBuild.Stage.PARTS else Vector3.INF
	_places.assign(_named().filter(func(index: int) -> bool: return state.seen.has(index)))
	_places.sort_custom(func(a: int, b: int) -> bool: return _flat(_spot_of(a), here) < _flat(_spot_of(b), here))
	_show_seen()
	visible = true
	show_nav("map")
	show_life(state)
	show_marks(state)
	_quest.text = "现在的目标\n" + "\n".join([Quests.step(state)["text"], state.jobs.line()].filter(func(line: String) -> bool: return line != ""))
	_zoom = _USUAL
	_zoom_goal = _USUAL
	_look_at(here if state.pin == Vector3.INF else state.pin, true)
	choose(state.pin)


## 选中地图上一处，说明浮在旁边。Vector3.INF 是什么都不选。
func choose(at: Vector3) -> void:
	_chosen = at
	_note.visible = at != Vector3.INF
	_canvas.queue_redraw()
	if at == Vector3.INF:
		return
	var target: Variant = Quests.target(_state)
	var index := WorldMap.index_at(at)
	var known := _state.seen.has(index)
	var zone := WorldMap.zone_of(index)
	var info: Dictionary = ZonePlan.ZONES[zone] if zone >= 0 else {}
	_title_line.text = WorldMap.title(index) if known else "没去过的地方"
	var facts: Array[String] = ["%d 米" % roundi(_flat(at, _here))]
	if known:
		if Lands.of(index)["name"] != _title_line.text:
			facts.append(str(Lands.of(index)["name"]))
		if zone >= 0:
			facts.append("危险 " + "★".repeat(info["danger"]))
	_small.text = "    ".join(facts)
	var text: String = ("特产：" + info["rich"] if zone >= 0 else "能找到：" + _finds(index)) if known else "走近了才看得清。"
	for id in _bosses():
		if _flat(Bosses.place(id), at) < 60.0:
			text += "\n" + ("这一带的大家伙已经倒下了" if Bosses.is_down(_state, id) else "这一带有个难对付的大家伙" + ("，疫苗用得上它的" + Bosses.title("blood:" + id) if Bosses.ALL.has(id) else ""))
	if target != null and _flat(target, at) < 60.0:
		text += "\n任务目标在这附近"
	for camp in _camps():
		if _flat(JobSites.gate(camp), at) < 60.0:
			_title_line.text = Raiders.CAMPS[camp]["name"]
			text += "\n住着自己人" + ("，有人想找你帮忙" if _state.jobs.offer(_state, camp) != "" else "")
	for id in _quiet_places():
		if _flat(Nests.pose(id).origin, at) < 60.0:
			_title_line.text = NestRules.ALL[id]["name"]
			text += "\n这一带安静了，可以停车过夜"
	var errand: Variant = _state.jobs.target()
	if errand != null and _flat(errand, at) < 60.0:
		text += "\n接下的活要来这里"
	_words.text = text
	var same := _state.pin != Vector3.INF and _flat(at, _state.pin) < 1.0
	_go.visible = _in_car
	_pin.text = "取消标记" if same else "标在方位条上"
	_pin.look = TouchButton.Look.PRIMARY if not _in_car and not same else TouchButton.Look.NORMAL
	_fit_note()
	# 点在边上，说明会挡住或者出屏，就把地图挪一点。
	var on := to_map(at)
	var room := _canvas.size
	var wanted := on.clamp(Vector2(room.x * 0.14, HEAD + 130.0), Vector2(room.x * 0.62, room.y - 330.0))
	_goal = _middle + (on - wanted) / _zoom
	_place()


## 选中的地方叫什么，测试用。
func title() -> String:
	return _title_line.text if _note.visible else ""


## 野外这一格散着什么，挑最多的三样。树枝、石头和灌木哪里都有，不写。
static func _finds(index: int) -> String:
	var scatter: Dictionary = Lands.of(index)["scatter"].duplicate()
	for common: String in ["branches", "stones", "bush"]:
		scatter.erase(common)
	var kinds := scatter.keys()
	kinds.sort_custom(func(a: String, b: String) -> bool: return scatter[a] > scatter[b])
	return "、".join(kinds.slice(0, 3).map(func(id: String) -> String: return Props.ALL[id]["name"]))


func _bosses() -> Array[String]:
	return Bosses.known(_state)


## 清掉以后住上了自己人的营地。没住上人的不标。
func _camps() -> Array[String]:
	var result: Array[String] = []
	for camp: String in ["toll", "stilts", "yard", "timber"]:
		if _state.flags.has(camp + "_home"):
			result.append(camp)
	return result


## 打掉了的巢穴。没打掉的不标。
func _quiet_places() -> Array[String]:
	return NestRules.ALL.keys().filter(func(id: String) -> bool: return NestRules.is_quiet(_state, id))


func _press_pin() -> void:
	var same := _state.pin != Vector3.INF and _flat(_chosen, _state.pin) < 1.0
	pin_pressed.emit(Vector3.INF if same else _chosen)


func go_button() -> TouchButton:
	return _go


func pin_button() -> TouchButton:
	return _pin


## 把地图挪到看得见这一点，返回它在屏幕上的位置，测试用。
func screen_point(at: Vector3) -> Vector2:
	choose(Vector3.INF)
	_look_at(at, true)
	return _canvas.get_global_transform() * to_map(at)


func places() -> Array[int]:
	return _places


# ---- 挪动和缩放 ----

func to_map(at: Vector3) -> Vector2:
	return _canvas.size * 0.5 + (Vector2(at.x, at.z) - _middle) * _zoom


func to_world(at: Vector2) -> Vector3:
	var space := WorldMap.bounds()
	var point := (_middle + (at - _canvas.size * 0.5) / _zoom).clamp(space.position + Vector2.ONE * 6.0, space.end - Vector2.ONE * 6.0)
	return Vector3(point.x, 0, point.y)


func _look_at(at: Vector3, now := false) -> void:
	_goal = Vector2(at.x, at.z)
	if now:
		_middle = _goal
	_place()


func _go_home() -> void:
	choose(Vector3.INF)
	_look_at(_here)


func _step_zoom(ratio: float) -> void:
	_zoom_goal = clampf(_zoom_goal * ratio, _FAR, _NEAR)


## 缩放时手指底下那一点不动。at 是画布上的位置。
func _set_zoom(value: float, at: Vector2) -> void:
	value = clampf(value, _FAR, _NEAR)
	var hold := at - _canvas.size * 0.5
	_middle += hold / _zoom - hold / value
	_goal = _middle
	_zoom = value
	_zoom_goal = value
	_place()


func _process(delta: float) -> void:
	if not visible or _state == null:
		return
	var ease := 1.0 - exp(-14.0 * delta)
	if not is_equal_approx(_zoom, _zoom_goal):
		_zoom = _zoom_goal if absf(_zoom - _zoom_goal) < 0.004 else lerpf(_zoom, _zoom_goal, ease)
		_place()
	if _middle != _goal:
		_middle = _goal if _middle.distance_to(_goal) * _zoom < 0.5 else _middle.lerp(_goal, ease)
		_place()


## 底图、图标和说明都按现在看的地方摆好。
func _place() -> void:
	var space := WorldMap.bounds()
	_middle = _middle.clamp(space.position, space.end)
	_goal = _goal.clamp(space.position, space.end)
	var wide := _canvas.size / _zoom
	_paint.set_shader_parameter("from", (_middle - wide * 0.5 - space.position) / _span)
	_paint.set_shader_parameter("span", wide / _span)
	_paint.set_shader_parameter("screen", _canvas.size)
	_place_note()
	_canvas.queue_redraw()


func _fit_note() -> void:
	# 按实际的字数定宽，短的不留一大块空。
	var wide := 0.0
	for label: Label in [_title_line, _small, _words]:
		for line in label.text.split("\n"):
			wide = maxf(wide, UiTheme.text_width(label, line, label.get_theme_font_size("font_size")))
	wide = clampf(wide + 6.0, 240.0, _NOTE)
	for label: Label in [_title_line, _small, _words]:
		label.custom_minimum_size.x = wide
		label.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_note.reset_size()


func _place_note() -> void:
	if _chosen != Vector3.INF:
		_note.reset_size()
		_note.position = to_map(_chosen) + Vector2(76, -58)


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


# ---- 画地图 ----

## 哪几格去过，交给底图的着色器。
func _show_seen() -> void:
	var picture := Image.create_empty(WorldMap.SPREAD.x, WorldMap.SPREAD.y, false, Image.FORMAT_L8)
	for index: int in _state.seen:
		picture.set_pixelv(WorldMap.cell(index) - WorldMap.LOW, Color.WHITE)
	_paint.set_shader_parameter("seen", ImageTexture.create_from_image(picture))


func _draw_map() -> void:
	if _state == null:
		return
	for index in _places:
		if index != WorldMap.index_at(_chosen) or _chosen == Vector3.INF:
			UiTheme.draw_text(_canvas, to_map(_spot_of(index)) + Vector2(-200, 74), WorldMap.title(index), 36, _SAND, HORIZONTAL_ALIGNMENT_CENTER, 400, 10)
	for index in _places:
		_mark("home" if index == WorldMap.home_index() else "camp", _spot_of(index), _GLOW)
	for id in _bosses():
		_mark("confirm" if Bosses.is_down(_state, id) else "boss", Bosses.place(id), UiTheme.DIM if Bosses.is_down(_state, id) else Color("ffe14a"))
	var errand: Variant = _state.jobs.target()
	for camp in _camps():
		var gate := JobSites.gate(camp)
		UiTheme.draw_text(_canvas, to_map(gate) + Vector2(-200, 62), Raiders.CAMPS[camp]["name"], 30, _SAND, HORIZONTAL_ALIGNMENT_CENTER, 400, 9)
		# 活就在这座营地时只画活，两个图标不叠在一起。
		if errand != null and _flat(errand, gate) < 1.0:
			continue
		_mark(camp, gate, _GLOW)
		if _state.jobs.offer(_state, camp) != "":
			_draw_dot(to_map(gate) + Vector2(26, -24))
	for id in _quiet_places():
		var at := Nests.pose(id).origin
		UiTheme.draw_text(_canvas, to_map(at) + Vector2(-200, 62), NestRules.ALL[id]["name"], 30, _SAND, HORIZONTAL_ALIGNMENT_CENTER, 400, 9)
		_mark("camp", at, _GLOW)
	if _car != Vector3.INF:
		_mark("car", _car, UiTheme.LIT)
	if not _state.dropped.is_empty():
		_mark("bag", Vector3(_state.dropped["at"][0], 0, _state.dropped["at"][1]), UiTheme.DANGER)
	var target: Variant = Quests.target(_state)
	if target != null:
		_mark("place", target, UiTheme.ACCENT)
	if errand != null:
		_mark("job", errand, UiTheme.LIT)
	if _state.pin != Vector3.INF:
		_mark("place", _state.pin, UiTheme.GOOD)
	_draw_arrow(to_map(_here), -_heading)
	if _chosen != Vector3.INF:
		_draw_corners(to_map(_chosen), 44.0)


## 一个发光的图标。
func _mark(glyph: String, at: Vector3, ink: Color) -> void:
	var middle := to_map(at)
	_draw_glow(middle, 52.0, ink)
	UiGlyph.paint(_canvas, glyph, Rect2(middle - Vector2.ONE * 25.0, Vector2.ONE * 50.0), Color(0.01, 0.03, 0.07, 0.85))
	UiGlyph.paint(_canvas, glyph, Rect2(middle - Vector2.ONE * 21.0, Vector2.ONE * 42.0), ink.lightened(0.35))


## 图标右上角的黄色小菱形，和菜单上“有新东西”的一样：这座营地有活等着人接。
func _draw_dot(middle: Vector2) -> void:
	for pair: Array in [[16.0, UiTheme.INK], [11.0, UiTheme.ACCENT]]:
		_canvas.draw_colored_polygon(TouchButton.diamond(middle, pair[0]), pair[1])


func _draw_glow(middle: Vector2, radius: float, ink: Color) -> void:
	if _halo == null:
		var ramp := Gradient.new()
		ramp.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
		ramp.colors = PackedColorArray([Color(1, 1, 1, 0.62), Color(1, 1, 1, 0.3), Color(1, 1, 1, 0.0)])
		_halo = GradientTexture2D.new()
		_halo.gradient = ramp
		_halo.width = 96
		_halo.height = 96
		_halo.fill = GradientTexture2D.FILL_RADIAL
		_halo.fill_from = Vector2(0.5, 0.5)
		_halo.fill_to = Vector2(1.0, 0.5)
	_canvas.draw_texture_rect(_halo, Rect2(middle - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false, ink)


## 选中的点四角各一个小三角。
func _draw_corners(middle: Vector2, reach: float) -> void:
	_draw_glow(middle, reach * 1.7, Color(_GLOW, 0.8))
	for way: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var at := middle + way * reach
		_canvas.draw_colored_polygon(PackedVector2Array([at, at - Vector2(way.x * 18.0, 0), at - Vector2(0, way.y * 18.0)]), _GLOW.lightened(0.4))
	_canvas.draw_circle(middle, 6.0, UiTheme.LIT, true, -1.0, true)


## 我在哪、朝哪边。
func _draw_arrow(at: Vector2, angle: float) -> void:
	_draw_glow(at, 50.0, UiTheme.ACCENT)
	var arrow := PackedVector2Array()
	for corner: Vector2 in [Vector2(0, -24), Vector2(17, 18), Vector2(0, 9), Vector2(-17, 18)]:
		arrow.append(at + corner.rotated(angle))
	_canvas.draw_polyline(arrow + PackedVector2Array([arrow[0], arrow[1]]), UiTheme.INK, 7.0, true)
	_canvas.draw_colored_polygon(arrow, Color("fff0b0"))


## 说明后面一团很淡的暗影，没有边框。
func _draw_shade() -> void:
	if _halo != null:
		_note.draw_texture_rect(_halo, Rect2(Vector2(-150, -110), _note.size + Vector2(330, 220)), false, Color(0.01, 0.03, 0.07, 1.0))
	_note.draw_line(Vector2(0, 70), Vector2(_note.size.x, 70), Color(_GLOW, 0.5), 2.0)


## 有名字的几处：家、隧道和六个大地方。
static func _named() -> Array[int]:
	var result: Array[int] = [WorldMap.home_index(), WorldMap.index_of(WorldMap.TUNNEL)]
	for zone in WorldMap.ZONE_CELLS.size():
		result.append(WorldMap.zone_index(zone))
	return result


static func _spot_of(index: int) -> Vector3:
	return WorldMap.LANDMARKS["bay"] if index == WorldMap.home_index() else WorldMap.origin(index)
