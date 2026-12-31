class_name Mates
extends Node3D
## 上车的伙伴在车里车外怎么过日子：在灶台边做饭、坐着歇、夜里躺下；大山白天出门砍树，扛回车门口。
## 规则和数字见 Crew。只在车门 REACH 米以内活动，卡住了就回到车门口，绝不把人落在路上。

signal said(text: String)
## 大山放倒了这一棵，编号见 ZonePlan.Spot。
signal felled(id: int)
## 扛回来的料进了料堆。
signal brought(made: Dictionary, at: Vector3)

enum Mode { INSIDE, OUT, CHOP, BACK, FLEE, DOWN, BOARD }

const REACH := 30.0
## 一级平常快慢，来回一趟一共几秒。
const TRIP := 45.0
## 几点回车里。
const HOME_HOUR := 18.0
## 原地走不动多久就算卡住；开车时等他几秒。
const STUCK := 6.0
const BOARD_SECONDS := 3.0
const HEALTH := 90.0

const _WALK := 2.1
const _HAUL := 1.8
const _RUN := 4.8
const _INDOOR := 1.1
## 追过来的离多近就跑，闲逛的离多近才躲。
const _ALARM := 9.0
const _WARY := 4.5
const _CELL := 0.16
const _BODY := 0.2
## 两个人至少站开多远。
const _APART := 0.6
## 过不去时最多站着等几秒。
const _STUCK := 20.0
## 躺下时身子的高低，正好陷在被子里，只露出头。
const _BED_HIGH := 0.52


class One:
	var id := ""
	var model: ActorModel
	var mode := Mode.INSIDE
	## 在车里：第几层，那一层里的位置和朝向，车厢坐标。
	var storey := 0
	var at := Vector3.ZERO
	var facing := 0.0
	var way := PackedVector2Array()
	var goal: Array = []
	var goal_key := ""
	## 家具挡着走不过去，等了多久。
	var stuck := 0.0
	## 在外面：还要走的几段 [到哪儿, 是不是直着走]。
	var legs: Array[Array] = []
	var path := PackedVector2Array()
	var path_left := 0.0
	var tree := -1
	var spent := 0.0
	var chop := 0.0
	var beat := 0.0
	var wait := 4.0
	var health := HEALTH
	var hit_left := 0.0
	var still := 0.0
	var closest := INF
	var talk_left := 0.0


var state: GameState:
	set(value):
		state = value
		_clear()
var car: Car
var world: World
var battle: Battle
## 车在开，或者改造界面开着。
var driving := false
var hidden := false
## 顺路捎着的人，坐在凳子上，不占床也不吃饭。没有是空的，见 Errands。
var guest := ""

var _ones: Dictionary[String, One] = {}
var _grid := AStarGrid2D.new()
var _grid_key := ""
## 去过卡住了的树，车挪了地方再试。
var _skip: Dictionary[int, bool] = {}
var _parked := Vector3.INF
## 出门几趟、卡住几次、被赶回来几次，验收时看。
var trips := 0
var stucks := 0
var scares := 0


func _clear() -> void:
	for id in _ones:
		_ones[id].model.queue_free()
	_ones.clear()
	_guards.clear()
	_skip.clear()
	_grid_key = ""


func one(id: String) -> One:
	return _ones.get(id)


## 在车外的那个人的位置，没有是 Vector3.INF。丧尸看见了会追。
func out_position() -> Vector3:
	for id in _ones:
		if _ones[id].mode in [Mode.OUT, Mode.CHOP, Mode.BACK, Mode.FLEE]:
			return _ones[id].model.position
	return Vector3.INF


## 冷库门外守着的，打完才开得了门。跑远了它们不在了，回来还是那几只。
var _guards: Array[Zombie] = []


func _guard_cold() -> void:
	if state.crew.has("xiaoman") or state.flags.has("cold_clear"):
		return
	var at := World.landmark_pose("xiaoman").origin
	if battle.focus().distance_to(at) > 32.0 or not world.is_loaded(WorldMap.index_at(at)):
		_guards.clear()
		return
	if _guards.is_empty():
		for i in Crew.COLD_GUARD:
			_guards.append(battle.post("walker", world.grid.way_out(at + Vector3(-2.1 + i * 1.4, 0, 2.0 + 1.1 * (i % 2)))))
	if not state.flags.has("cold_heard") and battle.focus().distance_to(at) < 16.0:
		state.flags["cold_heard"] = true
		Sounds.play_at("clank", at, -4.0)
		said.emit("后屋的冷库里，有人在砸门")
	if _guards.all(func(foe: Variant) -> bool: return not is_instance_valid(foe) or not foe.alive):
		state.flags["cold_clear"] = true


func tick(delta: float) -> void:
	_guard_cold()
	for id: String in state.crew.keys() + ([guest] if guest != "" else []):
		if not _ones.has(id):
			_board(id)
	for id in _ones.keys():
		if not state.crew.has(id) and id != guest:
			_ones[id].model.queue_free()
			_ones.erase(id)
			continue
		_run(_ones[id], delta)


func _board(id: String) -> void:
	var it := One.new()
	it.id = id
	it.model = ActorModel.new(id)
	add_child(it.model)
	_ones[id] = it
	it.goal_key = ""
	_unload(it)


## 所有人马上算在车上。换车、昏倒、读档、传送以后用。
func gather() -> void:
	for id in _ones:
		if _ones[id].mode != Mode.INSIDE:
			_enter(_ones[id], 4.0)


func _run(it: One, delta: float) -> void:
	it.talk_left -= delta
	match it.mode:
		Mode.INSIDE:
			_live(it, delta)
			it.wait -= delta
			if it.id == "dashan" and it.wait <= 0.0:
				it.wait = 1.0
				_try_go_out(it)
		Mode.BOARD:
			_catch_up(it, delta)
		Mode.DOWN:
			it.wait -= delta
			it.model.animate(delta, 0.0)
			if it.wait <= 0.0:
				it.model.queue_free()
				it.model = ActorModel.new(it.id)
				add_child(it.model)
				_enter(it, 2.0)
		_:
			_work(it, delta)


# ---- 在车里 ----

func _live(it: One, delta: float) -> void:
	it.model.visible = car.is_open() and it.storey == car.storey() and not hidden
	var plan := _place_for(it)
	var key := str(plan)
	if key != it.goal_key:
		if it.way.is_empty() and it.goal.size() == 5 and it.goal[0] == it.storey:
			# 从床上、椅子上下来，先站到旁边的空地上，别踩着床走。
			it.at = it.goal[4]
		it.goal_key = key
		it.goal = plan
		it.stuck = 0.0
		if not it.model.visible or plan[0] != it.storey or it.at == Vector3.ZERO:
			it.storey = plan[0]
			it.at = plan[1]
			it.way = PackedVector2Array()
		else:
			it.way = _indoor_path(it.storey, it.at, plan[4])
			it.at.y = 0.0
	var speed := 0.0
	if not it.way.is_empty():
		var here := Vector2(it.at.x, it.at.z)
		var next := here.move_toward(it.way[0], _INDOOR * delta)
		speed = _INDOOR
		if here.distance_to(it.way[0]) > 0.02:
			var ahead := it.way[0] - here
			it.facing = lerp_angle(it.facing, atan2(-ahead.x, -ahead.y), minf(1.0, delta * 9.0))
		it.at = Vector3(next.x, 0, next.y)
		if next.distance_to(it.way[0]) < 0.03:
			it.way.remove_at(0)
		it.model.pose = ActorModel.Pose.NORMAL
	elif _cannot_pass(it, delta):
		it.model.pose = ActorModel.Pose.NORMAL
	else:
		it.at = it.goal[1]
		it.facing = it.goal[2]
		it.model.pose = it.goal[3]
	if not it.model.visible:
		return
	var turn := Basis(Vector3.UP, it.facing)
	if it.model.pose == ActorModel.Pose.LIE:
		turn *= Basis(Vector3.RIGHT, PI * 0.5)
	_tuck_in(it)
	it.model.global_transform = car.frame(it.storey) * Transform3D(turn, car.room_origin(it.storey) + it.at)
	it.model.animate(delta, speed)


## 家具把过道堵死了，走到头还够不着。先站着，等人没看这边，或者等久了，再换过去，免得当着面一下子挪走。
func _cannot_pass(it: One, delta: float) -> bool:
	if not it.model.visible or it.at.distance_to(it.goal[1]) < 0.1 or it.at.distance_to(it.goal[4]) < 0.5:
		return false
	it.stuck += delta
	var camera := get_viewport().get_camera_3d()
	var from := car.frame(it.storey) * (car.room_origin(it.storey) + it.at)
	var to := car.frame(it.storey) * (car.room_origin(it.storey) + (it.goal[1] as Vector3))
	return it.stuck < _STUCK and [from, to].any(func(at: Vector3) -> bool:
		return camera.is_position_in_frustum(at + Vector3.UP * 0.3) or camera.is_position_in_frustum(at + Vector3.UP * 1.4))


## 躺下就盖条毯子，盖到脖子，胳膊收在里面；起来就掀掉。
func _tuck_in(it: One) -> void:
	var lying := it.model.pose == ActorModel.Pose.LIE
	var quilt: Node3D = it.model.get_node_or_null("Quilt")
	if lying == (quilt != null):
		return
	if not lying:
		quilt.free()
		return
	var neck := 1.32 if it.id == "dashan" else 1.06
	quilt = Shapes.model([[Vector3(0, neck * 0.5 - 0.04, 0.05), Vector3(0.78, neck + 0.08, 0.50), Color(0.27, 0.38, 0.40), Shapes.SOFT],
		[Vector3(0, neck - 0.06, 0.045), Vector3(0.80, 0.14, 0.52), Shapes.CREAM, Shapes.SOFT]])
	quilt.name = "Quilt"
	it.model.add_child(quilt)


## 别人站着的地方：[哪层, 位置]。
var _kept: Array[Array] = []


## 这会儿该待在哪儿：[哪层, 位置, 朝哪边, 架势, 走到哪儿停下]，都是车厢坐标。
func _place_for(it: One) -> Array:
	# 排在前面的人站好的地方让开，两个人不叠在一起。
	_kept.clear()
	for other in _ones:
		if other < it.id and _ones[other].mode == Mode.INSIDE and _ones[other].goal.size() == 5:
			_kept.append([_ones[other].goal[0], _ones[other].goal[4]])
	if it.id == guest:
		var stool := _open_floor(0, Vector3(state.build.room(0).size.x * 0.42, 0, state.build.room(0).size.z * 0.3))
		if it.model.get_node_or_null("Stool") == null:
			var seat_model := Shapes.model([[Vector3(0, 0.21, 0.04), Vector3(0.36, 0.42, 0.36), Shapes.WOOD, Shapes.ROD]])
			seat_model.name = "Stool"
			it.model.add_child(seat_model)
		return [0, stool, PI * 0.5, ActorModel.Pose.REST, stool]
	var hour := state.clock.hour
	var lying := state.clock.is_night() or Crew.is_resting(state, it.id)
	if lying:
		var bed := _bed_of(it.id)
		if bed != null:
			var pose := bed.pose()
			return [bed.storey, pose * Vector3(0, _BED_HIGH, -0.80), pose.basis.get_euler().y, ActorModel.Pose.LIE, _beside(bed)]
	if it.id == "xiaoman" and (hour < 9.0 or absf(hour - 12.0) < 1.2 or hour > 16.5) and not lying:
		var stove := _first(["kitchen"])
		if stove != null:
			var spot := _beside(stove)
			return [stove.storey, spot, _toward(spot, stove.at), ActorModel.Pose.COOK, spot]
	if it.id == "baizhi" and not lying:
		var bench := _first(["table", "desk"])
		if bench != null:
			var spot := _beside(bench)
			return [bench.storey, spot, _toward(spot, bench.at), ActorModel.Pose.GRIND, spot]
	var taken: Array[Placement] = []
	for other in _ones:
		if other < it.id and _ones[other].mode == Mode.INSIDE:
			var chair := _first(["chair", "sofa", "armchair"], taken)
			if chair != null:
				taken.append(chair)
	var seat := _first(["chair", "sofa", "armchair"], taken)
	if seat != null:
		var pose := seat.pose()
		return [seat.storey, pose * Vector3(0.06, 0, 0), atan2(-pose.basis.x.x, -pose.basis.x.z), ActorModel.Pose.REST, _beside(seat)]
	var stand := _open_floor(0, Vector3(0, 0, state.build.room(0).size.z * (0.45 if it.id == "xiaoman" else 0.7)))
	return [0, stand, PI, ActorModel.Pose.NORMAL, stand]


## 玩家睡第一张，伙伴从最后一张往前排。
func _bed_of(id: String) -> Placement:
	var all := state.build.placed.filter(func(item: Placement) -> bool: return item.id == "bed")
	var index := all.size() - 1 - state.crew.keys().find(id)
	return all[index] if index >= 0 and all.size() > 0 else null


func _first(kinds: Array[String], except: Array[Placement] = []) -> Placement:
	for kind in kinds:
		for item in state.build.placed:
			if item.id == kind and not item in except:
				return item
	return null


static func _toward(from: Vector3, to: Vector3) -> float:
	return atan2(from.x - to.x, from.z - to.z)


## 站在一件家具正面前的空地上。
func _beside(item: Placement) -> Vector3:
	var front := item.pose() * Vector3(Catalog.bounds(item.id).end.x + 0.28, 0, 0)
	return _open_floor(item.storey, front)


func _open_floor(storey: int, near: Vector3) -> Vector3:
	_survey(storey)
	var cell := _nearest_cell(near, _kept.filter(func(spot: Array) -> bool: return spot[0] == storey))
	var at := _grid.get_point_position(cell)
	return Vector3(at.x, 0, at.y)


func _nearest_cell(near: Vector3, kept: Array = []) -> Vector2i:
	var region := _grid.region
	var best := region.position
	var nearest := INF
	for x in range(region.position.x, region.end.x):
		for y in range(region.position.y, region.end.y):
			var cell := Vector2i(x, y)
			if not _grid.is_point_solid(cell):
				var at := _grid.get_point_position(cell)
				var gap := at.distance_squared_to(Vector2(near.x, near.z))
				if kept.any(func(spot: Array) -> bool: return at.distance_to(Vector2(spot[1].x, spot[1].z)) < _APART):
					gap += 100.0
				if gap < nearest:
					nearest = gap
					best = cell
	return best


func _indoor_path(storey: int, from: Vector3, to: Vector3) -> PackedVector2Array:
	_survey(storey)
	return _grid.get_point_path(_nearest_cell(from), _nearest_cell(to), true)


## 这一层哪里站得下人。家具没动过就不重算。
func _survey(storey: int) -> void:
	var items := state.build.placed.filter(func(item: Placement) -> bool: return item.storey == storey and item.on() == "floor")
	var key := "%d %s %s" % [storey, state.build.room(storey), items.map(func(item: Placement) -> Array: return [item.id, item.at, item.turn])]
	if key == _grid_key:
		return
	_grid_key = key
	var space := state.build.room(storey)
	var front := 0.0 if storey == 0 else space.position.z
	_grid.region = Rect2i(0, 0, maxi(1, floori(space.size.x / _CELL)), maxi(1, floori((space.end.z - front) / _CELL)))
	_grid.cell_size = Vector2.ONE * _CELL
	_grid.offset = Vector2(space.position.x, front) + Vector2.ONE * _CELL * 0.5
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.update()
	for x in _grid.region.size.x:
		for y in _grid.region.size.y:
			var at := _grid.get_point_position(Vector2i(x, y))
			var point := Vector3(at.x, 0, at.y)
			if at.x < space.position.x + _BODY or at.x > space.end.x - _BODY or at.y > space.end.z - _BODY \
					or items.any(func(item: Placement) -> bool: return Car._gap_to(item, point) < _BODY):
				_grid.set_point_solid(Vector2i(x, y))


# ---- 大山出门 ----

## 车门口。那一边贴着树或石头就换另一边。
func _door() -> Vector3:
	var spots := car.exit_spots()
	for spot in spots:
		if world.grid.is_free(spot):
			return spot
	return spots[0]


func _is_day() -> bool:
	return not state.clock.is_night() and state.clock.hour < HOME_HOUR


func _is_wet() -> bool:
	return Moods.rain(state.clock.day, state.clock.hour) > 0.4


func _threat(near: Vector3) -> Zombie:
	for foe in battle.foes:
		if foe.alive:
			var gap := foe.position.distance_to(near)
			if gap < (_ALARM if foe.hunting else _WARY):
				return foe
	return null


func _try_go_out(it: One) -> void:
	if _parked.distance_to(car.position) > 3.0:
		_parked = car.position
		_skip.clear()
	if driving or hidden or not _is_day() or state.clock.hour > HOME_HOUR - 0.8 or _is_wet() or Crew.is_resting(state, it.id) \
			or state.scout.is_null() or not world.is_loaded(WorldMap.index_at(car.position)):
		return
	if state.build.materials["wood"] >= state.build.storage() * Factory.DIG_STOP or _threat(_door()) != null:
		it.wait = 5.0
		return
	if Mire.poison(Vector2(car.position.x, car.position.z)) >= Miasma.MATE_FEAR:
		it.wait = 10.0
		return
	var spot := state.factory.find_spot(state, ["tree", "pine"], REACH, _skip)
	if spot != null and Mire.poison(Vector2(spot.position.x, spot.position.z)) >= Miasma.MATE_FEAR:
		_skip[spot.id] = true
		return
	if spot == null or Tech.tool_problem(state.lit, spot.prop) != "":
		it.wait = 10.0
		return
	it.tree = spot.id
	state.factory.reserved = spot.id
	it.mode = Mode.OUT
	it.model.visible = true
	it.model.pose = ActorModel.Pose.NORMAL
	it.model.transform = Transform3D(Basis.IDENTITY, _door())
	it.model.hold_tool(Tech.tool_model(state.lit, "axe"))
	it.spent = 0.0
	it.legs = _way_out()
	var ahead := (it.model.position - spot.position) * Vector3(1, 0, 1)
	it.legs.append([spot.position + ahead.normalized() * 0.95, false])
	_start_leg(it)
	trips += 1


## 从车门走到护栏外面，没有护栏就不用绕。
func _way_out() -> Array[Array]:
	var legs: Array[Array] = []
	var gate := car.camp.gate_near(_door())
	if gate != null:
		legs.append([car.transform * (gate.at - gate.outward * 0.7), true])
		legs.append([car.transform * (gate.at + gate.outward * 0.9), true])
	return legs


func _start_leg(it: One) -> void:
	it.path_left = 0.0
	it.still = 0.0
	it.closest = INF


func _go_back(it: One, mode: Mode) -> void:
	it.mode = mode
	it.legs.clear()
	var out := _way_out()
	if car.camp.covers(it.model.position):
		out.clear()
	out.reverse()
	for i in out.size():
		out[i][1] = i > 0
	it.legs = out
	it.legs.append([_door(), not out.is_empty()])
	_start_leg(it)


func _work(it: One, delta: float) -> void:
	it.spent += delta
	it.hit_left -= delta
	if driving:
		it.mode = Mode.BOARD
		it.wait = BOARD_SECONDS
		return
	var foe := _threat(it.model.position)
	if foe != null:
		if it.mode != Mode.FLEE:
			scares += 1
			it.model.hold_tool("")
			it.model.pose = ActorModel.Pose.NORMAL
			_go_back(it, Mode.FLEE)
		if foe.position.distance_to(it.model.position) < foe.radius + 0.75 and foe.stunned <= 0.0 and it.hit_left <= 0.0:
			it.hit_left = 1.1
			it.health -= foe.damage()
			it.model.flinch()
			Sounds.play_at("hit", it.model.position, -8.0)
			if it.health <= 0.0:
				_fall(it)
				return
	elif not _is_day() and it.mode in [Mode.OUT, Mode.CHOP]:
		it.model.hold_tool("")
		_go_back(it, Mode.BACK)
	if it.mode == Mode.CHOP:
		_chop(it, delta)
		return
	var before := it.model.position
	if _step_legs(it, {Mode.OUT: _WALK, Mode.BACK: _HAUL if it.model.pose == ActorModel.Pose.HAUL else _WALK, Mode.FLEE: _RUN}[it.mode], delta):
		if it.mode == Mode.OUT:
			it.mode = Mode.CHOP
			it.chop = maxf(5.0, TRIP / Crew.pace(state, it.id) - it.spent * (1.0 + _WALK / _HAUL))
			it.beat = 0.0
		else:
			_enter(it, 12.0 if it.mode == Mode.FLEE else 2.0)
			return
	it.model.animate(delta, (it.model.position - before).length() / maxf(delta, 0.001))


## 往下一段走，全走完了返回 true。
func _step_legs(it: One, speed: float, delta: float) -> bool:
	if it.legs.is_empty():
		return true
	var goal: Vector3 = it.legs[0][0]
	var here := it.model.position
	var left := Vector2(goal.x - here.x, goal.z - here.z).length()
	if left < 0.35:
		it.legs.remove_at(0)
		_start_leg(it)
		return it.legs.is_empty()
	# 一直没靠近就是卡住了。绕路时会先走远一点，所以看走过的路而不是直线。
	var remaining := left
	if not it.legs[0][1]:
		it.path_left -= delta
		if it.path_left <= 0.0:
			it.path_left = 1.2
			it.path = world.grid.path(here, goal)
			if it.path.size() > 1:
				it.path.remove_at(0)
		remaining = _length(here, it.path, goal)
	it.still += delta
	if remaining < it.closest - 0.3:
		it.closest = remaining
		it.still = 0.0
	if it.still > STUCK:
		stucks += 1
		_skip[it.tree] = true
		_enter(it, 3.0)
		it.legs.clear()
		return false
	var next := Vector2(goal.x, goal.z)
	if not it.legs[0][1] and not it.path.is_empty():
		next = it.path[0]
		if next.distance_to(Vector2(here.x, here.z)) < 0.3:
			it.path.remove_at(0)
			if not it.path.is_empty():
				next = it.path[0]
			elif left < 1.3:
				it.legs.remove_at(0)
				_start_leg(it)
				return it.legs.is_empty()
	var move := Vector3(next.x - here.x, 0, next.y - here.z).normalized() * speed * delta
	if it.legs[0][1]:
		it.model.position += move
	else:
		_slide(it.model, move)
	it.model.position.y = world.height(it.model.position)
	if move.length_squared() > 0.0:
		it.model.rotation = Vector3(0, lerp_angle(it.model.rotation.y, atan2(-move.x, -move.z), minf(1.0, delta * 8.0)), 0)
	return false


static func _length(from: Vector3, path: PackedVector2Array, goal: Vector3) -> float:
	var total := 0.0
	var at := Vector2(from.x, from.z)
	for point in path:
		total += at.distance_to(point)
		at = point
	return total + at.distance_to(Vector2(goal.x, goal.z))


func _slide(model: ActorModel, offset: Vector3) -> void:
	var grid := world.grid
	var at := model.position
	if not grid.is_free(at):
		model.position += (grid.way_out(at) - at).normalized() * offset.length()
	elif grid.is_free(at + offset):
		model.position += offset
	elif grid.is_free(at + Vector3(offset.x, 0, 0)):
		model.position.x += offset.x
	elif grid.is_free(at + Vector3(0, 0, offset.z)):
		model.position.z += offset.z


func _chop(it: One, delta: float) -> void:
	var spot := world.spot(it.tree)
	if spot == null or state.taken.has(it.tree) or not world.has_spot(it.tree):
		it.model.hold_tool("")
		_go_back(it, Mode.BACK)
		return
	var way := spot.position - it.model.position
	it.model.rotation.y = lerp_angle(it.model.rotation.y, atan2(-way.x, -way.z), minf(1.0, delta * 8.0))
	it.chop -= delta
	it.beat -= delta
	if it.beat <= 0.0:
		it.beat = 1.2
		it.model.swing(1.2, Tech.tool_swing(state.lit, "axe"))
		Sounds.play_at("clank", spot.position, -14.0, 0.2)
	it.model.animate(delta, 0.0)
	if it.chop > 0.0:
		return
	var wood := roundi(Props.ALL[spot.prop]["cost"]["wood"] * (1.0 - state.cut.get(spot.id, 0.0)))
	state.crew[it.id]["load"] = {"wood": wood}
	state.take_spot(spot)
	felled.emit(spot.id)
	state.factory.reserved = -1
	it.model.hold_tool("")
	it.model.pose = ActorModel.Pose.HAUL
	_go_back(it, Mode.BACK)


## 进了车门：卸下肩上的，过一会儿再说。
func _enter(it: One, wait: float) -> void:
	it.mode = Mode.INSIDE
	it.wait = wait
	it.health = HEALTH
	it.goal_key = ""
	it.at = Vector3.ZERO
	it.legs.clear()
	it.model.hold_tool("")
	it.model.pose = ActorModel.Pose.NORMAL
	it.model.rotation = Vector3.ZERO
	if state.factory.reserved == it.tree:
		state.factory.reserved = -1
	it.tree = -1
	_unload(it)


func _unload(it: One) -> void:
	if not state.crew.has(it.id):
		return
	var load: Dictionary = state.crew[it.id].get("load", {})
	state.crew[it.id].erase("load")
	if load.is_empty():
		return
	state.build.gain(load)
	for material: String in load:
		state.factory.totals[material] = state.factory.totals.get(material, 0) + load[material]
	brought.emit(load, _door())


func _fall(it: One) -> void:
	it.mode = Mode.DOWN
	it.wait = 3.5
	it.model.pose = ActorModel.Pose.NORMAL
	it.model.hold_tool("")
	it.model.fall_down()
	Crew.knock_out(state, it.id)
	said.emit("%s被扑倒了。他爬回了床上，今天出不了门" % Crew.ALL[it.id]["name"])


## 车要开了：跑两步追上来，三秒里没到也算上了车。
func _catch_up(it: One, delta: float) -> void:
	it.wait -= delta
	var before := it.model.position
	it.model.pose = ActorModel.Pose.NORMAL
	it.model.hold_tool("")
	var goal := car.nearest_point(before)
	it.model.position = before.move_toward(Vector3(goal.x, before.y, goal.z), _RUN * 1.4 * delta)
	it.model.position.y = world.height(it.model.position)
	var way := it.model.position - before
	if way.length_squared() > 0.0001:
		it.model.rotation = Vector3(0, atan2(-way.x, -way.z), 0)
	it.model.animate(delta, way.length() / maxf(delta, 0.001))
	if it.wait <= 0.0 or car.distance_to(it.model.position) < 0.6 or not driving:
		_enter(it, 4.0)


# ---- 说话 ----

## 站在 point 朝 toward 看，跟前是谁，没有返回空。
func near(point: Vector3, toward: Vector3, inside: bool) -> String:
	for id in _ones:
		var it := _ones[id]
		if not it.model.visible or it.mode == Mode.DOWN or (it.mode == Mode.INSIDE) != inside:
			continue
		var way := it.model.global_position - point
		if it.model.pose == ActorModel.Pose.LIE:
			way += it.model.global_basis.y * 1.2
		way.y = 0.0
		var ahead := Vector3(toward.x, 0, toward.z).normalized()
		if way.length() < 1.5 and ahead.dot(way.normalized()) > 0.75:
			return id
	return ""


## 顺路捎着的人叫什么、说什么，见 guest。
const _GUESTS: Dictionary[String, Array] = {
	"folk_boy": ["少年", "“你的车里比我们那儿还暖和。”"],
	"folk_old": ["病人", "“没事，不疼……你开慢点就行。”"],
}


func title(id: String) -> String:
	return _GUESTS[id][0] if _GUESTS.has(id) else Crew.ALL[id]["name"]


func talk(id: String) -> void:
	if _GUESTS.has(id):
		said.emit("%s：%s" % _GUESTS[id])
		return
	said.emit("%s：%s" % [Crew.ALL[id]["name"], Crew.line(id, state.clock.is_night(), _is_wet(), WorldMap.land(WorldMap.index_at(car.position)) == Water.BOG)])
