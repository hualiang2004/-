class_name MapPanel
extends Page
## 整屏地图：去过的地方才看得清，没去过的只有路和一片灰。点一下选目的地，车能自己沿路开过去。
## 只负责画和转发点击。

## 让车自动开过去，或者只在方位条上标出来。
signal go_pressed(at: Vector3)
signal pin_pressed(at: Vector3)

const _GROUND: Array[Color] = [
	Color("5d6b58"), Color("6f7a45"), Color("7a6c56"), Color("56666f"), Color("7b7350"), Color("41573f")]
const _UNKNOWN := Color("123349")
const _ROAD := Color("c9bfa6")
const _FADED_ROAD := Color("2d5670")

## 整张地图的边长，米。
static var _span := maxf(WorldMap.bounds().size.x, WorldMap.bounds().size.y)

var card := InfoCard.new()

var _canvas := MapCanvas.new()
var _state: GameState
var _here := Vector3.ZERO
var _heading := 0.0
var _car := Vector3.INF
var _in_car := false
var _chosen := Vector3.INF


## 地图那一块，点一下告诉外面点在哪。
class MapCanvas extends UiTouchable:
	signal tapped(at: Vector2)

	func _init() -> void:
		super()
		add_theme_stylebox_override("panel", StyleBoxEmpty.new())

	func touch_began(_finger: int, at: Vector2) -> void:
		tapped.emit(at)


func _ready() -> void:
	super()
	var row := _columns()
	_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_canvas.draw.connect(_draw_map)
	_canvas.resized.connect(_canvas.queue_redraw)
	_canvas.tapped.connect(func(at: Vector2) -> void:
		Sounds.play("tap", -12.0)
		choose(to_world(_canvas.get_global_transform().affine_inverse() * at)))
	row.add_child(_canvas)
	row.add_child(card)
	card.action_pressed.connect(func(index: int) -> void:
		if index == 0 and _in_car:
			go_pressed.emit(_chosen)
		else:
			_press_pin())


## in_car 是人在能开的车上，可以让它自己开过去。
func open(state: GameState, here: Vector3, heading: float, in_car: bool) -> void:
	_state = state
	_here = here
	_heading = heading
	_in_car = in_car
	_car = state.car_pose.origin if state.build.stage != CarBuild.Stage.PARTS else Vector3.INF
	visible = true
	show_nav("map")
	set_nav_mark("tree", Tech.ready_count(state) > 0)
	choose(state.pin)


## 选中地图上一处。没选时右边写现在的目标。
func choose(at: Vector3) -> void:
	_chosen = at
	var target: Variant = Quests.target(_state)
	card.clear()
	if at == Vector3.INF:
		card.show_head("主线", "现在的目标", Quests.step(_state)["text"], UiTheme.ACCENT_DEEP.darkened(0.25))
		card.show_text("点一下地图，选要去的地方。")
		_canvas.queue_redraw()
		return
	var index := WorldMap.index_at(at)
	var known := _state.seen.has(index)
	var info := ZonePlan.ZONES[WorldMap.biome(index)]
	card.show_head("去过" if known else "没去过", WorldMap.title(index) if known else "没去过的地方", info["note"] if known else "走近了才看得清。",
		_GROUND[WorldMap.biome(index)].lightened(0.1) if known else Color("5f7d8e"))
	var rows: Array = [["离你", "%d 米" % roundi(_flat(at, _here))]]
	if known:
		rows.append(["危险", "★".repeat(info["danger"])])
	card.show_rows(rows)
	var text: String = "特产：" + info["rich"] if known else ""
	if target != null and _flat(target, at) < 60.0:
		text += ("\n" if text != "" else "") + "任务目标在这附近"
	card.show_text(text, Color("ffe3a0"))
	var same := _state.pin != Vector3.INF and _flat(at, _state.pin) < 1.0
	var pin := ["取消标记" if same else "标在方位条上", TouchButton.Look.NORMAL, true]
	card.set_actions([["沿路自动开过去", TouchButton.Look.PRIMARY, true], pin] if _in_car else [[pin[0], TouchButton.Look.NORMAL if same else TouchButton.Look.PRIMARY, true]])
	_canvas.queue_redraw()


func _press_pin() -> void:
	var same := _state.pin != Vector3.INF and _flat(_chosen, _state.pin) < 1.0
	pin_pressed.emit(Vector3.INF if same else _chosen)


func go_button() -> TouchButton:
	return card.action(0)


func pin_button() -> TouchButton:
	return card.action(1 if _in_car else 0)


## 世界里的一点在屏幕上的位置，测试用。
func screen_point(at: Vector3) -> Vector2:
	return _canvas.get_global_transform() * to_map(at)


func to_map(at: Vector3) -> Vector2:
	var space := WorldMap.bounds()
	return _frame().position + (Vector2(at.x, at.z) - space.position) / _span * _frame().size.x


func to_world(at: Vector2) -> Vector3:
	var space := WorldMap.bounds()
	var point := ((at - _frame().position) / _frame().size.x * _span + space.position).clamp(space.position + Vector2.ONE * 6.0, space.end - Vector2.ONE * 6.0)
	return Vector3(point.x, 0, point.y)


## 地图画在画布里的哪一块：正方形，尽量大，居中。
func _frame() -> Rect2:
	var side := minf(_canvas.size.x, _canvas.size.y)
	return Rect2((_canvas.size - Vector2.ONE * side) * 0.5, Vector2.ONE * side)


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


# ---- 画地图 ----

func _draw_map() -> void:
	if _state == null:
		return
	var unit := _frame().size.x / _span
	_canvas.draw_rect(_frame().grow(5.0), UiTheme.INK)
	_canvas.draw_rect(_frame().grow(7.0), UiTheme.BORDER, false, 3.0)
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
			UiTheme.draw_text(_canvas, middle + Vector2(-80, 58), WorldMap.title(index), 25, UiTheme.TEXT, HORIZONTAL_ALIGNMENT_CENTER, 160)
	_mark("home", WorldMap.LANDMARKS["bay"], UiTheme.TAG)
	if _car != Vector3.INF:
		_mark("car", _car, UiTheme.TEXT)
	if not _state.dropped.is_empty():
		_mark("bag", Vector3(_state.dropped["at"][0], 0, _state.dropped["at"][1]), UiTheme.DANGER)
	var target: Variant = Quests.target(_state)
	if target != null:
		_mark("place", target, UiTheme.ACCENT)
	if _state.pin != Vector3.INF:
		_mark("place", _state.pin, UiTheme.GOOD)
	if _chosen != Vector3.INF:
		_canvas.draw_arc(to_map(_chosen), 20.0, 0.0, TAU, 32, UiTheme.GOOD, 3.0, true)
	var at := to_map(_here)
	var arrow := PackedVector2Array()
	for corner: Vector2 in [Vector2(0, -17), Vector2(12, 13), Vector2(0, 6), Vector2(-12, 13)]:
		arrow.append(at + corner.rotated(-_heading))
	_canvas.draw_polyline(arrow + PackedVector2Array([arrow[0], arrow[1]]), UiTheme.INK, 7.0, true)
	_canvas.draw_colored_polygon(arrow, Color.WHITE)


func _mark(glyph: String, at: Vector3, ink: Color) -> void:
	var middle := to_map(at)
	_canvas.draw_circle(middle, 21.0, UiTheme.INK, true, -1.0, true)
	_canvas.draw_circle(middle, 20.0, ink, false, 2.5, true)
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
				_canvas.draw_colored_polygon(PackedVector2Array([at + Vector2(-tall, tall * 0.7), at + Vector2(0, -tall), at + Vector2(tall, tall * 0.7)]), Color("8d8577") if _state.seen.has(index) else Color("35607a"))
