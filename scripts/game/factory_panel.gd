class_name FactoryPanel
extends Control
## 工坊界面：左边是后备箱和仓库，中间是机器，右边是工坊等级和订单。
## 只负责显示和转发点击；打开时每帧刷新，能看着东西一件件做出来。

signal closed
signal build_pressed(id: String)
signal upgrade_pressed(id: String)
signal pause_pressed(id: String)
signal deliver_pressed(index: int)
signal skip_pressed(index: int)

const _BACK := Color(0.06, 0.08, 0.10, 0.93)
const _CARD := Color(0.20, 0.24, 0.28, 0.75)
const _LEFT := 560.0
const _MIDDLE := 810.0
const _RIGHT := 500.0
const _GAP := 16.0
const _JUNK_SHOWN := 10
const _FULL := Color(1.0, 0.62, 0.30)
const _FILL := Color(0.36, 0.66, 0.86)
const _WORK := Color(0.42, 0.78, 0.40)
const _GOLD := Color(0.95, 0.72, 0.25)

var _ui := TouchUi.new()
var _body := Control.new()
var _trunk_title: Label
var _trunk_bar: Panel
var _junk: Array[Dictionary] = []
var _stocks: Dictionary[String, Dictionary] = {}
var _machines: Dictionary[String, Dictionary] = {}
var _level: Label
var _level_bar: Panel
var _level_note: Label
var _orders: Array[Dictionary] = []
var _close: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	var back := TouchUi.add_panel(self, Control.PRESET_FULL_RECT, Rect2(-300, 0, 600, 0), _BACK, 0)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_body)
	var width := _LEFT + _MIDDLE + _RIGHT + _GAP * 2.0
	TouchUi.anchor(_body, Control.PRESET_CENTER_TOP, Rect2(-width * 0.5, 0, width, 1080))
	_build_left()
	_build_middle()
	_build_right()


func press_at(at: Vector2) -> bool:
	if not visible:
		return false
	_ui.press_at(at)
	return true


func open(state: GameState) -> void:
	visible = true
	refresh(state)


func close() -> void:
	visible = false


# ---- 显示 ----

func refresh(state: GameState) -> void:
	var factory := state.factory
	var build := state.build
	_trunk_title.text = "后备箱  %d / %d 件垃圾" % [factory.trunk_count(), build.trunk()]
	_set_bar(_trunk_bar, float(factory.trunk_count()) / build.trunk(), _LEFT - 48.0)
	var props := factory.trunk.keys()
	for i in _junk.size():
		_junk[i]["box"].visible = i < props.size()
		if i < props.size():
			_junk[i]["icon"].texture = Icons.icon("junk:" + props[i])
			_junk[i]["count"].text = "×%d" % factory.trunk[props[i]]
	for id in _stocks:
		var row := _stocks[id]
		var amount := build.materials[id]
		row["amount"].text = "%d / %d" % [amount, build.storage()]
		row["amount"].modulate = _FULL if amount >= build.storage() else Color.WHITE
		_set_bar(row["bar"], float(amount) / build.storage(), 170.0)
		var rate := factory.per_minute(id)
		row["rate"].text = "+%d / 分" % rate if rate > 0 else ""
	for id in _machines:
		_show_machine(id, state)
	_level.text = "工坊 %d 级" % factory.level()
	_set_bar(_level_bar, factory.level_progress(), _RIGHT - 48.0)
	_level_note.text = "已经是最高级" if factory.experience_left() == 0 else "再 %d 点经验升级：\n%s" % [
		factory.experience_left(), Factory.unlocks(factory.level() + 1)]
	for i in _orders.size():
		_show_order(i, state)


func _show_machine(id: String, state: GameState) -> void:
	var factory := state.factory
	var row := _machines[id]
	var name_text: String = Catalog.FACILITIES[id]["name"]
	var built := state.build.has(id)
	var open_level: int = Factory.MACHINES[id]["level"]
	row["icon"].modulate = Color.WHITE if built else Color(0.4, 0.4, 0.45)
	row["bar"].get_parent().visible = built
	row["pause"].get_parent().visible = built
	if not built:
		row["title"].text = name_text
		var problem := state.build.craft_problem(id)
		row["note"].text = "%s\n%s" % [recipe_text(id), "造价 " + Catalog.describe(Catalog.FACILITIES[id]["cost"]) if problem == "" else problem]
		_set_action(row["action"], "造" if factory.level() >= open_level else "%d 级" % open_level, problem == "")
		return
	row["title"].text = "%s  %d 级" % [name_text, factory.levels[id]]
	var stalled := factory.stall(id, state) if not factory.jobs.has(id) or factory.paused.has(id) else ""
	var doing := recipe_text(id)
	if id == "grinder" and factory.jobs.has(id):
		doing = "%s：%s" % [Props.ALL[factory.jobs[id]["item"]]["name"], Catalog.describe(Props.ALL[factory.jobs[id]["item"]]["cost"])]
	var problem := factory.upgrade_problem(id)
	var price := "升级要 " + Catalog.describe(factory.upgrade_cost(id)) if factory.levels[id] < Factory.MAX_LEVEL else "已满级"
	row["note"].text = "%s\n%s" % [stalled if stalled != "" else doing, price]
	_set_bar(row["bar"], factory.progress(id), 240.0)
	_set_action(row["action"], "升级", problem == "")
	row["pause"].text = "开机" if factory.paused.has(id) else "停机"


func _show_order(index: int, state: GameState) -> void:
	var card := _orders[index]
	var order := state.factory.orders[index]
	var waiting := order.has("wait")
	for key: String in ["wants", "gives", "deliver", "skip"]:
		(card[key] if key in ["wants", "gives"] else card[key].get_parent()).visible = not waiting
	if waiting:
		card["who"].text = "等下一张订单"
		card["say"].text = "%d 秒后有人来问" % ceili(order["wait"])
		return
	var customer := state.factory.customer(order)
	card["who"].text = customer[0]
	card["say"].text = "“%s”" % customer[1]
	var wants: Array[String] = []
	for id: String in order["wants"]:
		wants.append("%s %d/%d" % [Factory.title(id), mini(state.factory.stock(id, state), order["wants"][id]), order["wants"][id]])
	var problem := state.factory.order_problem(index, state)
	card["wants"].text = "要：" + "、".join(wants)
	card["wants"].modulate = _FULL if problem != "" else Color(0.65, 1.0, 0.65)
	card["gives"].text = "给：%s、经验 %d" % [Factory.describe(order["gives"]), order["experience"]]
	_set_action(card["deliver"], "交货", problem == "")


static func recipe_text(id: String) -> String:
	var info := Factory.MACHINES[id]
	if not info.has("takes"):
		return Catalog.FACILITIES[id]["note"]
	return "%s 做成 %s" % [Factory.describe(info["takes"]), Factory.describe(info["gives"])]


static func _set_bar(bar: Panel, ratio: float, width: float) -> void:
	bar.size.x = maxf(4.0, width * clampf(ratio, 0.0, 1.0))


static func _set_action(label: Label, text: String, ready: bool) -> void:
	label.text = text
	label.modulate = Color.WHITE if ready else TouchUi.DIM_TEXT
	TouchUi.tint(label.get_parent(), TouchUi.GOOD_COLOR if ready else TouchUi.BUTTON_COLOR)


# ---- 按钮，测试也用 ----

func machine_button(id: String) -> Label:
	return _machines[id]["action"]


func pause_button(id: String) -> Label:
	return _machines[id]["pause"]


func order_button(index: int) -> Label:
	return _orders[index]["deliver"]


# ---- 搭界面 ----

func _build_left() -> void:
	_trunk_title = TouchUi.add_text(_body, Control.PRESET_TOP_LEFT, Rect2(24, 26, _LEFT, 50), 38)
	_trunk_bar = _add_bar(_body, Rect2(24, 84, _LEFT - 48, 16), _GOLD)
	const SIZE := 98.0
	for i in _JUNK_SHOWN:
		var at := Vector2(24 + i % 5 * (SIZE + 5), 116 + i / 5 * (SIZE + 8))
		var box := TouchUi.add_panel(_body, Control.PRESET_TOP_LEFT, Rect2(at, Vector2.ONE * SIZE), _CARD, 12)
		var icon := TouchUi.add_icon(box, Rect2(6, 4, SIZE - 12, SIZE - 12))
		var count := TouchUi.add_text(box, Control.PRESET_TOP_LEFT, Rect2(4, SIZE - 34, SIZE - 12, 32), 24)
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		TouchUi.outline(count)
		_junk.append({"box": box, "icon": icon, "count": count})
	var title := TouchUi.add_text(_body, Control.PRESET_TOP_LEFT, Rect2(24, 342, _LEFT, 50), 38)
	title.text = "仓库"
	var y := 402.0
	for id in Catalog.MATERIALS:
		var row := TouchUi.add_panel(_body, Control.PRESET_TOP_LEFT, Rect2(24, y, _LEFT - 48, 84), _CARD, 12)
		TouchUi.add_icon(row, Rect2(6, 2, 80, 80)).texture = Icons.icon("material:" + id)
		var name_label := TouchUi.add_text(row, Control.PRESET_TOP_LEFT, Rect2(98, 8, 120, 40), 30)
		name_label.text = Catalog.MATERIALS[id]
		var amount := TouchUi.add_text(row, Control.PRESET_TOP_LEFT, Rect2(212, 10, 160, 40), 28)
		var bar := _add_bar(row, Rect2(98, 56, 170, 14), _FILL)
		var rate := TouchUi.add_text(row, Control.PRESET_TOP_LEFT, Rect2(340, 24, _LEFT - 48 - 356, 40), 28)
		rate.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		rate.modulate = Color(0.65, 1.0, 0.65)
		_stocks[id] = {"amount": amount, "bar": bar, "rate": rate}
		y += 92.0


func _build_middle() -> void:
	var x := _LEFT + _GAP
	var title := TouchUi.add_text(_body, Control.PRESET_TOP_LEFT, Rect2(x + 8, 26, _MIDDLE, 50), 38)
	title.text = "机器  开车、守夜、关掉游戏都在干活"
	var y := 92.0
	for id in Factory.MACHINES:
		var row := TouchUi.add_panel(_body, Control.PRESET_TOP_LEFT, Rect2(x, y, _MIDDLE, 130), _CARD, 14)
		var icon := TouchUi.add_icon(row, Rect2(8, 8, 114, 114))
		icon.texture = Icons.icon("facility:" + id)
		var name_label := TouchUi.add_text(row, Control.PRESET_TOP_LEFT, Rect2(132, 6, 260, 40), 30)
		var bar := _add_bar(row, Rect2(400, 20, 240, 14), _WORK)
		var note := TouchUi.add_text(row, Control.PRESET_TOP_LEFT, Rect2(132, 40, 520, 66), 24)
		note.autowrap_mode = TextServer.AUTOWRAP_OFF
		note.modulate = Color(0.82, 0.88, 0.92)
		var action := _ui.add_button(row, Control.PRESET_TOP_LEFT, Rect2(_MIDDLE - 146, 68, 134, 54), upgrade_or_build.bind(id), 28)
		var pause := _ui.add_button(row, Control.PRESET_TOP_LEFT, Rect2(_MIDDLE - 146, 8, 134, 52), pause_pressed.emit.bind(id), 26)
		_machines[id] = {"icon": icon, "title": name_label, "bar": bar, "note": note, "action": action, "pause": pause}
		y += 138.0


## 没造的先造，造了的升级。
func upgrade_or_build(id: String) -> void:
	if _machines[id]["pause"].get_parent().visible:
		upgrade_pressed.emit(id)
	else:
		build_pressed.emit(id)


func _build_right() -> void:
	var x := _LEFT + _MIDDLE + _GAP * 2.0
	_close = _ui.add_button(_body, Control.PRESET_TOP_LEFT, Rect2(x + _RIGHT - 170, 16, 170, 84), closed.emit, 38)
	_close.text = "完成"
	_level = TouchUi.add_text(_body, Control.PRESET_TOP_LEFT, Rect2(x + 8, 26, 320, 60), 44)
	_level_bar = _add_bar(_body, Rect2(x + 8, 112, _RIGHT - 48, 18), _GOLD)
	_level_note = TouchUi.add_text(_body, Control.PRESET_TOP_LEFT, Rect2(x + 8, 138, _RIGHT - 8, 70), 24)
	_level_note.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_level_note.modulate = Color(1.0, 0.88, 0.62)
	var title := TouchUi.add_text(_body, Control.PRESET_TOP_LEFT, Rect2(x + 8, 216, _RIGHT, 50), 38)
	title.text = "幸存者订单"
	var y := 276.0
	for i in Factory.ORDER_SLOTS:
		var card := TouchUi.add_panel(_body, Control.PRESET_TOP_LEFT, Rect2(x, y, _RIGHT, 254), _CARD, 14)
		var who := TouchUi.add_text(card, Control.PRESET_TOP_LEFT, Rect2(18, 10, _RIGHT - 36, 40), 31)
		var say := TouchUi.add_text(card, Control.PRESET_TOP_LEFT, Rect2(18, 52, _RIGHT - 36, 34), 23)
		say.modulate = Color(0.78, 0.82, 0.86)
		var wants := TouchUi.add_text(card, Control.PRESET_TOP_LEFT, Rect2(18, 88, _RIGHT - 36, 60), 24)
		wants.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
		var gives := TouchUi.add_text(card, Control.PRESET_TOP_LEFT, Rect2(18, 148, _RIGHT - 36, 34), 24)
		var deliver := _ui.add_button(card, Control.PRESET_TOP_LEFT, Rect2(18, 186, 300, 58), deliver_pressed.emit.bind(i), 30)
		var skip := _ui.add_button(card, Control.PRESET_TOP_LEFT, Rect2(_RIGHT - 164, 186, 146, 58), skip_pressed.emit.bind(i), 26)
		skip.text = "换一张"
		_orders.append({"who": who, "say": say, "wants": wants, "gives": gives, "deliver": deliver, "skip": skip})
		y += 264.0


func _add_bar(parent: Control, area: Rect2, color: Color) -> Panel:
	var back := TouchUi.add_panel(parent, Control.PRESET_TOP_LEFT, area, Color(0, 0, 0, 0.45), int(area.size.y * 0.5))
	return TouchUi.add_panel(back, Control.PRESET_TOP_LEFT, Rect2(Vector2.ZERO, area.size), color, int(area.size.y * 0.5))
