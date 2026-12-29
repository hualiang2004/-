@tool
class_name PageFrame
extends UiTouchable
## 整屏页面的外框：底是虚化的游戏画面，顶上正中一排页名、右上角的叉。内容放进 body。
## body 按 2184 宽来排版，屏幕窄就整体缩小，宽就往两边展开；高度跟着变，所以靠下的东西要锚在下面。

signal closed
## 点了顶上的分页，id 是 set_nav 里的编号。
signal nav_pressed(id: String)

const HEAD := 116.0
## 内容最少要这么宽才排得开。
const WIDTH := 2184.0

## 内容区，在分页下面，上边留了空。
var body := Control.new()
## 顶上右侧，放材料数量、经验条这些。
var corner := HBoxContainer.new()

var _back := ColorRect.new()
var _stage := Control.new()
var _bar := Panel.new()
var _nav := HBoxContainer.new()
## 页名底下的小圆点，一页一个。
var _dots := Control.new()
var _title := Label.new()
var _close := TouchButton.new()
var _tabs: Dictionary[String, TouchButton] = {}


func _init() -> void:
	super()
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_back.material = UiTheme.blurred()
	_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_back)
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(holder)
	holder.add_child(_stage)
	_stage.add_child(_bar)
	_bar.add_theme_stylebox_override("panel", Plate.make(Color(UiTheme.INK, 0.42), Color(UiTheme.INK, 0.42)).with_edge(UiTheme.BORDER, SIDE_BOTTOM, 2.0))
	_nav.add_theme_constant_override("separation", 0)
	_nav.alignment = BoxContainer.ALIGNMENT_CENTER
	_stage.add_child(_nav)
	_stage.add_child(_dots)
	_dots.draw.connect(_draw_dots)
	_stage.add_child(_title)
	_title.position = Vector2(4, 0)
	_title.size.y = HEAD
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 52)
	_stage.add_child(corner)
	corner.alignment = BoxContainer.ALIGNMENT_END
	corner.add_theme_constant_override("separation", 26)
	_close.glyph = "cancel"
	_close.icon_size = 66
	_close.shape = TouchButton.Shape.BARE
	_close.custom_minimum_size = Vector2(112, HEAD)
	_close.pressed.connect(closed.emit)
	_stage.add_child(_close)
	_stage.add_child(body)
	for node: Control in [_stage, _bar, _nav, _dots, _title, corner, body]:
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(_fit)
	get_viewport().size_changed.connect(_fit)
	_fit()


func close_button() -> TouchButton:
	return _close


func nav_button(id: String) -> TouchButton:
	return _tabs.get(id)


func set_title(text: String) -> void:
	_title.text = text


## 每一项是 [编号, 文字]。
func set_nav(list: Array[Array], current: String) -> void:
	for row in list:
		if not _tabs.has(row[0]):
			var tab := TouchButton.new()
			tab.shape = TouchButton.Shape.NAV
			tab.stacked = false
			tab.text = row[1]
			tab.font_size = 34
			tab.custom_minimum_size = Vector2(126, HEAD)
			tab.pressed.connect(func() -> void:
				if not tab.active:
					nav_pressed.emit(row[0]))
			_nav.add_child(tab)
			_tabs[row[0]] = tab
	for id in _tabs:
		_tabs[id].active = id == current
		_tabs[id].font_size = 48 if id == current else 32
		_tabs[id].visible = list.any(func(row: Array) -> bool: return row[0] == id)
	_dots.queue_redraw()


## 分页上的小菱形，提醒里面有能做的事。
func set_nav_mark(id: String, on: bool) -> void:
	if _tabs.has(id):
		_tabs[id].badge = "!" if on else ""


func _draw_dots() -> void:
	var shown := _tabs.values().filter(func(tab: TouchButton) -> bool: return tab.visible)
	for i in shown.size():
		var on: bool = shown[i].active
		_dots.draw_circle(Vector2(_dots.size.x * 0.5 + (i - (shown.size() - 1) * 0.5) * 20.0, 0), 4.5 if on else 3.0, UiTheme.LIT if on else Color(UiTheme.DIM, 0.6), true, -1.0, true)


func _fit() -> void:
	if not is_inside_tree() or size.x <= 0.0:
		return
	var insets := Vector4.ZERO
	if not Engine.is_editor_hint():
		insets = SafeArea.insets_for(Rect2(DisplayServer.get_display_safe_area()), Rect2(DisplayServer.window_get_position(), DisplayServer.window_get_size()), size)
	var left := maxf(insets.x, 40.0)
	var room := size.x - left - maxf(insets.z, 40.0)
	var shrink := minf(1.0, room / WIDTH)
	_stage.scale = Vector2.ONE * shrink
	_stage.position = Vector2(left, 0)
	_stage.size = Vector2(room, size.y) / shrink
	_bar.position = Vector2(-600, 0)
	_bar.size = Vector2(_stage.size.x + 1200, HEAD)
	_nav.position = Vector2.ZERO
	_nav.size = Vector2(_stage.size.x, HEAD)
	_dots.position = Vector2(0, HEAD - 15.0)
	_dots.size = Vector2(_stage.size.x, 0)
	_close.position = Vector2(_stage.size.x - 100.0, 0)
	_close.size = _close.custom_minimum_size
	corner.position = Vector2(_stage.size.x * 0.5, 0)
	corner.size = Vector2(_stage.size.x * 0.5 - 130.0, HEAD)
	body.position = Vector2(0, HEAD + 24.0)
	body.size = Vector2(_stage.size.x, _stage.size.y - HEAD - 24.0 - maxf(insets.w, 36.0))

