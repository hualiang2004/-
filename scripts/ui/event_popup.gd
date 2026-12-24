class_name EventPopup
extends UiTouchable
## 突发事件卡片：标题、一段话、一到四个按钮。选完先关掉，再发信号和回调，
## 所以回调里可以接着弹下一张。

signal opened
signal closed
signal choice_made(event_id: String, index: int)

var event_id := ""

var _calls: Array[Callable] = []


func _ready() -> void:
	visible = false
	%Card.add_theme_stylebox_override("panel", UiTheme.card(UiTheme.ACCENT_DEEP.darkened(0.3)).with_edge(UiTheme.ACCENT, SIDE_TOP, 8.0).pad(40, 32))
	for i in _buttons().size():
		_buttons()[i].pressed.connect(_choose.bind(i))


## options 每一项是 [按钮文字] 或者 [按钮文字, 回调]。第一项高亮，当作推荐的选择。
func open(id: String, title: String, text: String, options: Array, glyph := "wreck") -> void:
	event_id = id
	%Title.text = title
	%Text.text = text
	%Glyph.glyph = glyph
	%Glyph.visible = glyph != ""
	_calls.clear()
	%Options.columns = 1 if options.size() == 1 else 2
	var buttons := _buttons()
	for i in buttons.size():
		buttons[i].visible = i < options.size()
		if i < options.size():
			buttons[i].text = options[i][0]
			_calls.append(options[i][1] if options[i].size() > 1 else Callable())
	visible = true
	opened.emit()


func close() -> void:
	if visible:
		visible = false
		closed.emit()


func button(index: int) -> TouchButton:
	return _buttons()[index]


func _buttons() -> Array[TouchButton]:
	var result: Array[TouchButton] = []
	result.assign(%Options.get_children())
	return result


func _choose(index: int) -> void:
	var id := event_id
	var call := _calls[index]
	close()
	choice_made.emit(id, index)
	if call.is_valid():
		call.call()
