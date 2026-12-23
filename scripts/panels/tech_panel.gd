class_name TechPanel
extends Control
## 成长树：一行一条线，一列一个时代。够得着的是彩色，后面的是灰色，但看得出是什么。
## 点一个节点看详情，按“投料”把手上的材料放进去，放满就点亮。

signal closed
signal invest_pressed(id: String)

const _BACK := Color(0.055, 0.075, 0.094, 0.94)
const _CARD := Color(1, 1, 1, 0.07)
const _LEFT := 130.0
const _TOP := 92.0
const _COLUMN := 320.0
const _ROW := 188.0
const _TILE := Vector2(100, 150)
const _SIDE := 1440.0
const _LIT := Color("b9f29b")
const _READY := Color("ffc247")
## 没够着的节点：图标去掉颜色，压暗一点。
const _LOCKED := Color(0.82, 0.86, 0.90, 0.72)
const _GRAY := "shader_type canvas_item;
void fragment() {
	COLOR.rgb = vec3(dot(COLOR.rgb, vec3(0.3, 0.59, 0.11)) * 0.75 + 0.16);
}"

var _ui := TouchUi.new()
var _body := Control.new()
var _wires := Control.new()
## 节点 -> {box, icon, title, bar}
var _gray := ShaderMaterial.new()
var _tiles: Dictionary[String, Dictionary] = {}
var _chosen := ""
var _state: GameState
var _stock: Label
var _icon: TextureRect
var _title: Label
var _gives: Label
var _needs: Array[Dictionary] = []
var _problem: Label
var _action: Label
var _close: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	var back := TouchUi.add_panel(self, Control.PRESET_FULL_RECT, Rect2(-300, 0, 600, 0), _BACK, 0)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_body)
	TouchUi.anchor(_body, Control.PRESET_CENTER_TOP, Rect2(-960, 0, 1920, 1080))
	_body.add_child(_wires)
	_wires.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_wires.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wires.draw.connect(_draw_wires)
	_gray.shader = Shader.new()
	_gray.shader.code = _GRAY
	_build_tree()
	_build_side()


func press_at(at: Vector2) -> bool:
	if not visible:
		return false
	_ui.press_at(at)
	return true


## 打开时先选中最该点的那个。
func open(state: GameState, wanted := "") -> void:
	_state = state
	visible = true
	var next := Tech.reachable(state)
	if wanted != "":
		_chosen = wanted
	elif _chosen == "" or state.lit.has(_chosen):
		_chosen = next[0] if not next.is_empty() else "bench"
	refresh()


func close() -> void:
	visible = false


func choose(id: String) -> void:
	_chosen = id
	refresh()


func chosen() -> String:
	return _chosen


func tile(id: String) -> Control:
	return _tiles[id]["box"]


func close_button() -> Label:
	return _close


func action_button() -> Label:
	return _action


# ---- 显示 ----

func refresh() -> void:
	var open_nodes := Tech.reachable(_state)
	for id in _tiles:
		var tile := _tiles[id]
		var info := Tech.NODES[id]
		var lit := _state.lit.has(id)
		var near := id in open_nodes or Tech.is_open(_state.lit, id)
		var progress := 1.0 if lit else _state.build.project_progress("tech:" + id, info) if near and not info.get("auto", false) else 0.0
		tile["icon"].modulate = Color.WHITE if lit or near else _LOCKED
		tile["icon"].material = null if lit or near else _gray
		tile["title"].modulate = _LIT if lit else (Color.WHITE if near else Color(1, 1, 1, 0.66))
		tile["bar"].size.x = maxf(0.0, (_TILE.x - 12.0) * progress)
		tile["bar"].visible = progress > 0.0
		var style: StyleBoxFlat = tile["box"].get_theme_stylebox("panel")
		var ready := near and not lit and id in open_nodes and _left(id).is_empty()
		style.bg_color = Color(0.45, 0.80, 0.40, 0.20) if lit else (Color(1, 1, 1, 0.14) if near else Color(1, 1, 1, 0.04))
		style.border_color = Color.WHITE if id == _chosen else (_LIT if lit else (_READY if ready else Color(1, 1, 1, 0.22 if near else 0.08)))
		style.set_border_width_all(4 if id == _chosen or ready else 2)
	var stock: Array[String] = []
	for material in Catalog.MATERIALS:
		if _state.build.materials[material] > 0 or material in ["wood", "stone", "scrap"]:
			stock.append("%s %d" % [Catalog.MATERIALS[material], _state.build.materials[material]])
	_stock.text = "料堆：" + "   ".join(stock)
	_show_side()
	_wires.queue_redraw()


## 还差的料里，手上现在也凑不出来的部分。
func _left(id: String) -> Dictionary:
	var short := {}
	var left := _state.build.project_left("tech:" + id, Tech.NODES[id])
	for item: String in left:
		var have: int = (_state.build.materials if Catalog.MATERIALS.has(item) else _state.parts).get(item, 0)
		if have < left[item]:
			short[item] = left[item] - have
	return short


func _show_side() -> void:
	var info := Tech.NODES[_chosen]
	var lit := _state.lit.has(_chosen)
	_icon.texture = Icons.icon(info["icon"])
	_title.text = info["name"]
	_gives.text = info["gives"]
	var cost: Dictionary = info.get("cost", {}).duplicate()
	cost.merge(info.get("comps", {}))
	var left := _state.build.project_left("tech:" + _chosen, info) if not lit else {}
	var items := cost.keys()
	for i in _needs.size():
		var row := _needs[i]
		row["box"].visible = i < items.size() and not lit
		if not row["box"].visible:
			continue
		var item: String = items[i]
		var material := Catalog.MATERIALS.has(item)
		var have: int = (_state.build.materials if material else _state.parts).get(item, 0)
		var put: int = cost[item] - left.get(item, 0)
		row["icon"].texture = Icons.icon(("material:" if material else "part:") + item)
		row["name"].text = Catalog.MATERIALS[item] if material else Components.ALL[item]["name"]
		row["count"].text = "够了" if put >= cost[item] else "%d / %d" % [mini(cost[item], put + have), cost[item]]
		row["count"].modulate = _LIT if put + have >= cost[item] else _READY
	var problem := Tech.problem(_state, _chosen)
	var can_put: bool = not left.is_empty() and Tech.is_open(_state.lit, _chosen) and not info.get("auto", false) \
		and not (info.has("plan") and not _state.flags.has(info["plan"]))
	_problem.text = "" if can_put else problem
	var short := _left(_chosen)
	var useful: bool = can_put and left.keys().any(func(item: String) -> bool:
		return (_state.build.materials if Catalog.MATERIALS.has(item) else _state.parts).get(item, 0) > 0)
	TouchUi.set_button(_action, "" if not can_put else ("点亮" if short.is_empty() else ("把有的先投进去" if useful else "材料还不够")))
	TouchUi.tint(_action.get_parent(), TouchUi.GOOD_COLOR if short.is_empty() else TouchUi.BUTTON_COLOR)


## 选中的节点要先点亮哪几个，拉一条线过去。
func _draw_wires() -> void:
	if _state == null or _chosen == "":
		return
	var to := _center(_chosen)
	for other: String in Tech.NODES[_chosen]["needs"]:
		_wires.draw_line(_center(other), to, Color(_LIT if _state.lit.has(other) else _READY, 0.7), 4.0, true)


func _center(id: String) -> Vector2:
	var box: Control = _tiles[id]["box"]
	return box.position + box.size * 0.5


# ---- 搭界面 ----

func _build_tree() -> void:
	var corner := Control.PRESET_TOP_LEFT
	for i in Tech.ERAS.size():
		var head := TouchUi.add_text(_body, corner, Rect2(_LEFT + i * _COLUMN, 26, _COLUMN, 50), 34)
		head.text = Tech.ERAS[i]
	var row := 0
	for line in Tech.LINES:
		var y := _TOP + row * _ROW
		TouchUi.add_panel(_body, corner, Rect2(16, y, _LEFT + _COLUMN * 4 - 24, _ROW - 12), Color(1, 1, 1, 0.03), 8)
		var name_label := TouchUi.add_text(_body, corner, Rect2(24, y, _LEFT - 32, _ROW - 12), 28)
		name_label.text = Tech.LINES[line].replace("和", "\n和")
		name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var filled: Array[int] = [0, 0, 0, 0]
		for id in Tech.NODES:
			if Tech.NODES[id]["line"] == line:
				var era: int = Tech.NODES[id]["era"]
				_add_tile(id, Vector2(_LEFT + era * _COLUMN + filled[era] * (_TILE.x + 5), y + 13))
				filled[era] += 1
		row += 1
	_stock = TouchUi.add_text(_body, corner, Rect2(24, 1036, _SIDE - 40, 40), 26)
	_stock.modulate = Color(0.85, 0.89, 0.92)


func _add_tile(id: String, at: Vector2) -> void:
	var corner := Control.PRESET_TOP_LEFT
	var label := _ui.add_button(_body, corner, Rect2(at, _TILE), choose.bind(id), 21)
	var box: Panel = label.get_parent()
	label.text = Tech.NODES[id]["name"]
	label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	label.offset_bottom = -8
	label.add_theme_constant_override("line_spacing", -4)
	var icon := TouchUi.add_icon(box, Rect2(8, 2, 84, 84))
	icon.texture = Icons.icon(Tech.NODES[id]["icon"])
	var bar := TouchUi.add_panel(box, corner, Rect2(6, _TILE.y - 7, _TILE.x - 12, 4), _LIT, 2)
	_tiles[id] = {"box": box, "icon": icon, "title": label, "bar": bar}


func _build_side() -> void:
	var corner := Control.PRESET_TOP_LEFT
	_close = _ui.add_button(_body, corner, Rect2(1920 - 210, 20, 180, 80), closed.emit, 38)
	_close.text = "返回"
	TouchUi.add_panel(_body, corner, Rect2(_SIDE - 14, 120, 470, 900), _CARD, 10)
	_icon = TouchUi.add_icon(_body, Rect2(_SIDE + 6, 136, 130, 130))
	_title = TouchUi.add_text(_body, corner, Rect2(_SIDE + 146, 150, 300, 110), 38)
	_title.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_gives = TouchUi.add_text(_body, corner, Rect2(_SIDE + 8, 280, 430, 130), 28)
	_gives.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_gives.modulate = Color(0.85, 0.89, 0.92)
	for i in 5:
		var box := TouchUi.add_panel(_body, corner, Rect2(_SIDE + 4, 424 + i * 76, 434, 68), _CARD, 8)
		var icon := TouchUi.add_icon(box, Rect2(6, 4, 60, 60))
		var name_label := TouchUi.add_text(box, corner, Rect2(78, 14, 190, 40), 30)
		var count := TouchUi.add_text(box, corner, Rect2(250, 14, 170, 40), 30)
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_needs.append({"box": box, "icon": icon, "name": name_label, "count": count})
	_problem = TouchUi.add_text(_body, corner, Rect2(_SIDE + 8, 822, 430, 90), 28)
	_problem.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_problem.modulate = _READY
	_action = _ui.add_button(_body, corner, Rect2(_SIDE + 4, 914, 434, 94), func() -> void: invest_pressed.emit(_chosen), 40)
