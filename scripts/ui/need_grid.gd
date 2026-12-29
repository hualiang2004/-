@tool
class_name NeedGrid
extends GridContainer
## 要用的材料，一样一格：图标、名字、已经有的和要多少，不够的写成红字。说明卡和改造页共用。

## 一格多高，图标跟着缩放。
var tall := 90.0
## 一行最多排几样。
var most := 2


func _init() -> void:
	columns = 2
	add_theme_constant_override("h_separation", 10)
	add_theme_constant_override("v_separation", 10)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## 每样是 [图片, 名字, 已经有的, 要多少]。
func show_needs(needs: Array) -> void:
	columns = clampi(needs.size(), 1, most)
	while get_child_count() < needs.size():
		var made := Control.new()
		made.custom_minimum_size.y = tall
		made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		made.mouse_filter = Control.MOUSE_FILTER_IGNORE
		made.draw.connect(_draw_need.bind(made))
		add_child(made)
	for i in get_child_count():
		var need := get_child(i)
		need.visible = i < needs.size()
		if need.visible:
			need.set_meta("need", needs[i])
			need.queue_redraw()
	visible = not needs.is_empty()


static func is_short(need: Array) -> bool:
	return need[2] < need[3]


func _draw_need(need: Control) -> void:
	var data: Array = need.get_meta("need", [])
	if data.is_empty():
		return
	var lacking := is_short(data)
	need.draw_rect(Rect2(Vector2.ZERO, need.size), Color(UiTheme.INK, 0.48))
	var side := need.size.y - 16.0
	if data[0] != null:
		need.draw_texture_rect(data[0], Rect2(6, 5, side, side), false)
	var left := side + 16.0
	UiTheme.draw_text(need, Vector2(left, need.size.y * 0.38), data[1], 28, UiTheme.TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, 0)
	var have := str(data[2])
	var line := need.size.y - 16.0
	UiTheme.draw_text(need, Vector2(left, line), have, 36, UiTheme.BAD_TEXT if lacking else UiTheme.GOOD, HORIZONTAL_ALIGNMENT_LEFT, -1, 0)
	UiTheme.draw_text(need, Vector2(left + 2.0 + UiTheme.text_width(need, have, 36), line), "/%d" % data[3], 29, UiTheme.TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, 0)
	need.draw_rect(Rect2(0, need.size.y - 5, need.size.x * clampf(float(data[2]) / maxf(1.0, data[3]), 0.0, 1.0), 5), UiTheme.ACCENT if lacking else Color("3fbf83"))
