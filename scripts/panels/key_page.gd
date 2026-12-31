class_name KeyPage
extends UiTouchable
## 调按键：把走路和开车的按键照真样子摆出来，拖着挪，选中了放大缩小，顺便调转视角快慢。
## 边调边存进 Comfort，后面还看得见游戏，在空白处划一划就能试视角快慢。

signal closed
## 手指在空白处划动了多少像素。
signal looked(relative: Vector2)

const _TABS: Array[Array] = [["walk", "走路"], ["ride", "开车"]]
## 手指要挪开这么远才算拖，免得点一下就把键碰歪。
const _DRAG := 10.0
## 键的边上多抓一点也算抓到。
const _REACH := 14.0

var _safe := SafeArea.new()
var _board := Board.new()
var _panel := PanelContainer.new()
var _hint := Label.new()
var _size_text := Label.new()
var _look_text := Label.new()
var _buttons: Dictionary[String, TouchButton] = {}

## 照着真的 HUD 再摆一份，打开时才造。
var _huds: Dictionary[String, HudBase] = {}
var _tab := "walk"
var _chosen: KeyGroup
## 按过“恢复默认”，这里是恢复以前的样子，用来反悔。
var _before := {}

## 刚打开时按键还在排位置，过几帧再看一遍有没有压着。
var _settling := 0

var _finger := -1
var _from := Vector2.ZERO
var _hold := Vector2.ZERO
var _dragging := false


## 盖在按键上面的一层：收手指，画框。
class Board:
	extends UiTouchable

	signal began(finger: int, at: Vector2)
	signal moved(finger: int, at: Vector2, relative: Vector2)
	signal ended(finger: int)

	func touch_began(finger: int, at: Vector2) -> void:
		began.emit(finger, at)


	func touch_moved(finger: int, at: Vector2, relative: Vector2) -> void:
		moved.emit(finger, at, relative)


	func touch_ended(finger: int, _cancelled: bool) -> void:
		ended.emit(finger)


func _init() -> void:
	super()
	visible = false
	add_theme_stylebox_override("panel", Plate.make(Color(UiTheme.INK, 0.62), Color(UiTheme.INK, 0.34)))
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(holder)
	holder.add_child(_safe)
	holder.add_child(_board)
	_board.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_board.draw.connect(_draw_board)
	_board.began.connect(_on_began)
	_board.moved.connect(_on_moved)
	_board.ended.connect(_on_ended)
	var front := SafeArea.new()
	holder.add_child(front)
	front.add_child(_panel)
	_build_panel()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_board.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	Comfort.keys.changed.connect(_board.queue_redraw)


func _process(_delta: float) -> void:
	if _settling > 0:
		_settling -= 1
		_refresh()


func open() -> void:
	_before = {}
	_chosen = null
	_dragging = false
	_finger = -1
	for id in ["walk", "ride"]:
		var hud: HudBase = load("res://scenes/ui/%s_hud.tscn" % ("explore" if id == "walk" else "cruise")).instantiate()
		_safe.add_child(hud)
		_huds[id] = hud
		hud.bind(UiData.new())
		hud.top.hide()
	_fill_walk(_huds["walk"])
	_fill_ride(_huds["ride"])
	for id in _huds:
		_huds[id].follow(Comfort.keys)
	visible = true
	_show_tab("walk")


func close() -> void:
	visible = false
	for id in _huds:
		_huds[id].queue_free()
	_huds.clear()
	_chosen = null


## 编号见 _build_panel，给测试用。
func button(id: String) -> TouchButton:
	return _buttons[id]


## 某个键现在占着屏幕上哪一块，没有这个键是空的。
func box_of(id: String) -> Rect2:
	for group in _groups():
		if group.id == id:
			return _on_screen(group)
	return Rect2()


func chosen() -> String:
	return _chosen.id if _chosen != null else ""


# ---- 摆出来看的样子 ----

func _fill_walk(hud: ExploreHUD) -> void:
	hud.get_node("Crosshair").hide()
	hud.get_node("Compass").hide()
	hud.set_interact("拾取 罐头")
	hud.set_gunning(false)
	var bag := UiAction.make("bag", "背包")
	bag.glyph = "bag"
	hud.set_bag(bag)
	var drive := UiAction.make("drive", "开车")
	drive.glyph = "drive"
	hud.set_extra([drive])
	hud.set_skills([UiSkill.make("dash", "急闪"), UiSkill.make("stomp", "震开"), UiSkill.make("brace", "硬撑")])
	var items: Array[UiItem] = []
	items.resize(Hotbar.SIZE)
	for pair: Array in [[4, "supply:medkit"], [5, "supply:food"]]:
		var item := UiItem.make(pair[1], "")
		item.icon = Icons.icon(pair[1])
		items[pair[0]] = item
	hud.bar.show_slots(items, -1)


func _fill_ride(hud: CruiseHUD) -> void:
	hud.get_node("RoutePanel").hide()
	hud.set_parking("停车搜刮")
	hud.set_cabin("车内管理")
	hud.set_extra([UiAction.make("auto", "自动巡航")])


# ---- 顶上的面板 ----

func _build_panel() -> void:
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_theme_stylebox_override("panel", Plate.make(Color(UiTheme.INK, 0.94), Color(UiTheme.INK, 0.9)).with_line(Color(UiTheme.LINE, 0.66)).pad(20, 14))
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 12)
	_panel.add_child(rows)
	var head := _row(rows)
	for tab in _TABS:
		_add(head, tab[0], tab[1], 130, TouchButton.Shape.CHIP).pressed.connect(_show_tab.bind(tab[0]))
	_label(head, _hint, 440, UiTheme.TEXT)
	_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_add(head, "reset", "恢复默认", 210).pressed.connect(_on_reset)
	var done := _add(head, "done", "完成", 170)
	done.look = TouchButton.Look.PRIMARY
	done.pressed.connect(closed.emit)
	var tune := _row(rows)
	_label(tune, _named("按键大小"), 150, UiTheme.DIM)
	_add(tune, "smaller", "小", 104).pressed.connect(_resize.bind(-1))
	_label(tune, _size_text, 110, UiTheme.ACCENT)
	_add(tune, "larger", "大", 104).pressed.connect(_resize.bind(1))
	_label(tune, _named("转视角"), 170, UiTheme.DIM)
	_add(tune, "slower", "慢", 104).pressed.connect(_retune.bind(-1))
	_label(tune, _look_text, 110, UiTheme.ACCENT)
	_add(tune, "faster", "快", 104).pressed.connect(_retune.bind(1))


static func _row(parent: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 14)
	parent.add_child(row)
	return row


static func _named(text: String) -> Label:
	var label := Label.new()
	label.text = text
	return label


static func _label(parent: Control, label: Label, wide: float, ink: Color) -> void:
	label.custom_minimum_size.x = wide
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	label.add_theme_font_size_override("font_size", 30)
	label.add_theme_color_override("font_color", ink)
	parent.add_child(label)


func _add(parent: Control, id: String, text: String, wide: float, shape := TouchButton.Shape.BAR) -> TouchButton:
	var made := TouchButton.new()
	made.shape = shape
	made.text = text
	made.font_size = 32
	made.custom_minimum_size = Vector2(wide, 84)
	parent.add_child(made)
	_buttons[id] = made
	return made


func _show_tab(id: String) -> void:
	_tab = id
	_chosen = null
	_settling = 4
	for each in _huds:
		_huds[each].visible = each == id
		_buttons[each].active = each == id
	_refresh()


func _refresh() -> void:
	var large := Comfort.keys.size_of(_chosen.id) if _chosen != null else 1.0
	_size_text.text = "%d%%" % roundi(large * 100.0) if _chosen != null else "没选"
	_buttons["smaller"].disabled = _chosen == null or large <= TouchLayout.SMALLEST + 0.01
	_buttons["larger"].disabled = _chosen == null or large >= TouchLayout.LARGEST - 0.01
	_look_text.text = "%d%%" % roundi(Comfort.look_speed * 100.0)
	_buttons["slower"].disabled = Comfort.look_speed <= Comfort.SLOWEST + 0.01
	_buttons["faster"].disabled = Comfort.look_speed >= Comfort.FASTEST - 0.01
	_buttons["reset"].text = "恢复默认" if _before.is_empty() else "撤销恢复"
	_buttons["reset"].disabled = _before.is_empty() and Comfort.keys.is_default() and is_equal_approx(Comfort.look_speed, 1.0)
	var clash := _clashing()
	_hint.text = "“%s”和“%s”压在一起了" % clash if not clash.is_empty() else ("点一个键，拖着挪" if _chosen == null else "拖着挪“%s”" % _chosen.title)
	_hint.add_theme_color_override("font_color", UiTheme.BAD_TEXT if not clash.is_empty() else UiTheme.TEXT)
	_board.queue_redraw()


func _resize(way: int) -> void:
	_before = {}
	Comfort.keys.set_size(_chosen.id, Comfort.keys.size_of(_chosen.id) + way * TouchLayout.STEP)
	_refresh()


func _retune(way: int) -> void:
	_before = {}
	Comfort.look_speed += way * Comfort.LOOK_STEP
	_refresh()


func _on_reset() -> void:
	if _before.is_empty():
		_before = {"keys": Comfort.keys.to_dict(), "look": Comfort.look_speed}
		Comfort.keys.reset()
		Comfort.look_speed = 1.0
	else:
		Comfort.keys.load_dict(_before["keys"])
		Comfort.look_speed = _before["look"]
		_before = {}
	_refresh()


# ---- 拖按键 ----

func _groups() -> Array[KeyGroup]:
	return _huds[_tab].key_groups() if _huds.has(_tab) else ([] as Array[KeyGroup])


func _on_screen(group: KeyGroup) -> Rect2:
	var box := group.box(_safe.size)
	return Rect2(box.position + _safe.position, box.size)


func _on_began(finger: int, at: Vector2) -> void:
	if _finger >= 0:
		return
	_finger = finger
	_from = at
	_dragging = false
	# 叠在一起时先抓小的，大的露在外面总抓得到。
	var hit: KeyGroup = null
	for group in _groups():
		if _on_screen(group).grow(_REACH).has_point(at) and (hit == null or _over(group, hit, at)):
			hit = group
	_chosen = hit
	if hit != null:
		_hold = hit.grip(_safe.size) - at
	_refresh()


## 两个都抓得到时该抓 group：它更小，或者一样大但离手指更近。
func _over(group: KeyGroup, other: KeyGroup, at: Vector2) -> bool:
	var mine := _on_screen(group)
	var its := _on_screen(other)
	if not is_equal_approx(mine.get_area(), its.get_area()):
		return mine.get_area() < its.get_area()
	return mine.get_center().distance_to(at) < its.get_center().distance_to(at)


func _on_moved(finger: int, at: Vector2, relative: Vector2) -> void:
	if finger != _finger:
		return
	if _chosen == null:
		looked.emit(relative)
		return
	if not _dragging and at.distance_to(_from) < _DRAG:
		return
	_dragging = true
	_before = {}
	_chosen.drag_to(at + _hold, Comfort.keys, _safe.size)
	_refresh()


func _on_ended(finger: int) -> void:
	if finger == _finger:
		_finger = -1
		_dragging = false


## 压在一起的头两个键叫什么，没有就是空的。
func _clashing() -> Array[String]:
	var groups := _groups()
	for i in groups.size():
		for other in groups.slice(i + 1):
			if groups[i].presses(other, _safe.size):
				return [groups[i].title, other.title]
	return []


func _draw_board() -> void:
	var clash := _clashing()
	for group in _groups():
		var box := _on_screen(group).grow(8.0)
		var mine := group == _chosen
		var ink := UiTheme.ACCENT if mine else (UiTheme.DANGER if group.title in clash else Color(UiTheme.TEXT, 0.5))
		if group.is_round():
			_board.draw_circle(box.get_center(), box.size.x * 0.5, Color(ink, 0.12 if mine else 0.04))
			_board.draw_arc(box.get_center(), box.size.x * 0.5, 0.0, TAU, 64, ink, 5.0 if mine else 2.5, true)
			continue
		_board.draw_rect(box, Color(ink, 0.12 if mine else 0.04))
		_board.draw_rect(box, ink, false, 5.0 if mine else 2.5)
