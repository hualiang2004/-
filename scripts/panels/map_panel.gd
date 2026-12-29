class_name MapPanel
extends Page
## 整屏地图：去过的地方露出手绘的地形，没去过的只有空白图纸上的路和山脊。左边列着去过的地方和图例。点一下选目的地，车能自己沿路开过去。
## 只负责画和转发点击。

## 让车自动开过去，或者只在方位条上标出来。
signal go_pressed(at: Vector3)
signal pin_pressed(at: Vector3)

## 左边那栏多宽，标题、一行地方、一行图例各多高。
const _SIDE := 420.0
const _HEAD := 52.0
const _ROW := 60.0
const _KEY := 48.0

## 整张地图的边长，米。
static var _span := maxf(WorldMap.bounds().size.x, WorldMap.bounds().size.y)

var card := InfoCard.new()

var _canvas := MapCanvas.new()
## 画好的地形，垫在画布底下。由 tools/map/paint.sh 照着真地图画出来。
var _picture := TextureRect.new()
var _side := TouchArea.new()
var _places: Array[int] = []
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
	_canvas.resized.connect(_place_picture)
	var paint := ShaderMaterial.new()
	paint.shader = preload("map.gdshader")
	paint.set_shader_parameter("lines", load("res://assets/ui/map_lines.webp"))
	paint.set_shader_parameter("paper", UiTheme.BACK_LOW.lerp(UiTheme.BACK_HIGH, 0.45))
	paint.set_shader_parameter("chalk", UiTheme.CELL_LIT)
	paint.set_shader_parameter("ink", UiTheme.INK)
	_picture.material = paint
	_picture.texture = load("res://assets/ui/map.webp")
	_picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# 画布是容器，会把孩子撑满，所以中间隔一层。
	var under := Control.new()
	under.mouse_filter = Control.MOUSE_FILTER_IGNORE
	under.show_behind_parent = true
	under.add_child(_picture)
	_canvas.add_child(under)
	_side.custom_minimum_size.x = _SIDE
	_side.draw.connect(_draw_side)
	_side.resized.connect(_side.queue_redraw)
	_side.touched.connect(_on_side)
	row.add_child(_side)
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
	_places.assign(_named().filter(func(index: int) -> bool: return state.seen.has(index)))
	_places.sort_custom(func(a: int, b: int) -> bool: return _flat(_spot_of(a), here) < _flat(_spot_of(b), here))
	_show_seen()
	visible = true
	show_nav("map")
	set_nav_mark("tree", Tech.ready_count(state) > 0)
	choose(state.pin)


## 选中地图上一处。没选时右边写现在的目标。
func choose(at: Vector3) -> void:
	_chosen = at
	_side.queue_redraw()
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
		_ground(index).lightened(0.1) if known else Color("71797d"))
	var rows: Array = [["离你", "%d 米" % roundi(_flat(at, _here))]]
	if known and zone >= 0:
		rows.append(["危险", "★".repeat(info["danger"])])
	card.show_rows(rows)
	var text: String = ("特产：" + info["rich"] if zone >= 0 else "能找到：" + _finds(index)) if known else ""
	for id in _bosses():
		if _flat(Bosses.place(id), at) < 60.0:
			text += ("\n" if text != "" else "") + ("这一带的大家伙已经倒下了" if _state.felled.has(id) else "这一带有个难对付的大家伙，疫苗用得上它的" + Bosses.title("blood:" + id))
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


func _bosses() -> Array[String]:
	return Bosses.known(_state)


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

## 地形的颜色，说明卡上用：草皮和泥土按草长了多少掺在一起。
static func _ground(index: int) -> Color:
	var land := Lands.of(index)
	return Color(land["dirt"]).lerp(Color(land["turf"]), land["lush"]).darkened(0.1)


## 哪几格去过，交给底图的着色器。
func _show_seen() -> void:
	var picture := Image.create_empty(WorldMap.COLUMNS, WorldMap.ROWS, false, Image.FORMAT_L8)
	for index: int in _state.seen:
		picture.set_pixelv(WorldMap.cell(index), Color.WHITE)
	(_picture.material as ShaderMaterial).set_shader_parameter("seen", ImageTexture.create_from_image(picture))


func _place_picture() -> void:
	_picture.position = _frame().position
	_picture.size = _frame().size
	_canvas.queue_redraw()


func _draw_map() -> void:
	if _state == null:
		return
	_canvas.draw_rect(_frame().grow(3.0), UiTheme.INK, false, 6.0)
	_canvas.draw_rect(_frame().grow(7.0), UiTheme.BORDER, false, 3.0)
	for index in WorldMap.count():
		if _state.seen.has(index) and (WorldMap.zone_of(index) >= 0 or index == WorldMap.home_index()):
			var middle := to_map(WorldMap.origin(index))
			UiTheme.draw_text(_canvas, middle + Vector2(-100, 60), WorldMap.title(index), 28, UiTheme.TEXT, HORIZONTAL_ALIGNMENT_CENTER, 200, 9)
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
	_draw_arrow(_canvas, to_map(_here), -_heading)


func _mark(glyph: String, at: Vector3, ink: Color) -> void:
	_draw_mark(_canvas, glyph, to_map(at), ink)


static func _draw_mark(canvas: Control, glyph: String, middle: Vector2, ink: Color, radius := 21.0) -> void:
	canvas.draw_circle(middle, radius, UiTheme.INK, true, -1.0, true)
	canvas.draw_circle(middle, radius - 1.0, ink, false, 2.5, true)
	UiGlyph.paint(canvas, glyph, Rect2(middle - Vector2.ONE * radius * 0.67, Vector2.ONE * radius * 1.34), ink)


static func _draw_arrow(canvas: Control, at: Vector2, angle: float) -> void:
	var arrow := PackedVector2Array()
	for corner: Vector2 in [Vector2(0, -17), Vector2(12, 13), Vector2(0, 6), Vector2(-12, 13)]:
		arrow.append(at + corner.rotated(angle))
	canvas.draw_polyline(arrow + PackedVector2Array([arrow[0], arrow[1]]), UiTheme.INK, 7.0, true)
	canvas.draw_colored_polygon(arrow, Color.WHITE)


# ---- 左边：去过的地方和图例 ----

## 有名字的几处：家、隧道和六个大地方。
static func _named() -> Array[int]:
	var result: Array[int] = [WorldMap.home_index(), WorldMap.index_of(WorldMap.TUNNEL)]
	for zone in WorldMap.ZONE_CELLS.size():
		result.append(WorldMap.zone_index(zone))
	return result


static func _spot_of(index: int) -> Vector3:
	return WorldMap.LANDMARKS["bay"] if index == WorldMap.home_index() else WorldMap.origin(index)


func _row_area(row: int) -> Rect2:
	return Rect2(0, _HEAD + row * (_ROW + 8.0), _side.size.x, _ROW)


## 列表里第几行在屏幕上的位置，测试用。
func place_point(row: int) -> Vector2:
	return _side.get_global_transform() * _row_area(row).get_center()


func places() -> Array[int]:
	return _places


func _on_side(at: Vector2) -> void:
	var local := _side.get_global_transform().affine_inverse() * at
	for i in _places.size():
		if _row_area(i).has_point(local):
			Sounds.play("tap", -12.0)
			choose(_spot_of(_places[i]))


func _draw_side() -> void:
	if _state == null:
		return
	var wide := _side.size.x
	var total := _named().size()
	UiTheme.draw_text(_side, Vector2(0, 34), "去过的地方", 34, UiTheme.TEXT)
	UiTheme.draw_text(_side, Vector2(0, 34), "%d/%d" % [_places.size(), total], 30, UiTheme.TAG, HORIZONTAL_ALIGNMENT_RIGHT, wide)
	for i in _places.size():
		var index := _places[i]
		var area := _row_area(i)
		var picked := _chosen != Vector3.INF and WorldMap.index_at(_chosen) == index
		_side.draw_rect(area, Color(UiTheme.CELL_LIT, 0.8) if picked else Color(UiTheme.INK, 0.62))
		_side.draw_rect(Rect2(area.position, Vector2(7, _ROW)), UiTheme.ACCENT if picked else _ground(index).lightened(0.25))
		UiTheme.draw_text(_side, area.position + Vector2(22, 41), WorldMap.title(index), 29, UiTheme.TEXT)
		UiTheme.draw_text(_side, area.position + Vector2(0, 41), "%d 米" % roundi(_flat(_spot_of(index), _here)), 26, UiTheme.DIM, HORIZONTAL_ALIGNMENT_RIGHT, wide - 14.0)
	if _places.size() < total:
		UiTheme.draw_text(_side, _row_area(_places.size()).position + Vector2(22, 38), "还有 %d 处没去过" % (total - _places.size()), 26, UiTheme.DIM)
	var keys := _legend()
	var from := _side.size.y - ceili(keys.size() / 2.0) * _KEY
	UiTheme.draw_text(_side, Vector2(0, from - 18), "图例", 28, UiTheme.TEXT)
	_side.draw_line(Vector2(70, from - 27), Vector2(wide, from - 27), UiTheme.BORDER, 2.0)
	for i in keys.size():
		var middle := Vector2(24 + i % 2 * wide * 0.5, from + (i / 2 + 0.5) * _KEY)
		match keys[i][0]:
			"me":
				_draw_arrow(_side, middle, 0.0)
			"road", "trail":
				_side.draw_line(middle - Vector2(22, 0), middle + Vector2(22, 0), UiTheme.INK, 14.0)
				_side.draw_line(middle - Vector2(22, 0), middle + Vector2(22, 0), keys[i][2], 9.0)
			"ridge":
				for x: float in [-11.0, 9.0]:
					var peak := PackedVector2Array([middle + Vector2(x - 15, 13), middle + Vector2(x, -14), middle + Vector2(x + 15, 13)])
					_side.draw_colored_polygon(peak, keys[i][2])
					_side.draw_polyline(peak, UiTheme.INK, 3.0, true)
			_:
				_draw_mark(_side, keys[i][0], middle, keys[i][2], 19.0)
		UiTheme.draw_text(_side, middle + Vector2(32, 9), keys[i][1], 25, UiTheme.DIM)


## 图上现在有的才列出来，每样是 [图标, 说明, 颜色]。
func _legend() -> Array[Array]:
	var keys: Array[Array] = [["me", "你在这里", Color.WHITE], ["home", "家", UiTheme.TAG]]
	if _car != Vector3.INF:
		keys.append(["car", "车", UiTheme.TEXT])
	if Quests.target(_state) != null:
		keys.append(["place", "任务目标", UiTheme.ACCENT])
	if _state.pin != Vector3.INF:
		keys.append(["place", "你的标记", UiTheme.GOOD])
	if not _state.dropped.is_empty():
		keys.append(["bag", "掉的背包", UiTheme.DANGER])
	if _bosses().any(func(id: String) -> bool: return not _state.felled.has(id)):
		keys.append(["boss", "难对付的", UiTheme.DANGER])
	if _bosses().any(func(id: String) -> bool: return _state.felled.has(id)):
		keys.append(["confirm", "已经打倒", UiTheme.DIM])
	keys.append_array([["road", "公路", Color("e8d8b0")], ["trail", "土路", Color("c4a070")], ["ridge", "翻不过去", Color("a89e8e")]])
	return keys
