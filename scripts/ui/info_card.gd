@tool
class_name InfoCard
extends PanelContainer
## 整页右边的说明卡：名字、大图、几行数值、要用的材料，底下一到六个按钮。背包、成长、属性页共用。
## 只负责显示，按了第几个按钮由 action_pressed 告诉外面。

signal action_pressed(index: int)
## 按了中间那几格里的第几个，见 show_choices。
signal choice_pressed(index: int)

const WIDTH := 600.0
## 躺平时字和数值最宽多少，再往右留给站着的人。
const LOW_WIDTH := 610.0

## 躺平时名字和小标签排一行。
var _head := HBoxContainer.new()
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
var _rows := GridContainer.new()
var _choices := GridContainer.new()
var _needs_title := Label.new()
var _needs := NeedGrid.new()
var _text := Label.new()
var _buttons: Array[TouchButton] = []
var _foot := Label.new()
var _pair := GridContainer.new()
## 躺平：矮矮一条，不画大图，数值横着排，按钮排一行。
var _low := false


func _init() -> void:
	custom_minimum_size.x = WIDTH
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	add_child(column)
	_tag.custom_minimum_size.y = 40
	_tag.draw.connect(_draw_tag)
	_tag.item_rect_changed.connect(_tag.queue_redraw)
	column.add_child(_tag)
	_style(_title, 52, UiTheme.TEXT)
	column.add_child(_title)
	_style(_note, 30, UiTheme.DIM)
	column.add_child(_note)
	_picture.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_picture.custom_minimum_size.y = 90
	_picture.draw.connect(_draw_picture)
	_picture.resized.connect(_picture.queue_redraw)
	column.add_child(_picture)
	_rows.add_theme_constant_override("h_separation", 10)
	_rows.add_theme_constant_override("v_separation", 0)
	column.add_child(_rows)
	_choices.columns = 3
	_choices.add_theme_constant_override("h_separation", 10)
	_choices.add_theme_constant_override("v_separation", 10)
	column.add_child(_choices)
	_style(_needs_title, 30, Color("ffe3a0"))
	column.add_child(_needs_title)
	column.add_child(_needs)
	_style(_text, 30, UiTheme.DIM)
	column.add_child(_text)
	var buttons := VBoxContainer.new()
	buttons.add_theme_constant_override("separation", 14)
	column.add_child(buttons)
	_pair.add_theme_constant_override("h_separation", 14)
	_pair.add_theme_constant_override("v_separation", 14)
	for i in 6:
		var button := TouchButton.new()
		button.shape = TouchButton.Shape.BAR
		button.custom_minimum_size = Vector2(0, 104 if i == 0 else 92)
		button.font_size = 42 if i == 0 else 34
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.visible = false
		button.pressed.connect(action_pressed.emit.bind(i))
		(buttons if i == 0 else _pair).add_child(button)
		_buttons.append(button)
	buttons.add_child(_pair)
	_style(_foot, 28, UiTheme.DIM)
	column.add_child(_foot)
	for node: Control in find_children("*", "Control", true, false):
		if not node is TouchButton:
			node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clear()


## 换成躺平的样子，底板由外面画，好让人站在底板和字中间。只在进场前叫一次。
func lie_down(wide := LOW_WIDTH) -> void:
	_low = true
	var column: Control = _title.get_parent()
	column.add_child(_head)
	column.move_child(_head, 0)
	_head.add_theme_constant_override("separation", 22)
	_head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.reparent(_head)
	_title.autowrap_mode = TextServer.AUTOWRAP_OFF
	_tag.reparent(_head)
	_tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	column.move_child(_rows, _head.get_index() + 1)
	custom_minimum_size.x = 0
	_buttons[0].reparent(_pair)
	_pair.move_child(_buttons[0], 0)
	# 宽的那种一行多排一个。
	_rows.columns = 4 if wide > LOW_WIDTH else 3
	_needs.most = 3 if wide > LOW_WIDTH else 2
	_rows.add_theme_constant_override("v_separation", 8)
	for part: Control in [_note, _rows, _choices, _needs, _text, _foot]:
		part.custom_minimum_size.x = wide
		part.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_pair.get_parent().custom_minimum_size.x = wide
	_pair.get_parent().size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_pair.get_parent().get_parent().add_theme_constant_override("separation", 10)
	for button in _buttons:
		button.custom_minimum_size.y = 92
		button.font_size = 34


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
	_picture.visible = not _low
	_picture.custom_minimum_size.y = 90 if picture != null else 0
	# 没有图时，空出来的地方让到按钮上面，数值紧跟着说明。
	_picture.get_parent().move_child(_picture, _note.get_index() + 1 if picture != null else _text.get_index())
	_picture.queue_redraw()
	add_theme_stylebox_override("panel", UiTheme.card(ink) if not _low else Plate.make(Color.TRANSPARENT, Color.TRANSPARENT).pad(34, 24))


## 每行是 [名称, 数值, 和手上那件差多少]，第三项可以是空的、带正负号的文字，或者 [文字, 颜色]。
func show_rows(rows: Array) -> void:
	while _rows.get_child_count() < rows.size():
		var made := Control.new()
		made.custom_minimum_size.y = 88 if _low else 52
		made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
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
	_needs.show_needs(needs)


## 数值和按钮之间的一段话。
func show_text(text: String, ink := UiTheme.DIM) -> void:
	_text.text = text
	_text.visible = text != ""
	_text.add_theme_color_override("font_color", ink)


## 最底下一行小字。
func show_foot(text: String) -> void:
	_foot.text = text
	_foot.visible = text != ""


## 每个是 [文字, 样子, 能不能按]，最多六个。第一个是主按钮，占一整行，躺平时和别的排在一起。
func set_actions(actions: Array) -> void:
	# 五六个一行挤不下，排成两行。
	var inline := actions.size() - (0 if _low else 1)
	_pair.columns = maxi(1, inline if inline <= 4 else 3)
	for i in _buttons.size():
		var button := _buttons[i]
		button.visible = i < actions.size()
		if button.visible:
			button.text = actions[i][0]
			# 按不了的主按钮退回普通样子，免得看着像能按。
			button.look = actions[i][1] if actions[i][2] or actions[i][1] != TouchButton.Look.PRIMARY else TouchButton.Look.NORMAL
			button.disabled = not actions[i][2]
			# 下面一行挤三个时字小一号。
			if i > 0 or _low:
				button.font_size = 34 if actions.size() != 4 else 28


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
	var wide := UiTheme.text_width(_tag, _tag_text, 28)
	_tag.draw_rect(Rect2(0, 0, wide + 24, 40), Color(UiTheme.INK, 0.6))
	_tag.draw_rect(Rect2(1, 1, wide + 22, 38), Color(_tag_ink.lightened(0.25), 0.8), false, 2.0)
	UiTheme.draw_text(_tag, Vector2(12, 30), _tag_text, 28, _tag_ink.lightened(0.55), HORIZONTAL_ALIGNMENT_LEFT, -1, 0)


func _draw_picture() -> void:
	if _image == null:
		return
	var middle := _picture.size * 0.5
	var radius := minf(_picture.size.x * 0.4, _picture.size.y * 0.46)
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
	if _low:
		row.draw_rect(Rect2(Vector2.ZERO, row.size), Color(UiTheme.INK, 0.55))
		row.draw_rect(Rect2(Vector2.ONE, row.size - Vector2(2, 2)), Color(UiTheme.LINE, 0.2), false, 2.0)
		UiTheme.draw_text(row, Vector2(14, 34), data[0], 27, UiTheme.DIM, HORIZONTAL_ALIGNMENT_LEFT, -1, 0)
		UiTheme.draw_text(row, Vector2(14, 75), str(data[1]), 38, UiTheme.TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, 0)
		UiTheme.draw_text(row, Vector2(0, 74), str(more), 28, ink, HORIZONTAL_ALIGNMENT_RIGHT, wide - 12.0, 0)
		return
	UiTheme.draw_text(row, Vector2(0, 36), data[0], 31, UiTheme.DIM, HORIZONTAL_ALIGNMENT_LEFT, -1, 0)
	if str(more) != "":
		UiTheme.draw_text(row, Vector2(0, 32), str(more), 28, ink, HORIZONTAL_ALIGNMENT_RIGHT, wide, 0)
		wide -= maxf(96.0, UiTheme.text_width(row, str(more), 28) + 14.0)
	UiTheme.draw_text(row, Vector2(0, 37), str(data[1]), 35, UiTheme.TEXT, HORIZONTAL_ALIGNMENT_RIGHT, wide, 0)
	row.draw_line(Vector2(0, 50), Vector2(row.size.x, 50), Color(UiTheme.LINE, 0.25), 2.0)


static func _style(label: Label, font_size: int, ink: Color) -> void:
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", ink)
	label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	label.add_theme_constant_override("line_spacing", -4)
