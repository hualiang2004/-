class_name World
extends Node3D
## 整张大地图。走到哪里就把附近几格摆出来，走远的收掉，中间没有黑屏。
## 平面图来自 ZonePlan，在别的线程里算好；这里负责摆出模型、碰撞，以及拆掉以后清理干净。

## 一格摆好了，里面的丧尸可以出来了；一格收掉了。
signal cell_ready(index: int)
signal cell_gone(index: int)

const REACH := 1.5
## 手上的家伙拆不动的东西，挑的时候当成远这么多米。
const _UNHANDY := 0.8
## 平地和坡面的碰撞形状记的编号，见 spot_of_shape。
const GROUND := -2
const LANDMARK_REACH := 2.2
## 合成机旁边的试管架摆在哪、歪几度，相对合成机。
const _RACK_AT := Vector3(3.3, 0, 1.0)
const _RACK_YAW := -24.0
## 离格子边缘多近开始摆，多远收掉。
const LOAD_DISTANCE := 130.0
const DROP_DISTANCE := 165.0
## 近到这个程度还没摆好，就停下来等它摆完，免得走进空地。
const _MUST_DISTANCE := 14.0
## 一帧最多花几毫秒摆东西。
const _BUDGET := 2.5

## 城区到这里为止，再往北是草坡。
const CITY_EDGE := -56.0

const _SHOW_DISTANCE := 58.0
const _TALL_DISTANCE := 92.0
## 楼里的东西离这么近才画，隔着窗子也看得见一些。
const _INDOOR_DISTANCE := 34.0
## 这几种废车走远了换成简版。
const _CARS: Array[String] = ["sedan", "pickup", "dead_sedan", "dead_pickup"]
const _CAR_NEAR := 20.0
## 比这还细的零碎不投影。
const _THIN := 0.35
## 楼房的窗框离这么远以外不画。
const _WINDOW_DISTANCE := 75.0
## 零碎从街区中心算起，这么远以外不画。
const _TRIM_DISTANCE := 165.0
## 分成四块的，每块离得多远就不画。
const _QUARTER_DISTANCE := 112.0

## 一张桌子，上面摊着发光的图纸。
const _PLAN: Array = [
	[Vector3(0, 0.72, 0), Vector3(1.10, 0.07, 0.70), Shapes.WOOD],
	[Vector3(-0.42, 0.36, 0), Vector3(0.08, 0.72, 0.60), Shapes.DARK_WOOD],
	[Vector3(0.42, 0.36, 0), Vector3(0.08, 0.72, 0.60), Shapes.DARK_WOOD],
	[Vector3(0, 0.77, 0), Vector3(0.74, 0.02, 0.50), Shapes.BLUE_GLOW, Shapes.BOX, Vector3(0, 8, 0)],
	[Vector3(0.10, 0.81, 0.06), Vector3(0.09, 0.62, 0.09), Shapes.CREAM, Shapes.ROD, Vector3(90, 60, 0)]]
## 任务地点的样子和按钮文字。look 表示站着一个人。
const LANDMARKS: Dictionary[String, Dictionary] = {
	"sample": {"action": "取出样本", "parts": [
		[Vector3(0, 0.55, 0), Vector3(0.90, 1.10, 0.70), Shapes.WHITE],
		[Vector3(0, 1.15, 0), Vector3(0.96, 0.10, 0.76), Shapes.STEEL],
		[Vector3(0, 1.32, 0), Vector3(0.18, 0.26, 0.18), Shapes.GOOD_GLOW, Shapes.ROD],
		[Vector3(0, 0.60, 0.36), Vector3(0.50, 0.50, 0.02), Shapes.BLUE_GLOW]]},
	"radio": {"action": "听收音机", "parts": [
		[Vector3(0, 0.30, 0), Vector3(0.50, 0.60, 0.40), Shapes.WOOD],
		[Vector3(0, 0.74, 0), Vector3(0.40, 0.26, 0.16), Shapes.RED], [Vector3(-0.09, 0.74, 0.09), Vector3(0.16, 0.02, 0.16), Shapes.DARK_STEEL, Shapes.ROD, Vector3(90, 0, 0)],
		[Vector3(0.11, 0.78, 0.09), Vector3(0.12, 0.05, 0.02), Shapes.WARM_GLOW], [Vector3(0.17, 1.02, 0), Vector3(0.02, 0.36, 0.02), Shapes.STEEL]]},
	"filter": {"action": "拆下滤芯", "parts": [
		[Vector3(0, 0.70, 0), Vector3(1.10, 1.40, 0.90), Shapes.BLUE],
		[Vector3(-0.30, 1.60, 0), Vector3(0.30, 0.60, 0.30), Shapes.WHITE, Shapes.ROD],
		[Vector3(0.30, 1.60, 0), Vector3(0.30, 0.60, 0.30), Shapes.BLUE_GLOW, Shapes.ROD],
		[Vector3(0, 0.80, 0.46), Vector3(0.60, 0.30, 0.02), Shapes.WHITE]]},
	"synth": {"action": "启动合成机", "parts": [
		[Vector3(0, 0.30, 0), Vector3(2.60, 0.60, 1.60), Shapes.DARK_STEEL],
		[Vector3(0, 1.50, 0), Vector3(1.10, 1.90, 1.10), Shapes.BLUE_GLOW, Shapes.ROD],
		[Vector3(0, 2.55, 0), Vector3(1.40, 0.24, 1.40), Shapes.WHITE, Shapes.ROD],
		[Vector3(-1.00, 1.00, 0.30), Vector3(0.40, 0.90, 0.60), Shapes.WHITE],
		[Vector3(1.00, 1.00, 0.30), Vector3(0.40, 0.90, 0.60), Shapes.WHITE],
		[Vector3(1.00, 1.20, 0.61), Vector3(0.26, 0.20, 0.02), Shapes.GOOD_GLOW]]},
	"plan_van": {"action": "捡起图纸", "parts": _PLAN},
	"plan_fire": {"action": "捡起图纸", "parts": _PLAN},
	"plan_tesla": {"action": "捡起图纸", "parts": _PLAN},
	# 升级车用的大件，样子和占地见 ZonePlan.BIG。一直摆着，任务到了才能动手。
	"cooler": {"action": "装上冷却机", "big": true},
	"roof_kit": {"action": "拆下屋架", "big": true},
	"old_trailer": {"action": "修好旧拖车", "big": true},
	"wreck_fire": {"action": "切下车壳", "big": true},
	"big_gen": {"action": "装上发电机", "big": true},
	"blast_plate": {"action": "搬走防爆钢板", "big": true},
	"cooler_pad": {"action": "接上冷却机", "big": true},
	"gen_pad": {"action": "接上发电机", "big": true},
	# 压着大山的树干，自己不能动手，跟大山说话才锯。done 是锯开以后的两截。
	"logger_trunk": {"action": "", "big": true, "parts": [
		[Vector3(0, 0.55, 0), Vector3(0.62, 5.0, 0.62), Color(0.42, 0.287, 0.168), Shapes.ROD, Vector3(0, 0, 90)],
		[Vector3(0, 0.55, 0), Vector3(0.50, 5.04, 0.50), Color(0.86, 0.66, 0.40), Shapes.ROD, Vector3(0, 0, 90)],
		[Vector3(-1.4, 0.98, 0.1), Vector3(0.12, 0.5, 0.12), Color(0.42, 0.287, 0.168), Shapes.ROD, Vector3(20, 0, 14)],
		[Vector3(1.2, 0.95, -0.1), Vector3(0.10, 0.4, 0.10), Color(0.42, 0.287, 0.168), Shapes.ROD, Vector3(-24, 0, -10)]],
		"done": [
		[Vector3(-1.75, 0.31, 0.5), Vector3(0.62, 2.0, 0.62), Color(0.42, 0.287, 0.168), Shapes.ROD, Vector3(0, 24, 90)],
		[Vector3(-1.75, 0.31, 0.5), Vector3(0.50, 2.04, 0.50), Color(0.86, 0.66, 0.40), Shapes.ROD, Vector3(0, 24, 90)],
		[Vector3(1.75, 0.31, 0.3), Vector3(0.62, 2.2, 0.62), Color(0.42, 0.287, 0.168), Shapes.ROD, Vector3(0, -16, 90)],
		[Vector3(1.75, 0.31, 0.3), Vector3(0.50, 2.24, 0.50), Color(0.86, 0.66, 0.40), Shapes.ROD, Vector3(0, -16, 90)]]},
	# 大山坐在地上，腿压在树干底下，面朝南。救人的规则没接上之前先不给按钮，见 nearest_landmark。
	"logger": {"action": "和大山说话", "look": "dashan", "pose": ActorModel.Pose.PINNED, "yaw": 180.0},
	# 荒野公路加油站后屋的冷库，小满躲在里面。
	"xiaoman": {"action": "打开冷库", "parts": [
		[Vector3(0, 1.05, -0.05), Vector3(1.50, 2.10, 1.10), Shapes.WHITE], [Vector3(0, 2.18, -0.05), Vector3(1.20, 0.26, 0.80), Shapes.DARK_STEEL],
		[Vector3(0.05, 0.98, 0.52), Vector3(1.04, 1.84, 0.06), Shapes.STEEL], [Vector3(0.44, 1.00, 0.58), Vector3(0.07, 0.42, 0.07), Shapes.DARK_STEEL],
		[Vector3(-0.42, 1.55, 0.56), Vector3(0.10, 0.10, 0.10), Shapes.RUST], [Vector3(-0.42, 0.45, 0.56), Vector3(0.10, 0.10, 0.10), Shapes.RUST],
		[Vector3(0.10, 1.62, 0.56), Vector3(0.34, 0.20, 0.02), Shapes.BLUE_GLOW]]},
	# 沼泽里的两样，各只有一个：泡水小镇诊所里采药人的药箱、货轮里的船用滤网。拿走后设同名的旗子。
	"doctor_box": {"action": "拿起药箱", "parts": [
		[Vector3(0, 0.36, 0), Vector3(0.62, 0.72, 0.46), Shapes.WOOD, Shapes.BOX],
		[Vector3(0, 0.90, 0), Vector3(0.56, 0.36, 0.30), Shapes.WHITE, Shapes.BOX], [Vector3(0, 1.12, 0), Vector3(0.24, 0.05, 0.06), Shapes.DARK_WOOD],
		[Vector3(0, 0.90, 0.16), Vector3(0.22, 0.07, 0.02), Shapes.RED], [Vector3(0, 0.90, 0.16), Vector3(0.07, 0.22, 0.02), Shapes.RED],
		[Vector3(0.22, 0.98, 0.16), Vector3(0.06, 0.06, 0.02), Shapes.GOOD_GLOW]]},
	"ship_filter": {"action": "拆下船用滤网", "parts": [
		[Vector3(0, 0.75, 0), Vector3(1.0, 1.5, 0.7), Shapes.STEEL, Shapes.BOX],
		[Vector3(0, 0.95, 0.30), Vector3(0.74, 0.16, 0.74), Shapes.YELLOW, Shapes.ROD, Vector3(90, 0, 0)],
		[Vector3(0, 0.95, 0.34), Vector3(0.60, 0.16, 0.60), Shapes.WHITE, Shapes.ROD, Vector3(90, 0, 0)],
		[Vector3(0, 0.95, 0.42), Vector3(0.10, 0.52, 0.04), Shapes.DARK_STEEL], [Vector3(0, 0.95, 0.42), Vector3(0.52, 0.10, 0.04), Shapes.DARK_STEEL],
		[Vector3(0, 1.72, 0), Vector3(0.30, 0.50, 0.30), Shapes.RUST, Shapes.ROD], [Vector3(0.36, 0.40, 0.36), Vector3(0.10, 0.10, 0.02), Shapes.GOOD_GLOW]]},
	"herbalist": {"action": "和采药人说话", "look": "baizhi", "yaw": 180.0},
	"lin": {"action": "和林婶说话", "look": "lin"},
	"can": {"action": "和阿灿说话", "look": "can"},
}


## 摆出来的一格。
class Cell:
	var index := 0
	var plan: ZonePlan
	var patch: WalkGrid.Patch
	var body: StaticBody3D
	var models: Dictionary[int, MeshInstance3D] = {}
	var colliders: Dictionary[int, CollisionShape3D] = {}
	## 物件编号 -> [哪一片远树, 第几棵]
	var cards: Dictionary[int, Array] = {}
	var roofs: Array[MeshInstance3D] = []
	var landmarks: Dictionary[String, Node3D] = {}
	## 等在原地的人，会喘气、会动。
	var people: Dictionary[String, ActorModel] = {}
	## 每处会换样子的地方：四个模型，见 Draft.outfits。
	var outfits: Array[Array] = []
	## 现在摆的是第几套，和它挡路的方块。
	var worn: Array[int] = []
	var worn_blockers: Array[Array] = []
	## 敲完的矿剩下的一地碎块。
	var chippings: Dictionary[int, MeshInstance3D] = {}
	## 那一套摆设里没有的东西，天亮也不长回来。
	var hidden: Dictionary[int, bool] = {}


## 别的线程算出来的一格，摆完就丢掉。
class Draft:
	var index := 0
	## 已经拆掉、先不摆的编号。
	var skip: Dictionary[int, bool] = {}
	var plan: ZonePlan
	var patch: WalkGrid.Patch
	var walls: ArrayMesh
	var flat: ArrayMesh
	var trims: Array[ArrayMesh] = []
	## 会换样子的地方，每处四个网格：前一套的大件、零碎，后一套的大件、零碎。
	var outfits: Array[Array] = []
	var facades: ArrayMesh
	var windows: Array[MultiMesh] = []
	var hills: ArrayMesh
	## 隧道顶上那块山。
	var cap: ArrayMesh
	var pillars: ArrayMesh
	var reeds: Array = []
	var crops: ArrayMesh
	var marks: ArrayMesh
	var banks: Array[AABB] = []
	## 能走上去的坡面。
	var slopes: ConcavePolygonShape3D
	var roofs: Array[ArrayMesh] = []
	## 每栋打开了底层的楼里的零碎。
	var insides: Array[ArrayMesh] = []
	## 还没有的物件外形，键是 _look_key。
	var known: Dictionary[String, bool] = {}
	var looks: Dictionary[String, Mesh] = {}
	var grass: Array = []
	## 树的品种 -> [MultiMesh, 编号列表]
	var woods: Dictionary[String, Array] = {}
	var with_grass := true
	var task := -1
	## 摆到第几件了，-1 是还没开始摆。
	var placed := -1
	var cell: Cell


## 镜头盯着的人或者车，每帧由 Main 更新。
var watch := Vector3.INF
## 盯着的是不是走路的人。人进了屋，镜头也跟进去，屋顶留着当天花板。
var on_foot := false
var grid := WalkGrid.new()

var _state: GameState
var _cells: Dictionary[int, Cell] = {}
var _drafts: Dictionary[int, Draft] = {}
var _looks: Dictionary[String, Mesh] = {}
var _highlighted := -1
## 车停着时挡住的格子，开走时要还回去。
var _parked: Array = []
## 每处巢穴头上的乌鸦。
var _crows: Dictionary[String, Crows] = {}
var _look_left := 0.0


func _ready() -> void:
	Landscape.warm_up()
	Landscape.add_ground(self)
	Water.add_to(self)
	add_child(Backdrop.new())
	add_child(MireMist.new())
	for id in Nests.ALL:
		_crows[id] = Crows.new()
		_crows[id].position = Nests.pose(id) * Vector3(0, 0, -12)
		add_child(_crows[id])
	var body := StaticBody3D.new()
	body.name = "Ground"
	add_child(body)
	var space := WorldMap.bounds()
	var middle := Vector3(space.get_center().x, 0, space.get_center().y)
	Shapes.add_blocker(body, middle + Vector3.DOWN * 0.5, Vector3(space.size.x + 40, 1, space.size.y + 40)).set_meta("spot", GROUND)
	# 地图的边：看不见的墙，外面是密林。
	for edge in _borders():
		var from: Vector2 = edge[0]
		var to: Vector2 = edge[1]
		var mid: Vector2 = (from + to) * 0.5 - edge[2]
		Shapes.add_blocker(body, Vector3(mid.x, 6, mid.y), Vector3(absf(to.x - from.x) + 2.0, 14, absf(to.y - from.y) + 2.0))
	_add_border_woods()


func _exit_tree() -> void:
	_wait_all()


# ---- 边走边摆 ----

## 换一份进度：全部收掉，从 at 附近重新摆。
func start(state: GameState, at: Vector3) -> void:
	_wait_all()
	_drafts.clear()
	for index: int in _cells.keys():
		_drop(index)
	_parked.clear()
	grid = WalkGrid.new()
	_highlighted = -1
	_state = state
	Nests.calm.clear()
	for id in Nests.ALL:
		if _state.flags.has(Nests.ALL[id]["quiet"]):
			Nests.calm.append(Nests.points(id, "nest")[0].origin)
	for id in _crows:
		_crows[id].start(state.flags.has(Nests.ALL[id]["quiet"]))
	watch = at
	finish_loading()


## 把附近该有的几格一口气摆完。开局、读档和测试里用，平时不停顿。
func finish_loading() -> void:
	_look_around()
	for draft: Draft in _drafts.values():
		_wait(draft)
		_assemble(draft, INF)


func _process(delta: float) -> void:
	if _state == null:
		return
	_look_left -= delta
	if _look_left <= 0.0:
		_look_left = 0.25
		_look_around()
	_build_some()
	_hide_roofs()
	for cell: Cell in _cells.values():
		for person: ActorModel in cell.people.values():
			person.animate(delta, 0.0)


func is_loaded(index: int) -> bool:
	return _cells.has(index)


func cells() -> Array[Cell]:
	return _cells.values()


func _look_around() -> void:
	if watch == Vector3.INF:
		return
	for index: int in _cells.keys():
		if _gap(index) > DROP_DISTANCE:
			_drop(index)
	for index in WorldMap.count():
		if not _cells.has(index) and not _drafts.has(index) and _gap(index) < LOAD_DISTANCE:
			_begin(index)


## watch 离这一格的边缘多远。
func _gap(index: int) -> float:
	var at := Vector2(watch.x, watch.z)
	var area := WorldMap.area(index)
	return at.distance_to(at.clamp(area.position, area.end))


func _begin(index: int) -> void:
	var draft := Draft.new()
	draft.index = index
	draft.with_grass = DisplayServer.get_name() != "headless"
	for id in _state.taken:
		if id / ZonePlan.ID_STEP == index:
			draft.skip[id] = true
	for key in _looks:
		draft.known[key] = true
	_drafts[index] = draft
	draft.task = WorkerThreadPool.add_task(_prepare.bind(draft), true, "map cell")


func _wait(draft: Draft) -> void:
	if draft.task >= 0:
		WorkerThreadPool.wait_for_task_completion(draft.task)
		draft.task = -1


func _wait_all() -> void:
	for draft: Draft in _drafts.values():
		_wait(draft)
		if draft.cell != null and not _cells.has(draft.index):
			draft.cell.body.free()


## 每帧摆一点，先摆近的。
func _build_some() -> void:
	var next: Draft = null
	for draft: Draft in _drafts.values():
		if draft.task >= 0 and not WorkerThreadPool.is_task_completed(draft.task) and _gap(draft.index) > _MUST_DISTANCE:
			continue
		if next == null or _gap(draft.index) < _gap(next.index):
			next = draft
	if next != null:
		_wait(next)
		_assemble(next, INF if _gap(next.index) < _MUST_DISTANCE else _BUDGET)


## 在别的线程里跑：只算数据、合成网格，不碰场景。
static func _prepare(draft: Draft) -> void:
	var plan := ZonePlan.new(draft.index)
	draft.plan = plan
	draft.patch = WalkGrid.Patch.new(draft.index)
	plan.obstruct(draft.patch)
	var walls: Array = []
	for wall in plan.walls:
		var box := wall.box
		var ground := plan.height(box.get_center())
		if not wall.shown:
			continue
		if wall.shape == Shapes.BALL:
			# 石头用雕好的模型，每块样子和朝向不同。
			var lot := absi(hash(box.position.snappedf(0.1)))
			walls.append([box.get_center(), box.size * Vector3(1.05, 1.0, 1.05), wall.color, ["rock_a", "rock_b", "rock_c"][lot % 3], Vector3(0, 90.0 * (lot % 2) * 2.0, 0)])
		else:
			walls.append([box.get_center(), box.size, wall.color, wall.shape])
		if wall.shape == Shapes.BOX:
			# 墙脚压一条深色，和地面分得开。
			walls.append([Vector3(box.get_center().x, ground + 0.08, box.get_center().z),
				Vector3(box.size.x + 0.05, 0.16, box.size.z + 0.05), wall.color.darkened(0.45), Shapes.SLAB])
	var trims: Array = []
	_sort_parts(plan.details, walls, trims)
	for outfit in plan.outfits:
		var looks: Array[ArrayMesh] = []
		for dress: ZonePlan.Dress in [outfit.before, outfit.after]:
			var big: Array = []
			var small: Array = []
			_sort_parts(dress.details, big, small)
			looks.append(Shapes.merge(big, false))
			looks.append(Shapes.merge(small, false))
		draft.outfits.append(looks)
	if not walls.is_empty():
		draft.walls = Shapes.merge(walls, false)
	# 城里的零碎多，一格分成四块，远处和身后的那几块就不用画。
	var quarters: Array[Array] = [[], [], [], []]
	for part: Array in trims:
		quarters[(int(part[0].x > plan.origin.x) + 2 * int(part[0].z > plan.origin.z)) if plan.facades.size() > 2 else 0].append(part)
	for quarter in quarters:
		if not quarter.is_empty():
			draft.trims.append(Shapes.merge(quarter, false))
	for inside in plan.insides:
		draft.insides.append(Shapes.merge(inside.parts, false))
	for roof in plan.roofs:
		draft.roofs.append(Shapes.merge(roof.parts, false))
	var flat: Array = []
	if _has_pavement(plan):
		flat.append_array(_pavement(plan))
	for block in plan.decor:
		flat.append([block.box.get_center(), block.box.size, block.color, block.shape if block.shape != Shapes.BOX or block.box.size.y >= 0.1 else Shapes.SLAB])
	if not flat.is_empty():
		draft.flat = Shapes.merge(flat, false)
	draft.facades = Facades.build(plan.facades)
	draft.windows = Facades.windows(plan.facades)
	draft.crops = Landscape.sow(plan.crops)
	draft.marks = Marks.build(plan.marks)
	if plan.relief != null or not plan.hills.is_empty():
		draft.hills = Landscape.raise_ground(WorldMap.area(plan.index), Relief.STEP, plan.seen_lift, true, plan.tint)
		draft.banks = plan.banks()
		if plan.relief != null:
			draft.slopes = ConcavePolygonShape3D.new()
			draft.slopes.set_faces(plan.relief.faces())
	if not plan.pillars.is_empty():
		draft.pillars = _pillars(plan.pillars)
	for bank in Water.banks(plan.index):
		draft.banks.append(bank)
	if not plan.caps.is_empty():
		draft.cap = Landscape.raise_ground(plan.caps[0], 2.0, plan.cap_lift, false)
	draft.reeds = Landscape.reed_beds(plan.reeds)
	var land := WorldMap.land(plan.index)
	var woods: Dictionary[String, Array] = {}
	for spot in plan.spots:
		if draft.skip.has(spot.id):
			continue
		if not Props.ALL[spot.prop].get("walk", false):
			draft.patch.block(spot.foot(), 1)
		if Lands.TREES.has(spot.prop):
			var title := Lands.tree_model(spot.prop, land, spot.id)
			if title in Landscape.FAR_TREES:
				var kept: Array = woods.get_or_add(title, [[], []])
				kept[0].append(_tree_pose(spot))
				kept[1].append(spot.id)
			continue
		var key := _look_key(spot)
		if not draft.known.has(key) and not draft.looks.has(key):
			var parts := Props.painted(spot.prop, spot.id)
			draft.looks[key] = Shapes.merge(parts)
			if spot.prop in _CARS:
				var far: Array = parts.duplicate(true)
				far[0][3] += "_far"
				draft.looks[_far_key(spot)] = Shapes.merge(far)
	# 坡上的树：远处是树片，走近了换成真的。
	for thing in plan.scenery:
		var lot := hash(thing[1].origin)
		var title := Lands.tree_model(thing[0], land, lot)
		var kept: Array = woods.get_or_add(title, [[], []])
		kept[0].append(thing[1])
		kept[1].append(-1)
	for title in woods:
		var places: Array[Transform3D] = []
		places.assign(woods[title][0])
		draft.woods[title] = [Landscape.far_woods(title, places), woods[title][1]]
	if draft.with_grass:
		draft.grass = Landscape.grow_grass(draft.index, _bare_ground(plan), plan.relief.at if plan.relief != null else plan.lift)


## 零件分两拨：大的进 walls，投影子；小的进 trims，不投。
static func _sort_parts(details: Array, walls: Array, trims: Array) -> void:
	# 窗框、电线这些细条不投影，走远了也不画，省下的面数留给近处。
	for part: Array in details:
		var size: Vector3 = part[1]
		var thick := size.x + size.y + size.z - size[size.max_axis_index()] - size[size.min_axis_index()]
		# 薄片和高处的倒角小得看不见，直接用直角的。
		if size[size.min_axis_index()] < 0.14 or part[0].y > 3.4:
			if part.size() == 3:
				part.append(Shapes.SLAB)
			elif part[3] is int and part[3] == Shapes.BOX:
				part[3] = Shapes.SLAB
		# 补上去的铁皮、沙袋这些贴着墙，不投影也看不出来；棚屋和水箱站在楼顶，要投影。
		if part.size() > 3 and part[3] is String and part[3].begins_with("scrap_") and part[3] not in ["scrap_hut", "scrap_tank"]:
			trims.append(part)
			continue
		(trims if thick < _THIN or size[size.max_axis_index()] < 0.5 else walls).append(part)


## 一格里的石柱合成一个网格，用地面的材质。
static func _pillars(pillars: Array[ZonePlan.Pillar]) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	tool.set_color(Color.WHITE)
	for pillar in pillars:
		for corner in pillar.faces():
			tool.add_vertex(corner)
	tool.generate_normals()
	return tool.commit()


## 城里和热闹的地方，马路两边有人行道。
static func _has_pavement(plan: ZonePlan) -> bool:
	return plan.zone >= 0 and not ZonePlan.ZONES[plan.zone].get("wild", false) or WorldMap.land(plan.index) == "C"


## 一块块的人行道砖，每隔几米有道缝。沿着每个方向的路铺，路口断开。
static func _pavement(plan: ZonePlan) -> Array:
	var result: Array = []
	var bits := WorldMap.arms(plan.index)
	if WorldMap.is_bend(bits):
		return result
	for arm: int in WorldMap.WAYS:
		if not bits & arm:
			continue
		var way := Vector2(WorldMap.WAYS[arm])
		var side := way.orthogonal()
		var reach := absf(way.dot(WorldMap.CELL)) * 0.5
		for i in floori((reach - 1.0) / 3.0) + 1:
			for hand: float in [-1.0, 1.0]:
				var at := way * (i * 3.0 + 1.5) + side * hand * 5.35
				# 出城的那一头没有人行道。
				if WorldMap.local_road_distance(bits, at) < 5.2 or plan.origin.z + at.y < CITY_EDGE:
					continue
				result.append([plan.origin + Vector3(at.x, 0.05, at.y), Vector3(1.3 + absf(way.x) * 1.66, 0.12, 1.3 + absf(way.y) * 1.66), Shapes.CONCRETE, Shapes.SLAB])
	return result


## 有马路、房子、地板的地方，一米一格，不长草。
static func _bare_ground(plan: ZonePlan) -> PackedByteArray:
	var mask := PackedByteArray()
	var wide := int(WorldMap.CELL.x)
	var tall := int(WorldMap.CELL.y)
	mask.resize(wide * tall)
	var verge := 6.3 if _has_pavement(plan) else 5.4
	var arms := WorldMap.arms(plan.index)
	if arms != 0:
		for y in tall:
			for x in wide:
				if WorldMap.local_road_distance(arms, Vector2(x + 0.5 - wide * 0.5, y + 0.5 - tall * 0.5)) < verge:
					mask[y * wide + x] = 1
	var corner := WorldMap.area(plan.index).position
	for block in plan.walls + plan.decor:
		for x in range(maxi(0, floori(block.box.position.x - corner.x)), mini(wide, ceili(block.box.end.x - corner.x))):
			for y in range(maxi(0, floori(block.box.position.z - corner.y)), mini(tall, ceili(block.box.end.z - corner.y))):
				mask[y * wide + x] = 1
	# 首领的地盘和路边的小景点踩秃了，边上还剩几丛。
	for bare in plan.trodden:
		var reach := bare.z + 4.0
		for y in range(maxi(0, floori(bare.y - corner.y - reach)), mini(tall, ceili(bare.y - corner.y + reach))):
			for x in range(maxi(0, floori(bare.x - corner.x - reach)), mini(wide, ceili(bare.x - corner.x + reach))):
				var here := corner + Vector2(x + 0.5, y + 0.5)
				if here.distance_to(Vector2(bare.x, bare.y)) + Hill.rough(here * 3.0) * bare.z * 0.5 < bare.z:
					mask[y * wide + x] = 1
	if Water.touches(plan.index):
		for y in tall:
			for x in wide:
				var here := corner + Vector2(x + 0.5, y + 0.5)
				if Water.depth(here) > -0.8 or Mire.deck(here, plan.index) > 0.0:
					mask[y * wide + x] = 1
	for crop in plan.crops:
		for x in range(maxi(0, floori(crop.position.x - corner.x)), mini(wide, ceili(crop.end.x - corner.x))):
			for y in range(maxi(0, floori(crop.position.y - corner.y)), mini(tall, ceili(crop.end.y - corner.y))):
				mask[y * wide + x] = 2
	return mask


## 同一种东西、同一种漆色共用一个网格。
static func _look_key(spot: ZonePlan.Spot) -> String:
	return "%s:%d" % [spot.prop, spot.id % Props.paint_count(spot.prop)]


## 远处那份简版的名字，只有废车有。
static func _far_key(spot: ZonePlan.Spot) -> String:
	return _look_key(spot) + ":far"


## 同一种树大小略有不同。往地里栽一点，长在坡上树脚也不悬空。
static func _tree_pose(spot: ZonePlan.Spot) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(spot.yaw)).scaled(Vector3.ONE * (0.82 + 0.07 * (spot.loot_seed % 6))), spot.position + Vector3.DOWN * 0.15)


## 把算好的一格摆进场景，超过 budget 毫秒就留到下一帧。摆完了才一起露面。
func _assemble(draft: Draft, budget: float) -> void:
	var began := Time.get_ticks_usec()
	var plan := draft.plan
	if draft.placed < 0:
		draft.placed = 0
		_looks.merge(draft.looks)
		var fresh := Cell.new()
		fresh.index = draft.index
		fresh.plan = plan
		fresh.patch = draft.patch
		fresh.body = StaticBody3D.new()
		draft.cell = fresh
		if draft.walls != null:
			Shapes.add_mesh(fresh.body, draft.walls)
		for mesh in draft.trims:
			var trims := Shapes.add_mesh(fresh.body, mesh)
			trims.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			trims.visibility_range_end = _TRIM_DISTANCE if draft.trims.size() == 1 else _QUARTER_DISTANCE
		for looks in draft.outfits:
			var models: Array[MeshInstance3D] = []
			for i in 4:
				models.append(Shapes.add_mesh(fresh.body, looks[i]))
				if i % 2 == 1:
					models[i].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					models[i].visibility_range_end = _QUARTER_DISTANCE
			fresh.outfits.append(models)
			fresh.worn.append(-1)
			fresh.worn_blockers.append([])
		if draft.flat != null:
			Shapes.add_mesh(fresh.body, draft.flat).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in plan.roofs.size():
			var model := Shapes.add_mesh(fresh.body, draft.roofs[i])
			model.transform = plan.roofs[i].pose
			if plan.roofs[i].near:
				model.visibility_range_end = _INDOOR_DISTANCE
				model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			fresh.roofs.append(model)
		for inside in draft.insides:
			var model := Shapes.add_mesh(fresh.body, inside)
			model.visibility_range_end = _INDOOR_DISTANCE
			model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for title in draft.woods:
			var woods := MultiMeshInstance3D.new()
			woods.multimesh = draft.woods[title][0]
			woods.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			fresh.body.add_child(woods)
			var ids: Array = draft.woods[title][1]
			for i in ids.size():
				if ids[i] >= 0:
					fresh.cards[ids[i]] = [woods.multimesh, i]
				else:
					_add_far_tree(fresh.body, title, draft.woods[title][0].get_instance_transform(i))
		for wall in plan.walls:
			Shapes.add_blocker(fresh.body, wall.box.get_center(), wall.box.size)
		for bank in draft.banks:
			Shapes.add_blocker(fresh.body, bank.get_center(), bank.size)
		if draft.slopes != null:
			var slopes := CollisionShape3D.new()
			slopes.shape = draft.slopes
			slopes.set_meta("spot", GROUND)
			fresh.body.add_child(slopes)
		for pair: Array in [[draft.hills, Landscape.ground_paint()], [draft.cap, Landscape.ground_paint()], [draft.pillars, Landscape.ground_paint()], [draft.crops, Landscape.crop_paint()], [draft.marks, Marks.paint()], [draft.facades, Facades.paint()]]:
			if pair[0] != null:
				Shapes.add_mesh(fresh.body, pair[0]).material_override = pair[1]
		for frames in draft.windows:
			var model := MultiMeshInstance3D.new()
			model.multimesh = frames
			model.visibility_range_end = _WINDOW_DISTANCE
			model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			fresh.body.add_child(model)
		Landscape.add_grass(fresh.body, draft.index, draft.grass)
		Landscape.add_reeds(fresh.body, draft.reeds)
	var cell := draft.cell
	while draft.placed < plan.spots.size():
		if (Time.get_ticks_usec() - began) * 0.001 > budget:
			return
		var spot := plan.spots[draft.placed]
		draft.placed += 1
		if draft.skip.has(spot.id):
			_leave_chippings(cell, spot)
			continue
		if _state.taken.has(spot.id):
			_forget_spot(cell, spot)
			_leave_chippings(cell, spot)
			continue
		_add_spot(cell, spot, false)
	_cells[cell.index] = cell
	_drafts.erase(cell.index)
	grid.add_patch(cell.index, cell.patch)
	add_child(cell.body)
	refresh_landmarks()
	cell_ready.emit(cell.index)


## 坡上的树，走近时画真的树，远处已经有树片。
func _add_far_tree(body: Node3D, title: String, pose: Transform3D) -> void:
	var model := Shapes.add_mesh(body, Sculpts.mesh(title))
	model.transform = pose
	model.visibility_range_end = Landscape.NEAR + 1.0


func _drop(index: int) -> void:
	var cell := _cells[index]
	_cells.erase(index)
	grid.remove_patch(index)
	if _highlighted / ZonePlan.ID_STEP == index:
		_highlighted = -1
	cell.body.queue_free()
	cell_gone.emit(index)


# ---- 找东西 ----

## 脚下的地面有多高，平地和没摆出来的格子是 0。丧尸、掉落的东西和落点都问这里。
func height(at: Vector3) -> float:
	var cell := cell_at(at)
	return cell.plan.height(at) if cell != null else 0.0


## 这里是不是大山，只能走上去。山脚那一小截不算。
func is_mountain(at: Vector3) -> bool:
	var cell := cell_at(at)
	return cell != null and cell.plan.hills.any(func(hill: Hill) -> bool: return hill is Peak and hill.lift(Vector2(at.x, at.z)) > 0.5)


## 站在高处的瞭望点上没有。
func at_lookout(at: Vector3) -> bool:
	var cell := cell_at(at)
	return cell != null and cell.plan.lookouts.any(func(point: Vector3) -> bool: return point.distance_to(at) < 5.0)


## 按编号找一件东西；所在的格子没摆出来时是 null。
func spot(id: int) -> ZonePlan.Spot:
	var cell: Cell = _cells.get(id / ZonePlan.ID_STEP) if id >= 0 else null
	return cell.plan.spot(id) if cell != null else null


func has_spot(id: int) -> bool:
	var cell: Cell = _cells.get(id / ZonePlan.ID_STEP) if id >= 0 else null
	return cell != null and cell.models.has(id)


func cell_at(at: Vector3) -> Cell:
	return _cells.get(WorldMap.index_at(at))


## 还没拆的东西，所有摆出来的格子都算。
func standing_spots() -> Array[ZonePlan.Spot]:
	var result: Array[ZonePlan.Spot] = []
	for cell: Cell in _cells.values():
		for id in cell.models:
			result.append(cell.plan.spot(id))
	return result


## 最近的、还没拆的东西；够不着返回 -1。
## toward 是面朝的方向，差不多近时选面前的；current 是正在拆的，还够得着就不换。
func nearest_spot(from: Vector3, toward := Vector3.ZERO, current := -1, handy := Callable()) -> int:
	var best := -1
	var best_score := INF
	var at := Vector2(from.x, from.z)
	for cell: Cell in _cells.values():
		if not WorldMap.area(cell.index).grow(5.0).has_point(at):
			continue
		for id in cell.models:
			var spot := cell.plan.spot(id)
			if absf(spot.position.x - from.x) > 5.0 or absf(spot.position.z - from.z) > 5.0:
				continue
			var area := spot.area() if not Props.TRUNKS.has(spot.prop) else spot.foot().grow(0.3)
			var distance := at.distance_to(at.clamp(area.position, area.end))
			if distance >= REACH:
				continue
			if id == current:
				return id
			var score := distance - toward.dot((spot.position - from).normalized()) * 0.6
			if handy.is_valid() and not handy.call(spot.prop):
				score += _UNHANDY
			if score < best_score:
				best_score = score
				best = id
	return best


func _model(id: int) -> MeshInstance3D:
	var cell: Cell = _cells.get(id / ZonePlan.ID_STEP) if id >= 0 else null
	return cell.models.get(id) if cell != null else null


## 要拆的那一件罩上蓝光，tone 换颜色，表示现在还拆不动。
func highlight(id: int, blocked := false) -> void:
	var model := _model(id)
	if id != _highlighted:
		var before := _model(_highlighted)
		if before != null:
			before.material_overlay = null
		_highlighted = id
	if model != null:
		model.material_overlay = Shapes.highlight() if not blocked else null


## 拆的时候晃一晃，amount 为 0 时摆正。
func shake_spot(id: int, amount: float) -> void:
	var model := _model(id)
	if model != null:
		model.position = spot(id).position + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * amount


## 拆掉一件，过几夜会长回来的记在存档里。
func remove_spot(id: int) -> void:
	var cell: Cell = _cells.get(id / ZonePlan.ID_STEP)
	if cell == null:
		return
	var spot := cell.plan.spot(id)
	_state.take_spot(spot)
	if not cell.models.has(id):
		return
	_clear_spot(cell, spot)
	_leave_chippings(cell, spot)


## 只把模型和挡路的收走，不算玩家拆的。
func _clear_spot(cell: Cell, spot: ZonePlan.Spot) -> void:
	var id := spot.id
	if not cell.models.has(id):
		return
	if Props.TRUNKS.get(spot.prop, 0.0) == 0.2:
		_fell(cell.models[id])
	else:
		cell.models[id].queue_free()
	cell.models.erase(id)
	if cell.colliders.has(id):
		cell.colliders[id].queue_free()
		cell.colliders.erase(id)
	_forget_spot(cell, spot)


## 矿敲到一半裂开。
func crack_spot(id: int) -> void:
	if _model(id) != null:
		_show_crack(_model(id), spot(id))


func _show_crack(model: MeshInstance3D, spot: ZonePlan.Spot) -> void:
	if Props.VEINS.has(spot.prop) and _state.cut.get(spot.id, 0.0) >= 0.5:
		model.mesh = _vein_look(Props.VEINS[spot.prop] + "_b")


func _vein_look(title: String) -> ArrayMesh:
	if not _looks.has(title):
		_looks[title] = Shapes.merge([Sculpts.part(title)])
	return _looks[title]


## 敲完的矿在原地留一堆碎块，不挡路，长回来时收走。
func _leave_chippings(cell: Cell, spot: ZonePlan.Spot) -> void:
	if not Props.VEINS.has(spot.prop):
		return
	var model := Shapes.add_mesh(cell.body, _vein_look(Props.VEINS[spot.prop] + "_c"))
	model.position = spot.position
	model.rotation_degrees.y = spot.yaw
	model.visibility_range_end = _SHOW_DISTANCE
	cell.chippings[spot.id] = model


## 树慢慢倒下去再消失。
func _fell(tree: MeshInstance3D) -> void:
	tree.material_overlay = null
	var way := Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU)
	var pose := tree.transform
	var tween := tree.create_tween()
	tween.tween_method(func(turned: float) -> void:
		tree.transform = Transform3D(Basis(way, turned) * pose.basis, pose.origin), 0.0, PI * 0.48, 0.8).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.tween_interval(0.5)
	tween.tween_property(tree, "scale", Vector3.ONE * 0.02, 0.25)
	tween.tween_callback(tree.queue_free)


## 路通了，远处的树片也收掉。
func _forget_spot(cell: Cell, spot: ZonePlan.Spot) -> void:
	if not Props.ALL[spot.prop].get("walk", false):
		cell.patch.block(spot.foot(), -1, grid.moving())
	_show_card(cell, spot, false)


func _show_card(cell: Cell, spot: ZonePlan.Spot, on: bool) -> void:
	if cell.cards.has(spot.id):
		var card: Array = cell.cards[spot.id]
		(card[0] as MultiMesh).set_instance_transform(card[1], _tree_pose(spot) if on else Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3(spot.position.x, -40, spot.position.z)))


## 车停到新位置，丧尸会绕着它走。每一截是 [姿势, 外框]，后面挂的车厢也算。
func park_car(blocks: Array) -> void:
	lift_car()
	_parked = blocks
	for block: Array in _parked:
		grid.block_box(block[0], block[1], 1)


func lift_car() -> void:
	for block: Array in _parked:
		grid.block_box(block[0], block[1], -1)
	_parked = []


## 物理形状属于哪一件东西，墙返回 -1，平地和坡面返回 GROUND。
func spot_of_shape(body: Object, shape: int) -> int:
	if not body is StaticBody3D:
		return -1
	var node: Node = body.shape_owner_get_owner(body.shape_find_owner(shape))
	return node.get_meta("spot", -1)


## 不挡路的小东西里，哪些被车身盖住了。
func soft_spots_under(pose: Transform3D, box: AABB) -> Array[int]:
	var inverse := pose.affine_inverse()
	var result: Array[int] = []
	var at := Vector2(pose.origin.x, pose.origin.z)
	for cell: Cell in _cells.values():
		if not WorldMap.area(cell.index).grow(6.0).has_point(at):
			continue
		for id in cell.models:
			if cell.colliders.has(id):
				continue
			var local := inverse * cell.plan.spot(id).position
			if local.x > box.position.x and local.x < box.end.x and local.z > box.position.z and local.z < box.end.z:
				result.append(id)
	return result


## 过了一夜，把重新长出来的东西摆回来；压在车底下、人身边的先不摆。
func refresh_spots(busy: Array[Rect2]) -> void:
	for cell: Cell in _cells.values():
		for spot in cell.plan.spots:
			if not cell.models.has(spot.id) and not _state.taken.has(spot.id) and not cell.hidden.has(spot.id):
				if busy.any(func(area: Rect2) -> bool: return area.intersects(spot.area())):
					_state.take_spot(spot)
				else:
					_add_spot(cell, spot, true)


func spots_left() -> int:
	return _cells.values().reduce(func(total: int, cell: Cell) -> int: return total + cell.models.size(), 0)


func _add_spot(cell: Cell, spot: ZonePlan.Spot, late: bool) -> void:
	var info := Props.ALL[spot.prop]
	var model := MeshInstance3D.new()
	if not Lands.TREES.has(spot.prop):
		var key := _look_key(spot)
		if not _looks.has(key):
			_looks[key] = Shapes.merge(Props.painted(spot.prop, spot.id))
		model.mesh = _looks[key]
		model.visibility_range_end = _INDOOR_DISTANCE if spot.indoor else _TALL_DISTANCE if Props.bounds(spot.prop).size.y > 2.2 else _SHOW_DISTANCE
		var far := _far_key(spot)
		if _looks.has(far):
			# 走远了换成简版。
			var simple := Shapes.add_mesh(model, _looks[far])
			simple.visibility_range_begin = _CAR_NEAR
			simple.visibility_range_end = model.visibility_range_end
			model.visibility_range_end = _CAR_NEAR
		model.transform = Transform3D(spot.lean * Basis(Vector3.UP, deg_to_rad(spot.yaw)), spot.position)
	else:
		var title := Lands.tree_model(spot.prop, WorldMap.land(cell.index), spot.id)
		model.mesh = Sculpts.mesh(title)
		model.visibility_range_end = Landscape.NEAR + 1.0 if title in Landscape.FAR_TREES else _SHOW_DISTANCE
		model.transform = _tree_pose(spot)
	cell.body.add_child(model)
	cell.models[spot.id] = model
	_show_crack(model, spot)
	if cell.chippings.has(spot.id):
		cell.chippings[spot.id].queue_free()
		cell.chippings.erase(spot.id)
	if late:
		_show_card(cell, spot, true)
	if info.get("walk", false):
		return
	var box := Props.bounds(spot.prop)
	# 树冠很大，只有树干挡路。
	if Props.TRUNKS.has(spot.prop):
		var half: float = Props.TRUNKS[spot.prop]
		box = AABB(Vector3(-half, 0, -half), Vector3(half * 2, 2.4, half * 2))
	var turn := spot.lean * Basis(Vector3.UP, deg_to_rad(spot.yaw))
	var collider := Shapes.add_blocker(cell.body, spot.position + turn * box.get_center(), box.size)
	collider.basis = turn
	collider.set_meta("spot", spot.id)
	cell.colliders[spot.id] = collider
	if late:
		cell.patch.block(spot.foot(), 1, grid.moving())


# ---- 任务地点 ----

## 任务地点在世界里的位置，没摆出来的格子也查得到。
static func landmark_position(id: String) -> Vector3:
	return WorldMap.LANDMARKS[id]


## 身边能互动的任务地点，没有返回空。
func nearest_landmark(from: Vector3) -> String:
	var best := ""
	var nearest := INF
	for cell: Cell in _cells.values():
		for id in cell.landmarks:
			# 听过以后不再抢床边的按钮。
			if id == "radio" and _state.flags.has("radio") or id in ["logger_trunk"]:
				continue
			var away := cell.landmarks[id].position.distance_to(from)
			if ZonePlan.BIG.has(id):
				if not _state.flags.has("big_parts") or _state.flags.has(id):
					continue
				# 大件从边上算起，走到跟前就行。
				var foot := ZonePlan.big_area(id, cell.landmarks[id].position)
				var here := Vector2(from.x, from.z)
				away = here.distance_to(here.clamp(foot.position, foot.end)) + 0.6
			if away < LANDMARK_REACH + (0.8 if id == "synth" else 0.0) and away < nearest:
				nearest = away
				best = id
	return best


## 按任务进度决定哪些地点还在，掠夺者的营地该是哪一套摆设。
func refresh_landmarks() -> void:
	Mire.nest_clear = _state.flags.has(Mire.NEST_FLAG)
	Mire.holes.clear()
	for i in 3:
		if _state.flags.has(Bosses.SAC_FLAG + str(i)):
			var sac := MireSights.nest("sacs")[i].origin
			Mire.holes.append(Vector3(sac.x, sac.z, 7.0))
	for id in _crows:
		_crows[id].gone = _state.flags.has(Nests.ALL[id]["quiet"])
	for cell: Cell in _cells.values():
		for i in cell.outfits.size():
			_dress_up(cell, i)
		for id in cell.plan.landmarks:
			var wanted := LANDMARKS.has(id) and _landmark_wanted(id)
			var done := ZonePlan.BIG.has(id) and _state.flags.has(id)
			if cell.landmarks.has(id) and (not wanted or cell.landmarks[id].get_meta("done") != done):
				_remove_landmark(cell, id)
			if wanted and not cell.landmarks.has(id):
				_add_landmark(cell, id, done)


## 换成该有的那套摆设：模型、挡路的方块和寻路一起换。
func _dress_up(cell: Cell, which: int) -> void:
	var outfit := cell.plan.outfits[which]
	var now := 1 if _state.flags.has(outfit.flag) else 0
	if cell.worn[which] == now:
		return
	if cell.worn[which] >= 0:
		_block_dress(cell, outfit.before if cell.worn[which] == 0 else outfit.after, -1)
	for blocker: Node in cell.worn_blockers[which]:
		blocker.queue_free()
	cell.worn_blockers[which].clear()
	cell.worn[which] = now
	for i in 4:
		cell.outfits[which][i].visible = i / 2 == now
	var dress := outfit.after if now == 1 else outfit.before
	for wall in dress.walls:
		cell.worn_blockers[which].append(Shapes.add_blocker(cell.body, wall.box.get_center(), wall.box.size))
	_block_dress(cell, dress, 1)
	for id in outfit.only_before + outfit.only_after:
		if (now == 1) == (id in outfit.only_before):
			cell.hidden[id] = true
			_clear_spot(cell, cell.plan.spot(id))
		elif cell.hidden.erase(id) and not _state.taken.has(id):
			_add_spot(cell, cell.plan.spot(id), true)


func _block_dress(cell: Cell, dress: ZonePlan.Dress, change: int) -> void:
	for wall in dress.walls:
		cell.patch.block(Rect2(wall.box.position.x, wall.box.position.z, wall.box.size.x, wall.box.size.z), change, grid.moving())


## 合成机旁边那架子上的试管，打倒一个首领亮一支。
func light_tubes() -> void:
	for cell: Cell in _cells.values():
		if cell.landmarks.has("synth"):
			_light_tubes(cell.landmarks["synth"])


func _light_tubes(place: Node3D) -> void:
	if place.has_meta("rack"):
		(place.get_meta("rack") as Node).queue_free()
	var rack := Shapes.model(Blood.rack(_state.felled.keys()))
	place.add_child(rack)
	rack.position = _RACK_AT
	rack.rotation.y = deg_to_rad(_RACK_YAW)
	place.set_meta("rack", rack)


func _landmark_wanted(id: String) -> bool:
	match id:
		"sample":
			return not _state.flags.has("sample")
		"filter":
			return not _state.flags.has("filter")
		"plan_van", "plan_fire", "plan_tesla", "roof_kit", "old_trailer", "cooler", "wreck_fire", "big_gen", "blast_plate", "doctor_box", "ship_filter":
			return not _state.flags.has(id)
		"xiaoman":
			return not _state.crew.has("xiaoman")
		"herbalist":
			return not _state.crew.has("baizhi")
		"can":
			return not _state.flags.has("can_joined")
		"logger":
			return not _state.flags.has("logger_joined")
	# 大件搬走以后有的留下光架子，装机的地方换成装好的样子。
	return not ZonePlan.BIG.has(id) or not _state.flags.has(id) or ZonePlan.BIG[id].has("after")


## 任务地点摆在哪儿、朝哪边，没加载出来也能问。
static func landmark_pose(id: String) -> Transform3D:
	var yaw: float = ZonePlan.BIG[id]["yaw"] if ZonePlan.BIG.has(id) else 0.0
	return Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), WorldMap.LANDMARKS[id])


func _add_landmark(cell: Cell, id: String, done: bool) -> void:
	var info := LANDMARKS[id]
	var place := Node3D.new()
	cell.body.add_child(place)
	place.position = cell.plan.landmarks[id]
	# 站在木台上的，抬到台面上。
	place.position.y = maxf(place.position.y, Mire.deck(Vector2(place.position.x, place.position.z), cell.plan.index))
	place.set_meta("done", done)
	cell.landmarks[id] = place
	if ZonePlan.BIG.has(id):
		_add_big(cell, id, place, done)
		return
	if info.has("look"):
		var person := ActorModel.new(info["look"])
		# 一进场就摆姿势，所以要先定好。
		if info.has("pose"):
			person.pose = info["pose"]
		place.add_child(person)
		cell.people[id] = person
	else:
		place.add_child(Shapes.model(info["parts"]))
	# 面朝马路。
	place.rotation.y = PI * 0.5 * (-1.0 if place.position.x > cell.plan.origin.x else 1.0) + (PI if info.has("look") else 0.0)
	if info.has("yaw"):
		place.rotation.y = deg_to_rad(info["yaw"])
	var size := Vector3(0.6, 1.6, 0.6) if info.has("look") else Vector3(1.2, 1.6, 1.2)
	_block_landmark(cell, place, size)
	if id == "synth":
		_light_tubes(place)


## 升级大件，或者装它的底座。
func _add_big(cell: Cell, id: String, place: Node3D, done: bool) -> void:
	var info := ZonePlan.BIG[id]
	var size: Vector3 = info["size"]
	place.rotation.y = deg_to_rad(info["yaw"])
	var parts: Array = []
	if LANDMARKS[id].has("parts"):
		place.add_child(Shapes.model(LANDMARKS[id]["done" if done else "parts"]))
		if not done:
			_block_landmark(cell, place, size)
		return
	if not info.has("model"):
		# 水泥底座，四角有螺栓，边上刷着黄线。
		parts.append([Vector3(0, 0.09, 0), size * Vector3(1, 0.8, 1), Shapes.CONCRETE])
		for x: float in [-1.0, 1.0]:
			parts.append([Vector3(x * (size.x * 0.5 - 0.16), 0.18, 0), Vector3(0.12, 0.02, size.z - 0.2), Shapes.YELLOW, Shapes.SLAB])
			for z: float in [-1.0, 1.0]:
				parts.append([Vector3(x * (size.x * 0.5 - 0.45), 0.26, z * (size.z * 0.5 - 0.35)), Vector3(0.10, 0.22, 0.10), Shapes.STEEL, Shapes.ROD])
	if done or info.has("model"):
		parts.append(Sculpts.part(info["after"] if done else info["model"], Color.WHITE, Vector3.ZERO if info.has("model") else Vector3.UP * 0.17))
	place.add_child(Shapes.model(parts))
	_block_landmark(cell, place, size if info.has("model") or not done else size + Vector3.UP * 2.0)


## 任务地点挡路，拿走以后连挡路的一起去掉。
func _block_landmark(cell: Cell, place: Node3D, size: Vector3) -> void:
	var blocker := Shapes.add_blocker(cell.body, place.position + Vector3.UP * size.y * 0.5, size)
	blocker.rotation = place.rotation
	place.set_meta("blocker", blocker)
	# 寻路也要绕开，不然丧尸会贴着机器走不动。
	var flat := Vector2(size.z, size.x) if absf(sin(place.rotation.y)) > 0.7 else Vector2(size.x, size.z)
	var foot := Rect2(Vector2(place.position.x, place.position.z) - flat * 0.5, flat)
	cell.patch.block(foot, 1, grid.moving())
	place.set_meta("foot", foot)


func _remove_landmark(cell: Cell, id: String) -> void:
	var place := cell.landmarks[id]
	if place.has_meta("blocker"):
		(place.get_meta("blocker") as Node).queue_free()
		cell.patch.block(place.get_meta("foot"), -1, grid.moving())
	place.queue_free()
	cell.landmarks.erase(id)
	cell.people.erase(id)


# ---- 房顶和边界 ----

## 头顶上是哪个屋顶，露天是 null。
func roof_over(at: Vector3) -> ZonePlan.Roof:
	var cell := cell_at(at)
	if cell != null:
		for roof in cell.plan.roofs:
			if roof.covers(at):
				return roof
	return null


## 屋顶挡在镜头和人之间时藏起来。人自己走进屋里时不藏，抬头看得见天花板。
func _hide_roofs() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var eye := camera.global_position
	# 镜头盯着的那个人或者那辆车，大致在镜头前面几米。
	var watched := watch if watch != Vector3.INF else eye
	for cell: Cell in _cells.values():
		if _gap(cell.index) > 25.0:
			continue
		for i in cell.roofs.size():
			var roof := cell.plan.roofs[i]
			if roof.pose.origin.distance_squared_to(watched) > 1600.0:
				cell.roofs[i].visible = true
				continue
			var into := roof.pose.affine_inverse()
			var from := into * eye
			var to := into * watched
			var box := roof.box.grow(0.05 if cell.roofs[i].visible else 0.4)
			var inside := to.x > box.position.x and to.x < box.end.x and to.z > box.position.z and to.z < box.end.z
			if inside and on_foot:
				cell.roofs[i].visible = true
				continue
			cell.roofs[i].visible = not inside and not box.has_point(from) and box.intersects_segment(from, to) == null


## 地图的边，一格一段：[一头, 另一头, 朝外的方向]。
static func _borders() -> Array[Array]:
	var result: Array[Array] = []
	for index in WorldMap.count():
		var middle := WorldMap.area(index).get_center()
		for way: Vector2i in WorldMap.WAYS.values():
			if not WorldMap.has_cell(WorldMap.cell(index) + way):
				var out := Vector2(way)
				var half := out.orthogonal().abs() * WorldMap.CELL * 0.5
				var edge := middle + out * WorldMap.CELL * 0.5
				result.append([edge - half, edge + half, out])
	return result


## 地图外面是长满树的山坡，走不出去。
func _add_border_woods() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 5
	for border in _borders():
		var kinds: Dictionary[String, Array] = {}
		var long: float = border[0].distance_to(border[1])
		var inside: Vector2 = (border[0] + border[1]) * 0.5 - border[2] * 10.0
		var land := WorldMap.land(WorldMap.index_at(Vector3(inside.x, 0, inside.y)))
		for i in roundi(long / 3.75):
			var spot: Vector2 = border[0].lerp(border[1], random.randf_range(-0.1, 1.1)) + border[2] * (4.0 + random.randf() * 52.0)
			if WorldMap.beyond(spot) < 3.0:
				continue
			var title := Lands.tree_model("pine" if land in ["N", "D", "S", "M"] else "tree", land, random.randi())
			var at := Vector3(spot.x, Landscape.rim(spot) - 0.3, spot.y)
			kinds.get_or_add(title, []).append(Transform3D(Basis(Vector3.UP, random.randf() * TAU).scaled(Vector3.ONE * random.randf_range(0.9, 1.5)), at))
		for title in kinds:
			var places: Array[Transform3D] = []
			places.assign(kinds[title])
			var woods := MultiMeshInstance3D.new()
			woods.multimesh = Landscape.far_woods(title, places)
			woods.material_override = Landscape.border_material()
			woods.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(woods)
	# 外面那圈坡按格子切开，看不见的整块不画。
	for y in range(-1, WorldMap.SPREAD.y + 1):
		for x in range(-1, WorldMap.SPREAD.x + 1):
			var cell := WorldMap.LOW + Vector2i(x, y)
			if WorldMap.has_cell(cell):
				continue
			var ground := Landscape.raise_ground(Rect2((Vector2(cell - WorldMap.HOME) - Vector2.ONE * 0.5) * WorldMap.CELL, WorldMap.CELL), 7.5, Landscape.rim)
			if ground == null:
				continue
			var slope := Shapes.add_mesh(self, ground)
			slope.material_override = Landscape.ground_paint()
			slope.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
