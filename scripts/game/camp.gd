class_name Camp
extends Node3D
## 车外营地：护栏、地刺、升降架、落地炮架、灯和篝火，平时折叠着焊在车身上，停车以后一键展开。
## 挂在 Car 下面，全部用车自己的坐标：车头朝 -Z，车门在 +X。
## 有几级、开没开、每片护栏还剩多少都记在 CarBuild 和 GameState 里，每样立在哪儿、护栏围多大见 CampPlan；
## 这里负责摆出来、挡路和挨打。

signal breached

## 只挡人，不挡视线和子弹，隔着护栏能打到外面。
const LAYER := 4
const _PANEL := 1.6
const THICK := 0.16
const _HEIGHTS: Array[float] = [1.10, 1.20, 1.65]
const _PLATFORM := Vector2(2.1, 1.9)
## 地刺铺在护栏外多宽。
const _SPIKES := 1.3
const _FIRE_REACH := 2.8
const _UNFOLD := 0.55


## 一片护栏。
class Section:
	var at := Vector3.ZERO
	var along := Vector3.RIGHT ## 顺着护栏的方向
	var outward := Vector3.FORWARD
	var length := 0.0
	var gate := false
	var model: Node3D
	var collider: CollisionShape3D
	var solid := false ## 正挡着路


@export var car: Car
@export var world: World

var state: GameState

var _panels: Array[Section] = []
var _body: StaticBody3D
var _folded: Node3D
var _platform: Node3D
var _platform_shape: CollisionShape3D
## 篝火和升降架占的格子。
var _solid_boxes: Array[AABB] = []
var _grid: WalkGrid
var _grid_pose := Transform3D.IDENTITY
## 在改造界面里看，只是摆给人看。
var _previewing := false
var _fold := 0.0
var _fire_time := 0.0
var _flames: Node3D
var _rigs: Dictionary[String, Node3D] = {}
var _rig_time := 0.0


func build() -> CarBuild:
	return state.build


func plan() -> CampPlan:
	return state.build.camp


## 立着的一样东西在哪儿、朝哪边，车自己的坐标。
func spot_pose(id: String) -> Transform3D:
	return pose_of(plan().spots[id], car.camp_box())


static func pose_of(spot: CampPlan.Spot, box: AABB) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(spot.turn)), spot.at(box))


func is_out() -> bool:
	return state != null and state.camp_out and build().has_camp()


## 有护栏围着，而且展开了。
func is_fenced() -> bool:
	return is_out() and not _panels.is_empty()


# ---- 展开和收起 ----

## 护栏底下不能悬空，也不能埋进坡里太深。
const _UNEVEN := 0.35


## 停的地方够不够平，坡上展不开。
func is_level() -> bool:
	if Footing.tilt(car.transform) > 3.0:
		return false
	var space := area()
	for x in 5:
		for y in 5:
			var spot := car.transform * Vector3(lerpf(space.position.x, space.end.x, x * 0.25), 0, lerpf(space.position.y, space.end.y, y * 0.25))
			if absf(world.height(spot) - spot.y) > _UNEVEN:
				return false
	return true


func deploy() -> void:
	state.camp_out = true
	_rebuild(true)


func stow() -> void:
	if state == null:
		return
	state.camp_out = false
	_rebuild(false)


## 改造、读档、换地方以后按现在的状态重新摆一遍。
func refresh() -> void:
	if state != null:
		_rebuild(false)


## 改造界面翻到营地那一页时，没展开也摆出来看。
func preview(on: bool) -> void:
	if on != _previewing:
		_previewing = on
		_rebuild(false)


## 换区域时旧的格子地图作废，不用还。
func forget_ground() -> void:
	_grid = null
	for panel in _panels:
		panel.solid = false


func _rebuild(animated: bool) -> void:
	_release_ground()
	for child in get_children():
		child.free()
	_panels.clear()
	_solid_boxes.clear()
	_platform = null
	_flames = null
	_rigs.clear()
	var open := is_out() or _previewing
	_folded = _make_folded()
	_folded.visible = not open
	add_child(_folded)
	car.show_posts(open)
	if not open:
		return
	_body = StaticBody3D.new()
	_body.collision_layer = LAYER if is_out() else 0
	_body.collision_mask = 0
	add_child(_body)
	_make_fence()
	_make_things()
	if is_out():
		_claim_ground()
	if animated:
		_unfold()


## 每样东西从车身边弹出去，落到自己的位置。
func _unfold() -> void:
	var delay := 0.0
	for child in _body.get_children():
		if not child is Node3D or child is CollisionShape3D or child is OmniLight3D:
			continue
		var node: Node3D = child
		var pose := node.transform
		var from := pose.origin * Vector3(0.25, 0, 0.6) + Vector3.UP * 0.7
		node.transform = Transform3D(pose.basis.scaled(Vector3.ONE * 0.05), from)
		var tween := node.create_tween()
		tween.tween_interval(delay)
		tween.tween_property(node, "transform", pose, _UNFOLD).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		delay += 0.035


func _process(delta: float) -> void:
	if _flames != null:
		_fire_time += delta
		_flames.scale = Vector3(1.0, 1.0 + sin(_fire_time * 9.0) * 0.12, 1.0)
		_flames.rotation.y += delta * 1.5


## 玩家走近时门自己打开，丧尸推不动。
func swing_gates(player: Vector3, mate := Vector3.INF) -> void:
	for panel in _panels:
		if panel.gate and panel.model != null:
			var near := minf(_flat(car.transform * panel.at, player), _flat(car.transform * panel.at, mate)) < 1.9
			panel.model.position.y = move_toward(panel.model.position.y, -_fence_height() - 0.1 if near else 0.0, 0.12)


# ---- 挡路 ----

func _claim_ground() -> void:
	_grid = world.grid
	_grid_pose = car.transform
	if _grid == null:
		return
	for panel in _panels:
		if _panel_health(_panels.find(panel)) > 0.0:
			_block(panel, true)
	for box in _solid_boxes:
		_grid.block_box(_grid_pose, box, 1)


func _release_ground() -> void:
	if _grid != null:
		for panel in _panels:
			_block(panel, false)
		for box in _solid_boxes:
			_grid.block_box(_grid_pose, box, -1)
	_grid = null


func _block(panel: Section, solid: bool) -> void:
	if panel.solid == solid or _grid == null:
		return
	panel.solid = solid
	var size := panel.along.abs() * panel.length + panel.outward.abs() * THICK + Vector3.UP
	_grid.block_box(_grid_pose, AABB(panel.at - size * 0.5, size), 1 if solid else -1)


# ---- 护栏 ----

## 护栏围出的地方，车自己坐标里的 x 和 z。
func area() -> Rect2:
	return plan().area(car.camp_box())


func covers(point: Vector3, margin := 0.0) -> bool:
	var local := car.transform.affine_inverse() * point
	return area().grow(margin).has_point(Vector2(local.x, local.z))


## 站在护栏外的 from 想去护栏里的 to（或者反过来），中间隔着护栏。
func separates(from: Vector3, to: Vector3) -> bool:
	return is_fenced() and covers(from) != covers(to)


## 附近有没有已经拆开的口子，返回穿过去以后落脚的地方，没有是 null。
func gap_near(point: Vector3, distance := 7.0) -> Variant:
	var best: Variant = null
	var nearest := distance
	var inside := covers(point)
	for panel in _panels:
		if panel.solid:
			continue
		var at := car.transform * panel.at
		var away := _flat(at, point)
		if away < nearest and world.grid.is_free(at):
			nearest = away
			best = car.transform * (panel.at + panel.outward * (0.9 if inside else -0.9))
	return best


## 离这一点最近的门，没围护栏返回空。
func gate_near(point: Vector3) -> Section:
	if not is_fenced():
		return null
	var best: Section = null
	for panel in _panels:
		if panel.gate and (best == null or _flat(car.transform * panel.at, point) < _flat(car.transform * best.at, point)):
			best = panel
	return best


## 离这一点最近的、还立着的一片，没有返回 -1。
func nearest_panel(point: Vector3) -> int:
	var best := -1
	var nearest := INF
	for i in _panels.size():
		if _panels[i].solid:
			var away := _flat(panel_point(i, point), point)
			if away < nearest:
				nearest = away
				best = i
	return best


## 这片护栏上离 point 最近的地方。
func panel_point(index: int, point: Vector3) -> Vector3:
	var panel := _panels[index]
	var local := car.transform.affine_inverse() * point - panel.at
	var reach := panel.length * 0.5 - 0.2
	return car.transform * (panel.at + panel.along * clampf(local.dot(panel.along), -reach, reach))


## 护栏外面离这一点最近的地方，用来找从哪儿走得过来。没有护栏就是车边。
func doorstep(point: Vector3) -> Vector3:
	if not is_fenced():
		return car.nearest_point(point)
	var local := car.transform.affine_inverse() * point
	var space := area().grow(0.8)
	var edge := Vector2(local.x, local.z).clamp(space.position, space.end)
	return car.transform * Vector3(edge.x, 0, edge.y)


## 这片护栏还立着。
func has_panel(index: int) -> bool:
	return index >= 0 and index < _panels.size() and _panels[index].solid


func hit_panel(index: int, amount: float) -> void:
	if not has_panel(index):
		return
	var left := _panel_health(index) - amount
	state.fence[index] = maxf(0.0, left)
	var model := _panels[index].model
	model.rotation.z = randf_range(-0.05, 0.05)
	if left <= 0.0:
		_block(_panels[index], false)
		_panels[index].collider.disabled = true
		model.visible = false
		Sounds.play("break", -2.0)
		breached.emit()


## 爆炸和砸地。返回炸到了几片。
func splash(at: Vector3, reach: float, amount: float) -> int:
	var count := 0
	for i in _panels.size():
		if _panels[i].solid and _flat(panel_point(i, at), at) < reach:
			hit_panel(i, amount)
			count += 1
	return count


func panel_health_ratio() -> float:
	if _panels.is_empty():
		return 0.0
	var total := 0.0
	for i in _panels.size():
		total += _panel_health(i)
	return total / (_panels.size() * build().camp_value("fence", "health"))


func _panel_health(index: int) -> float:
	return state.fence.get(index, build().camp_value("fence", "health"))


func _fence_height() -> float:
	return _HEIGHTS[maxi(0, build().levels["fence"] - 1)]


func _make_fence() -> void:
	var level := build().levels["fence"]
	if level == 0 or not plan().has("fence"):
		return
	_panels = lay_out(area(), plan().turned)
	for i in _panels.size():
		var panel := _panels[i]
		var turn := Basis(panel.along, Vector3.UP, panel.along.cross(Vector3.UP))
		var parts := _panel_parts(level, panel.length, panel.gate)
		panel.model = Node3D.new()
		panel.model.add_child(Shapes.model(parts))
		panel.model.transform = Transform3D(turn, panel.at)
		_body.add_child(panel.model)
		if panel.gate:
			# 门不挡自己人。
			panel.collider = CollisionShape3D.new()
			_body.add_child(panel.collider)
		else:
			panel.collider = Shapes.add_blocker(_body, panel.at + Vector3.UP * 0.9, Vector3(panel.length, 1.8, THICK))
			panel.collider.basis = turn
		if is_out() and _panel_health(i) <= 0.0:
			panel.model.visible = false
			panel.collider.disabled = true


## 沿着四条边一片片排开，左右两边正中各有一扇门；turned 时门开在前后。
static func lay_out(space: Rect2, turned := false) -> Array[Section]:
	var result: Array[Section] = []
	var corners: Array[Vector3] = [Vector3(space.position.x, 0, space.position.y), Vector3(space.end.x, 0, space.position.y),
		Vector3(space.end.x, 0, space.end.y), Vector3(space.position.x, 0, space.end.y)]
	for side in 4:
		var from := corners[side]
		var to := corners[(side + 1) % 4]
		var along := (to - from).normalized()
		var count := maxi(1, roundi(from.distance_to(to) / _PANEL))
		var has_gate := (side % 2 == 1) != turned
		if has_gate and count % 2 == 0:
			count += 1
		for i in count:
			var panel := Section.new()
			panel.length = from.distance_to(to) / count
			panel.at = from + along * panel.length * (i + 0.5)
			panel.along = along
			panel.outward = along.rotated(Vector3.UP, PI * 0.5)
			panel.gate = has_gate and i == count / 2
			result.append(panel)
	return result


## 一片护栏，顺着 X 摆，中心在地上。
static func _panel_parts(level: int, length: float, gate: bool) -> Array:
	var parts: Array = []
	var high := _HEIGHTS[level - 1]
	var half := length * 0.5
	match level:
		1:
			var count := maxi(3, roundi(length / 0.27))
			for i in count:
				var x := lerpf(-half + 0.10, half - 0.10, i / float(count - 1))
				parts.append([Vector3(x, high * 0.5 - 0.05 * (i % 2), 0), Vector3(0.17, high - 0.10 * (i % 2), 0.06), Shapes.WOOD if i % 2 == 0 else Shapes.WOOD.darkened(0.15)])
				parts.append([Vector3(x, high + 0.03 - 0.10 * (i % 2), 0), Vector3(0.14, 0.16, 0.06), Shapes.WOOD, Shapes.CONE])
			for y: float in [0.32, 0.80]:
				parts.append([Vector3(0, y, 0.06), Vector3(length - 0.04, 0.10, 0.05), Shapes.STEEL])
		2:
			for y: float in [0.14, high - 0.06]:
				parts.append([Vector3(0, y, 0), Vector3(length - 0.04, 0.09, 0.09), Shapes.YELLOW])
			for x: float in [-half + 0.06, half - 0.06]:
				parts.append([Vector3(x, high * 0.5, 0), Vector3(0.09, high, 0.09), Shapes.DARK_STEEL])
			parts.append([Vector3(0, high * 0.5, 0), Vector3(length - 0.20, high - 0.34, 0.05), Shapes.STEEL])
			for i in 3:
				parts.append([Vector3((i - 1) * length * 0.27, high * 0.5, 0.035), Vector3(0.10, high - 0.40, 0.03), Shapes.BLACK, Shapes.BOX, Vector3(0, 0, -28)])
		_:
			parts.append([Vector3(0, high * 0.5, 0), Vector3(length - 0.03, high, 0.08), Shapes.DARK_STEEL])
			parts.append([Vector3(0, high * 0.32, 0.06), Vector3(length - 0.16, high * 0.40, 0.05), Shapes.STEEL])
			parts.append([Vector3(0, high * 0.72, 0.06), Vector3(length - 0.16, 0.16, 0.05), Shapes.ORANGE])
			for x: float in [-half + 0.08, half - 0.08]:
				parts.append([Vector3(x, high * 0.5, 0.03), Vector3(0.14, high + 0.06, 0.18), Shapes.STEEL])
			for i in 5:
				parts.append([Vector3(lerpf(-half + 0.16, half - 0.16, i / 4.0), high + 0.12, 0), Vector3(0.09, 0.26, 0.09), Shapes.STEEL, Shapes.CONE])
	if gate:
		parts.append([Vector3(0, high * 0.60, 0.10), Vector3(0.44, 0.30, 0.03), Shapes.GOOD_GLOW])
	return parts


# ---- 其他设施 ----

func _make_things() -> void:
	var levels := build().levels
	for track: String in ["spikes", "beacon", "campfire"]:
		if levels[track] > 0 and plan().has(track):
			# 合成一个网格，少画几次。
			_body.add_child(Shapes.model(track_parts(track, levels[track], car.camp_box(), plan())))
	if plan().has("campfire"):
		var at := spot_pose("campfire").origin
		_flames = Node3D.new()
		_flames.add_child(Shapes.model([
			[Vector3(0, 0.34, 0), Vector3(0.40, 0.62, 0.40), Shapes.FIRE_GLOW, Shapes.CONE],
			[Vector3(0.09, 0.26, 0.06), Vector3(0.24, 0.42, 0.24), Shapes.WARM_GLOW, Shapes.CONE]]))
		_flames.position = at
		_body.add_child(_flames)
		_add_light(at + Vector3.UP * 0.9, Shapes.FIRE_GLOW, 1.6, 7.0)
		Shapes.add_blocker(_body, at + Vector3.UP * 0.25, Vector3(0.7, 0.5, 0.7))
	if plan().has("beacon"):
		var space := area()
		for corner: Vector2 in [space.position, space.end]:
			_add_light(Vector3(corner.x, 2.7, corner.y), Shapes.WARM_GLOW, 2.2, 13.0)
	for id: String in ["post1", "post2"]:
		if plan().has(id):
			var stand := Shapes.model(_post_parts())
			stand.transform = spot_pose(id)
			_body.add_child(stand)
	for id in Rigs.SIZES:
		if plan().has(id):
			_make_rig(id)
	if plan().has("lift"):
		_make_lift(levels["lift"])


func _make_rig(id: String) -> void:
	var model := Rigs.make(id)
	model.transform = spot_pose(id)
	_body.add_child(model)
	_rigs[id] = model
	var size := Rigs.SIZES[id]
	Shapes.add_blocker(_body, model.transform * (Vector3.UP * size.y * 0.5), size).basis = model.basis
	_solid_boxes.append(model.transform * AABB(Vector3(-size.x * 0.5, 0, -size.z * 0.5), size))


## 锯木架和钻机在干活时动起来，停了就不动。
func animate_rigs(factory: Factory, delta: float) -> void:
	_rig_time += delta
	for id in _rigs:
		if is_out() and factory.is_working(id):
			Rigs.turn(_rigs[id], id, minf(3.0, factory.speed(id)), _rig_time, delta)


## 立着的那台机器，没展开时是 null。
func rig(id: String) -> Node3D:
	return _rigs.get(id)


func _add_light(at: Vector3, color: Color, energy: float, reach: float) -> void:
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	light.position = at
	_body.add_child(light)


## 某一样在某一级的全部零件，车自己的坐标。改造界面拿来画蓝光预览，还没摆的画在原来自动摆的地方。
static func track_parts(track: String, level: int, box: AABB, plan: CampPlan) -> Array:
	var parts: Array = []
	var id: String = CampPlan.pieces(track, level)[-1]
	if id in CampPlan.FEET:
		var spot: CampPlan.Spot = plan.spots[id] if plan.has(id) else CampPlan.usual(id)
		return Shapes.posed(spot_parts(id, level, box), pose_of(spot, box))
	for group: Array in _track_groups(track, level, plan.area(box), plan.turned):
		for part: Array in group[1]:
			var moved := part.duplicate()
			moved[0] = group[0] + part[0]
			parts.append(moved)
	return parts


## 分成几组 [位置, 零件]。
static func _track_groups(track: String, level: int, space: Rect2, gates_ahead: bool) -> Array:
	var result: Array = []
	match track:
		"fence":
			for panel in lay_out(space, gates_ahead):
				var turn := Basis(panel.along, Vector3.UP, panel.along.cross(Vector3.UP))
				result.append([panel.at, _panel_parts(level, panel.length, panel.gate).map(func(part: Array) -> Array:
					var turned := part.duplicate()
					turned[0] = turn * part[0]
					while turned.size() < 5:
						turned.append(Shapes.BOX if turned.size() == 3 else Vector3.ZERO)
					turned[4] = turn * Basis.from_euler(turned[4] * (PI / 180.0))
					return turned)])
		"spikes":
			for panel in lay_out(space, gates_ahead):
				if panel.gate:
					continue
				var parts: Array = []
				var turn := atan2(panel.outward.x, panel.outward.z)
				var count := 3 + level
				parts.append([panel.outward * 0.62, panel.along.abs() * (panel.length - 0.1) + panel.outward.abs() * 0.12 + Vector3.UP * 0.10, Shapes.DARK_WOOD if level == 1 else Shapes.DARK_STEEL])
				for i in count:
					var along := lerpf(-0.42, 0.42, i / float(count - 1)) * panel.length
					var tall := 0.62 + level * 0.12
					var lean := Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, deg_to_rad(58.0 if i % 2 == 0 else 38.0))
					parts.append([panel.along * along + panel.outward * 0.78 + Vector3.UP * 0.26, Vector3(0.10, tall, 0.10), Shapes.WOOD if level == 1 and i % 2 == 1 else Shapes.STEEL, Shapes.CONE, lean])
				if level >= 3:
					parts.append([panel.outward * 0.52 + Vector3.UP * 0.16, panel.along.abs() * (panel.length - 0.1) + panel.outward.abs() * 0.04 + Vector3.UP * 0.04, Shapes.BLUE_GLOW])
				result.append([panel.at, parts])
		"beacon":
			for corner: Vector2 in [space.position, Vector2(space.end.x, space.position.y), space.end, Vector2(space.position.x, space.end.y)]:
				var out := (corner - space.get_center()).normalized()
				var turn := rad_to_deg(atan2(out.x, out.y))
				result.append([Vector3(corner.x, 0, corner.y), [
					[Vector3(0, 1.45, 0), Vector3(0.10, 2.90, 0.10), Shapes.DARK_STEEL, Shapes.ROD],
					[Vector3(0, 0.06, 0), Vector3(0.44, 0.12, 0.44), Shapes.DARK_STEEL, Shapes.ROD],
					[Vector3(0, 2.90, 0), Vector3(0.56, 0.30, 0.18), Shapes.YELLOW, Shapes.BOX, Vector3(12, turn, 0)],
					[Vector3(out.x * 0.09, 2.89, out.y * 0.09), Vector3(0.46, 0.20, 0.10), Shapes.WARM_GLOW, Shapes.BOX, Vector3(12, turn, 0)]]])
	return result


## 单独立着的一样，自己的坐标，中心在地上。
static func spot_parts(id: String, level: int, box: AABB) -> Array:
	match id:
		"campfire":
			return campfire_parts(level)
		"sawmill", "drill":
			return Rigs.parts(id)
		"lift":
			var high := lift_height(level, box)
			return _tower_parts(high) + _platform_parts(level).map(func(part: Array) -> Array:
				var raised := part.duplicate()
				raised[0] = part[0] + Vector3.UP * high
				return raised)
	return _post_parts()


# ---- 篝火 ----

static func campfire_parts(level: int) -> Array:
	var parts: Array = [
		[Vector3(0, 0.10, 0), Vector3(0.14, 0.74, 0.14), Shapes.DARK_WOOD, Shapes.ROD, Vector3(90, 40, 0)],
		[Vector3(0, 0.14, 0), Vector3(0.14, 0.74, 0.14), Shapes.WOOD, Shapes.ROD, Vector3(90, -40, 0)]]
	for i in 8:
		var angle := TAU * i / 8.0
		parts.append([Vector3(cos(angle) * 0.46, 0.08, sin(angle) * 0.46), Vector3(0.24, 0.18, 0.24), Shapes.ROCK, Shapes.BALL])
	if level >= 2:
		for side: float in [-1.0, 1.0]:
			parts.append([Vector3(side * 0.52, 0.55, 0), Vector3(0.06, 1.20, 0.06), Shapes.STEEL, Shapes.ROD, Vector3(0, 0, side * 14.0)])
			# 两把木椅，面朝火堆。
			var seat := Vector3(0.10, 0, side * 1.35)
			parts.append([seat + Vector3(0, 0.36, 0), Vector3(0.50, 0.07, 0.46), Shapes.WOOD])
			parts.append([seat + Vector3(0, 0.66, side * 0.22), Vector3(0.50, 0.52, 0.07), Shapes.CLOTH])
			for x: float in [-0.20, 0.20]:
				for z: float in [-0.18, 0.18]:
					parts.append([seat + Vector3(x, 0.17, z), Vector3(0.06, 0.34, 0.06), Shapes.DARK_WOOD])
		parts.append([Vector3(0, 1.12, 0), Vector3(0.96, 0.05, 0.05), Shapes.STEEL])
		parts.append([Vector3(0, 0.82, 0), Vector3(0.40, 0.28, 0.40), Shapes.BLACK, Shapes.ROD])
		parts.append([Vector3(0, 0.96, 0), Vector3(0.44, 0.05, 0.44), Shapes.STEEL, Shapes.ROD])
	return parts


## 站在火边每秒回多少血，不在火边是 0。
func warmth(point: Vector3) -> float:
	if not is_out() or not plan().has("campfire") or _flat(car.transform * spot_pose("campfire").origin, point) > _FIRE_REACH:
		return 0.0
	return build().camp_value("campfire", "heal")


# ---- 落地炮架 ----

const POST_HEIGHT := 1.35


static func _post_parts() -> Array:
	var parts: Array = [[Vector3(0, POST_HEIGHT * 0.5, 0), Vector3(0.24, POST_HEIGHT, 0.24), Shapes.STEEL, Shapes.ROD],
		[Vector3(0, POST_HEIGHT - 0.04, 0), Vector3(1.04, 0.08, 1.04), Shapes.DARK_STEEL, Shapes.ROD]]
	for i in 3:
		var angle := TAU * i / 3.0
		parts.append([Vector3(sin(angle) * 0.30, 0.42, cos(angle) * 0.30), Vector3(0.10, 1.00, 0.10), Shapes.DARK_STEEL, Shapes.ROD,
			Basis(Vector3.UP, angle) * Basis(Vector3.RIGHT, deg_to_rad(-34.0))])
	return parts


# ---- 升降架 ----

## 台面离地多高。二级和车顶差不多平。
static func lift_height(level: int, box: AABB) -> float:
	var height: float = Catalog.TRACKS["lift"]["levels"][level - 1]["height"]
	return height if level == 1 else maxf(height, box.end.y + 0.1)


func _make_lift(level: int) -> void:
	var box := car.camp_box()
	var pose := spot_pose("lift")
	var high := lift_height(level, box)
	var tower := Shapes.model(_tower_parts(high))
	tower.transform = pose
	_body.add_child(tower)
	_platform = Shapes.model(_platform_parts(level))
	_platform.transform = pose.translated_local(Vector3.UP * high)
	_body.add_child(_platform)
	# 台子下面是架子，走不进去；台面四周有栏杆，掉不下来。
	var walls: Array[Array] = [[Vector3.UP * high * 0.5, Vector3(_PLATFORM.x, high, _PLATFORM.y)]]
	for side: float in [-1.0, 1.0]:
		walls.append([Vector3(side * _PLATFORM.x * 0.5, high + 0.9, 0), Vector3(0.1, 1.8, _PLATFORM.y)])
		walls.append([Vector3(0, high + 0.9, side * _PLATFORM.y * 0.5), Vector3(_PLATFORM.x, 1.8, 0.1)])
	for wall in walls:
		Shapes.add_blocker(_body, pose * (wall[0] as Vector3), wall[1]).basis = pose.basis
	_solid_boxes.append(pose * AABB(Vector3(-_PLATFORM.x * 0.5, 0, -_PLATFORM.y * 0.5), Vector3(_PLATFORM.x, 1, _PLATFORM.y)))


## 站在台子旁边，能上去。
func near_lift(point: Vector3) -> bool:
	if not is_out() or not plan().has("lift"):
		return false
	var local := (car.transform * spot_pose("lift")).affine_inverse() * point
	return local.y < 1.0 and absf(local.x) < _PLATFORM.x * 0.5 + 1.3 and local.z > -_PLATFORM.y * 0.5 - 0.2 and local.z < _PLATFORM.y * 0.5 + 1.3


## 台面中间，世界坐标。
func lift_top() -> Vector3:
	var box := car.camp_box()
	return car.transform * spot_pose("lift") * (Vector3.UP * (lift_height(build().levels["lift"], box) + 0.05))


## 从台子上下来站的地方。
func lift_foot() -> Vector3:
	return car.transform * spot_pose("lift") * Vector3(_PLATFORM.x * 0.5 + 0.6, 0.05, 0)


## 剪刀叉架子。
static func _tower_parts(high: float) -> Array:
	var parts: Array = [[Vector3(0, 0.09, 0), Vector3(_PLATFORM.x, 0.18, _PLATFORM.y), Shapes.DARK_STEEL],
		[Vector3(0, 0.20, 0), Vector3(_PLATFORM.x - 0.3, 0.05, _PLATFORM.y - 0.3), Shapes.YELLOW]]
	var floors := maxi(2, roundi((high - 0.3) / 0.85))
	var step := (high - 0.28) / floors
	var wide := _PLATFORM.x - 0.30
	var angle := rad_to_deg(atan2(step, wide))
	for side: float in [-1.0, 1.0]:
		var z := side * (_PLATFORM.y * 0.5 - 0.12)
		for i in floors:
			var y := 0.18 + step * (i + 0.5)
			for lean: float in [-1.0, 1.0]:
				parts.append([Vector3(0, y, z + lean * 0.04), Vector3(Vector2(step, wide).length(), 0.10, 0.07), Shapes.YELLOW if lean > 0 else Shapes.ORANGE, Shapes.BOX, Vector3(0, 0, lean * angle)])
			parts.append([Vector3(0, y, z), Vector3(0.14, 0.14, 0.20), Shapes.STEEL, Shapes.ROD, Vector3(90, 0, 0)])
	# 侧面一把梯子。
	for z: float in [-0.22, 0.22]:
		parts.append([Vector3(_PLATFORM.x * 0.5 + 0.06, high * 0.5, z), Vector3(0.05, high, 0.05), Shapes.STEEL])
	for i in floori(high / 0.30):
		parts.append([Vector3(_PLATFORM.x * 0.5 + 0.06, 0.25 + i * 0.30, 0), Vector3(0.05, 0.04, 0.44), Shapes.STEEL])
	return parts


static func _platform_parts(level: int) -> Array:
	var half := _PLATFORM * 0.5
	var parts: Array = [[Vector3(0, -0.05, 0), Vector3(_PLATFORM.x, 0.10, _PLATFORM.y), Shapes.STEEL]]
	for i in 6:
		parts.append([Vector3(lerpf(-half.x + 0.18, half.x - 0.18, i / 5.0), 0.005, 0), Vector3(0.30, 0.02, _PLATFORM.y - 0.08), Shapes.WOOD if i % 2 == 0 else Shapes.DARK_WOOD])
	for side: float in [-1.0, 1.0]:
		for y: float in [0.42, 0.86]:
			parts.append([Vector3(0, y, side * half.y), Vector3(_PLATFORM.x, 0.06, 0.06), Shapes.YELLOW])
			if side < 0.0:
				parts.append([Vector3(side * half.x, y, 0), Vector3(0.06, 0.06, _PLATFORM.y), Shapes.YELLOW])
		for z: float in [-half.y, half.y]:
			parts.append([Vector3(side * half.x, 0.45, z), Vector3(0.08, 0.90, 0.08), Shapes.DARK_STEEL])
		if level >= 2:
			parts.append([Vector3(0, 0.42, side * (half.y + 0.05)), Vector3(_PLATFORM.x - 0.1, 0.62, 0.05), Shapes.DARK_STEEL])
	if level >= 2:
		parts.append([Vector3(-half.x - 0.05, 0.42, 0), Vector3(0.05, 0.62, _PLATFORM.y - 0.1), Shapes.DARK_STEEL])
	return parts


# ---- 地刺 ----

func on_spikes(point: Vector3) -> bool:
	return is_out() and plan().has("spikes") and covers(point, _SPIKES) and not covers(point)


# ---- 收起来的样子 ----

## 护栏叠在车身两侧，架子收在车尾，走在路上也看得出这车带着一座营地。
func _make_folded() -> Node3D:
	var levels := build().levels
	var box := car.outline_box()
	var parts: Array = []
	var middle := box.get_center().z + 0.3
	var length := box.size.z * 0.42
	if plan().has("fence"):
		var color: Color = [Shapes.WOOD, Shapes.STEEL, Shapes.DARK_STEEL][levels["fence"] - 1]
		for side: float in [-1.0, 1.0]:
			for i in 3:
				parts.append([Vector3(side * (box.end.x + 0.06 + i * 0.06), 0.78, middle), Vector3(0.045, 0.62, length - i * 0.10), color.darkened(0.10 * i)])
			for z: float in [-0.32, 0.32]:
				parts.append([Vector3(side * (box.end.x + 0.13), 0.78, middle + length * z), Vector3(0.24, 0.70, 0.07), Shapes.YELLOW])
	if plan().has("spikes"):
		for side: float in [-1.0, 1.0]:
			for i in 5:
				parts.append([Vector3(side * (box.end.x + 0.16), 0.40, middle - length * 0.4 + i * length * 0.2), Vector3(0.08, 0.40, 0.08), Shapes.STEEL, Shapes.CONE, Vector3(0, 0, side * -70.0)])
	if plan().has("lift"):
		parts.append([Vector3(0, 0.95, box.end.z + 0.20), Vector3(1.70, 1.10, 0.10), Shapes.STEEL])
		for lean: float in [-1.0, 1.0]:
			parts.append([Vector3(0, 0.95, box.end.z + 0.29), Vector3(1.75, 0.10, 0.07), Shapes.YELLOW, Shapes.BOX, Vector3(0, 0, lean * 30.0)])
	for i in ["post1", "post2"].filter(plan().has).size():
		parts.append([Vector3(box.end.x * (0.55 if i == 0 else -0.55), 0.36, box.end.z + 0.18), Vector3(0.16, 0.90, 0.16), Shapes.STEEL, Shapes.ROD, Vector3(0, 0, 90)])
	var result := Node3D.new()
	if not parts.is_empty():
		result.add_child(Shapes.model(parts))
	return result


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
