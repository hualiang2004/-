class_name FactoryPanel
extends Page
## 工坊：左边是后备箱和仓库，中间是机器，右边是幸存者的订单，右上角是工坊等级。
## 只负责显示和转发点击；打开时每帧刷新，能看着东西一件件做出来。

signal build_pressed(id: String)
signal upgrade_pressed(id: String)
signal pause_pressed(id: String)
signal deliver_pressed(index: int)
signal skip_pressed(index: int)

const _JUNK_COLUMNS := 5
const _JUNK_ROWS := 2

var _state: GameState
var _store := Control.new()
var _level := Control.new()
## 机器编号 -> {row, action, pause}
var _machines: Dictionary[String, Dictionary] = {}
var _orders: Array[Dictionary] = []


func _ready() -> void:
	super()
	set_title("工坊")
	var row := _columns(28)
	_store.custom_minimum_size.x = 580
	_store.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_store.draw.connect(_draw_store)
	row.add_child(_store)
	var middle := _column(row, 980, 10, true)
	for id in Factory.MACHINES:
		_add_machine(middle, id)
	var right := _column(row, 540, 14)
	_text(right, 34, UiTheme.TEXT, "幸存者的订单")
	for i in Factory.ORDER_SLOTS:
		_add_order(right, i)
	_level.custom_minimum_size = Vector2(760, HEAD)
	_level.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_level.draw.connect(_draw_level)
	corner.add_child(_level)


func open(state: GameState) -> void:
	visible = true
	refresh(state)


# ---- 显示 ----

func refresh(state: GameState) -> void:
	_state = state
	_store.queue_redraw()
	_level.queue_redraw()
	for id in _machines:
		var row := _machines[id]
		var built := state.factory.owns(id)
		var problem := state.factory.upgrade_problem(id) if built else ("" if state.build.found.has(id) else state.build.craft_problem(id))
		row["row"].queue_redraw()
		row["pause"].visible = built
		row["pause"].text = "开机" if state.factory.paused.has(id) else "停机"
		row["action"].text = "升级" if built else ("摆放" if state.build.found.has(id) else "造一台")
		row["action"].look = TouchButton.Look.PRIMARY if problem == "" else TouchButton.Look.NORMAL
		row["action"].tint = Color.TRANSPARENT if problem == "" else Color(UiTheme.DIM, 0.6)
	for i in _orders.size():
		var card := _orders[i]
		var order := state.factory.orders[i]
		card["row"].queue_redraw()
		card["buttons"].visible = not order.has("wait")
		if not order.has("wait"):
			var ready := state.factory.order_problem(i, state) == ""
			card["deliver"].look = TouchButton.Look.PRIMARY if ready else TouchButton.Look.NORMAL
			card["deliver"].tint = Color.TRANSPARENT if ready else Color(UiTheme.DIM, 0.6)


## 没造的先造，造了的升级。
func upgrade_or_build(id: String) -> void:
	if _state.factory.owns(id):
		upgrade_pressed.emit(id)
	else:
		build_pressed.emit(id)


static func recipe_text(id: String) -> String:
	var info := Factory.MACHINES[id]
	if not info.has("takes"):
		return Catalog.FACILITIES[id]["note"]
	return "%s 做成 %s" % [Factory.describe(info["takes"]), Factory.describe(info["gives"])]


# ---- 按钮，测试也用 ----

func machine_button(id: String) -> TouchButton:
	return _machines[id]["action"]


func pause_button(id: String) -> TouchButton:
	return _machines[id]["pause"]


func order_button(index: int) -> TouchButton:
	return _orders[index]["deliver"]


# ---- 搭界面 ----

func _add_machine(parent: Control, id: String) -> void:
	var row := _plate(parent)
	row.draw.connect(_draw_machine.bind(row, id))
	var buttons := HBoxContainer.new()
	buttons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	buttons.add_theme_constant_override("separation", 10)
	row.add_child(buttons)
	buttons.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	buttons.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	buttons.grow_vertical = Control.GROW_DIRECTION_BOTH
	buttons.offset_right = -14
	var pause := _button(buttons, "停机", Vector2(108, 72), 29)
	pause.pressed.connect(pause_pressed.emit.bind(id))
	var action := _button(buttons, "升级", Vector2(136, 72), 31)
	action.pressed.connect(upgrade_or_build.bind(id))
	_machines[id] = {"row": row, "action": action, "pause": pause}


func _add_order(parent: Control, index: int) -> void:
	var row := _plate(parent)
	row.draw.connect(_draw_order.bind(row, index))
	var buttons := HBoxContainer.new()
	buttons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	buttons.add_theme_constant_override("separation", 12)
	row.add_child(buttons)
	buttons.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	buttons.grow_vertical = Control.GROW_DIRECTION_BEGIN
	buttons.offset_left = 18
	buttons.offset_right = -18
	buttons.offset_bottom = -14
	var deliver := _button(buttons, "交货", Vector2(0, 72), 34)
	deliver.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	deliver.pressed.connect(deliver_pressed.emit.bind(index))
	var skip := _button(buttons, "换一张", Vector2(150, 72), 29)
	skip.pressed.connect(skip_pressed.emit.bind(index))
	_orders.append({"row": row, "buttons": buttons, "deliver": deliver})


static func _plate(parent: Control) -> Control:
	var row := Control.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(row)
	return row


# ---- 画 ----

func _draw_level() -> void:
	if _state == null:
		return
	var factory := _state.factory
	UiTheme.draw_nut(_level, Vector2(48, HEAD * 0.5), 42.0, str(factory.level()))
	var left := factory.experience_left()
	UiTheme.draw_text(_level, Vector2(108, 50), "已经是最高级" if left == 0 else "再 %d 经验升级" % left, 28, UiTheme.TEXT)
	UiTheme.draw_bar(_level, Rect2(108, 66, 250, 15), factory.level_progress(), UiTheme.XP)
	if left > 0:
		UiTheme.draw_text(_level, Vector2(390, 66), Factory.unlocks(factory.level() + 1), 25, UiTheme.DIM, HORIZONTAL_ALIGNMENT_LEFT, 370)


func _draw_store() -> void:
	if _state == null:
		return
	var factory := _state.factory
	var wide := _store.size.x
	var have := factory.trunk_count()
	var room := _state.build.trunk()
	UiTheme.draw_text(_store, Vector2(0, 32), "后备箱", 34, UiTheme.TEXT)
	UiTheme.draw_text(_store, Vector2(0, 32), "%d / %d" % [have, room], 33, UiTheme.BAD_TEXT if have >= room else UiTheme.TEXT, HORIZONTAL_ALIGNMENT_RIGHT, wide)
	UiTheme.draw_bar(_store, Rect2(0, 48, wide, 14), float(have) / maxf(1.0, room), UiTheme.DANGER if have >= room else UiTheme.ACCENT)
	var side := (wide - 10.0 * (_JUNK_COLUMNS - 1)) / _JUNK_COLUMNS
	var props := factory.trunk.keys()
	for i in _JUNK_COLUMNS * _JUNK_ROWS:
		var item := UiItem.make("", "", "", str(factory.trunk[props[i]]) if i < props.size() else "")
		item.icon = Icons.icon("junk:" + props[i]) if i < props.size() else null
		item.glyph = ""
		ItemView.draw_cell(_store, Rect2(i % _JUNK_COLUMNS * (side + 10), 82 + i / _JUNK_COLUMNS * (side + 10), side, side), item, false, false)
	var y := 82.0 + _JUNK_ROWS * (side + 10) + 44.0
	UiTheme.draw_text(_store, Vector2(0, y), "仓库", 34, UiTheme.TEXT)
	UiTheme.draw_text(_store, Vector2(0, y), "每种最多存 %d" % _state.build.storage(), 27, UiTheme.DIM, HORIZONTAL_ALIGNMENT_RIGHT, wide)
	y += 18.0
	var ids := Catalog.MATERIALS.keys()
	var lines := ceili(ids.size() / 2.0)
	var tall := minf(104.0, (_store.size.y - y - 10.0 * (lines - 1)) / lines)
	for i in ids.size():
		_draw_material(ids[i], Rect2(i % 2 * (wide + 10) * 0.5, y + i / 2 * (tall + 10), (wide - 10) * 0.5, tall))


func _draw_material(id: String, area: Rect2) -> void:
	var amount := _state.build.materials[id]
	var room := _state.build.storage()
	var full := amount >= room
	_store.draw_rect(area, Color(UiTheme.INK, 0.62))
	var side := minf(area.size.y - 10.0, 72.0)
	_store.draw_texture_rect(Icons.icon("material:" + id), Rect2(area.position + Vector2(6, (area.size.y - side) * 0.5 - 2), Vector2.ONE * side), false)
	var middle := area.position.y + area.size.y * 0.5
	UiTheme.draw_text(_store, Vector2(area.position.x + 86, middle - 6), Catalog.MATERIALS[id], 25, UiTheme.DIM, HORIZONTAL_ALIGNMENT_LEFT, -1, 0)
	UiTheme.draw_text(_store, Vector2(area.position.x + 86, middle + 28), str(amount), 33, UiTheme.WARN if full else UiTheme.TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, 0)
	var rate := _state.factory.per_minute(id)
	if rate > 0:
		UiTheme.draw_text(_store, Vector2(area.position.x, middle + 26), "+%d/分" % rate, 25, UiTheme.GOOD, HORIZONTAL_ALIGNMENT_RIGHT, area.size.x - 12, 0)
	_store.draw_rect(Rect2(area.position.x, area.end.y - 5, area.size.x * clampf(float(amount) / room, 0.0, 1.0), 5), UiTheme.WARN if full else UiTheme.XP)


func _draw_machine(row: Control, id: String) -> void:
	if _state == null:
		return
	var factory := _state.factory
	var built := factory.owns(id)
	var tall := row.size.y
	row.draw_rect(Rect2(Vector2.ZERO, row.size), Color(UiTheme.INK, 0.62 if built else 0.4))
	var side := minf(tall - 10.0, 100.0)
	row.draw_texture_rect(Icons.icon("facility:" + id), Rect2(12, (tall - side) * 0.5, side, side), false, Color.WHITE if built else Color(0.55, 0.65, 0.72, 0.8))
	var x := 128.0
	var middle := tall * 0.5
	var name_text: String = Catalog.FACILITIES[id]["name"]
	UiTheme.draw_text(row, Vector2(x, middle - 16), name_text, 31, UiTheme.TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, 0)
	var after := x + UiTheme.text_width(row, name_text, 31) + 14.0
	var doing := recipe_text(id)
	var price := ""
	var wide := row.size.x - x - (290.0 if built else 170.0)
	var bad := false
	if built:
		UiTheme.draw_text(row, Vector2(after, middle - 16), "%d 级" % factory.levels[id], 27, UiTheme.TAG, HORIZONTAL_ALIGNMENT_LEFT, -1, 0)
		var stalled := factory.stall(id, _state) if not factory.jobs.has(id) or factory.paused.has(id) else ""
		if stalled != "":
			doing = stalled
			bad = true
		elif id == "grinder" and factory.jobs.has(id):
			var item: String = factory.jobs[id]["item"]
			doing = "%s：%s" % [Props.ALL[item]["name"], Catalog.describe(Props.ALL[item]["cost"])]
		price = "升级要 " + Catalog.describe(factory.upgrade_cost(id)) if factory.levels[id] < Factory.MAX_LEVEL else "已满级"
		if factory.jobs.has(id):
			row.draw_rect(Rect2(0, tall - 6, row.size.x * factory.progress(id), 6), Color("3fbf83"))
	else:
		var problem := _state.build.craft_problem(id)
		if _state.build.found.has(id):
			problem = "在背包里，还没摆出来"
		price = "造价 " + Catalog.describe(Catalog.FACILITIES[id]["cost"]) if problem == "" else problem
	UiTheme.draw_text(row, Vector2(x, middle + 14), doing, 24, Color("ffe3a0") if bad else UiTheme.DIM, HORIZONTAL_ALIGNMENT_LEFT, wide, 0)
	UiTheme.draw_text(row, Vector2(x, middle + 43), price, 23, Color(UiTheme.DIM, 0.8), HORIZONTAL_ALIGNMENT_LEFT, wide, 0)


func _draw_order(row: Control, index: int) -> void:
	if _state == null:
		return
	var order := _state.factory.orders[index]
	row.draw_rect(Rect2(Vector2.ZERO, row.size), Color(UiTheme.INK, 0.62))
	row.draw_rect(Rect2(0, 0, 7, row.size.y), UiTheme.XP)
	if order.has("wait"):
		UiTheme.draw_text(row, Vector2(26, 48), "等下一张订单", 32, UiTheme.DIM, HORIZONTAL_ALIGNMENT_LEFT, -1, 0)
		UiTheme.draw_text(row, Vector2(26, 86), "%d 秒后有人来问" % ceili(order["wait"]), 26, UiTheme.DIM, HORIZONTAL_ALIGNMENT_LEFT, -1, 0)
		return
	var customer := _state.factory.customer(order)
	var wide := row.size.x - 44.0
	UiTheme.draw_text(row, Vector2(26, 40), customer[0], 31, UiTheme.TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, 0)
	UiTheme.draw_text(row, Vector2(26, 74), "“%s”" % customer[1], 24, UiTheme.DIM, HORIZONTAL_ALIGNMENT_LEFT, wide, 0)
	var wants: Array[String] = []
	for id: String in order["wants"]:
		wants.append("%s %d/%d" % [Factory.title(id), mini(_state.factory.stock(id, _state), order["wants"][id]), order["wants"][id]])
	var ready := _state.factory.order_problem(index, _state) == ""
	UiTheme.draw_text(row, Vector2(26, 112), "要：" + "、".join(wants), 27, UiTheme.GOOD if ready else UiTheme.BAD_TEXT, HORIZONTAL_ALIGNMENT_LEFT, wide, 0)
	UiTheme.draw_text(row, Vector2(26, 148), "给：%s、经验 %d" % [Factory.describe(order["gives"]), order["experience"]], 27, UiTheme.TEXT, HORIZONTAL_ALIGNMENT_LEFT, wide, 0)
