class_name TitlePage
extends UiTouchable
## 标题画面，照《旷野之息》的排法：暖色的底上淡淡的等高线，左边一个大大的主角，右边是游戏名和一列纯文字的菜单，都靠右对齐。
## 选完自己关掉，再调用那一项的函数。

const _MOST := 5

var _title := Label.new()
var _text := Label.new()
var _figure := HeroView.new()
var _buttons: Array[TouchButton] = []
var _actions: Array[Callable] = []


func _init() -> void:
	super()
	visible = false
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var back := ColorRect.new()
	back.material = ShaderMaterial.new()
	back.material.shader = preload("title_back.gdshader")
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(back)
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.clip_contents = true
	add_child(holder)
	# 只露到大腿，人才够大。
	holder.add_child(_figure)
	_figure.space = Vector2i(1200, 1500)
	_figure.turn = -0.5
	_figure.anchor_left = 0.3
	_figure.anchor_right = 0.3
	_figure.offset_left = -760
	_figure.offset_right = 760
	_figure.offset_top = -120
	_figure.offset_bottom = 1780
	var safe := SafeArea.new()
	safe.margin = Vector2(PageFrame.SIDE, 56)
	holder.add_child(safe)
	var head := _corner(safe, Control.PRESET_TOP_RIGHT, Control.GROW_DIRECTION_END, 14)
	_title.add_theme_font_size_override("font_size", 156)
	_title.add_theme_color_override("font_color", UiTheme.LIT)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	head.add_child(_title)
	var stripe := Control.new()
	stripe.custom_minimum_size.y = 18
	stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stripe.draw.connect(func() -> void: _draw_stripe(stripe))
	head.add_child(stripe)
	_text.add_theme_font_size_override("font_size", 31)
	_text.add_theme_color_override("font_color", Color(UiTheme.TEXT, 0.72))
	_text.add_theme_constant_override("outline_size", 8)
	_text.add_theme_color_override("font_outline_color", Color("33262199"))
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	head.add_child(_text)
	var foot := _corner(safe, Control.PRESET_BOTTOM_RIGHT, Control.GROW_DIRECTION_BEGIN, 0)
	for i in _MOST:
		var button := TouchButton.new()
		button.shape = TouchButton.Shape.NAV
		button.stacked = false
		button.size_flags_horizontal = Control.SIZE_SHRINK_END
		button.custom_minimum_size = Vector2(520, 88)
		button.font_size = 50 if i == 0 else 42
		button.active = i == 0
		button._box.alignment = BoxContainer.ALIGNMENT_END
		button.pressed.connect(_choose.bind(i))
		foot.add_child(button)
		_buttons.append(button)
		if i == 0:
			button.draw.connect(func() -> void: _draw_pointer(button))
	# 图标的许可证要求在游戏里写明出处。
	var credit := Label.new()
	credit.text = "版本 %s\n部分界面图标来自 game-icons.net，作者 Lorc、Delapouite 和其他贡献者，CC BY 3.0，颜色改成了白色" % ProjectSettings.get_setting("application/config/version", "")
	credit.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	credit.add_theme_font_size_override("font_size", 22)
	credit.add_theme_color_override("font_color", Color(UiTheme.TEXT, 0.55))
	credit.add_theme_constant_override("line_spacing", 2)
	credit.custom_minimum_size.y = 84
	credit.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	foot.add_child(credit)


static func _corner(parent: Control, where: Control.LayoutPreset, up: Control.GrowDirection, gap: int) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", gap)
	parent.add_child(column)
	column.set_anchors_and_offsets_preset(where)
	column.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	column.grow_vertical = up
	return column


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## options 是一串 [按钮文字, 按下后调用的函数]。
func open(state: GameState, title: String, text: String, options: Array) -> void:
	_title.text = title
	_text.text = text
	_actions.clear()
	for i in _buttons.size():
		_buttons[i].visible = i < options.size()
		if i < options.size():
			_buttons[i].text = options[i][0]
			_actions.append(options[i][1])
	visible = true
	_figure.show_state(state, Gear.sample("machete"))


func button(index: int) -> TouchButton:
	return _buttons[index]


func _choose(index: int) -> void:
	var act := _actions[index]
	visible = false
	act.call()


## 名字下面一道马路上的虚线，靠右排。
static func _draw_stripe(stripe: Control) -> void:
	for i in 7:
		stripe.draw_rect(Rect2(stripe.size.x - 58.0 - i * 92.0, 4, 58, 7), Color(UiTheme.ACCENT, 0.95 - i * 0.12))


## 头一项左边一个小箭头。
static func _draw_pointer(button: TouchButton) -> void:
	var tip := Vector2(button.size.x - UiTheme.text_width(button, button.text, button.font_size) - 34.0, button.size.y * 0.5)
	button.draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-30, -13), tip + Vector2(-20, 0), tip + Vector2(-30, 13)]), UiTheme.LIT)
