@tool
class_name GarageView
extends UiTouchable
## 成长页车辆那一页的中间：上面是选中那一级的车，中间一条写升到这一级能造什么，底下一排是每一级，点一下选中。
## 和 LadderView 一样全部自己画，数据由外面填。

signal stage_pressed(id: String)


class Stage:
	var id := ""
	var level := 1
	var title := ""
	var icon: Texture2D
	var lit := false ## 已经升到了
	var now := false ## 现在就是这一级


const _ROW := 186.0
const _STRIP := 156.0
const _GAP := 12.0

var stages: Array[Stage] = []
var chosen := ""
var picture: Texture2D
## 中间那条：左边两行字，后面每样是 [图片, 名字]。
var strip_title := ""
var gives: Array[Array] = []

static var _boxes: Dictionary[String, CutBox] = {}


func _init() -> void:
	super()
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	resized.connect(queue_redraw)


func show_stages(new_stages: Array[Stage], chosen_id: String) -> void:
	stages = new_stages
	chosen = chosen_id
	queue_redraw()


## 这一级的卡片在屏幕上的中心。
func spot(id: String) -> Vector2:
	for i in stages.size():
		if stages[i].id == id:
			return get_global_transform() * _stage_area(i).get_center()
	return Vector2.INF


func touch_began(_finger: int, at: Vector2) -> void:
	var where := get_global_transform().affine_inverse() * at
	for i in stages.size():
		if _stage_area(i).has_point(where):
			stage_pressed.emit(stages[i].id)
			return


func _stage_area(index: int) -> Rect2:
	var wide := (size.x + _GAP) / maxi(1, stages.size())
	return Rect2(index * wide, size.y - _ROW, wide - _GAP, _ROW)


func _draw() -> void:
	var strip := Rect2(0, size.y - _ROW - 16.0 - _STRIP, size.x, _STRIP)
	_draw_picture(Rect2(0, 0, size.x, strip.position.y - 10.0))
	_draw_gives(strip)
	for i in stages.size():
		if stages[i].id != chosen:
			_draw_stage(stages[i], _stage_area(i), false)
	for i in stages.size():
		if stages[i].id == chosen:
			_draw_stage(stages[i], _stage_area(i), true)


func _draw_picture(area: Rect2) -> void:
	# 脚下一个压扁的圆台。
	draw_set_transform(Vector2(area.get_center().x, area.position.y + area.size.y * 0.74), 0.0, Vector2(1.0, 0.2))
	var radius := area.size.x * 0.36
	draw_circle(Vector2.ZERO, radius, Color(UiTheme.CELL_LIT, 0.28), true, -1.0, true)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 96, Color(UiTheme.LINE, 0.85), 5.0, true)
	draw_arc(Vector2.ZERO, radius + 22.0, 0.0, TAU, 96, Color(UiTheme.LINE, 0.25), 12.0, true)
	draw_set_transform(Vector2.ZERO)
	if picture == null:
		return
	var shape := picture.get_size()
	var fit := shape * minf(area.size.x / shape.x, area.size.y / shape.y)
	draw_texture_rect(picture, Rect2(area.get_center() - fit * 0.5, fit), false)


func _draw_gives(area: Rect2) -> void:
	draw_rect(area, Color(UiTheme.INK, 0.5))
	draw_rect(Rect2(area.position, Vector2(area.size.x, 3)), Color(UiTheme.LINE, 0.5))
	var lines := strip_title.split("\n")
	for i in lines.size():
		UiTheme.draw_text(self, area.position + Vector2(22, area.size.y * 0.5 + 12 + (i - (lines.size() - 1) * 0.5) * 42), lines[i], 32, UiTheme.TEXT)
	var left := 200.0
	var wide := minf(224.0, (area.size.x - left - 10.0) / maxi(1, gives.size()))
	for i in gives.size():
		var cell := Rect2(area.position + Vector2(left + i * wide, 14), Vector2(wide - 12.0, area.size.y - 26))
		draw_style_box(_box("give", UiTheme.CELL_DARK, UiTheme.CELL, 16.0), cell)
		if gives[i][0] != null:
			draw_texture_rect(gives[i][0], Rect2(cell.get_center().x - 43, cell.position.y + 2, 86, 86), false)
		UiTheme.draw_text(self, Vector2(cell.position.x + 2, cell.end.y - 12), gives[i][1], 27 if gives[i][1].length() < 7 else 23, UiTheme.TEXT, HORIZONTAL_ALIGNMENT_CENTER, cell.size.x - 4, 5)


func _draw_stage(stage: Stage, area: Rect2, picked: bool) -> void:
	var box := _box("%s%s" % [stage.lit, picked], UiTheme.CELL_DARK, UiTheme.CELL_LIT if stage.lit or picked else UiTheme.CELL_DARK.lerp(UiTheme.CELL, 0.4), 0.0 if picked else 20.0)
	box.selected = picked
	draw_style_box(box, area)
	var clear := stage.lit or picked
	var side := minf(area.size.x - 12.0, area.size.y - 44.0)
	if stage.icon != null:
		draw_texture_rect(stage.icon, Rect2(area.get_center().x - side * 0.5, area.position.y + 6, side, side), false, Color.WHITE if clear else Color(0.62, 0.64, 0.66, 0.8))
	UiTheme.draw_nut(self, area.position + Vector2(34, 36), 28.0, str(stage.level), stage.lit, stage.now)
	UiTheme.draw_text(self, Vector2(area.position.x + 2, area.end.y - 16), stage.title, 29, UiTheme.TEXT if clear else UiTheme.DIM, HORIZONTAL_ALIGNMENT_CENTER, area.size.x - 4, 6)
	if stage.now:
		draw_rect(Rect2(area.end.x - 72, area.position.y + 6, 66, 34), UiTheme.GOOD_FILL)
		UiTheme.draw_text(self, Vector2(area.end.x - 72, area.position.y + 32), "现在", 25, UiTheme.TEXT, HORIZONTAL_ALIGNMENT_CENTER, 66, 0)


static func _box(key: String, from: Color, to: Color, corner: float) -> CutBox:
	if not _boxes.has(key):
		_boxes[key] = CutBox.make(from, to, corner, CutBox.Flow.RISE)
	return _boxes[key]
