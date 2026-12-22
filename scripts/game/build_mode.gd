class_name BuildMode
extends Node3D
## 改造时的镜头和操作：把 CarBuild 的规则翻译成图标、预览和摆放。
## 车体和车外看外观，可以拖动转圈；车内和装饰是掀开车顶的俯视图。
## 选中一项时，车上用蓝光显示装好以后的样子。

signal changed
signal closed
signal weld_requested

enum Tab { BODY, MOUNTS, MACHINES, FACILITIES, FOUND, SUPPLIES }

const TAN_HALF_FOV := 0.4142 # 45° 视角的一半
const _NOTHING := -1

@export var car: Car
@export var controls: TouchControls
@export var hud: Hud

var state: GameState

var _panel: BuildPanel
var _camera := Camera3D.new()
var _tab := Tab.BODY
## 选中的图标编号，见 Icons。
var _chosen := ""
var _yaw := -145.0
var _pitch := -18.0
var _preview: Node3D

## 正在俯视摆放，手上拿着的设施编号。
var _placing := false
var _held := ""
var _held_cell := Vector2i.ZERO
var _held_turns := 0
## 拿的是已经摆好的第几件；新做的是 _NOTHING。
var _held_index := _NOTHING
## 手指正拖着家具走，两边的栏还留着；松手就放下。
var _dragging := false
## 从格子上按下、还没拖进车里的设施编号。
var _carrying := ""
## 拖之前家具在哪，放不下时退回去。
var _origin := Vector2i.ZERO
## 手指按下后有没有挪动过，没挪动就是点一下。
var _pressed_index := _NOTHING
var _travel := 0.0
## 手指按在画面上，而不是按钮上。
var _pointing := false
var _zoom := 1.0


func _ready() -> void:
	add_child(_camera)
	_camera.fov = 45.0
	_camera.near = 0.1
	_camera.far = 230.0
	_panel = hud.build_panel
	_panel.closed.connect(closed.emit)
	_panel.tab_chosen.connect(_on_tab)
	_panel.body_chosen.connect(func(id: String) -> void: _choose("body:" + id))
	_panel.weld_pressed.connect(weld_requested.emit)
	_panel.gift_pressed.connect(_on_gift)
	_panel.rotate_pressed.connect(_on_rotate)
	_panel.confirm_pressed.connect(_on_confirm)
	_panel.remove_pressed.connect(_on_remove)
	_panel.cancel_pressed.connect(_on_cancel)
	controls.pointed.connect(_on_pointed)
	controls.carried.connect(_on_carried)
	controls.released.connect(_on_released)
	controls.pinched.connect(func(ratio: float) -> void:
		if is_open() and not _placing and not _is_inside_tab():
			_zoom = clampf(_zoom / ratio, 0.5, 1.4)
			_aim_camera())
	get_viewport().size_changed.connect(func() -> void:
		if is_open():
			_aim_camera())


func open() -> void:
	_panel.visible = true
	# 车停在哪里、朝哪边，镜头就跟到哪里。
	transform = car.transform
	_zoom = 1.0
	_drop()
	_chosen = ""
	_camera.make_current()
	_refresh()


func close() -> void:
	_drop()
	_clear_preview()
	_panel.visible = false
	car.set_layout_view(false)


func is_open() -> bool:
	return _panel.visible


# ---- 清单 ----

func _refresh() -> void:
	var build := state.build
	var inside := _placing or _is_inside_tab()
	car.show_interior(inside)
	car.set_layout_view(inside)
	car.hide_furniture(_held_index)
	_clear_preview()
	if _placing and not _dragging:
		_show_placing()
	elif _dragging:
		_show_held(state.build.place_problem(_held, _held_cell, _held_turns, _held_index))
	else:
		_panel.show_items(_tab, _make_tiles(), _chosen, _status_text())
		var notes := {}
		for id in Catalog.BODIES:
			var problem := build.body_problem(id)
			notes[id] = "可以换" if problem == "" else problem
		_panel.show_bodies(build.body, _chosen.trim_prefix("body:"), notes)
		_panel.show_offer(_make_offer())
		_show_preview()
	_aim_camera()


func _is_inside_tab() -> bool:
	return _tab in [Tab.MACHINES, Tab.FACILITIES, Tab.FOUND]


func _status_text() -> String:
	var build := state.build
	var stock: Array[String] = []
	var index := 0
	for material in Catalog.MATERIALS:
		stock.append("%s %d%s" % [Catalog.MATERIALS[material], build.materials[material], "\n" if index % 2 == 1 else "    "])
		index += 1
	var level := build.home_level()
	var goal := "已经是最高级"
	if level + 1 < Catalog.HOME_LEVELS.size():
		var next := Catalog.HOME_LEVELS[level + 1]
		goal = "到 %d 升为“%s”" % [next["comfort"], next["name"]]
	return "家：%s  温馨度 %d\n%s\n供电 %d / %d    耐久 %d\n%s每种最多存 %d" % [
		Catalog.HOME_LEVELS[level]["name"], build.comfort(), goal,
		build.power_used(), build.power_supply(), build.durability(), "".join(stock), build.storage()]


func _make_tiles() -> Array[TileGrid.Tile]:
	var tiles: Array[TileGrid.Tile] = []
	var build := state.build
	match _tab:
		Tab.BODY:
			for track in Catalog.TRACKS:
				tiles.append(_tile("track:" + track, Catalog.TRACKS[track]["name"],
					"%d/%d" % [build.levels[track], Catalog.TRACKS[track]["levels"].size()], build.upgrade_problem(track) == ""))
			tiles.append(_tile("body:" + build.body, "换颜色", Catalog.PAINTS[build.paint]["name"], true))
		Tab.MOUNTS:
			for id in Catalog.MOUNTS:
				tiles.append(_tile("mount:" + id, Catalog.MOUNTS[id]["name"],
					_count(build.slots_with(id).size()), build.mount_problem(id) == ""))
		Tab.MACHINES, Tab.FACILITIES, Tab.FOUND:
			for id in Catalog.FACILITIES:
				if _tab_of(id) == _tab:
					tiles.append(_tile("facility:" + id, Catalog.FACILITIES[id]["name"],
						_count(_placed_count(id)), build.craft_problem(id) == ""))
		Tab.SUPPLIES:
			for id in GameState.RECIPES:
				var owned := "" if not state.supplies.has(id) else str(state.supplies[id])
				tiles.append(_tile("supply:" + id, GameState.RECIPES[id]["name"], owned, state.recipe_problem(id) == ""))
	return tiles


static func _tab_of(facility: String) -> Tab:
	if Catalog.is_machine(facility):
		return Tab.MACHINES
	return Tab.FOUND if Catalog.is_found_item(facility) else Tab.FACILITIES


func _tile(key: String, title: String, badge: String, bright: bool) -> TileGrid.Tile:
	var tile := TileGrid.Tile.new()
	tile.key = key
	tile.title = title
	tile.badge = badge
	tile.bright = bright
	tile.on_press = _choose.bind(key)
	return tile


static func _count(number: int) -> String:
	return "×%d" % number if number > 0 else ""


func _placed_count(id: String) -> int:
	return state.build.placed.filter(func(item: CarBuild.Placement) -> bool: return item.id == id).size()


func _choose(key: String) -> void:
	# 车体页里的车身图标用来换颜色。
	if key == "body:" + state.build.body and _tab == Tab.BODY and _chosen == key:
		state.build.next_paint()
		_apply()
		return
	_chosen = key
	var id := key.get_slice(":", 1)
	_carrying = id if key.begins_with("facility:") and state.build.craft_problem(id) == "" else ""
	_refresh()


func _make_offer() -> BuildPanel.Offer:
	if _chosen == "":
		return null
	var id := _chosen.get_slice(":", 1)
	match _chosen.get_slice(":", 0):
		"track":
			return _track_offer(id)
		"body":
			return _body_offer(id)
		"mount":
			return _mount_offer(id)
		"facility":
			return _facility_offer(id)
	return _supply_offer(id)


func _track_offer(track: String) -> BuildPanel.Offer:
	var info := Catalog.TRACKS[track]
	var next := state.build.next_level(track)
	var offer := BuildPanel.Offer.new()
	offer.title = "%s  %d / %d 级" % [info["name"], state.build.levels[track], info["levels"].size()]
	if next.is_empty():
		offer.note = "已经满级"
		return offer
	offer.note = _describe(next)
	_price(offer, "升级", next, state.build.upgrade_problem(track), func() -> void:
		state.build.upgrade(track)
		_apply())
	return offer


func _body_offer(id: String) -> BuildPanel.Offer:
	var info := Catalog.BODIES[id]
	var offer := BuildPanel.Offer.new()
	offer.title = info["name"]
	if id == state.build.body:
		offer.note = "车身颜色：%s。共 %d 种颜色，随时可换。" % [Catalog.PAINTS[state.build.paint]["name"], Catalog.PAINTS.size()]
		offer.detail = "免费"
		offer.action = "换颜色"
		offer.can_act = true
		offer.on_action = func() -> void:
			state.build.next_paint()
			_apply()
		return offer
	offer.note = "%s。%d×%d 格，耐久 %d。车上的东西会拆下来全部退给你。" % [
		info["note"], info["columns"], info["rows"], info["durability"]]
	_price(offer, "换车", info, state.build.body_problem(id), func() -> void:
		state.change_body(id)
		_chosen = ""
		_apply())
	return offer


func _mount_offer(id: String) -> BuildPanel.Offer:
	var build := state.build
	var info := Catalog.MOUNTS[id]
	var used := build.slots_with(id)
	var offer := BuildPanel.Offer.new()
	offer.title = info["name"] + ("  已装 %d" % used.size() if not used.is_empty() else "")
	offer.note = "%s（%s）" % [_describe(info), _fits_text(info["fits"])]
	_price(offer, "安装", info, build.mount_problem(id), func() -> void:
		build.mount(id)
		_apply())
	if not used.is_empty():
		offer.undo = "拆下"
		offer.can_undo = build.unmount_problem(used[-1]) == ""
		offer.on_undo = func() -> void:
			build.unmount(used[-1])
			_apply()
	return offer


func _facility_offer(id: String) -> BuildPanel.Offer:
	var info := Catalog.FACILITIES[id]
	var offer := BuildPanel.Offer.new()
	offer.title = info["name"]
	offer.note = "%s，占 %d×%d 格。拖进车里就能放。" % [_describe(info), info["size"].x, info["size"].y]
	var is_found := Catalog.is_found_item(id)
	_price(offer, "摆放" if is_found else "制作", info, state.build.craft_problem(id), _hold_new.bind(id))
	if is_found and offer.can_act:
		offer.detail = "手上有 %d 件" % state.build.found[id]
	return offer


func _supply_offer(id: String) -> BuildPanel.Offer:
	var info := GameState.RECIPES[id]
	var offer := BuildPanel.Offer.new()
	offer.title = info["name"]
	offer.note = info["note"]
	_price(offer, "制作" if id != "repair" else "修理", info, state.recipe_problem(id), func() -> void:
		state.make(id)
		_apply())
	return offer


func _price(offer: BuildPanel.Offer, action: String, info: Dictionary, problem: String, act: Callable) -> void:
	offer.action = action
	offer.can_act = problem == ""
	offer.detail = "需要 " + Catalog.describe(info.get("cost", {})) if offer.can_act else problem
	offer.on_action = act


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
	Sounds.play("weld", -8.0)
	car.rebuild(state.build, state.turret_gun())
	changed.emit()
	_refresh()


func _on_tab(index: int) -> void:
	_tab = index as Tab
	_chosen = ""
	_panel.grid.first_page()
	_refresh()


func _on_gift() -> void:
	state.gift()
	changed.emit()
	_refresh()


# ---- 蓝光预览 ----

func _clear_preview() -> void:
	if _preview != null:
		_preview.free()
		_preview = null


func _show_preview() -> void:
	car.visible = true
	if _chosen == "":
		return
	var id := _chosen.get_slice(":", 1)
	var build := state.build
	match _chosen.get_slice(":", 0):
		"mount":
			var slot := build.free_slot(id)
			if slot != "":
				_add_preview(Shapes.model(PartModels.MOUNTS[id]), car.slot_transform(slot, id))
		"body":
			if id != build.body:
				var other := CarBuild.new()
				other.body = id
				other.paint = Catalog.BODIES[id]["paint"]
				_add_preview(Shapes.add_mesh(null, Shapes.merge(Car.shell_parts(other), false)), Transform3D.IDENTITY)
				car.show_interior(true)
				car.visible = false
		"track":
			if not build.next_level(id).is_empty():
				var parts := Car.upgrade_parts(build, id)
				if not parts.is_empty():
					_add_preview(Shapes.add_mesh(null, Shapes.merge(parts, false)), Transform3D.IDENTITY)
	car.visible = _preview == null or not _chosen.begins_with("body:")


func _add_preview(model: MeshInstance3D, pose: Transform3D) -> void:
	_preview = Node3D.new()
	add_child(_preview)
	_preview.transform = pose
	_preview.add_child(model)
	model.material_override = Shapes.hologram()


# ---- 摆放 ----

func _hold_new(id: String) -> void:
	_placing = true
	_held = id
	_held_index = _NOTHING
	_held_turns = 0
	_held_cell = state.build.suggest_cell(id, 0)
	# 靠右墙时默认转过来面朝过道。
	if _held_cell.x == state.build.columns() - 1:
		_held_turns = 2
	_refresh()


func _hold_placed(index: int) -> void:
	_take_placed(index)
	_refresh()


func _take_placed(index: int) -> void:
	var item := state.build.placed[index]
	_origin = item.cell
	_placing = true
	_held = item.id
	_held_index = index
	_held_cell = item.cell
	_held_turns = item.turns


func _drop() -> void:
	_placing = false
	_dragging = false
	_carrying = ""
	_held = ""
	_held_index = _NOTHING


func _held_area() -> Rect2i:
	return Rect2i(_held_cell, Catalog.footprint(_held, _held_turns))


func _show_placing() -> void:
	var build := state.build
	var problem := build.place_problem(_held, _held_cell, _held_turns, _held_index)
	_show_held(problem)
	var text: String = Catalog.FACILITIES[_held]["name"]
	var can_remove := false
	if _held_index != _NOTHING:
		var reason := build.remove_problem(_held_index)
		can_remove = reason == ""
		if reason != "":
			text += "（%s）" % (reason if reason.begins_with("车上") else "拆除前" + reason)
	text += "\n" + ("拖到想放的位置，松手就放下" if problem == "" else problem)
	_panel.show_placing(text, problem == "", can_remove)


## 手上的家具和脚下的绿框、红框。
func _show_held(problem: String) -> void:
	_clear_preview()
	_preview = Node3D.new()
	add_child(_preview)
	# 抬到所有家具上方，重叠时也看得见；俯视图没有透视，位置不会偏。
	_preview.position.y = car.inner_height()
	_preview.add_child(car.make_furniture(_held, _held_area(), _held_turns))
	var size := Vector2(_held_area().size) * Car.CELL
	Shapes.add_cube(_preview, car.area_center(_held_area()) + Vector3.UP * 0.02,
		Vector3(size.x + 0.06, 0.02, size.y + 0.06), Shapes.GOOD_GLOW if problem == "" else Shapes.BAD_GLOW)


func _on_rotate() -> void:
	_held_turns = (_held_turns + 1) % 4
	_move_held(_held_cell)


## 把手上的东西移到某格，整体留在车厢范围内。
func _move_held(cell: Vector2i) -> void:
	var limit := Vector2i(state.build.columns(), state.build.rows()) - Catalog.footprint(_held, _held_turns)
	_held_cell = cell.clamp(Vector2i.ZERO, limit.max(Vector2i.ZERO))
	_refresh()


func _on_confirm() -> void:
	var done := state.build.place(_held, _held_cell, _held_turns) if _held_index == _NOTHING \
		else state.build.move(_held_index, _held_cell, _held_turns)
	if not done:
		return
	_drop()
	_apply()


func _on_remove() -> void:
	if _held_index == _NOTHING or not state.build.remove(_held_index):
		return
	_drop()
	_apply()


func _on_cancel() -> void:
	_drop()
	_refresh()


func _on_pointed(at: Vector2, relative: Vector2) -> void:
	if not is_open():
		return
	if relative == Vector2.ZERO:
		_travel = 0.0
		_pointing = true
		_pressed_index = state.build.placement_at(Vector2i(_grid_at(at).floor())) if _is_inside_tab() and not _placing else _NOTHING
	_travel += relative.length()
	if _dragging or _placing:
		_drag_to(at)
	elif _is_inside_tab():
		if _pressed_index != _NOTHING and _travel > 16.0:
			_take_placed(_pressed_index)
			_dragging = true
			_drag_to(at)
	else:
		_yaw -= relative.x * 0.25
		_pitch = clampf(_pitch - relative.y * 0.15, -60.0, -4.0)
		_aim_camera()


## 从格子里把家具直接拖进车里。
func _on_carried(at: Vector2) -> void:
	if not is_open() or _carrying == "" and not _dragging:
		return
	if not _dragging:
		if at.x < BuildPanel.LEFT:
			return
		_placing = true
		_dragging = true
		_held = _carrying
		_held_index = _NOTHING
		_held_turns = 0
		_held_cell = Vector2i(-99, 0)
	_drag_to(at)


## 松手就放下。放不下时，新拿的留在手上接着挪，搬动的退回原处。
func _on_released(_at: Vector2) -> void:
	_carrying = ""
	var pointing := _pointing
	_pointing = false
	if not is_open():
		return
	if not _dragging:
		if not pointing:
			return
		if _placing:
			_on_confirm()
		elif _pressed_index != _NOTHING:
			_hold_placed(_pressed_index)
		_pressed_index = _NOTHING
		return
	_pressed_index = _NOTHING
	_dragging = false
	if state.build.place_problem(_held, _held_cell, _held_turns, _held_index) == "":
		_on_confirm()
	elif _held_index != _NOTHING:
		_held_cell = _origin
		_on_confirm()
	else:
		_refresh()


func _drag_to(at: Vector2) -> void:
	var corner := _grid_at(at) - Vector2(Catalog.footprint(_held, _held_turns)) * 0.5
	var cell := Vector2i(corner.round())
	if _held_cell.x == -99 or cell != _held_cell:
		# 靠右墙时转过来面朝过道。
		if _dragging and _held_index == _NOTHING and Catalog.footprint(_held, 0).x == 1:
			_held_turns = 2 if cell.x >= state.build.columns() - 1 else 0
		_move_held(cell)


func _grid_at(at: Vector2) -> Vector2:
	return car.to_grid(to_local(_camera.project_ray_origin(at)))


# ---- 镜头 ----

func _aim_camera() -> void:
	var view := get_viewport().get_visible_rect().size
	var alone := _placing and not _dragging
	var side := 0.0 if alone else BuildPanel.LEFT - BuildPanel.RIGHT
	var free := view.x - (0.0 if alone else BuildPanel.LEFT + BuildPanel.RIGHT)
	var bottom := 0.0 if alone else BuildPanel.BOTTOM
	if _placing or _is_inside_tab():
		var middle := (car.inner_back() + car.inner_front()) * 0.5
		var length := car.inner_back() - car.inner_front()
		var width := car.half_width() * 2.0 + 0.6
		var per_pixel := maxf((length + 0.8) / free, width / (view.y - bottom - (330.0 if alone else 60.0)))
		_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		_camera.size = per_pixel * view.y
		_camera.h_offset = 0.0
		_camera.v_offset = 0.0
		# 正上方往下看，车头在屏幕左边。
		_camera.transform = Transform3D(Basis(Vector3.BACK, Vector3.RIGHT, Vector3.UP),
			Vector3(-bottom * 0.5 * per_pixel, 12, middle - side * 0.5 * per_pixel))
	else:
		# 预览别的车身时按那辆车的大小来取景。
		var id := _chosen.trim_prefix("body:") if _chosen.begins_with("body:") else state.build.body
		orbit_car(_camera, Catalog.body_boxes(id, state.build.rows() if id == state.build.body else Catalog.BODIES[id]["rows"]),
			_yaw, _pitch, view, BuildPanel.BOTTOM, _zoom)


static func orbit_car(camera: Camera3D, boxes: Array[AABB], yaw: float, pitch: float, view: Vector2, bottom: float, zoom := 1.0) -> void:
	var shell := boxes[0].merge(boxes[1])
	orbit(camera, shell.get_center() + Vector3.UP * 0.1, yaw, pitch,
		(maxf(shell.size.z * 0.95, shell.size.y * 2.2) + 1.8) * zoom, view, BuildPanel.LEFT, BuildPanel.RIGHT, bottom)


## 绕着一点看，让宽 wide 米的东西落在左右两栏之间。拼装界面也用。
static func orbit(
		camera: Camera3D, center: Vector3, yaw: float, pitch: float, wide: float,
		view: Vector2, left: float, right: float, bottom: float) -> void:
	var free := maxf(view.x - left - right, 300.0)
	var distance := wide / (free / view.y * 2.0 * TAN_HALF_FOV)
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.h_offset = -(left - right) / view.y * distance * TAN_HALF_FOV
	camera.v_offset = -bottom / view.y * distance * TAN_HALF_FOV
	var turn := Basis.from_euler(Vector3(deg_to_rad(pitch), deg_to_rad(yaw), 0))
	camera.transform = Transform3D(turn, center + turn.z * distance)
