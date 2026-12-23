class_name MapPanel
extends Control
## 整屏地图：去过的地方才看得清，没去过的只有路和一片灰。点一下选目的地，车能自己沿路开过去。
## 只负责画和转发点击。

signal closed
## 让车自动开过去，或者只在方位条上标出来。
signal go_pressed(at: Vector3)
signal pin_pressed(at: Vector3)

const _BACK := Color(0.055, 0.075, 0.094, 0.94)
const _MAP := Rect2(40, 60, 960, 960)
const _SIDE := 1060.0
const _GROUND: Array[Color] = [
	Color("5d6b58"), Color("6f7a45"), Color("7a6c56"), Color("56666f"), Color("7b7350"), Color("41573f")]
const _UNKNOWN := Color("20272d")
const _ROAD := Color("c9bfa6")
const _FADED_ROAD := Color("4b5257")

## 整张地图的边长，米。
static var _span := maxf(WorldMap.bounds().size.x, WorldMap.bounds().size.y)

var _ui := TouchUi.new()
var _body := Control.new()
var _canvas := Control.new()
var _state: GameState
var _here := Vector3.ZERO
var _heading := 0.0
var _car := Vector3.INF
var _in_car := false
var _chosen := Vector3.INF
var _title: Label
var _note: Label
var _go: Label
var _pin: Label
var _close: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	var back := TouchUi.add_panel(self, Control.PRESET_FULL_RECT, Rect2(-300, 0, 600, 0), _BACK, 0)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_body)
	TouchUi.anchor(_body, Control.PRESET_CENTER_TOP, Rect2(-960, 0, 1920, 1080))
	_body.add_child(_canvas)
	TouchUi.anchor(_canvas, Control.PRESET_TOP_LEFT, _MAP)
	_canvas.draw.connect(_draw_map)
	var corner := Control.PRESET_TOP_LEFT
	_title = TouchUi.add_text(_body, corner, Rect2(_SIDE, 150, 780, 70), 52)
	_note = TouchUi.add_text(_body, corner, Rect2(_SIDE, 230, 760, 330), 32)
	_note.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_note.modulate = Color(0.85, 0.89, 0.92)
	_go = _ui.add_button(_body, corner, Rect2(_SIDE, 600, 520, 120), func() -> void: go_pressed.emit(_chosen), 42)
	_pin = _ui.add_button(_body, corner, Rect2(_SIDE, 740, 520, 100), _press_pin, 36)
	_close = _ui.add_button(_body, corner, Rect2(1920 - 40 - 200, 40, 200, 90), closed.emit, 40)
	_close.text = "返回"


func press_at(at: Vector2) -> bool:
	if not visible:
		return false
	if not _ui.press_at(at) and _canvas.get_global_rect().has_point(at):
		choose(to_world((at - _canvas.global_position) / _canvas.get_global_transform().get_scale()))
	return true


## in_car 是人在能开的车上，可以让它自己开过去。
func open(state: GameState, here: Vector3, heading: float, in_car: bool) -> void:
	_state = state
	_here = here
	_heading = heading
	_in_car = in_car
	_car = state.car_pose.origin if state.build.stage != CarBuild.Stage.PARTS else Vector3.INF
	visible = true
	choose(state.pin)


func close() -> void:
	visible = false


## 选中地图上一处。没选时右边写现在的目标。
func choose(at: Vector3) -> void:
	_chosen = at
	var target: Variant = Quests.target(_state)
	if at == Vector3.INF:
		_title.text = "点一下地图，选要去的地方"
		_note.text = "现在的目标：%s" % Quests.step(_state)["text"]
	else:
		var index := WorldMap.index_at(at)
		var known := _state.seen.has(index)
		_title.text = WorldMap.title(index) if known else "没去过的地方"
		var lines: Array[String] = ["离你 %d 米" % roundi(_flat(at, _here))]
		if known:
			var info := ZonePlan.ZONES[WorldMap.biome(index)]
			lines.append("危险 %s    特产：%s" % ["★".repeat(info["danger"]), info["rich"]])
			lines.append(info["note"])
		else:
			lines.append("走近了才看得清。")
		if target != null and _flat(target, at) < 60.0:
			lines.append("任务目标在这附近")
		_note.text = "\n".join(lines)
	TouchUi.set_button(_go, "沿着马路自动开过去" if _in_car and at != Vector3.INF else "")
	var same := at != Vector3.INF and _state.pin != Vector3.INF and _flat(at, _state.pin) < 1.0
	TouchUi.set_button(_pin, "" if at == Vector3.INF else ("取消标记" if same else "标在方位条上"))
	_canvas.queue_redraw()


func _press_pin() -> void:
	var same := _state.pin != Vector3.INF and _flat(_chosen, _state.pin) < 1.0
	pin_pressed.emit(Vector3.INF if same else _chosen)


func go_button() -> Label:
	return _go


func pin_button() -> Label:
	return _pin


## 世界里的一点在屏幕上的位置，测试用。
func screen_point(at: Vector3) -> Vector2:
	return _canvas.get_global_transform() * to_map(at)


func to_map(at: Vector3) -> Vector2:
	var space := WorldMap.bounds()
	return (Vector2(at.x, at.z) - space.position) / _span * _MAP.size.x


func to_world(at: Vector2) -> Vector3:
	var space := WorldMap.bounds()
	var point := (at / _MAP.size.x * _span + space.position).clamp(space.position + Vector2.ONE * 6.0, space.end - Vector2.ONE * 6.0)
	return Vector3(point.x, 0, point.y)


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


# ---- 画地图 ----

func _draw_map() -> void:
	if _state == null:
		return
	var unit := _MAP.size.x / _span
	for index in WorldMap.count():
		var area := WorldMap.area(index)
		var box := Rect2(to_map(Vector3(area.position.x, 0, area.position.y)), area.size * unit)
		var known := _state.seen.has(index)
		var tone := _GROUND[WorldMap.biome(index)] if known else _UNKNOWN
		if known and WorldMap.zone_of(index) >= 0:
			tone = tone.lightened(0.14)
		_canvas.draw_rect(box.grow(-1.0), tone)
	for index in WorldMap.count():
		_draw_ridge(index, unit)
		_draw_road(index, unit)
	for index in WorldMap.count():
		if _state.seen.has(index) and (WorldMap.zone_of(index) >= 0 or index == WorldMap.home_index()):
			var middle := to_map(WorldMap.origin(index))
			UiTheme.draw_text(_canvas, middle + Vector2(-60, 56), WorldMap.title(index), 22, UiTheme.TEXT, HORIZONTAL_ALIGNMENT_CENTER, 120)
	_mark("home", WorldMap.LANDMARKS["bay"], Color("9ad0ff"))
	if _car != Vector3.INF:
		_mark("drive", _car, UiTheme.WARN)
	if not _state.dropped.is_empty():
		_mark("bag", Vector3(_state.dropped["at"][0], 0, _state.dropped["at"][1]), UiTheme.DANGER)
	var target: Variant = Quests.target(_state)
	if target != null:
		_mark("place", target, Color("ffd24a"))
	if _state.pin != Vector3.INF:
		_mark("place", _state.pin, UiTheme.GOOD)
	if _chosen != Vector3.INF:
		_canvas.draw_arc(to_map(_chosen), 20.0, 0.0, TAU, 32, UiTheme.GOOD, 3.0, true)
	var at := to_map(_here)
	var arrow := PackedVector2Array()
	for corner: Vector2 in [Vector2(0, -17), Vector2(12, 13), Vector2(0, 6), Vector2(-12, 13)]:
		arrow.append(at + corner.rotated(-_heading))
	_canvas.draw_colored_polygon(arrow, Color.WHITE)


func _mark(glyph: String, at: Vector3, ink: Color) -> void:
	var middle := to_map(at)
	_canvas.draw_circle(middle, 19.0, Color(0.05, 0.07, 0.09, 0.85))
	UiGlyph.paint(_canvas, glyph, Rect2(middle - Vector2.ONE * 14.0, Vector2.ONE * 28.0), ink)


func _draw_road(index: int, unit: float) -> void:
	var bits := WorldMap.arms(index)
	var ink := _ROAD if _state.seen.has(index) else _FADED_ROAD
	var middle := WorldMap.origin(index)
	if WorldMap.is_bend(bits):
		var turn := Vector3(1.0 if bits & WorldMap.Arm.EAST else -1.0, 0, 1.0 if bits & WorldMap.Arm.SOUTH else -1.0)
		var line := PackedVector2Array([to_map(middle + Vector3(0, 0, turn.z * WorldMap.CELL.y * 0.5))])
		for i in 9:
			var angle := PI * 0.5 * i / 8.0
			line.append(to_map(middle + turn * WorldMap.BEND - Vector3(cos(angle) * turn.x, 0, sin(angle) * turn.z) * WorldMap.BEND))
		line.append(to_map(middle + Vector3(turn.x * WorldMap.CELL.x * 0.5, 0, 0)))
		_canvas.draw_polyline(line, ink, 10.0 * unit, true)
		return
	for arm: int in WorldMap.WAYS:
		if bits & arm:
			var way := Vector2(WorldMap.WAYS[arm]) * WorldMap.CELL * 0.5
			_canvas.draw_line(to_map(middle), to_map(middle + Vector3(way.x, 0, way.y)), ink, 10.0 * unit, true)


func _draw_ridge(index: int, unit: float) -> void:
	var bits := WorldMap.ridge(index)
	var middle := WorldMap.origin(index)
	for arm: int in WorldMap.WAYS:
		if bits & arm:
			var way := Vector2(WorldMap.WAYS[arm]) * WorldMap.CELL * 0.5
			var gap := 0.14 if index == WorldMap.index_of(WorldMap.TUNNEL) else 0.0
			for i in 5:
				var at := to_map(middle + Vector3(way.x, 0, way.y) * lerpf(gap, 1.0, (i + 0.5) / 5.0))
				var tall := 13.0 * unit
				_canvas.draw_colored_polygon(PackedVector2Array([at + Vector2(-tall, tall * 0.7), at + Vector2(0, -tall), at + Vector2(tall, tall * 0.7)]), Color("8d8577") if _state.seen.has(index) else Color("5a5a58"))
