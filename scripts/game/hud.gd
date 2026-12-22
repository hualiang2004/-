class_name Hud
extends CanvasLayer
## 走动和坐车时的界面：状态条、目标、按钮、摇杆、地图、对话框和黑屏。
## 只负责显示和转发点击。改造、焊接和合成武器的界面单独在 BuildPanel、WorkshopPanel、ForgePanel 里。

signal action_pressed(id: String)
signal zone_chosen(index: int)

const _EDGE := 90.0
const _TOAST_SECONDS := 3.6
const _PANEL := Color(0.07, 0.08, 0.09, 0.72)
const _BAR_WIDTH := 300.0
const _BARS: Dictionary[String, Array] = {
	"health": ["生命", Color(0.86, 0.26, 0.22)],
	"food": ["饱食", Color(0.92, 0.62, 0.18)],
	"infection": ["感染", Color(0.55, 0.75, 0.25)],
	"car": ["车体", Color(0.36, 0.62, 0.82)],
}

@export var controls: TouchControls

var build_panel: BuildPanel
var workshop_panel: WorkshopPanel
var forge_panel: ForgePanel
var factory_panel: FactoryPanel
var bag_panel: BagPanel

var _ui := TouchUi.new()
var _root := Control.new()
## 走动时才显示的部分；打开地图、对话框或改造界面时整体隐藏。
var _walking := Control.new()
var _on_foot := Control.new()
var _map := ColorRect.new()
var _dialog := ColorRect.new()
var _fade := ColorRect.new()

var _bars: Dictionary[String, Panel] = {}
var _bar_texts: Dictionary[String, Label] = {}
var _supply: Label
var _objective: Label
var _side: Label
var _stats: Label
var _clock: Label
var _bag_mark: Label
## 丧尸头上的血条。
var _bars_layer := Control.new()
var _foe_bars: Array[Array] = []
var _toast: Label
var _toast_left := 0.0
var _alert: Label
var _alert_left := 0.0
var _context: Label
var _attack: Panel
## 正被按住的键：attack 攻击、gas 油门、brake 刹车 -> 哪根手指。
var _holds: Dictionary[String, int] = {}
var _hold_panels: Dictionary[String, Panel] = {}
## 站在车边时直接开走。
var _drive: Label
## 展开或收起营地，天黑了还没展开就一亮一亮。
var _camp: Label
var _camp_urgent := false
var _time := 0.0
## 守着炮台时屏幕中间的准星。
var _cross: Control
## 开车时的界面。
var _driving := Control.new()
var _speed: Label
var _drive_menu: Dictionary[String, Label] = {}
## 分解机正在做什么，下面跟着刚做出来的东西。
var _work: Label
var _work_bar: Panel
var _feed: Array[Label] = []
var _feed_lines: Array[Dictionary] = []
var _quick: Dictionary[String, Label] = {}
## 现在按攻击键会拆什么。
var _target: Label
var _progress: Panel
var _progress_fill: Panel
var _marker := Control.new()
var _marker_text: Label
## 坐在车里时的几个大按钮。
var _menu: Dictionary[String, Label] = {}
var _zone_buttons: Array[Label] = []
var _dialog_title: Label
var _dialog_text: Label
var _dialog_buttons: Array[Label] = []
var _dialog_actions: Array[Callable] = []
var _hurt := ColorRect.new()
var _hurt_left := 0.0
var _stick_base: Panel
var _stick_knob: Panel


func _ready() -> void:
	add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_hurt)
	_hurt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hurt.color = Color(0.7, 0.05, 0.02, 0.0)
	_root.add_child(_bars_layer)
	_bars_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bars_layer.draw.connect(_draw_foe_bars)
	_root.add_child(_walking)
	_walking.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_walking.add_child(_on_foot)
	_on_foot.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_walking.add_child(_driving)
	_driving.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_stick_base = _add_circle(TouchControls.STICK_RADIUS)
	_stick_knob = _add_circle(TouchControls.STICK_RADIUS * 0.4)
	_build_status()
	_build_corner()
	_build_actions()
	_build_driving()
	_build_menu()
	_build_marker()

	_build_map()
	build_panel = BuildPanel.new()
	_root.add_child(build_panel)
	workshop_panel = WorkshopPanel.new()
	_root.add_child(workshop_panel)
	forge_panel = ForgePanel.new()
	_root.add_child(forge_panel)
	factory_panel = FactoryPanel.new()
	_root.add_child(factory_panel)
	bag_panel = BagPanel.new()
	_root.add_child(bag_panel)
	_build_dialog()

	_root.add_child(_fade)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	set_fade(0.0)


func _process(delta: float) -> void:
	_walking.visible = not (_map.visible or _dialog.visible or build_panel.visible or workshop_panel.visible or forge_panel.visible or factory_panel.visible or bag_panel.visible)
	_bars_layer.visible = _walking.visible
	_show_feed(delta)
	_toast_left -= delta
	_toast.visible = _toast_left > 0.0
	_toast.modulate.a = clampf(_toast_left * 2.0, 0.0, 1.0)
	_time += delta
	_camp.get_parent().modulate = Color.WHITE * (1.0 + 0.45 * absf(sin(_time * 4.0))) if _camp_urgent else Color.WHITE
	_alert_left -= delta
	_alert.visible = _alert_left > 0.0
	_alert.modulate.a = clampf(_alert_left * 1.5, 0.0, 1.0)
	_hurt_left = maxf(0.0, _hurt_left - delta * 2.0)
	_hurt.color.a = _hurt_left * 0.35

	var active := controls.is_stick_active()
	_stick_base.visible = active
	_stick_knob.visible = active
	if active:
		var move := controls.get_move()
		_stick_base.position = controls.stick_center - _stick_base.size * 0.5
		_stick_knob.position = controls.stick_center - _stick_knob.size * 0.5 \
			+ Vector2(move.x, -move.y) * TouchControls.STICK_RADIUS


# ---- 手指 ----

## 触发手指位置上的按钮，返回是否按到了按钮。
func press_at(at: Vector2, finger := 0) -> bool:
	if _fade.visible:
		return false
	for id in _hold_panels:
		if _hold_panels[id].is_visible_in_tree() and _hold_panels[id].get_global_rect().has_point(at):
			_holds[id] = finger
			_hold_panels[id].modulate = Color(1.3, 1.3, 1.3)
			return true
	return _ui.press_at(at) or build_panel.press_at(at) or workshop_panel.press_at(at) or forge_panel.press_at(at) or factory_panel.press_at(at) or bag_panel.press_at(at)


func release(finger: int) -> void:
	for id: String in _holds.keys():
		if _holds[id] == finger:
			_holds.erase(id)
			_hold_panels[id].modulate = Color.WHITE


func release_all() -> void:
	for id in _holds:
		_hold_panels[id].modulate = Color.WHITE
	_holds.clear()


func is_held(id: String) -> bool:
	return _holds.has(id)


## 攻击键正被按着。
func is_attacking() -> bool:
	return is_held("attack")


# ---- 显示 ----

func set_fade(alpha: float) -> void:
	_fade.color = Color(0, 0, 0, alpha)
	_fade.visible = alpha > 0.0


func show_status(state: GameState, stats: String) -> void:
	var values: Dictionary[String, Vector2] = {
		"health": Vector2(state.health, state.max_health()),
		"food": Vector2(state.food, 100),
		"infection": Vector2(state.infection, 100),
		"car": Vector2(state.car_health, state.build.durability()),
	}
	for key in values:
		var value := values[key]
		_bars[key].size.x = maxf(6.0, _BAR_WIDTH * clampf(value.x / maxf(1.0, value.y), 0.0, 1.0))
		_bars[key].visible = value.x > 0.0
		_bar_texts[key].text = "%s %d" % [_BARS[key][0], ceili(value.x)]
	var factory := state.factory
	_supply.text = "弹药 %d    燃油 %d / %d\n背包 %d / %d    后备箱 %d / %d" % [state.supplies["ammo"], roundi(state.fuel), state.build.tank(),
		state.bag.size(), GameState.BAG_SIZE, factory.trunk_count(), state.build.trunk()]
	var working := factory.jobs.has("grinder")
	_work.get_parent().visible = working
	if working:
		_work.text = "分解%s" % Props.ALL[factory.jobs["grinder"]["item"]]["name"]
		_work_bar.size.x = maxf(6.0, _BAR_WIDTH * factory.progress("grinder"))
	_stats.text = stats
	_clock.text = state.clock.text()
	_clock.modulate = Color(1.0, 0.55, 0.45) if state.clock.is_night() else (Color(1.0, 0.82, 0.45) if state.clock.seconds_left() < 60.0 else Color.WHITE)
	_bag_mark.visible = state.hero.can_upgrade_any()
	_quick["medkit"].text = str(state.supplies["medkit"])
	_quick["food"].text = str(state.supplies["food"])
	_quick["serum"].text = str(state.supplies["serum"])
	_quick["medkit"].get_parent().modulate.a = 1.0 if state.supplies["medkit"] > 0 and not state.is_zombie else 0.45
	_quick["food"].get_parent().modulate.a = 1.0 if state.supplies["food"] > 0 else 0.45
	_quick["serum"].get_parent().visible = state.supplies["serum"] > 0


## 做出来的东西在左边一行行冒出来，同一种会合并。
func feed(id: String, amount: int) -> void:
	for line in _feed_lines:
		if line["id"] == id:
			line["amount"] += amount
			line["left"] = 3.5
			return
	_feed_lines.append({"id": id, "amount": amount, "left": 3.5})
	if _feed_lines.size() > _feed.size():
		_feed_lines.pop_front()


static func _feed_title(id: String) -> String:
	return Hero.CRYSTALS[id]["name"] if Hero.CRYSTALS.has(id) else Factory.title(id)


func _show_feed(delta: float) -> void:
	for line in _feed_lines:
		line["left"] -= delta
	_feed_lines = _feed_lines.filter(func(line: Dictionary) -> bool: return line["left"] > 0.0)
	for i in _feed.size():
		_feed[i].visible = i < _feed_lines.size()
		if _feed[i].visible:
			_feed[i].text = "+%d %s" % [_feed_lines[i]["amount"], _feed_title(_feed_lines[i]["id"])]
			_feed[i].add_theme_color_override("font_color", Hero.CRYSTALS[_feed_lines[i]["id"]]["color"] if Hero.CRYSTALS.has(_feed_lines[i]["id"]) else Color(0.75, 1.0, 0.62))
			_feed[i].modulate.a = clampf(_feed_lines[i]["left"] * 2.0, 0.0, 1.0)


## 开车时显示油门、刹车和车速；menu 同 set_mode。
func set_driving(on: bool, speed: float, menu: Dictionary) -> void:
	_driving.visible = on
	_speed.text = "%d 公里/时" % roundi(absf(speed) * 3.6 * 1.5)
	for id in _drive_menu:
		TouchUi.set_button(_drive_menu[id], menu.get(id, "") if on else "")


func set_objective(text: String, side := "") -> void:
	_objective.text = text
	_side.text = side


## 在车外时显示攻击键和上车、对话这类按钮；坐车时显示菜单。menu 的键是按钮编号，空文字表示隐藏。
func set_mode(on_foot: bool, context: String, menu: Dictionary, near_car := false) -> void:
	_on_foot.visible = on_foot
	TouchUi.set_button(_context, context)
	TouchUi.set_button(_drive, "开车" if near_car else "")
	for id in _menu:
		TouchUi.set_button(_menu[id], menu.get(id, ""))


## 展开营地的按钮，空文字表示没有营地或者离车太远。
func set_camp(text: String, urgent: bool) -> void:
	TouchUi.set_button(_camp, text)
	_camp_urgent = urgent
	TouchUi.tint(_camp.get_parent(), TouchUi.ACTIVE_COLOR if urgent else _PANEL)


## 守着炮台时的准星，瞄准了变红。
func set_cross(on: bool, locked := false) -> void:
	_cross.visible = on
	_cross.modulate = Color(1.0, 0.35, 0.2) if locked else Color(1, 1, 1, 0.8)


## 攻击键会砸到的东西和已经砸了多少，0 时不显示进度条。
func set_target(text: String, ratio: float) -> void:
	_target.text = text
	_progress.visible = ratio > 0.0
	_progress_fill.size.x = maxf(4.0, 412.0 * clampf(ratio, 0.0, 1.0))


## 挨过打的、精英和大块头头上显示血条。
func show_foes(camera: Camera3D, foes: Array[Zombie]) -> void:
	_foe_bars.clear()
	for foe in foes:
		if foe.alive and (foe.hurt_left > 0.0 or foe.elite and foe.hunting or foe.kind == "brute"):
			var head := foe.position + Vector3.UP * (1.75 * foe.scale.y)
			if not camera.is_position_behind(head) and camera.global_position.distance_to(head) < 26.0:
				_foe_bars.append([camera.unproject_position(head), clampf(foe.health / foe.max_health, 0.0, 1.0), foe.elite or foe.kind == "brute"])
	_bars_layer.queue_redraw()


func _draw_foe_bars() -> void:
	for bar in _foe_bars:
		var wide := 130.0 if bar[2] else 84.0
		var at: Vector2 = bar[0] - Vector2(wide * 0.5, 6.0)
		_bars_layer.draw_rect(Rect2(at - Vector2(2, 2), Vector2(wide + 4, 14)), Color(0, 0, 0, 0.6))
		_bars_layer.draw_rect(Rect2(at, Vector2(wide * bar[1], 10)), Color(1.0, 0.30, 0.12) if bar[2] else Color(0.90, 0.75, 0.25))


## 目标的方位标。at 是屏幕位置，behind 表示在身后。
func set_marker(camera: Camera3D, target: Variant, distance: float) -> void:
	_marker.visible = target != null and distance > 3.0
	if not _marker.visible:
		return
	var view := _root.size
	var at := camera.unproject_position(target)
	if camera.is_position_behind(target):
		at = view - at
		at.y = view.y
	var low := Vector2(110, 230)
	var high := view - Vector2(110, 330)
	_marker.position = at.clamp(low, high)
	_marker_text.text = "%d 米" % roundi(distance)


## 屏幕上方显示几秒钟的提示，例如拆出了什么。
func show_toast(text: String) -> void:
	_toast.text = text
	_toast_left = _TOAST_SECONDS


## 屏幕中间的大字，例如第几波。
func show_alert(text: String) -> void:
	_alert.text = text
	_alert_left = 2.6


func flash_hurt() -> void:
	_hurt_left = 1.0


## options 是一串 [按钮文字, 按下后调用的函数]，按下后自动关闭。
func show_dialog(title: String, text: String, options: Array) -> void:
	_set_dialog_style(false)
	_dialog_title.text = title
	_dialog_text.text = text
	_dialog_actions.clear()
	for i in _dialog_buttons.size():
		var used := i < options.size()
		TouchUi.set_button(_dialog_buttons[i], options[i][0] if used else "")
		if used:
			_dialog_actions.append(options[i][1])
	_dialog.visible = true


## 标题画面：没有底框，看得见后面的车。
func show_title(title: String, text: String, options: Array) -> void:
	show_dialog(title, text, options)
	_set_dialog_style(true)


func _set_dialog_style(is_title: bool) -> void:
	TouchUi.tint(_dialog_title.get_parent(), Color(0.08, 0.09, 0.10, 0.0 if is_title else 0.94))
	_dialog.color.a = 0.0 if is_title else 0.45
	_dialog_title.add_theme_font_size_override("font_size", 150 if is_title else 56)
	_dialog_title.offset_top = -60.0 if is_title else 34.0
	_dialog_text.offset_top = 130.0
	_dialog_text.offset_bottom = 240.0 if is_title else 510.0


func hide_dialog() -> void:
	_dialog.visible = false


func show_map(state: GameState, current: int) -> void:
	for i in ZonePlan.ZONES.size():
		var info := ZonePlan.ZONES[i]
		var problem := "你在这里" if i == current else Quests.zone_problem(state, i)
		_zone_buttons[i].text = "%s%s\n%s\n危险 %s    特产：%s" % [info["name"], "" if problem == "" else "（%s）" % problem, info["note"], "★".repeat(info["danger"]), info["rich"]]
		_zone_buttons[i].modulate = Color.WHITE if problem == "" else TouchUi.DIM_TEXT
		TouchUi.highlight(_zone_buttons[i], Quests.step(state).get("zone", -1) == i)
	_map.visible = true


func hide_map() -> void:
	_map.visible = false


## 地图或对话框开着，不能走动。
func is_blocking() -> bool:
	return _map.visible or _dialog.visible or factory_panel.visible or bag_panel.visible


func is_dialog_open() -> bool:
	return _dialog.visible


# ---- 搭界面 ----

func _build_status() -> void:
	var y := 34.0
	for key in _BARS:
		var back := TouchUi.add_panel(_walking, Control.PRESET_TOP_LEFT, Rect2(_EDGE, y, _BAR_WIDTH + 8, 36), _PANEL, 10)
		_bars[key] = TouchUi.add_panel(back, Control.PRESET_TOP_LEFT, Rect2(4, 4, _BAR_WIDTH, 28), _BARS[key][1], 7)
		_bar_texts[key] = TouchUi.add_text(back, Control.PRESET_TOP_LEFT, Rect2(12, -1, 280, 36), 24)
		_bar_texts[key].vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		TouchUi.outline(_bar_texts[key])
		y += 42.0
	_supply = TouchUi.add_text(_walking, Control.PRESET_TOP_LEFT, Rect2(_EDGE, y + 2, 0, 0), 26)
	TouchUi.outline(_supply)
	y += 88.0
	var work := TouchUi.add_panel(_walking, Control.PRESET_TOP_LEFT, Rect2(_EDGE, y, _BAR_WIDTH + 8, 32), _PANEL, 10)
	_work_bar = TouchUi.add_panel(work, Control.PRESET_TOP_LEFT, Rect2(4, 4, _BAR_WIDTH, 24), Color(0.80, 0.50, 0.16), 7)
	_work = TouchUi.add_text(work, Control.PRESET_TOP_LEFT, Rect2(12, -2, 280, 34), 22)
	_work.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	TouchUi.outline(_work)
	for i in 5:
		var line := TouchUi.add_text(_walking, Control.PRESET_TOP_LEFT, Rect2(_EDGE + 6, y + 38 + i * 34, 300, 34), 27)
		line.add_theme_color_override("font_color", Color(0.75, 1.0, 0.62))
		TouchUi.outline(line)
		_feed.append(line)

	var box := TouchUi.add_panel(_walking, Control.PRESET_CENTER_TOP, Rect2(-430, 28, 860, 66), _PANEL, 14)
	_objective = TouchUi.add_text(box, Control.PRESET_FULL_RECT, Rect2(), 32)
	_objective.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_objective.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_side = _add_center_text(98, 26)
	_side.modulate = Color(1.0, 0.85, 0.55)
	_toast = _add_center_text(150, 34)
	_alert = _add_center_text(330, 72)
	_stats = TouchUi.add_text(_walking, Control.PRESET_TOP_RIGHT, Rect2(-_EDGE, 34, 0, 0), 24)
	_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_stats.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_stats.modulate = Color(1, 1, 1, 0.7)
	TouchUi.outline(_stats)


## 右上角的时间和背包。
func _build_corner() -> void:
	var corner := Control.PRESET_TOP_RIGHT
	var box := TouchUi.add_panel(_walking, corner, Rect2(-_EDGE - 290, 72, 290, 54), _PANEL, 12)
	_clock = TouchUi.add_text(box, Control.PRESET_FULL_RECT, Rect2(), 32)
	_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_clock.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var label := _ui.add_button(_walking, corner, Rect2(-_EDGE - 112, 136, 112, 112), action_pressed.emit.bind("bag"), 26)
	TouchUi.tint(label.get_parent(), _PANEL)
	label.text = "背包"
	label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	TouchUi.outline(label)
	TouchUi.add_icon(label.get_parent(), Rect2(14, 2, 84, 84)).texture = Icons.icon("supply:bag")
	label.move_to_front()
	_bag_mark = TouchUi.add_text(label.get_parent(), Control.PRESET_TOP_RIGHT, Rect2(-150, 34, 140, 40), 24)
	_bag_mark.text = "可升级"
	_bag_mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_bag_mark.position = Vector2(-28, 114)
	_bag_mark.modulate = Color(1.0, 0.82, 0.35)
	TouchUi.outline(_bag_mark)
	_quick["bag"] = label

	_camp = _ui.add_button(_walking, corner, Rect2(-_EDGE - 290, 136, 164, 112), action_pressed.emit.bind("camp"), 28)
	_camp.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	TouchUi.outline(_camp)
	TouchUi.add_icon(_camp.get_parent(), Rect2(42, 0, 80, 80)).texture = Icons.icon("track:fence")
	_camp.move_to_front()

	_cross = Control.new()
	_walking.add_child(_cross)
	_cross.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	for bar: Rect2 in [Rect2(-30, -2, 20, 4), Rect2(10, -2, 20, 4), Rect2(-2, -30, 4, 20), Rect2(-2, 10, 4, 20), Rect2(-3, -3, 6, 6)]:
		TouchUi.add_panel(_cross, Control.PRESET_TOP_LEFT, bar, Color.WHITE, 2)
	_cross.visible = false


func _add_center_text(y: float, font_size: int) -> Label:
	var label := TouchUi.add_text(_walking, Control.PRESET_CENTER_TOP, Rect2(0, y, 0, 0), font_size)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	TouchUi.outline(label)
	return label


func _build_actions() -> void:
	var corner := Control.PRESET_BOTTOM_RIGHT
	_attack = _add_hold("attack", _on_foot, corner, Rect2(-_EDGE - 210, -290, 210, 210), Color(0.62, 0.20, 0.12, 0.82), 105)
	var icon := TouchUi.add_icon(_attack, Rect2(30, 30, 150, 150))
	icon.texture = Icons.icon("supply:attack")
	_context = _ui.add_button(_on_foot, corner, Rect2(-_EDGE - 590, -230, 350, 120), action_pressed.emit.bind("context"), 40)
	TouchUi.tint(_context.get_parent(), Color(0.12, 0.38, 0.56, 0.92))

	_drive = _ui.add_button(_on_foot, corner, Rect2(-_EDGE - 880, -230, 270, 120), action_pressed.emit.bind("drive"), 40)
	TouchUi.tint(_drive.get_parent(), TouchUi.GOOD_COLOR)

	var x := -_EDGE - 112.0
	for id: String in ["swap", "medkit", "food", "serum"]:
		var label := _ui.add_button(_on_foot, corner, Rect2(x, -430, 112, 112), action_pressed.emit.bind(id), 26)
		TouchUi.tint(label.get_parent(), _PANEL)
		label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		label.offset_right = -10.0
		TouchUi.outline(label)
		var picture := TouchUi.add_icon(label.get_parent(), Rect2(10, 6, 92, 92))
		picture.texture = Icons.icon("supply:" + id)
		label.move_to_front()
		_quick[id] = label
		x -= 126.0

	_target = TouchUi.add_text(_on_foot, corner, Rect2(-_EDGE - 740, -88, 500, 50), 36)
	_target.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_target.modulate = Color(0.62, 0.88, 1.0)
	TouchUi.outline(_target)
	_progress = TouchUi.add_panel(_on_foot, Control.PRESET_CENTER_BOTTOM, Rect2(-210, -330, 420, 30), _PANEL, 10)
	_progress_fill = TouchUi.add_panel(_progress, Control.PRESET_TOP_LEFT, Rect2(4, 4, 412, 22), Color(0.35, 0.75, 1.0), 7)
	_progress.visible = false


## 右手踩的油门和刹车，按住才有效。
func _build_driving() -> void:
	var corner := Control.PRESET_BOTTOM_RIGHT
	for item: Array in [["gas", "油门", Rect2(-_EDGE - 230, -350, 230, 290), Color(0.18, 0.46, 0.24, 0.80)],
			["brake", "刹车\n倒车", Rect2(-_EDGE - 480, -260, 230, 200), Color(0.55, 0.20, 0.14, 0.80)]]:
		var pedal := _add_hold(item[0], _driving, corner, item[2], item[3], 34)
		var label := TouchUi.add_text(pedal, Control.PRESET_FULL_RECT, Rect2(), 42)
		label.text = item[1]
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_speed = TouchUi.add_text(_driving, corner, Rect2(-_EDGE - 480, -330, 230, 50), 40)
	_speed.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	TouchUi.outline(_speed)
	var hint := TouchUi.add_text(_driving, Control.PRESET_BOTTOM_LEFT, Rect2(_EDGE, -110, 500, 40), 28)
	hint.text = "按住这边，左右拖动打方向"
	hint.modulate = Color(1, 1, 1, 0.75)
	TouchUi.outline(hint)
	var y := 262.0
	for id: String in ["exit", "park", "auto"]:
		_drive_menu[id] = _ui.add_button(_driving, Control.PRESET_TOP_RIGHT, Rect2(-_EDGE - 250, y, 250, 92), action_pressed.emit.bind(id), 36)
		y += 104.0


func _add_hold(id: String, parent: Control, preset: Control.LayoutPreset, area: Rect2, color: Color, corner: int) -> Panel:
	_hold_panels[id] = TouchUi.add_panel(parent, preset, area, color, corner)
	return _hold_panels[id]


func _build_menu() -> void:
	var items := {"drive": Vector2(0, 0), "exit": Vector2(0, 1), "map": Vector2(0, 2), "gun": Vector2(0, 3), "up": Vector2(2, 1), "down": Vector2(2, 2),
		"factory": Vector2(1, 0), "build": Vector2(1, 1), "weapon": Vector2(1, 2), "decorate": Vector2(1, 3), "use": Vector2(2, 0), "pick": Vector2(0, 1), "skip": Vector2(0, 2)}
	const BUTTON := Vector2(270, 116)
	for id: String in items:
		var place: Vector2 = items[id]
		_menu[id] = _ui.add_button(_walking, Control.PRESET_BOTTOM_RIGHT,
			Rect2(Vector2(-_EDGE - BUTTON.x - place.x * 290, -70 - BUTTON.y - place.y * 134), BUTTON), action_pressed.emit.bind(id), 42)
		if id in ["up", "down", "pick", "drive", "use", "gun"]:
			TouchUi.tint(_menu[id].get_parent(), {"up": Color(0.25, 0.20, 0.48, 0.94), "down": Color(0.25, 0.20, 0.48, 0.94), "pick": TouchUi.ACTIVE_COLOR,
				"drive": TouchUi.GOOD_COLOR, "use": Color(0.12, 0.38, 0.56, 0.92), "gun": Color(0.62, 0.20, 0.12, 0.90)}[id])


func _build_marker() -> void:
	_walking.add_child(_marker)
	var diamond := Polygon2D.new()
	diamond.polygon = PackedVector2Array([Vector2(0, -20), Vector2(15, 0), Vector2(0, 20), Vector2(-15, 0)])
	diamond.color = Color(1.0, 0.75, 0.2)
	_marker.add_child(diamond)
	_marker_text = TouchUi.add_text(_marker, Control.PRESET_TOP_LEFT, Rect2(-60, 20, 120, 34), 26)
	_marker_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	TouchUi.outline(_marker_text)
	_marker.visible = false


func _build_map() -> void:
	_root.add_child(_map)
	_map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_map.color = Color(0.03, 0.04, 0.05, 0.86)
	_map.visible = false
	var title := TouchUi.add_text(_map, Control.PRESET_CENTER, Rect2(-560, -440, 1120, 80), 52)
	title.text = "开去哪里？"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for i in ZonePlan.ZONES.size():
		_zone_buttons.append(_ui.add_button(_map, Control.PRESET_CENTER,
			Rect2(Vector2(-840 + i % 2 * 850, -330 + i / 2 * 206), Vector2(830, 190)), zone_chosen.emit.bind(i), 34))
	var back := _ui.add_button(_map, Control.PRESET_CENTER, Rect2(-200, 310, 400, 110), hide_map)
	back.text = "返回"


func _build_dialog() -> void:
	_root.add_child(_dialog)
	_dialog.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dialog.color = Color(0, 0, 0, 0.45)
	_dialog.visible = false
	var box := TouchUi.add_panel(_dialog, Control.PRESET_CENTER, Rect2(-640, -400, 1280, 800), Color(0.08, 0.09, 0.10, 0.94), 26)
	_dialog_title = TouchUi.add_text(box, Control.PRESET_TOP_WIDE, Rect2(40, 34, -80, 80), 56)
	_dialog_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dialog_text = TouchUi.add_text(box, Control.PRESET_TOP_WIDE, Rect2(70, 130, -140, 380), 34)
	_dialog_text.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_dialog_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dialog_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	TouchUi.outline(_dialog_title)
	TouchUi.outline(_dialog_text)
	for i in 4:
		_dialog_buttons.append(_ui.add_button(box, Control.PRESET_TOP_LEFT,
			Rect2(60 + i % 2 * 590, 530 + i / 2 * 130, 570, 114), _press_dialog.bind(i), 38))


func _press_dialog(index: int) -> void:
	var action := _dialog_actions[index]
	_dialog.visible = false
	action.call()


func _add_circle(radius: float) -> Panel:
	var circle := TouchUi.add_panel(_walking, Control.PRESET_TOP_LEFT,
		Rect2(Vector2.ZERO, Vector2.ONE * radius * 2.0), Color(1, 1, 1, 0.22), int(radius))
	circle.visible = false
	return circle
