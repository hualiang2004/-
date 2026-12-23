class_name HudBase
extends Control
## 三个 HUD 共用的部分：绑定数据、上半部分和数值条、附加按钮。
## 整个 HUD 根节点和所有容器都不挡手指，挡手指的只有 UiTouchable。

## 附加按钮被按下，id 是 UiAction 的编号。
signal action_pressed(id: String)

var data: UiData

## 上半部分：等级、任务、菜单、车况。
@onready var top: HudTop = %Top
@onready var vitals: VitalPanel = %Vitals

var _buttons: Dictionary[String, TouchButton] = {}
var _bars: Array[StatBar] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bars.assign(find_children("*", "Control", true, false).filter(func(node: Node) -> bool: return node is StatBar))
	for label: Label in find_children("*", "Label", true, true):
		# 直接压在画面上的字才描边，面板里的不用。
		if label.get_parent() is BoxContainer or label.get_parent().name == "Keys":
			UiTheme.halo(label)


func bind(new_data: UiData) -> void:
	if data != null:
		data.changed.disconnect(_on_changed)
	data = new_data
	top.data = new_data
	vitals.data = new_data
	data.changed.connect(_on_changed)
	refresh_all()


## 把每个字段都刷新一遍，刚绑定时用。
func refresh_all() -> void:
	for info in data.get_property_list():
		if info["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE:
			_on_changed(StringName(info["name"]))


## 某个字段变了。子类重写时先调用 super。
func _on_changed(field: StringName) -> void:
	for bar in _bars:
		if bar.field == field:
			bar.show_value(data.get(field))
	top.show_field(field)
	vitals.show_field(field)


## 摆一组附加按钮到某个容器里。编号没变就只改文字，不会打断正按着的手指。
func set_actions(holder: Container, actions: Array[UiAction], button_size: Vector2, font_size := 28, icon_size := 48, shape := TouchButton.Shape.AUTO) -> void:
	for id: String in _buttons.keys():
		if _buttons[id].get_parent() == holder and not actions.any(func(action: UiAction) -> bool: return action.id == id):
			_buttons[id].hide()
			_buttons[id].queue_free()
			_buttons.erase(id)
	for i in actions.size():
		var action := actions[i]
		if not _buttons.has(action.id):
			var made := TouchButton.new()
			made.custom_minimum_size = button_size
			made.font_size = font_size
			made.icon_size = icon_size
			made.shape = shape
			made.pressed.connect(action_pressed.emit.bind(action.id))
			holder.add_child(made)
			_buttons[action.id] = made
		var button := _buttons[action.id]
		button.text = action.text
		button.icon = action.icon
		button.glyph = action.glyph
		button.badge = action.badge
		button.active = action.active
		button.look = action.look
		button.disabled = not action.enabled
		button.urgent = action.urgent
		if button.get_index() != i:
			holder.move_child(button, i)


## 按编号找附加按钮，没有返回 null。
func find_button(id: String) -> TouchButton:
	return _buttons.get(id)


## 右上角菜单，图标加字，没有圈。
func set_top(actions: Array[UiAction]) -> void:
	set_actions(top.menu, actions, Vector2(112, 108), 25, 60, TouchButton.Shape.BARE)


static func _text(label: Label, text: String) -> void:
	if label != null:
		label.text = text
		label.visible = text != ""
