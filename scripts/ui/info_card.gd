@tool
class_name InfoCard
extends PanelContainer
## 整页右边的说明卡：名字、大图、几行数值、要用的材料，底下一到四个按钮。背包、成长、属性页共用。
## 只负责显示，按了第几个按钮由 action_pressed 告诉外面。

signal action_pressed(index: int)
## 按了中间那几格里的第几个，见 show_choices。
signal choice_pressed(index: int)

const WIDTH := 552.0

var _tag := Control.new()
var _tag_text := ""
var _tag_ink := UiTheme.LINE
var _title := Label.new()
var _note := Label.new()
var _picture := Control.new()
var _image: Texture2D
## 只画剪影，还没弄到手的东西用。
var _shaded := false
var _ink := UiTheme.LINE
var _rows := VBoxContainer.new()
var _choices := GridContainer.new()
var _needs_title := Label.new()
var _needs := GridContainer.new()
var _text := Label.new()
var _buttons: Array[TouchButton] = []
var _foot := Label.new()


func _init() -> void:
	custom_minimum_size.x = WIDTH
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	add_child(column)
	_tag.custom_minimum_size.y = 36
	_tag.draw.connect(_draw_tag)
	_tag.item_rect_changed.connect(_tag.queue_redraw)
	column.add_child(_tag)
	_style(_title, 52, UiTheme.TEXT)
	column.add_child(_title)
	_style(_note, 28, UiTheme.DIM)
	column.add_child(_note)
	_picture.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_picture.custom_minimum_size.y = 90
	_picture.draw.connect(_draw_picture)
	_picture.resized.connect(_picture.queue_redraw)
	column.add_child(_picture)
	_rows.add_theme_constant_override("separation", 0)
	column.add_child(_rows)
	_choices.columns = 3
	_choices.add_theme_constant_override("h_separation", 10)
	_choices.add_theme_constant_override("v_separation", 10)
	column.add_child(_choices)
	_style(_needs_title, 27, Color("ffe3a0"))
	column.add_child(_needs_title)
	_needs.columns = 2
	_needs.add_theme_constant_override("h_separation", 10)
	_needs.add_theme_constant_override("v_separation", 10)
	column.add_child(_needs)
	_style(_text, 27, UiTheme.DIM)
	column.add_child(_text)
	var buttons := VBoxContainer.new()
	buttons.add_theme_constant_override("separation", 14)
	column.add_child(buttons)
	var pair := HBoxContainer.new()
	pair.add_theme_constant_override("separation", 14)
	for i in 4:
		var button := TouchButton.new()
		button.shape = TouchButton.Shape.BAR
		button.custom_minimum_size = Vector2(0, 104 if i == 0 else 92)
		button.font_size = 42 if i == 0 else 34
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.visible = false
		button.pressed.connect(action_pressed.emit.bind(i))
		(buttons if i == 0 else pair).add_child(button)
		_buttons.append(button)
	buttons.add_child(pair)
	_style(_foot, 24, UiTheme.DIM)
	column.add_child(_foot)
	for node: Control in find_children("*", "Control", true, false):
		if not node is TouchButton:
			node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clear()


func clear() -> void:
	show_head("", "", "")
	show_rows([])
	show_choices([], 0)
	show_needs("", [])
	show_text("")
	show_foot("")
	set_actions([])


## ink 是品质色，卡片的底和上边那条线都跟着它。picture 为空就不画中间的圆。
func show_head(tag: String, title: String, note: String, ink := UiTheme.LINE.darkened(0.3), picture: Texture2D = null, shaded := false) -> void:
	_shaded = shaded
	_ink = ink
	_tag_text = tag
	_tag_ink = ink
	_tag.visible = tag != ""
	_tag.queue_redraw()
	_title.text = title
	# 名字长就缩小，不折行。
	_title.add_theme_font_size_override("font_size", 52 if title.length() <= 9 else 40)
	_note.text = note
	_note.visible = note != ""
	_image = picture
	_picture.custom_minimum_size.y = 90 if picture != null else 0
	# 没有图时，空出来的地方让到按钮上面，数值紧跟着说明。
	_picture.get_parent().move_child(_picture, _note.get_index() + 1 if picture != null else _text.get_index())
	_picture.queue_redraw()
	add_theme_stylebox_override("panel", UiTheme.card(ink))


## 每行是 [名称, 数值, 和手上那件差多少]，第三项可以是空的、带正负号的文字，或者 [文字, 颜色]。
func show_rows(rows: Array) -> void:
	while _rows.get_child_count() < rows.size():
		var made := Control.new()
		made.custom_minimum_size.y = 46
		made.mouse_filter = Control.MOUSE_FILTER_IGNORE
		made.draw.connect(_draw_row.bind(made))
		_rows.add_child(made)
	for i in _rows.get_child_count():
		var row := _rows.get_child(i)
		row.visible = i < rows.size()
		if row.visible:
			row.set_meta("row", rows[i])
			row.queue_redraw()
	_rows.visible = not rows.is_empty()


## 几个里面挑一个。每样是 [图片, 名字, 右下角的数]，chosen 是挑中的第几个。
func show_choices(items: Array, chosen: int) -> void:
	while _choices.get_child_count() < items.size():
		var made := TouchButton.new()
		made.shape = TouchButton.Shape.SLOT
		made.custom_minimum_size = Vector2(0, 132)
		made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		made.stacked = true
		made.icon_size = 70
		made.font_size = 26
		made.pressed.connect(choice_pressed.emit.bind(_choices.get_child_count()))
		_choices.add_child(made)
	for i in _choices.get_child_count():
		var button: TouchButton = _choices.get_child(i)
		button.visible = i < items.size()
		if button.visible:
			button.icon = items[i][0]
			button.text = items[i][1]
			button.badge = items[i][2]
			button.active = i == chosen
	_choices.visible = not items.is_empty()


## 每样是 [图片, 名字, 已经有的, 要多少]。
func show_needs(title: String, needs: Array) -> void:
	_needs_title.text = title
	_needs_title.visible = title != ""
	_needs.columns = 1 if needs.size() == 1 else 2
	while _needs.get_child_count() < needs.size():
		var made := Control.new()
		made.custom_minimum_size.y = 82
		made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		made.mouse_filter = Control.MOUSE_FILTER_IGNORE
		made.draw.connect(_draw_need.bind(made))
		_needs.add_child(made)
	for i in _needs.get_child_count():
		var need := _needs.get_child(i)
		need.visible = i < needs.size()
		if need.visible:
			need.set_meta("need", needs[i])
			need.queue_redraw()
	_needs.visible = not needs.is_empty()


## 数值和按钮之间的一段话。
func show_text(text: String, ink := UiTheme.DIM) -> void:
	_text.text = text
	_text.visible = text != ""
	_text.add_theme_color_override("font_color", ink)


## 最底下一行小字。
func show_foot(text: String) -> void:
	_foot.text = text
	_foot.visible = text != ""


## 每个是 [文字, 样子, 能不能按]。第一个是主按钮，占一整行。
func set_actions(actions: Array) -> void:
	for i in _buttons.size():
		var button := _buttons[i]
		button.visible = i < actions.size()
		if button.visible:
			button.text = actions[i][0]
			# 按不了的主按钮不用路牌黄，免得看着像能按。
			button.look = actions[i][1] if actions[i][2] or actions[i][1] != TouchButton.Look.PRIMARY else TouchButton.Look.NORMAL
			button.disabled = not actions[i][2]
			# 下面一行挤三个时字小一号。
			if i > 0:
				button.font_size = 34 if actions.size() < 4 else 28


func action(index: int) -> TouchButton:
	return _buttons[index]


func choice(index: int) -> TouchButton:
	return _choices.get_child(index)


func title() -> String:
	return _title.text


func note() -> String:
	return _note.text


func picture() -> Texture2D:
	return _image


func _draw_tag() -> void:
	if _tag_text == "":
		return
	var wide := UiTheme.text_width(_tag, _tag_text, 26)
	_tag.draw_rect(Rect2(0, 0, wide + 24, 36), _tag_ink.lightened(0.1))
	UiTheme.draw_text(_tag, Vector2(12, 27), _tag_text, 26, UiTheme.INK, HORIZONTAL_ALIGNMENT_LEFT, -1, 0)


func _draw_picture() -> void:
	if _image == null:
		return
	var middle := _picture.size * 0.5
	var radius := minf(_picture.size.x * 0.4, _picture.size.y * 0.46)
	_picture.draw_circle(middle, radius, Color(UiTheme.INK.lerp(_ink, 0.5), 0.5), true, -1.0, true)
	_picture.draw_arc(middle, radius, 0.0, TAU, 64, Color(_ink.lightened(0.3), 0.6), 3.0, true)
	_picture.draw_arc(middle, radius + 9.0, 0.0, TAU, 64, Color(_ink.lightened(0.3), 0.2), 7.0, true)
	var shape := _image.get_size()
	var room := Vector2(_picture.size.x, radius * 2.0) if shape.x > shape.y * 1.2 else Vector2.ONE * radius * 1.7
	var fit := shape * minf(room.x / shape.x, room.y / shape.y)
	_picture.draw_texture_rect(_image, Rect2(middle - fit * 0.5, fit), false, UiTheme.SHADE if _shaded else Color.WHITE)


func _draw_row(row: Control) -> void:
	var data: Array = row.get_meta("row", [])
	if data.is_empty():
		return
	var wide := row.size.x
	var more: Variant = data[2] if data.size() > 2 else ""
	var ink := UiTheme.DIM
	if more is Array:
		ink = more[1]
		more = more[0]
	elif str(more).begins_with("+"):
		ink = UiTheme.GOOD
	elif str(more).begins_with("-"):
		ink = UiTheme.BAD_TEXT
	UiTheme.draw_text(row, Vector2(0, 32), data[0], 29, UiTheme.DIM, HORIZONTAL_ALIGNMENT_LEFT, -1, 0)
	if str(more) != "":
		UiTheme.draw_text(row, Vector2(0, 32), str(more), 28, ink, HORIZONTAL_ALIGNMENT_RIGHT, wide, 0)
		wide -= maxf(96.0, UiTheme.text_width(row, str(more), 28) + 14.0)
	UiTheme.draw_text(row, Vector2(0, 33), str(data[1]), 33, UiTheme.TEXT, HORIZONTAL_ALIGNMENT_RIGHT, wide, 0)
	row.draw_line(Vector2(0, 45), Vector2(row.size.x, 45), Color(UiTheme.LINE, 0.25), 2.0)


func _draw_need(need: Control) -> void:
	var data: Array = need.get_meta("need", [])
	if data.is_empty():
		return
	var enough: bool = data[2] >= data[3]
	need.draw_rect(Rect2(Vector2.ZERO, need.size), Color(UiTheme.INK, 0.62))
	if data[0] != null:
		need.draw_texture_rect(data[0], Rect2(6, 5, 66, 66), false)
	UiTheme.draw_text(need, Vector2(82, 31), data[1], 26, UiTheme.TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, 0)
	var have := str(data[2])
	UiTheme.draw_text(need, Vector2(82, 66), have, 32, UiTheme.GOOD if enough else UiTheme.BAD_TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, 0)
	UiTheme.draw_text(need, Vector2(84 + UiTheme.text_width(need, have, 32), 66), "/%d" % data[3], 26, UiTheme.TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, 0)
	need.draw_rect(Rect2(0, need.size.y - 5, need.size.x * clampf(float(data[2]) / maxf(1.0, data[3]), 0.0, 1.0), 5), Color("3fbf83") if enough else UiTheme.ACCENT)


static func _style(label: Label, font_size: int, ink: Color) -> void:
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", ink)
	label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	label.add_theme_constant_override("line_spacing", -4)
