class_name MapPanel
extends Page
## 整屏地图：去过的地方才看得清，没去过的只有路和一片灰。点一下选目的地，车能自己沿路开过去。
## 只负责画和转发点击。

## 让车自动开过去，或者只在方位条上标出来。
signal go_pressed(at: Vector3)
signal pin_pressed(at: Vector3)

const _WATER := Color("2f7fa8")
const _SHORE := Color("7cc4e0")
## 水面那张图一个像素几米。
const _GRAIN := 3.0
const _UNKNOWN := Color("123349")
const _ROAD := Color("c9bfa6")
const _FADED_ROAD := Color("2d5670")

## 整张地图的边长，米。
static var _span := maxf(WorldMap.bounds().size.x, WorldMap.bounds().size.y)

static var _water: Texture2D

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
	var zone := WorldMap.zone_of(index)
	var info: Dictionary = ZonePlan.ZONES[zone] if zone >= 0 else {}
	var note: String = info.get("note", "你从这里出发。" if index == WorldMap.home_index() else "野外，没有几间房子。")
	card.show_head("去过 · " + str(Lands.of(index)["name"]) if known else "没去过", WorldMap.title(index) if known else "没去过的地方", note if known else "走近了才看得清。",
		_ground(index).lightened(0.1) if known else Color("5f7d8e"))
	var rows: Array = [["离你", "%d 米" % roundi(_flat(at, _here))]]
	if known and zone >= 0:
		rows.append(["危险", "★".repeat(info["danger"])])
	card.show_rows(rows)
	var text: String = ("特产：" + info["rich"] if zone >= 0 else "能找到：" + _finds(index)) if known else ""
	for id in _bosses():
		if _flat(Bosses.place(id), at) < 60.0:
			text += ("\n" if text != "" else "") + ("这一带的大家伙已经倒下了" if _state.felled.has(id) else "这一带有个难对付的大家伙")
	if target != null and _flat(target, at) < 60.0:
		text += ("\n" if text != "" else "") + "任务目标在这附近"
	card.show_text(text, Color("ffe3a0"))
	var same := _state.pin != Vector3.INF and _flat(at, _state.pin) < 1.0
	var pin := ["取消标记" if same else "标在方位条上", TouchButton.Look.NORMAL, true]
	card.set_actions([["沿路自动开过去", TouchButton.Look.PRIMARY, true], pin] if _in_car else [[pin[0], TouchButton.Look.NORMAL if same else TouchButton.Look.PRIMARY, true]])
	_canvas.queue_redraw()


## 野外这一格散着什么，挑最多的三样。树枝、石头和灌木哪里都有，不写。
static func _finds(index: int) -> String:
	var scatter: Dictionary = Lands.of(index)["scatter"].duplicate()
	for common: String in ["branches", "stones", "bush"]:
		scatter.erase(common)
	var kinds := scatter.keys()
	kinds.sort_custom(func(a: String, b: String) -> bool: return scatter[a] > scatter[b])
	return "、".join(kinds.slice(0, 3).map(func(id: String) -> String: return Props.ALL[id]["name"]))


## 自己碰见过的首领。没见过的不标，零号没有固定的地盘也不标。
func _bosses() -> Array[String]:
	return Bosses.ALL.keys().filter(func(id: String) -> bool: return id != "zero" and (_state.met.has(id) or _state.felled.has(id)))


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

## 地形的颜色：草皮和泥土按草长了多少掺在一起。
static func _ground(index: int) -> Color:
	var land := Lands.of(index)
	return Color(land["dirt"]).lerp(Color(land["turf"]), land["lush"]).darkened(0.1)


## 湖和江画成一张透明底的图，只画一次，用的时候按格子裁。
static func _water_picture() -> Texture2D:
	if _water == null:
		var space := WorldMap.bounds()
		var picture := Image.create_empty(ceili(space.size.x / _GRAIN), ceili(space.size.y / _GRAIN), false, Image.FORMAT_RGBA8)
		for index in WorldMap.count():
			if not Water.touches(index):
				continue
			var area := WorldMap.area(index)
			var from := Vector2i((area.position - space.position) / _GRAIN)
			for x in int(area.size.x / _GRAIN):
				for y in int(area.size.y / _GRAIN):
					var deep := Water.depth(area.position + Vector2(x + 0.5, y + 0.5) * _GRAIN)
					if deep > -_GRAIN * 0.5:
						picture.set_pixelv(from + Vector2i(x, y), Color(_SHORE.lerp(_WATER, clampf(deep / 9.0, 0.0, 1.0)), clampf(deep / _GRAIN + 0.5, 0.0, 1.0)))
		_water = ImageTexture.create_from_image(picture)
	return _water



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
		var tone := _ground(index) if known else _UNKNOWN
		if known and WorldMap.zone_of(index) >= 0:
			tone = tone.lightened(0.14)
		_canvas.draw_rect(box.grow(-1.0), tone)
		if known and Water.touches(index):
			_canvas.draw_texture_rect_region(_water_picture(), box, Rect2((area.position - WorldMap.bounds().position) / _GRAIN, area.size / _GRAIN))
	for index in WorldMap.count():
		_draw_ridge(index, unit)
		_draw_road(index, unit)
	for index in WorldMap.count():
		if _state.seen.has(index) and (WorldMap.zone_of(index) >= 0 or index == WorldMap.home_index()):
			var middle := to_map(WorldMap.origin(index))
			UiTheme.draw_text(_canvas, middle + Vector2(-80, 58), WorldMap.title(index), 25, UiTheme.TEXT, HORIZONTAL_ALIGNMENT_CENTER, 160)
	_mark("home", WorldMap.LANDMARKS["bay"], UiTheme.TAG)
	for id in _bosses():
		_mark("confirm" if _state.felled.has(id) else "boss", Bosses.place(id), UiTheme.DIM if _state.felled.has(id) else UiTheme.DANGER)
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
