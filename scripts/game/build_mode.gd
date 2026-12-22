class_name BuildMode
extends Node3D
## 改造时的镜头和操作：把 CarBuild 的规则翻译成清单、预览和摆放。
## 车体和车外看外观，可以拖动转圈；车内和装饰是掀开车顶的俯视图。

signal changed
signal closed

enum Tab { BODY, MOUNTS, FACILITIES, FOUND }

const _TAN_HALF_FOV := 0.4142 # 45° 视角的一半
const _ORBIT_DISTANCE := 9.5
const _NOTHING := -1

@export var car: Car
@export var controls: TouchControls
@export var hud: Hud

var build: CarBuild

var _panel: BuildPanel
var _camera := Camera3D.new()
var _tab := Tab.BODY
var _page := 0
var _yaw := -145.0
var _pitch := -18.0

## 正在俯视摆放。
var _placing := false
## 手上拿着的设施编号，空表示没拿。
var _held := ""
var _held_cell := Vector2i.ZERO
var _held_turns := 0
## 拿的是已经摆好的第几件；新做的是 _NOTHING。
var _held_index := _NOTHING
var _ghost: Node3D


func _ready() -> void:
	add_child(_camera)
	_camera.fov = 45.0
	_camera.near = 0.1
	_camera.far = 170.0
	_panel = hud.build_panel
	_panel.closed.connect(closed.emit)
	_panel.tab_chosen.connect(_on_tab)
	_panel.page_turned.connect(_on_page)
	_panel.arrange_pressed.connect(_on_arrange)
	_panel.gift_pressed.connect(_on_gift)
	_panel.rotate_pressed.connect(_on_rotate)
	_panel.confirm_pressed.connect(_on_confirm)
	_panel.remove_pressed.connect(_on_remove)
	_panel.cancel_pressed.connect(_on_cancel)
	controls.pointed.connect(_on_pointed)
	get_viewport().size_changed.connect(_aim_camera)


func open() -> void:
	_panel.visible = true
	_placing = false
	_camera.make_current()
	_refresh()


func close() -> void:
	_drop()
	_panel.visible = false
	car.set_layout_view(false)


func is_open() -> bool:
	return _panel.visible


# ---- 清单 ----

func _refresh() -> void:
	car.hide_furniture(_held_index)
	if _placing:
		_show_placing()
	else:
		var rows := _make_rows()
		_page = clampi(_page, 0, BuildPanel.page_count(rows.size()) - 1)
		_panel.show_list(_tab, _header(), rows, _page, _tab >= Tab.FACILITIES and not build.placed.is_empty())
	var inside := _placing or _tab >= Tab.FACILITIES
	car.show_interior(inside)
	car.set_layout_view(inside)
	_aim_camera()


func _header() -> String:
	var stock: Array[String] = []
	for material in Catalog.MATERIALS:
		stock.append("%s %d" % [Catalog.MATERIALS[material], build.materials[material]])
	var level := build.home_level()
	var goal := ""
	if level + 1 < Catalog.HOME_LEVELS.size():
		var next := Catalog.HOME_LEVELS[level + 1]
		goal = "，到 %d 升为“%s”" % [next["comfort"], next["name"]]
	return "%s（每种最多 %d）\n家：%s  温馨度 %d%s\n供电 %d / %d    车体耐久 %d" % [
		"  ".join(stock), build.storage(), Catalog.HOME_LEVELS[level]["name"], build.comfort(), goal,
		build.power_used(), build.power_supply(), build.durability()]


func _make_rows() -> Array[BuildPanel.Row]:
	var rows: Array[BuildPanel.Row] = []
	match _tab:
		Tab.BODY:
			for track in Catalog.TRACKS:
				rows.append(_track_row(track))
			rows.append(_paint_row())
		Tab.MOUNTS:
			for id in Catalog.MOUNTS:
				rows.append(_mount_row(id))
		Tab.FACILITIES, Tab.FOUND:
			for id in Catalog.FACILITIES:
				if Catalog.is_found_item(id) == (_tab == Tab.FOUND):
					rows.append(_facility_row(id))
	return rows


func _track_row(track: String) -> BuildPanel.Row:
	var info := Catalog.TRACKS[track]
	var next := build.next_level(track)
	var row := BuildPanel.Row.new()
	row.title = "%s  %d / %d 级" % [info["name"], build.levels[track], info["levels"].size()]
	if next.is_empty():
		row.note = "已经满级"
		return row
	row.note = _describe(next)
	_offer(row, "升级", next, build.upgrade_problem(track), func() -> void:
		build.upgrade(track)
		_apply())
	return row


func _paint_row() -> BuildPanel.Row:
	var row := BuildPanel.Row.new()
	row.title = "车身颜色  %s" % Catalog.PAINTS[build.paint]["name"]
	row.note = "共 %d 种颜色，随时可换" % Catalog.PAINTS.size()
	row.detail = "免费"
	row.action = "换色"
	row.can_act = true
	row.on_action = func() -> void:
		build.next_paint()
		_apply()
	return row


func _mount_row(id: String) -> BuildPanel.Row:
	var info := Catalog.MOUNTS[id]
	var used := build.slots_with(id)
	var row := BuildPanel.Row.new()
	row.title = info["name"] + _count_text("已装", used.size())
	row.note = "%s（%s）" % [_describe(info), _fits_text(info["fits"])]
	_offer(row, "安装", info, build.mount_problem(id), func() -> void:
		build.mount(id)
		_apply())
	if not used.is_empty():
		var problem := build.unmount_problem(used[-1])
		row.undo = "拆下"
		row.can_undo = problem == ""
		row.on_undo = func() -> void:
			build.unmount(used[-1])
			_apply()
	return row


func _facility_row(id: String) -> BuildPanel.Row:
	var info := Catalog.FACILITIES[id]
	var count := build.placed.filter(func(item: CarBuild.Placement) -> bool: return item.id == id).size()
	var row := BuildPanel.Row.new()
	row.title = info["name"] + _count_text("已摆", count)
	row.note = "%s，占 %d×%d 格" % [_describe(info), info["size"].x, info["size"].y]
	var is_found := Catalog.is_found_item(id)
	_offer(row, "摆放" if is_found else "制作", info, build.craft_problem(id), _hold_new.bind(id))
	if is_found and row.can_act:
		row.detail = "手上有 %d 件" % build.found[id]
	return row


func _offer(row: BuildPanel.Row, action: String, info: Dictionary, problem: String, act: Callable) -> void:
	row.action = action
	row.can_act = problem == ""
	row.detail = Catalog.describe(info.get("cost", {})) if row.can_act else problem
	row.on_action = act


static func _count_text(word: String, count: int) -> String:
	return "  %s %d" % [word, count] if count > 0 else ""


## 说明里补上温馨度和用电，车体等级的说明只写了效果。
static func _describe(info: Dictionary) -> String:
	var text: String = info["note"]
	if info.has("comfort") and not "温馨度" in text:
		text += "，温馨度 +%d" % info["comfort"]
	if info.get("power", 0) < 0:
		text += "，用电 %d" % -info["power"]
	return text


static func _fits_text(kinds: Array) -> String:
	var names: Array[String] = []
	for slot in Catalog.SLOTS:
		var title: String = Catalog.SLOTS[slot]
		if Catalog.slot_kind(slot) in kinds and not title in names:
			names.append(title)
	return "、".join(names)


func _apply() -> void:
	car.rebuild(build)
	changed.emit()
	_refresh()


func _on_tab(index: int) -> void:
	_tab = index as Tab
	_page = 0
	_refresh()


func _on_page(step: int) -> void:
	_page += step
	_refresh()


func _on_gift() -> void:
	for material in Catalog.MATERIALS:
		build.materials[material] = maxi(build.materials[material], build.storage())
	for id in Catalog.FACILITIES:
		if Catalog.is_found_item(id) and build.found.get(id, 0) == 0:
			build.gain_found(id)
	changed.emit()
	_refresh()


# ---- 摆放 ----

func _on_arrange() -> void:
	_placing = true
	_refresh()


func _hold_new(id: String) -> void:
	_placing = true
	_held = id
	_held_index = _NOTHING
	_held_turns = 0
	_held_cell = build.suggest_cell(id, 0)
	# 靠右墙时默认转过来面朝过道。
	if _held_cell.x == Catalog.COLUMNS - 1:
		_held_turns = 2
	_refresh()


func _hold_placed(index: int) -> void:
	var item := build.placed[index]
	_held = item.id
	_held_index = index
	_held_cell = item.cell
	_held_turns = item.turns
	_refresh()


func _drop() -> void:
	_held = ""
	_held_index = _NOTHING
	if _ghost != null:
		_ghost.free()
		_ghost = null


func _held_area() -> Rect2i:
	return Rect2i(_held_cell, Catalog.footprint(_held, _held_turns))


func _show_placing() -> void:
	if _ghost != null:
		_ghost.free()
		_ghost = null
	if _held == "":
		_panel.show_placing("点一件东西，可以搬动、旋转或拆除", false, false, false)
		return
	var problem := build.place_problem(_held, _held_cell, _held_turns, _held_index)
	_ghost = Node3D.new()
	add_child(_ghost)
	# 抬到所有家具上方，重叠时也看得见；俯视图没有透视，位置不会偏。
	_ghost.position.y = Car.INNER_HEIGHT
	_ghost.add_child(Car.make_furniture(_held, _held_area(), _held_turns))
	var size := Vector2(_held_area().size) * Car.CELL
	Greybox.add_cube(_ghost, Car.area_center(_held_area()) + Vector3.UP * 0.02,
		Vector3(size.x + 0.06, 0.02, size.y + 0.06), Greybox.GOOD_GLOW if problem == "" else Greybox.BAD_GLOW)
	var text: String = Catalog.FACILITIES[_held]["name"]
	var can_remove := false
	if _held_index != _NOTHING:
		var reason := build.remove_problem(_held_index)
		can_remove = reason == ""
		if reason != "":
			text += "（拆除前%s）" % reason
	text += "\n" + ("拖到想放的位置" if problem == "" else problem)
	_panel.show_placing(text, true, problem == "", can_remove)


func _on_rotate() -> void:
	if _held == "":
		return
	_held_turns = (_held_turns + 1) % 4
	_move_held(_held_cell)


## 把手上的东西移到某格，整体留在车厢范围内。
func _move_held(cell: Vector2i) -> void:
	var limit := Vector2i(Catalog.COLUMNS, build.rows()) - Catalog.footprint(_held, _held_turns)
	_held_cell = cell.clamp(Vector2i.ZERO, limit.max(Vector2i.ZERO))
	_refresh()


func _on_confirm() -> void:
	var is_new := _held_index == _NOTHING
	var done := build.place(_held, _held_cell, _held_turns) if is_new \
		else build.move(_held_index, _held_cell, _held_turns)
	if not done:
		return
	_drop()
	_placing = not is_new
	_apply()


func _on_remove() -> void:
	if _held_index == _NOTHING or not build.remove(_held_index):
		return
	_drop()
	_apply()


func _on_cancel() -> void:
	if _held == "" or _held_index == _NOTHING:
		_placing = false
	_drop()
	_refresh()


func _on_pointed(at: Vector2, relative: Vector2) -> void:
	if not is_open():
		return
	if _placing:
		var grid := Car.to_grid(_camera.project_ray_origin(at))
		if _held != "":
			var corner := grid - Vector2(Catalog.footprint(_held, _held_turns)) * 0.5
			var cell := Vector2i(corner.round())
			if cell != _held_cell:
				_move_held(cell)
		elif relative == Vector2.ZERO:
			var index := build.placement_at(Vector2i(grid.floor()))
			if index != _NOTHING:
				_hold_placed(index)
	elif _tab < Tab.FACILITIES:
		_yaw -= relative.x * 0.25
		_pitch = clampf(_pitch - relative.y * 0.15, -60.0, -4.0)
		_aim_camera()


# ---- 镜头 ----

func _aim_camera() -> void:
	if build == null:
		return
	var view := get_viewport().get_visible_rect().size
	var hidden := 0.0 if _placing else BuildPanel.LIST_WIDTH
	var middle := (car.inner_back() + Car.INNER_FRONT) * 0.5
	if _placing or _tab >= Tab.FACILITIES:
		var length := car.inner_back() - Car.INNER_FRONT
		var meters_per_pixel := maxf((length + 1.0) / (view.x - hidden), 2.6 / 800.0)
		_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		_camera.size = meters_per_pixel * view.y
		_camera.h_offset = 0.0
		# 正上方往下看，车头在屏幕左边。
		_camera.transform = Transform3D(Basis(Vector3.BACK, Vector3.RIGHT, Vector3.UP),
			Vector3(0, 12, middle + hidden * 0.5 * meters_per_pixel))
	else:
		var distance := _ORBIT_DISTANCE + (car.inner_back() - 2.2)
		_camera.projection = Camera3D.PROJECTION_PERSPECTIVE
		_camera.h_offset = hidden / view.y * distance * _TAN_HALF_FOV
		var turn := Basis.from_euler(Vector3(deg_to_rad(_pitch), deg_to_rad(_yaw), 0))
		_camera.transform = Transform3D(turn, Vector3(0, 1.3, middle) + turn.z * distance)
