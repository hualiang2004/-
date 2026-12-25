class_name TitlePage
extends UiTouchable
## 标题画面：左边是游戏名和一竖排按钮，右边留给后面的车。选完自己关掉，再调用那一项的函数。

const _MOST := 5

var _title := Label.new()
var _text := Label.new()
var _buttons: Array[TouchButton] = []
var _actions: Array[Callable] = []


func _init() -> void:
	super()
	visible = false
	add_theme_stylebox_override("panel", CutBox.make(Color(UiTheme.INK, 0.82), Color(UiTheme.INK, 0.0), 0.0, CutBox.Flow.RIGHT))
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(holder)
	var safe := SafeArea.new()
	safe.margin = Vector2(110, 60)
	holder.add_child(safe)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 18)
	safe.add_child(column)
	column.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	column.custom_minimum_size.x = 800
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 170)
	_title.add_theme_constant_override("line_spacing", -20)
	column.add_child(_title)
	var stripe := Control.new()
	stripe.custom_minimum_size.y = 26
	stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stripe.draw.connect(func() -> void: _draw_stripe(stripe))
	column.add_child(stripe)
	_text.add_theme_font_size_override("font_size", 32)
	_text.add_theme_color_override("font_color", UiTheme.DIM)
	_text.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_text.custom_minimum_size.y = 100
	column.add_child(_text)
	# 头一个是大的，其余两个一排。
	var others := GridContainer.new()
	others.columns = 2
	others.mouse_filter = Control.MOUSE_FILTER_IGNORE
	others.add_theme_constant_override("h_separation", 16)
	others.add_theme_constant_override("v_separation", 16)
	for i in _MOST:
		var button := TouchButton.new()
		button.shape = TouchButton.Shape.BAR
		button.custom_minimum_size = Vector2(560, 104) if i == 0 else Vector2(272, 88)
		button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		button.font_size = 40 if i == 0 else 34
		button.look = TouchButton.Look.PRIMARY if i == 0 else TouchButton.Look.NORMAL
		button.pressed.connect(_choose.bind(i))
		(column if i == 0 else others).add_child(button)
		_buttons.append(button)
	column.add_child(others)
	# 图标的许可证要求在游戏里写明出处。
	var credit := Label.new()
	credit.text = "部分界面图标来自 game-icons.net，作者 Lorc、Delapouite 和其他贡献者，CC BY 3.0，颜色改成了白色"
	credit.add_theme_font_size_override("font_size", 21)
	credit.add_theme_color_override("font_color", Color(UiTheme.DIM, 0.8))
	safe.add_child(credit)
	credit.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	credit.grow_vertical = Control.GROW_DIRECTION_BEGIN


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## options 是一串 [按钮文字, 按下后调用的函数]。
func open(title: String, text: String, options: Array) -> void:
	_title.text = title
	_text.text = text
	_actions.clear()
	for i in _buttons.size():
		_buttons[i].visible = i < options.size()
		if i < options.size():
			_buttons[i].text = options[i][0]
			_actions.append(options[i][1])
	visible = true


func button(index: int) -> TouchButton:
	return _buttons[index]


func _choose(index: int) -> void:
	var act := _actions[index]
	visible = false
	act.call()


## 名字下面一道路牌黄的斜纹。
static func _draw_stripe(stripe: Control) -> void:
	for i in 15:
		var x := i * 38.0
		stripe.draw_colored_polygon(PackedVector2Array([Vector2(x + 14, 0), Vector2(x + 36, 0), Vector2(x + 22, 14), Vector2(x, 14)]), UiTheme.ACCENT)
