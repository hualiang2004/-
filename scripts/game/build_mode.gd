class_name BuildMode
extends Node3D
## 改造时的镜头和操作：把 CarBuild 的规则翻译成图标、预览和摆放。
## 车体和车外看外观；墙地、家具、装饰、机器看车里，可以像看娃娃屋一样从上面看，也可以站进去看。
## 拖空白处转视角，拖家具就搬家具。选中车外的一项时，车上用蓝光显示装好以后的样子。
## 做好的东西都先进背包，点“摆放”再选地方：炮台和挂件点车上的位置，营地的东西在车周围拖着放。

signal changed
signal closed
signal weld_requested

## 顺序和 BuildPanel.TABS 一致。一页里可以既有车里的也有车外的，选中哪件就看哪边。
enum Tab { SURVIVE, POWER, DEFENSE, STORAGE, BODY, ROOM, DECOR, MACHINES, SUPPLIES }

const TAN_HALF_FOV := 0.4142 # 45° 视角的一半
const _ROOF_SPACE := 1.1
const _NOTHING := -1
## 手指挪动不到这么多像素，算点一下。
const _TAP := 16.0
const _SNAP := 0.05
## 离墙这么近就自动贴上去。
const _MAGNET := 0.14
const _EYE_HEIGHT := 1.45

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

var _is_open := false
## 刚做好一件，提示一句去哪儿摆。
var _note := ""
## 正在车外选位置的那件：“mount:编号/几级”，或者“camp:编号”。
var _siting := ""
## 炮台或挂件打算装的位置。
var _slot := ""
## 动手前营地的样子，取消就照这个放回去。
var _plan_before: CampPlan
## 手指拖着营地里的哪样东西，或者护栏的哪条边（0 左、1 右、2 前、3 后）。
var _grabbed_spot := ""
var _grabbed_side := _NOTHING
## 摆营地时镜头看着这一块，不跟着护栏动。
var _site_view := Rect2()
## 选位置之前镜头朝哪边，选完转回去。
var _look_before := Vector2.INF

## 手上拿着一件正在摆，_held 是它现在的样子。
var _placing := false
var _held: Placement
## 拿的是已经摆好的第几件；新做的是 _NOTHING。
var _held_index := _NOTHING
## 玩家自己转过角度，就不再自动朝向车厢里。
var _turned := false
## 手指正拖着家具走，选择栏还留着；松手就放下。
var _dragging := false
## 从格子上按下、还没拖进车里的设施编号。
var _carrying := ""
## 手指按住的地方和家具原点差多少，拖的时候家具不会跳一下。
var _grip := Vector3.ZERO
## 手指按在拿着的那件上面。
var _grabbed := false
## 手指按下后有没有挪动过，没挪动就是点一下。
var _pressed_index := _NOTHING
var _travel := 0.0
## 手指按在画面上，而不是按钮上。
var _pointing := false
var _zoom := 1.0
## 看车里的视角：从上面看的方向，或者站在里面看。
var _standing := false
var _room_yaw := 68.0
var _room_pitch := -48.0
var _room_zoom := 1.0
var _eye_at := Vector3.ZERO
var _eye_yaw := 180.0
var _eye_pitch := -12.0


func _ready() -> void:
	add_child(_camera)
	_camera.fov = 45.0
	_camera.near = 0.1
	_camera.far = 230.0
	_panel = hud.build_panel
	_panel.closed.connect(closed.emit)
	_panel.tab_chosen.connect(_on_tab)
	_panel.weld_pressed.connect(weld_requested.emit)
	_panel.gift_pressed.connect(_on_gift)
	_panel.rotate_pressed.connect(_on_rotate)
	_panel.view_pressed.connect(_on_view)
	_panel.storey_pressed.connect(_on_storey)
	_panel.confirm_pressed.connect(_on_confirm)
	_panel.remove_pressed.connect(_on_remove)
	_panel.cancel_pressed.connect(_on_cancel)
	controls.pointed.connect(_on_pointed)
	controls.carried.connect(_on_carried)
	controls.released.connect(_on_released)
	controls.pinched.connect(func(ratio: float) -> void:
		if not is_open() or _standing and _shows_room():
			return
		if _shows_room():
			_room_zoom = clampf(_room_zoom / ratio, 0.35, 1.4)
		else:
			_zoom = clampf(_zoom / ratio, 0.5, 1.4)
		_aim_camera())
	get_viewport().size_changed.connect(func() -> void:
		if is_open():
			_aim_camera())


## tab 是先打开哪一页。给了 eye（世界坐标）就站在那里往车尾看，不给就从外面看。
func open(tab := Tab.BODY, eye: Variant = null) -> void:
	_is_open = true
	_panel.visible = true
	_zoom = 1.0
	_room_zoom = 1.0
	_tab = tab
	_standing = eye != null
	_eye_at = car.to_room(eye if eye != null else car.driver_spot())
	_eye_yaw = 180.0
	_eye_pitch = -12.0
	_drop()
	_chosen = ""
	_camera.make_current()
	_refresh()


func close() -> void:
	if not _is_open:
		return
	_is_open = false
	_on_cancel()
	_clear_preview()
	_panel.visible = false
	car.visible = true
	car.cut_away()
	car.hide_furniture([])
	car.camp.preview(false)


func is_open() -> bool:
	return _is_open


## 打开以后直接拿起背包里的一件，key 见 CarBuild.packed()。
func hold_kit(key: String) -> void:
	var id := key.get_slice(":", 1)
	match key.get_slice(":", 0):
		"facility":
			_chosen = key
			_tab = tab_of(key)
			_hold_new(id)
		"mount":
			_chosen = "mount:" + id.get_slice("/", 0)
			_tab = tab_of(_chosen)
			_start_siting(key)
		"camp":
			_chosen = "track:" + CampPlan.track_of(id)
			_tab = tab_of(_chosen)
			_start_siting(key)


# ---- 清单 ----

func _refresh() -> void:
	var build := state.build
	var inside := _shows_room()
	# 车停在哪里、朝哪边，镜头就跟到哪里；布置后面的车厢时跟着那一节。
	transform = car.frame() if inside else car.transform
	car.show_interior(inside)
	car.camp.preview(_shows_camp())
	car.show_posts(_tab == Tab.DEFENSE and not inside or car.camp.is_out())
	car.hide_furniture(_carried_along())
	_clear_preview()
	_panel.show_view("" if not inside else ("从上面看" if _standing else "站进去看"),
		build.room_name(car.storey()) if inside and not _placing and build.rooms().size() > 1 else "")
	if _siting != "":
		_show_siting()
	elif _placing and not _dragging:
		_show_placing()
	elif _dragging:
		var problem := _held_problem()
		_show_held(problem)
		_panel.show_hint("松手就放下" if problem == "" else problem)
	else:
		_panel.show_items(_tab, _make_tiles(), _chosen, _status_text())
		_panel.show_offer(_make_offer())
		_panel.show_hint(_note if _note != "" else "" if not inside else ("拖动转头看，点地板走过去，按住家具拖走" if _standing else "拖动空白处转着看，按住家具直接拖走"))
		_show_preview()
	_note = ""
	_aim_camera()


func _shows_room() -> bool:
	if _siting != "":
		return false
	if _placing:
		return true
	if _chosen != "":
		return _chosen.get_slice(":", 0) in ["facility", "wall", "ground"]
	return _tab in [Tab.SURVIVE, Tab.STORAGE, Tab.ROOM, Tab.DECOR, Tab.MACHINES]


## 正在看车外营地的一项，镜头要站远一点。
func _shows_camp() -> bool:
	if _siting != "":
		return _siting.begins_with("camp:") or state.build.open_slots(_kit_id()).any(func(slot: String) -> bool: return Catalog.slot_kind(slot) == "post")
	return not _placing and _chosen.begins_with("track:") and Catalog.is_camp(_chosen.get_slice(":", 1))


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
	if _tab == Tab.DEFENSE:
		# 先列已经装上的炮台，点开就能升级；后面是能新装的种类。
		for slot in build.armed_slots():
			var gun := _tile("slot:" + slot, Catalog.SLOTS[slot], "%d 级" % build.gun_levels[slot], build.gun_problem(slot) in ["", "已满级"])
			gun.icon = "mount:" + build.mounted[slot]
			gun.color = Color(1.0, 0.82, 0.45)
			tiles.append(gun)
	if _tab == Tab.BODY:
		if not build.next_car().is_empty():
			tiles.append(_car_tile())
		var paint := _tile("body:" + build.body, "换颜色", Catalog.PAINTS[build.paint]["name"], true)
		paint.icon = "car:%d" % build.car_level
		tiles.append(paint)
	for track in Catalog.TRACKS:
		if tab_of("track:" + track) == _tab:
			tiles.append(_tile("track:" + track, Catalog.TRACKS[track]["name"],
				"%d/%d" % [build.levels[track], Catalog.TRACKS[track]["levels"].size()], build.upgrade_problem(track) == ""))
			if _unplaced(track) != "":
				_mark_packed(tiles[-1])
	for id in Catalog.MOUNTS:
		if tab_of("mount:" + id) == _tab:
			tiles.append(_tile("mount:" + id, ("装" if Catalog.is_gun(id) else "") + Catalog.MOUNTS[id]["name"],
				"" if Catalog.is_gun(id) else _count(build.slots_with(id).size()), build.mount_problem(id) == ""))
			if build.best_kit(id) != "":
				_mark_packed(tiles[-1])
	for id in Catalog.FACILITIES:
		if tab_of("facility:" + id) == _tab:
			tiles.append(_tile("facility:" + id, Catalog.FACILITIES[id]["name"], _count(_placed_count(id)), build.craft_problem(id) == ""))
			if build.found.get(id, 0) > 0:
				_mark_packed(tiles[-1])
	if _tab == Tab.ROOM:
		for i in Catalog.WALLPAPERS.size():
			tiles.append(_tile("wall:%d" % i, "墙：" + Catalog.WALLPAPERS[i]["name"], "在用" if i == build.wallpaper else "", true))
		for i in Catalog.FLOORINGS.size():
			tiles.append(_tile("ground:%d" % i, "地：" + Catalog.FLOORINGS[i]["name"], "在用" if i == build.flooring else "", true))
	if _tab == Tab.SUPPLIES:
		for id in GameState.RECIPES:
			var owned := "" if not state.supplies.has(id) else str(state.supplies[id])
			tiles.append(_tile("supply:" + id, GameState.RECIPES[id]["name"], owned, state.recipe_problem(id) == ""))
	return tiles


## 升到下一级车，写着材料投了几成。
func _car_tile() -> TileGrid.Tile:
	var build := state.build
	var next := build.next_car()
	var ready := build.raise_problem() == ""
	var tile := _tile("car:%d" % (build.car_level + 1), next["name"],
		"可升级" if ready else "%d%%" % floori(build.project_progress(build.car_project(), next) * 100.0), ready)
	return tile


## 每一项归在哪一页，key 是图标编号。
static func tab_of(key: String) -> Tab:
	var id := key.get_slice(":", 1)
	match key.get_slice(":", 0):
		"slot":
			return Tab.DEFENSE
		"wall", "ground":
			return Tab.ROOM
		"supply":
			return Tab.SUPPLIES
		"track":
			if Catalog.is_camp(id) or id == "armor":
				return Tab.DEFENSE
			return Tab.POWER if id == "battery" else Tab.BODY
		"mount":
			if Catalog.is_gun(id) or id in ["ram", "spare"]:
				return Tab.DEFENSE
			if Catalog.MOUNTS[id].get("power", 0) > 0:
				return Tab.POWER
			return Tab.STORAGE if Catalog.MOUNTS[id].has("storage") else Tab.BODY
		"facility":
			if Catalog.is_machine(id):
				return Tab.MACHINES
			if Catalog.is_decor(id):
				return Tab.DECOR
			if id == "ammo":
				return Tab.DEFENSE
			return Tab.STORAGE if Catalog.FACILITIES[id].get("use") == "storage" else Tab.SURVIVE
	return Tab.BODY


func _tile(key: String, title: String, badge: String, bright: bool) -> TileGrid.Tile:
	var tile := TileGrid.Tile.new()
	tile.key = key
	tile.title = title
	tile.badge = badge
	tile.bright = bright
	tile.on_press = _choose.bind(key)
	return tile


## 背包里有现成的，亮起来等着摆。
static func _mark_packed(tile: TileGrid.Tile) -> void:
	tile.tag = "可摆"
	tile.bright = true


## 这一项营地改造里造好了还没摆的那件，没有返回空。
func _unplaced(track: String) -> String:
	for id in CampPlan.pieces(track, state.build.levels[track]) if Catalog.is_camp(track) else []:
		if not state.build.camp.has(id):
			return id
	return ""


static func _count(number: int) -> String:
	return "×%d" % number if number > 0 else ""


func _placed_count(id: String) -> int:
	return state.build.placed.filter(func(item: Placement) -> bool: return item.id == id).size()


func _choose(key: String) -> void:
	# 车体页里的车身图标用来换颜色。
	if key == "body:" + state.build.body and _tab == Tab.BODY and _chosen == key:
		state.build.next_paint()
		_apply()
		return
	_chosen = key
	var id := key.get_slice(":", 1)
	if key.begins_with("wall:") or key.begins_with("ground:"):
		if key.begins_with("wall:"):
			state.build.wallpaper = int(id)
		else:
			state.build.flooring = int(id)
		_apply()
		return
	_carrying = id if key.begins_with("facility:") and state.build.found.get(id, 0) > 0 else ""
	_refresh()


func _make_offer() -> BuildPanel.Offer:
	if _chosen == "":
		return null
	var id := _chosen.get_slice(":", 1)
	match _chosen.get_slice(":", 0):
		"track":
			return _track_offer(id)
		"body":
			return _paint_offer()
		"car":
			return _car_offer()
		"mount":
			return _mount_offer(id)
		"slot":
			return _gun_offer(id)
		"facility":
			return _facility_offer(id)
		"wall", "ground":
			return null
	return _supply_offer(id)


func _track_offer(track: String) -> BuildPanel.Offer:
	var info := Catalog.TRACKS[track]
	var next := state.build.next_level(track)
	var offer := BuildPanel.Offer.new()
	offer.title = "%s  %d / %d 级" % [info["name"], state.build.levels[track], info["levels"].size()]
	if next.is_empty():
		offer.note = "已经满级"
		if Catalog.is_camp(track):
			_offer_camp(offer, track)
		return offer
	offer.note = _describe(next)
	var act := func() -> void:
		state.build.upgrade(track)
		_apply()
	if next.has("where") or state.build.car_level < next.get("car", 0):
		_price(offer, "升级", next, state.build.upgrade_problem(track), act)
	elif next.get("project", false):
		_project(offer, "track:" + track, "盖上去", next, state.build.upgrade_problem(track), act)
	else:
		_price(offer, "升级", next, state.build.upgrade_problem(track), act)
	if Catalog.is_camp(track):
		_offer_camp(offer, track)
	return offer


## 营地的东西造好先收着。还没摆时先提醒摆放，摆好了随时能挪。
func _offer_camp(offer: BuildPanel.Offer, track: String) -> void:
	var level := state.build.levels[track]
	if level == 0:
		offer.action = "制作"
		offer.on_action = func() -> void:
			state.build.upgrade(track)
			_made()
		return
	var waiting := _unplaced(track)
	var site := _start_siting.bind("camp:" + (waiting if waiting != "" else CampPlan.pieces(track, level)[0]))
	if waiting == "":
		offer.undo = "挪地方"
		offer.can_undo = true
		offer.on_undo = site
		return
	offer.undo = "升级"
	offer.can_undo = offer.can_act
	offer.on_undo = offer.on_action
	offer.action = "摆放"
	offer.can_act = true
	offer.on_action = site
	offer.cost = "造好了，在背包里"


func _paint_offer() -> BuildPanel.Offer:
	var offer := BuildPanel.Offer.new()
	offer.title = Catalog.CAR_LEVELS[state.build.car_level - 1]["name"]
	offer.note = "车身颜色：%s。共 %d 种颜色，随时可换。" % [Catalog.PAINTS[state.build.paint]["name"], Catalog.PAINTS.size()]
	offer.cost = "免费"
	offer.action = "换颜色"
	offer.can_act = true
	offer.on_action = func() -> void:
		state.build.next_paint()
		_apply()
	return offer


func _car_offer() -> BuildPanel.Offer:
	var build := state.build
	var next := build.next_car()
	var offer := BuildPanel.Offer.new()
	if next.is_empty():
		return null
	var card := Garage.card(state, build.car_level + 1)
	offer.title = "%d 级：%s" % [card["level"], card["name"]]
	offer.note = "%s。车厢 %s，耐久 %d，挨打少受 %d%%，%d 个炮位，炮台能升到 %d 级。" % [card["note"], card["space"], card["durability"], card["soak"], card["slots"], card["gun_level"]]
	if next["body"] != build.body:
		offer.note += "家具、炮台和营地会一起搬过去，车外挂件收回背包。"
	_project(offer, build.car_project(), "升级", next, build.raise_problem(), func() -> void:
		state.raise_car()
		_chosen = ""
		_apply())
	return offer


func _mount_offer(id: String) -> BuildPanel.Offer:
	var build := state.build
	var info := Catalog.MOUNTS[id]
	var used := build.slots_with(id)
	var offer := BuildPanel.Offer.new()
	offer.title = info["name"] + ("  已装 %d" % used.size() if not used.is_empty() else "")
	offer.note = "%s（%s）" % [_describe(info), _fits_text(info["fits"])] if not info.has("gun") else "%s。%s\n炮位用了 %d / %d，%s" % [
		_describe(info), _gun_text(info["gun"], 1), build.armed_slots().size(), build.gun_slots().size(),
		"升车、立起落地炮架会多出炮位" if build.open_slots(id).is_empty() else "位置自己选"]
	var kit := build.best_kit(id)
	_price(offer, "制作", info, build.mount_problem(id), func() -> void:
		var gift := state.make_mount(id)
		_made()
		if gift > 0:
			hud.show_toast("炮台带着一箱弹药：%d 发" % gift))
	if kit != "":
		_offer_kit(offer, build.fit_problem(kit), build.kits[kit], _start_siting.bind("mount:" + kit))
	elif not used.is_empty() and not info.has("gun"):
		offer.undo = "拆下"
		offer.undo_removes = true
		offer.can_undo = build.unmount_problem(used[-1]) == ""
		offer.on_undo = func() -> void:
			build.unmount(used[-1])
			_apply()
	return offer


## 已经装上的一座炮台：升级或者拆下。
func _gun_offer(slot: String) -> BuildPanel.Offer:
	var build := state.build
	if not build.mounted.has(slot):
		return null
	var info := Catalog.MOUNTS[build.mounted[slot]]
	var level := build.gun_levels[slot]
	var offer := BuildPanel.Offer.new()
	offer.title = "%s（%s）  %d / %d 级" % [info["name"], Catalog.SLOTS[slot], level, Catalog.GUN_POWER.size()]
	offer.note = _gun_text(info["gun"], level)
	if level < Catalog.GUN_POWER.size():
		offer.note += "\n下一级：每秒伤害 %d" % roundi(_gun_dps(info["gun"], level + 1))
		_price(offer, "升级", {"cost": build.gun_cost(slot)}, build.gun_problem(slot), func() -> void:
			build.upgrade_gun(slot)
			_apply())
	else:
		offer.cost = "已经满级"
	offer.undo = "拆下"
	offer.undo_removes = true
	offer.can_undo = build.unmount_problem(slot) == ""
	offer.on_undo = func() -> void:
		build.unmount(slot)
		_chosen = ""
		_apply()
	return offer


static func _gun_dps(gun: Dictionary, level: int) -> float:
	return gun["damage"] * Catalog.GUN_POWER[level - 1] * gun.get("shots", 1) / gun["seconds"]


static func _gun_text(gun: Dictionary, level: int) -> String:
	return "每秒伤害 %d%s，射程 %d 米，%s" % [roundi(_gun_dps(gun, level)), "（一圈都受伤）" if gun.has("blast") else ("（跳 %d 只）" % gun["chain"] if gun.has("chain") else ""),
		roundi(gun["range"]), "不费弹药" if gun["ammo"] == 0.0 else "每秒耗弹 %s" % str(snappedf(gun["ammo"] / gun["seconds"], 0.1))]


func _facility_offer(id: String) -> BuildPanel.Offer:
	var info := Catalog.FACILITIES[id]
	var offer := BuildPanel.Offer.new()
	offer.title = info["name"]
	offer.note = "%s。%s" % [_describe(info), {
		"floor": "拖进车里，放哪儿都行。", "rug": "铺在地上，上面还能放家具。", "wall": "拖到墙上，高低随意。",
		"ceiling": "拖到车顶吊起来。", "small": "放地上、桌上、柜子上都行。"}[info.get("on", "floor")]]
	_price(offer, "制作", info, state.build.craft_problem(id), func() -> void:
		state.build.craft(id)
		_made())
	if state.build.found.get(id, 0) > 0:
		_offer_kit(offer, state.build.carry_problem(id), state.build.found[id], _hold_new.bind(id))
	return offer


## 背包里有现成的：主按钮变成摆放，旁边还能再做一件。
func _offer_kit(offer: BuildPanel.Offer, problem: String, count: int, act: Callable) -> void:
	if offer.can_act:
		offer.undo = "再做一件"
		offer.can_undo = true
		offer.on_undo = offer.on_action
	offer.action = "摆放"
	offer.can_act = problem == ""
	offer.cost = problem if problem != "" else ("在背包里，等着摆" if count == 1 else "背包里有 %d 件" % count)
	offer.on_action = act


## 做好一件，进了背包。
func _made() -> void:
	Sounds.play("weld", -8.0)
	changed.emit()
	_note = "做好了，在背包里。点“摆放”，自己选个地方"
	_refresh()


## 大工程：先把材料一点点投进去，投满才能动工。
func _project(offer: BuildPanel.Offer, key: String, action: String, info: Dictionary, problem: String, act: Callable) -> void:
	var build := state.build
	var left := build.project_left(key, info)
	offer.progress = build.project_progress(key, info)
	if left.is_empty():
		_price(offer, action, info, problem, act)
		offer.cost = "材料齐了，可以动工" if offer.can_act else problem
		return
	offer.cost = "投了 %d%%，还差%s" % [floori(offer.progress * 100.0), Catalog.describe(left)]
	offer.action = "投入材料"
	offer.can_act = left.keys().any(func(id: String) -> bool:
		return (build.materials if Catalog.MATERIALS.has(id) else state.parts).get(id, 0) > 0)
	offer.on_action = func() -> void:
		build.invest(key, info, state.parts)
		Sounds.play("clank", -4.0)
		_apply()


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
	offer.cost = "需要 " + Catalog.describe(info.get("cost", {})) if offer.can_act else problem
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
			# 能装的位置都亮出来。
			_preview = Node3D.new()
			add_child(_preview)
			for slot in build.open_slots(id):
				_add_ghost(PartModels.mount_parts(id), car.slot_transform(slot, id))
		"slot":
			if build.mounted.has(id) and build.gun_levels[id] < Catalog.GUN_POWER.size():
				var bigger := car.slot_transform(id, build.mounted[id])
				bigger.basis = bigger.basis.scaled(Vector3.ONE * 1.03)
				_add_preview(Shapes.model(PartModels.mount_parts(build.mounted[id], build.gun_levels[id] + 1)), bigger)
		"car":
			if int(id) <= Catalog.CAR_LEVELS.size():
				var other := CarBuild.new()
				other.car_level = int(id)
				other.paint = build.paint if other.body == build.body else Catalog.BODIES[other.body]["paint"]
				_add_preview(Shapes.add_mesh(null, Shapes.merge(Car.shell_parts(other), false)), Transform3D.IDENTITY)
				car.show_interior(true)
				car.visible = false
		"track":
			if not build.next_level(id).is_empty():
				var parts := Car.upgrade_parts(build, id) if not Catalog.is_camp(id) \
					else Camp.track_parts(id, build.levels[id] + 1, car.camp_box(), build.camp)
				if not parts.is_empty():
					_add_preview(Shapes.add_mesh(null, Shapes.merge(parts, false)), Transform3D.IDENTITY)
	car.visible = _preview == null or not _chosen.begins_with("car:")


func _add_preview(model: MeshInstance3D, pose: Transform3D) -> void:
	_preview = Node3D.new()
	add_child(_preview)
	_preview.transform = pose
	_preview.add_child(model)
	model.material_override = Shapes.hologram()


## 往预览里添一个蓝色的影子。
func _add_ghost(parts: Array, pose: Transform3D) -> void:
	var model := Shapes.model(parts)
	model.material_override = Shapes.hologram()
	model.transform = pose
	_preview.add_child(model)


# ---- 在车外选位置 ----

func _start_siting(key: String) -> void:
	_drop()
	_siting = key
	_plan_before = state.build.camp.copy()
	_grabbed_spot = ""
	_grabbed_side = _NOTHING
	if key.begins_with("mount:"):
		var free := state.build.open_slots(_kit_id())
		_slot = free[0] if not free.is_empty() else ""
	else:
		var id := key.get_slice(":", 1)
		if not state.build.camp.has(id):
			state.build.camp.put_usual(id)
			if id in CampPlan.FEET:
				_find_room(id)
	_site_view = car.camp.area().grow(1.5)
	if key.begins_with("camp:"):
		# 从那样东西的那一边、高处往下看，不让车和护栏挡着。
		var id := key.get_slice(":", 1)
		var side := Vector3(1.0, 0, -0.7) if id in CampPlan.RING else _camp_side(id)
		_look_before = Vector2(_yaw, _pitch)
		_yaw = rad_to_deg(atan2(side.x, side.z))
		_pitch = -56.0
	car.camp.refresh()
	_refresh()


## 营地里这样东西在车的哪一边。
func _camp_side(id: String) -> Vector3:
	var middle := car.camp_box().get_center()
	return state.build.camp.spots[id].at(car.camp_box()) - Vector3(middle.x, 0, middle.z)


func _end_siting() -> void:
	_siting = ""
	if _look_before != Vector2.INF:
		_yaw = _look_before.x
		_pitch = _look_before.y
		_look_before = Vector2.INF


## 原来的地方被占了，就绕着车找一处放得下的。
func _find_room(id: String) -> void:
	var plan := state.build.camp
	var box := car.camp_box()
	if plan.spot_problem(id, plan.spots[id], box) == "":
		return
	for ring in 4:
		for i in 16:
			var way := Vector2.RIGHT.rotated(TAU * i / 16.0)
			var middle := box.get_center()
			var at := Vector3(middle.x + way.x * (box.size.x * 0.5 + 2.0 + ring), 0, middle.z + way.y * (box.size.z * 0.5 + 2.0 + ring))
			var spot := CampPlan.spot_at(at, plan.spots[id].turn, box)
			if plan.spot_problem(id, spot, box) == "":
				plan.spots[id] = spot
				return


## 正拿着的是哪种炮台或者挂件。
func _kit_id() -> String:
	return _siting.get_slice(":", 1).get_slice("/", 0)


## 现在这样为什么放不下，可以返回空。
func _site_problem() -> String:
	if _siting.begins_with("mount:"):
		return state.build.fit_problem(_siting.get_slice(":", 1), _slot)
	var plan := state.build.camp
	for id in plan.spots:
		var problem := plan.spot_problem(id, plan.spots[id], car.camp_box())
		if problem != "":
			return CampPlan.NAMES[id] + problem
	return ""


func _show_siting() -> void:
	var problem := _site_problem()
	var id := _siting.get_slice(":", 1)
	_preview = Node3D.new()
	add_child(_preview)
	var glow := Shapes.GOOD_GLOW if problem == "" else Shapes.BAD_GLOW
	if _siting.begins_with("mount:"):
		var parts := PartModels.mount_parts(_kit_id(), int(id.get_slice("/", 1)))
		for slot in state.build.open_slots(_kit_id()):
			var pose := car.slot_transform(slot, _kit_id())
			if slot == _slot:
				var model := Shapes.model(parts)
				model.transform = pose
				_preview.add_child(model)
				Shapes.add_cube(model, Vector3(0, 0.08, 0), Vector3(1.3, 0.03, 1.3), glow)
			else:
				_add_ghost(parts, pose)
		_panel.show_placing("%s：%s\n%s" % [Kits.title(_siting), Catalog.SLOTS.get(_slot, "没有位置"), problem if problem != "" else "拖空白处转视角" if state.build.open_slots(_kit_id()).size() == 1 else "点蓝色的位置换地方，拖空白处转视角"],
			problem == "", false, false, false)
		return
	var is_ring := id in CampPlan.RING
	if not is_ring:
		var foot := CampPlan.FEET[id] * 2.0
		var frame := Node3D.new()
		frame.transform = car.camp.spot_pose(id)
		_preview.add_child(frame)
		Shapes.add_cube(frame, Vector3(0, 0.03, 0), Vector3(foot.x + 0.2, 0.03, foot.y + 0.2), glow)
	var hint := "拖护栏的边，往外拉就围得更大；旋转能换门的方向" if is_ring else "拖它挪位置，点地面直接放过去"
	_panel.show_placing("%s\n%s" % [CampPlan.NAMES[id], hint if problem == "" else problem], problem == "", _plan_before.has(id), true, true)


## 手指在地面上点着哪儿，车自己的坐标。
func _ground_at(at: Vector2) -> Variant:
	var into := transform.affine_inverse()
	return Plane(Vector3.UP, 0.0).intersects_ray(into * _camera.project_ray_origin(at), into.basis * _camera.project_ray_normal(at))


func _press_site(at: Vector2) -> void:
	_grabbed_spot = ""
	_grabbed_side = _NOTHING
	var ground: Variant = _ground_at(at)
	if ground == null or _siting.begins_with("mount:"):
		return
	var point := Vector2(ground.x, ground.z)
	var plan := state.build.camp
	var box := car.camp_box()
	for id in plan.spots:
		if CampPlan.footprint(id, plan.spots[id], box).grow(0.35).has_point(point):
			_grabbed_spot = id
			_grip = plan.spots[id].at(box) - ground
			return
	var space := car.camp.area()
	if plan.ring.is_empty() or not space.grow(1.0).has_point(point) or space.grow(-0.8).has_point(point):
		return
	var gaps: Array[float] = [absf(point.x - space.position.x), absf(point.x - space.end.x), absf(point.y - space.position.y), absf(point.y - space.end.y)]
	_grabbed_side = gaps.find(gaps.min())


## 拖着营地里的东西，或者护栏的一条边。
func _drag_site(at: Vector2) -> void:
	var ground: Variant = _ground_at(at)
	if ground == null:
		return
	var plan := state.build.camp
	var box := car.camp_box()
	if _grabbed_side != _NOTHING:
		var before := plan.area(box)
		plan.set_margin(_grabbed_side, [box.position.x - ground.x, ground.x - box.end.x, box.position.z - ground.z, ground.z - box.end.z][_grabbed_side])
		if plan.area(box) == before:
			return
	else:
		_siting = "camp:" + _grabbed_spot
		_put_spot(_grabbed_spot, ground + _grip)
	car.camp.refresh()
	_refresh()


func _put_spot(id: String, at: Vector3) -> void:
	var plan := state.build.camp
	plan.spots[id] = CampPlan.spot_at(at.snapped(Vector3.ONE * _SNAP), plan.spots[id].turn, car.camp_box())


## 点了一下：炮台换到离手指最近的位置，营地的东西挪过去。
func _tap_site(at: Vector2) -> void:
	if _siting.begins_with("mount:"):
		var nearest := 170.0
		for slot in state.build.open_slots(_kit_id()):
			var away := _camera.unproject_position(transform * (car.slot_transform(slot, _kit_id()).origin + Vector3.UP * 0.3)).distance_to(at)
			if away < nearest:
				nearest = away
				_slot = slot
		_refresh()
		return
	var id := _siting.get_slice(":", 1)
	var ground: Variant = _ground_at(at)
	if _grabbed_spot != "":
		_siting = "camp:" + _grabbed_spot
	elif ground != null and id in CampPlan.FEET:
		_put_spot(id, ground)
	car.camp.refresh()
	_refresh()


func _confirm_site() -> void:
	if _site_problem() != "":
		return
	if _siting.begins_with("mount:"):
		state.build.fit(_siting.get_slice(":", 1), _slot)
		if Catalog.is_gun(_kit_id()):
			_chosen = "slot:" + _slot
	_end_siting()
	_apply()


# ---- 摆放 ----

func _hold_new(id: String) -> void:
	_start_new(id)
	_held = state.build.suggest(id, car.storey())
	_held.off = Catalog.FACILITIES[id].get("use") == "music"
	_refresh()


func _start_new(id: String) -> void:
	_placing = true
	_held = Placement.new(id, Vector3(0, 0, state.build.room(car.storey()).size.z * 0.5), 0.0, car.storey())
	_held.off = Catalog.FACILITIES[id].get("use") == "music"
	_held_index = _NOTHING
	_turned = false
	_grip = Vector3.ZERO


func _take_placed(index: int) -> void:
	var item := state.build.placed[index]
	_placing = true
	_held = Placement.new(item.id, item.at, item.turn, item.storey)
	_held.off = item.off
	_held_index = index
	# 原来就贴着墙摆的，拖到对面会自动转过来；自己转过角度的保持不动。
	_turned = not _faces_wall(item)


## 背靠着哪面墙，面朝车厢里。
func _faces_wall(item: Placement) -> bool:
	var space := state.build.room(car.storey())
	var reach := item.extents()
	return item.turn == 0.0 and item.at.x + reach.position.x - space.position.x < 0.03 \
		or item.turn == 180.0 and space.end.x - item.at.x - reach.end.x < 0.03 \
		or item.turn == 90.0 and space.end.z - item.at.z - reach.end.y < 0.03


func _drop() -> void:
	_placing = false
	_dragging = false
	_grabbed = false
	_carrying = ""
	_held = null
	_held_index = _NOTHING
	_end_siting()


func _held_problem() -> String:
	if _held_index == _NOTHING:
		if state.build.carry_problem(_held.id) != "":
			return state.build.carry_problem(_held.id)
		return state.build.place_problem(_held.id, _held.at, _held.turn, {}, _held.storey)
	return state.build.move_problem(_held_index, _held.at, _held.turn)


## 正拿着的那件，和摆在它上面、会一起走的东西。
func _carried_along() -> Array[int]:
	var result: Array[int] = []
	if _held_index != _NOTHING:
		result = state.build.riders(_held_index)
		result.append(_held_index)
	return result


func _show_placing() -> void:
	var build := state.build
	var problem := _held_problem()
	_show_held(problem)
	var text: String = Catalog.FACILITIES[_held.id]["name"]
	var can_remove := false
	if _held_index != _NOTHING:
		var reason := build.remove_problem(_held_index)
		can_remove = reason == ""
		if reason != "":
			text += "（收起前%s）" % reason
	text += "\n" + ("拖它挪位置，拖空白处转视角" if problem == "" else problem)
	_panel.show_placing(text, problem == "", _held_index != _NOTHING, can_remove, _held.on() != "wall")


## 手上的东西和它背后的绿框、红框。
func _show_held(problem: String) -> void:
	_clear_preview()
	_preview = Node3D.new()
	add_child(_preview)
	var model := car.make_furniture(_held)
	_preview.add_child(model)
	var own := Catalog.bounds(_held.id)
	var center := own.get_center()
	var size := own.size + Vector3.ONE * 0.16
	match _held.on():
		"wall":
			center.x = 0.004
			size.x = 0.008
		"ceiling":
			center.y = -0.004
			size.y = 0.008
		_:
			center.y = 0.016
			size.y = 0.02
	Shapes.add_cube(model, center, size, Shapes.GOOD_GLOW if problem == "" else Shapes.BAD_GLOW)
	if _held_index == _NOTHING:
		return
	var change := _held.pose() * state.build.placed[_held_index].pose().affine_inverse()
	for i in state.build.riders(_held_index):
		var rider := state.build.placed[i]
		var moved := Placement.new(rider.id, change * rider.at, rider.turn + _held.turn - state.build.placed[_held_index].turn, rider.storey)
		moved.off = rider.off
		_preview.add_child(car.make_furniture(moved))


func _on_rotate(degrees: float) -> void:
	if not is_open():
		return
	if _siting != "":
		var id := _siting.get_slice(":", 1)
		var plan := state.build.camp
		if id in CampPlan.RING:
			plan.turned = not plan.turned
		elif plan.spots.has(id):
			plan.spots[id] = CampPlan.spot_at(plan.spots[id].at(car.camp_box()), plan.spots[id].turn + degrees, car.camp_box())
		car.camp.refresh()
		_refresh()
		return
	_held.turn = fposmod(_held.turn + degrees, 360.0)
	_turned = true
	_fit_held()
	_refresh()


func _on_confirm() -> void:
	if not is_open():
		return
	if _siting != "":
		_confirm_site()
		return
	var done := false
	if _held_index == _NOTHING:
		done = state.build.place(_held.id, _held.at, _held.turn, _held.storey)
		if done:
			state.build.placed[-1].off = _held.off
	else:
		done = state.build.move(_held_index, _held.at, _held.turn)
	if not done:
		return
	_drop()
	_apply()


func _on_remove() -> void:
	if not is_open():
		return
	if _siting.begins_with("camp:"):
		state.build.camp = _plan_before
		state.build.take_camp(_siting.get_slice(":", 1))
		_end_siting()
		_apply()
		return
	if _held_index == _NOTHING or not state.build.remove(_held_index):
		return
	_drop()
	_apply()


func _on_cancel() -> void:
	if _siting.begins_with("camp:"):
		state.build.camp = _plan_before
		car.camp.refresh()
	_drop()
	if is_open():
		_refresh()


func _on_view() -> void:
	_standing = not _standing
	_refresh()


## 换到下一层或者后面的车厢继续布置，转一圈回到底层。
func _on_storey() -> void:
	var rooms := state.build.rooms()
	car.set_storey(rooms[(rooms.find(car.storey()) + 1) % rooms.size()])
	_eye_at = car.to_room(car.driver_spot())
	_refresh()


func _on_pointed(at: Vector2, relative: Vector2) -> void:
	if not is_open():
		return
	if relative == Vector2.ZERO:
		_press(at)
	_travel += relative.length()
	if _siting != "" and (_grabbed_spot != "" or _grabbed_side != _NOTHING):
		if _travel > _TAP:
			_drag_site(at)
		return
	if _dragging or _grabbed:
		if _travel > _TAP:
			_drag_to(at)
	elif _pressed_index != _NOTHING:
		if _travel > _TAP:
			_take_placed(_pressed_index)
			_dragging = true
			_drag_to(at)
	elif not _shows_room():
		_yaw -= relative.x * 0.25
		_pitch = clampf(_pitch - relative.y * 0.15, -60.0 if _siting == "" else -85.0, -4.0)
		_aim_camera()
	elif _standing:
		_eye_yaw -= relative.x * 0.12
		_eye_pitch = clampf(_eye_pitch - relative.y * 0.12, -75.0, 70.0)
		_aim_camera()
	else:
		_room_yaw -= relative.x * 0.25
		_room_pitch = clampf(_room_pitch - relative.y * 0.15, -85.0, -8.0)
		_aim_camera()


func _press(at: Vector2) -> void:
	_travel = 0.0
	_pointing = true
	_grabbed = false
	_pressed_index = _NOTHING
	if _siting != "":
		_press_site(at)
	if not _shows_room():
		return
	var item := _held
	if _placing:
		_grabbed = _hit(_held, at) < INF
	else:
		_pressed_index = _item_at(at)
		item = state.build.placed[_pressed_index] if _pressed_index != _NOTHING else null
	_grip = Vector3.ZERO
	if item != null:
		var under: Variant = _surface_at(at, item, _pressed_index if not _placing else _held_index)
		if under != null:
			_grip = item.at - under
			if item.on() != "wall":
				_grip.y = 0.0
			# 从侧面点到高家具的顶上时，脚下离得远，直接拿中间。
			if _grip.length() > 0.7:
				_grip = Vector3.ZERO


## 从格子里把家具直接拖进车里。
func _on_carried(at: Vector2) -> void:
	if not is_open() or _carrying == "" and not _dragging:
		return
	if not _dragging:
		if at.y > get_viewport().get_visible_rect().size.y - BuildPanel.BOTTOM:
			return
		_start_new(_carrying)
		_dragging = true
	_drag_to(at)


## 松手就放下。放不下时，新拿的留在手上接着挪，搬动的退回原处。
func _on_released(at: Vector2) -> void:
	_carrying = ""
	var pointing := _pointing
	var pressed := _pressed_index
	var tapped := _travel <= _TAP
	_pointing = false
	_pressed_index = _NOTHING
	if not is_open():
		return
	if _siting != "":
		if pointing and tapped:
			_tap_site(at)
		_grabbed_spot = ""
		_grabbed_side = _NOTHING
		return
	if _dragging:
		_dragging = false
		if _held_problem() == "":
			_on_confirm()
		elif _held_index != _NOTHING:
			_on_cancel()
		else:
			_refresh()
	elif not pointing or not _shows_room():
		return
	elif _placing:
		if tapped and not _grabbed:
			_drag_to(at)
		elif _grabbed and not tapped and _held_problem() == "":
			_on_confirm()
		_grabbed = false
	elif tapped and pressed != _NOTHING:
		_take_placed(pressed)
		_refresh()
	elif tapped and _standing:
		var spot: Variant = _on_plane(at, Vector3.UP, 0.0)
		if spot != null and absf(spot.x) < state.build.room(car.storey()).end.x and spot.z > -0.5 and spot.z < state.build.room(car.storey()).end.z:
			_eye_at = car.to_room(car.free_spot(car.from_room(spot)))
			_aim_camera()


## 屏幕上这一点按着哪一件，-1 是空白处。
func _item_at(at: Vector2) -> int:
	var best := _NOTHING
	var nearest := INF
	for i in state.build.placed.size():
		var item := state.build.placed[i]
		if item.storey != car.storey() or item.on() == "wall" and car.is_cut(state.build.wall_of(item)):
			continue
		var far := _hit(item, at)
		if far < nearest:
			nearest = far
			best = i
	return best


## 视线打到这件东西有多远，没打到是无穷远。小东西的范围放大一点，好按。
func _hit(item: Placement, at: Vector2) -> float:
	var into := item.pose().affine_inverse()
	var from := car.to_room(_camera.project_ray_origin(at))
	var way := car.frame().basis.inverse() * _camera.project_ray_normal(at)
	var own := Catalog.bounds(item.id).grow(0.05 if item.on() in ["small", "wall", "ceiling"] else 0.0)
	var point: Variant = own.intersects_ray(into * from, into.basis * way)
	return INF if point == null else (point as Vector3).distance_to(into * from)


## 视线和一个平面的交点，车厢坐标。背对着就是 null。
func _on_plane(at: Vector2, normal: Vector3, distance: float) -> Variant:
	var from := car.to_room(_camera.project_ray_origin(at))
	var way := car.frame().basis.inverse() * _camera.project_ray_normal(at)
	return Plane(normal, distance).intersects_ray(from, way)


## 手指指着的、这件东西能放上去的那一面。指着天上就是 null。
func _surface_at(at: Vector2, item: Placement, index: int) -> Variant:
	var build := state.build
	var space := build.room(car.storey())
	match item.on():
		"ceiling":
			return _on_plane(at, Vector3.UP, space.size.y)
		"wall":
			var best: Variant = null
			var least := INF
			for wall: String in ["left", "right", "back"]:
				if car.is_cut(wall):
					continue
				var point: Variant = _on_plane(at, Vector3.BACK if wall == "back" else Vector3.RIGHT,
					{"left": space.position.x, "right": space.end.x, "back": space.end.z}[wall])
				if point == null:
					continue
				var inside: Vector3 = (point as Vector3).clamp(space.position, space.end)
				if inside.distance_to(point) < least:
					least = inside.distance_to(point)
					best = inside
					item.turn = CarBuild.WALL_TURNS[wall] if item == _held else item.turn
			return best
		"small":
			var skip := {index: true}
			var best: Variant = null
			var highest := 0.0
			for i in build.placed.size():
				var top := build.top_of(i)
				if skip.has(i) or top <= highest or build.placed[i].storey != item.storey:
					continue
				var point: Variant = _on_plane(at, Vector3.UP, top)
				if point != null and build.placed[i].covers(Vector2(point.x, point.z)):
					highest = top
					best = point
			if best != null:
				return best
	return _on_plane(at, Vector3.UP, 0.0)


func _drag_to(at: Vector2) -> void:
	var under: Variant = _surface_at(at, _held, _held_index)
	if under == null:
		return
	_held.at = under + _grip
	_fit_held()
	_refresh()


## 对齐到五厘米，留在车厢里，靠近墙时贴上去、转过来面朝车厢。
func _fit_held() -> void:
	var space := state.build.room(car.storey())
	var own := Catalog.bounds(_held.id)
	if _held.on() == "wall":
		var on_side := _held.turn != 90.0
		var along := clampf(_held.at.z if on_side else _held.at.x,
			(0.0 if on_side else space.position.x) + own.size.z * 0.5, (space.end.z if on_side else space.end.x) - own.size.z * 0.5)
		var high := clampf(snappedf(_held.at.y, _SNAP), -own.position.y + 0.02, space.end.y - own.end.y - 0.02)
		along = snappedf(along, 0.01)
		_held.at = Vector3(space.position.x if _held.turn == 0.0 else space.end.x, high, along) if on_side else Vector3(along, high, space.end.z)
		return
	var at := _held.at
	if _held.on() == "floor" and not _turned:
		var gaps: Dictionary[String, float] = {
			"left": at.x - space.position.x, "right": space.end.x - at.x, "back": space.end.z - at.z}
		var nearest: String = gaps.keys().reduce(func(a: String, b: String) -> String: return a if gaps[a] <= gaps[b] else b)
		if gaps[nearest] - own.size.x * 0.5 < 0.3:
			_held.turn = CarBuild.WALL_TURNS[nearest]
	var reach := _held.extents()
	at.x = _slide(snappedf(at.x, _SNAP), space.position.x - reach.position.x, space.end.x - reach.end.x)
	at.z = _slide(snappedf(at.z, _SNAP), -reach.position.y, space.end.z - reach.end.y)
	match _held.on():
		"ceiling":
			at.y = space.size.y
		"small":
			at.y = state.build.support_at(Vector2(at.x, at.z), {_held_index: true}, _held.storey)
		_:
			at.y = 0.0
	_held.at = at


static func _slide(value: float, low: float, high: float) -> float:
	if low > high:
		return (low + high) * 0.5
	if value < low + _MAGNET:
		return low
	return high if value > high - _MAGNET else value


# ---- 镜头 ----

func _aim_camera() -> void:
	if _shows_camp():
		# 营地比车大一圈，站远一点、从高处看。
		var space := car.camp.area() if _siting == "" else _site_view
		var middle := space.get_center()
		_camera.fov = 45.0
		orbit(_camera, Vector3(middle.x, 0.9, middle.y), _yaw, minf(_pitch, -16.0), (space.size.length() + 1.0) * (1.0 if _siting == "" else 1.2) * _zoom,
			get_viewport().get_visible_rect().size, 0.0, BuildPanel.RIGHT if _siting == "" else 220.0, BuildPanel.BOTTOM if _siting == "" else 40.0)
		return
	var view := get_viewport().get_visible_rect().size
	if not _shows_room():
		_camera.fov = 45.0
		# 预览下一级车时按那辆车的大小来取景。
		var shown := Catalog.CAR_LEVELS[int(_chosen.trim_prefix("car:")) - 1] if _chosen.begins_with("car:") else {}
		var boxes := Catalog.body_boxes(state.build.body, state.build.rows(), state.build.storeys()) if shown.is_empty() \
			else Catalog.body_boxes(shown["body"], shown["rows"], shown["storeys"])
		# 车顶上面留出炮台的高度，不然炮台会伸到画面外。
		var top: float = boxes.map(func(box: AABB) -> float: return box.end.y).max()
		boxes.append(AABB(Vector3(0, top, 0), Vector3(0, _ROOF_SPACE, 0)))
		orbit_car(_camera, boxes,
			_yaw, _pitch, view, 0.0, BuildPanel.RIGHT, BuildPanel.BOTTOM, _zoom)
		return
	if _standing:
		_camera.fov = 72.0
		_camera.h_offset = 0.0
		_camera.v_offset = 0.0
		_camera.transform = Transform3D(Basis.from_euler(Vector3(deg_to_rad(_eye_pitch), deg_to_rad(_eye_yaw), 0)),
			car.room_origin() + _eye_at + Vector3.UP * _EYE_HEIGHT)
		car.cut_away()
		return
	_camera.fov = 45.0
	var alone := _placing and not _dragging
	var space := state.build.room(car.storey())
	var nose := -car.nose()
	var center := car.room_origin() + Vector3(0, 0.7, (space.end.z - nose * 0.6) * 0.5)
	# 从侧面看时车厢横在屏幕上，从车尾看时是竖着的。
	var length := space.end.z + nose
	var turned := deg_to_rad(_room_yaw)
	var wide := absf(sin(turned)) * length + absf(cos(turned)) * space.size.x + 0.2
	var tall := absf(cos(turned)) * length * absf(sin(deg_to_rad(_room_pitch))) + space.size.y * 0.9 + space.size.x * 0.7
	var right := 220.0 if alone else BuildPanel.RIGHT
	var bottom := 40.0 if alone else BuildPanel.BOTTOM * 0.8
	wide = maxf(wide, tall * (view.x - right) / (view.y - bottom - 120.0))
	orbit(_camera, center, _room_yaw, _room_pitch, wide * _room_zoom, view, 0.0, right, bottom)
	car.cut_away(_camera.global_position)


static func orbit_car(camera: Camera3D, boxes: Array[AABB], yaw: float, pitch: float, view: Vector2, left: float, right: float, bottom: float, zoom := 1.0) -> void:
	var shell: AABB = boxes.reduce(func(all: AABB, box: AABB) -> AABB: return all.merge(box))
	orbit(camera, shell.get_center() + Vector3.UP * 0.1, yaw, pitch,
		(maxf(shell.size.z * 0.95, shell.size.y * 2.2) + 1.8) * zoom, view, left, right, bottom)


## 绕着一点看，让宽 wide 米的东西落在左右两栏之间。拼装界面也用。
static func orbit(
		camera: Camera3D, center: Vector3, yaw: float, pitch: float, wide: float,
		view: Vector2, left: float, right: float, bottom: float) -> void:
	var free := maxf(view.x - left - right, 300.0)
	var distance := wide / (free / view.y * 2.0 * TAN_HALF_FOV)
	camera.h_offset = -(left - right) / view.y * distance * TAN_HALF_FOV
	camera.v_offset = -bottom / view.y * distance * TAN_HALF_FOV
	var turn := Basis.from_euler(Vector3(deg_to_rad(pitch), deg_to_rad(yaw), 0))
	camera.transform = Transform3D(turn, center + turn.z * distance)
