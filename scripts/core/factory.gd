class_name Factory
extends RefCounted
## 工坊。捡来的垃圾放进料堆或后备箱，机器一刻不停地把它们分解成材料、再加工成成品；
## 守夜、开车、关掉游戏时也照样干活。干得越多工坊等级越高，仓库越大，机器能升得越高。
## 不碰画面。想调产量和节奏，只改这个文件。

## 哪台机器什么时候能用看解锁树，见 Tech。
## seconds 一级时做一份要多久    takes 用掉什么    gives 做出什么
## digs 立在营地里，自己去采车边的哪几样东西    burns 每采一件烧多少燃油
const MACHINES: Dictionary[String, Dictionary] = {
	"grinder": {"seconds": 1.6},
	"furnace": {"seconds": 9.0, "takes": {"scrap": 3, "wood": 2}, "gives": {"steel": 1}},
	"lathe": {"seconds": 10.0, "takes": {"scrap": 3, "plastic": 1}, "gives": {"parts": 2}},
	"circuit": {"seconds": 14.0, "takes": {"plastic": 3, "glass": 1, "parts": 1}, "gives": {"electronics": 2}},
	"press": {"seconds": 14.0, "takes": {"scrap": 3, "parts": 1}, "gives": {"ammo": 12}},
	"refinery": {"seconds": 16.0, "takes": {"plastic": 4, "wood": 2}, "gives": {"fuel": 4}},
	"lab": {"seconds": 30.0, "takes": {"cloth": 4, "glass": 2}, "gives": {"medkit": 1}},
	"drone": {"seconds": 26.0},
	"sawmill": {"seconds": 40.0, "digs": ["tree", "pine"]},
	"drill": {"seconds": 60.0, "digs": ["ore", "vein_stone", "vein_iron", "vein_copper", "vein_sulfur"], "burns": 1},
}
## 锯木架和钻机够得着离车多远的，米。
const DIG_REACH := 50.0
## 那样材料装到几成就不挖了，留点地方给手采的。
const DIG_STOP := 0.8
## 钻机给车留多少燃油。
const FUEL_RESERVE := 8
## 附近没有可干的，隔几秒再看一次，免得每帧把周围翻一遍。
const _LOOK_AGAIN := 1.0
## 成品最多存多少，免得机器把材料全吃光。燃油看油箱。
const SUPPLY_LIMITS: Dictionary[String, int] = {"ammo": 120, "medkit": 5}

## 加工用的原材料至少留下这么多，不会把你要用的也吃光。
const RESERVE := 8
## 家里那台摆出来就在干活的机器，不用再摆进车里。
const AT_SHOP: Array[String] = ["grinder", "furnace"]

const MAX_LEVEL := 8
## 机器每升一级，速度乘这么多。
const SPEED_STEP := 1.35
## 分解机每升一级，多分解出一成材料。
const YIELD_STEP := 0.1
## 机器拆得比手拆干净，多得三成。
const YIELD_BASE := 1.3
const STORAGE_PER_LEVEL := 60
## 升到每一级一共要多少经验。
const LEVELS: Array[int] = [0, 25, 70, 140, 240, 380, 560, 800]

const ORDER_SLOTS := 3
## 订单交掉或推掉以后，多久来下一张。
const _ORDER_WAIT := 25.0
## 一级时订单要多少，后两项是几级起会要。
const _WANTED: Dictionary[String, Array] = {
	"scrap": [10, 1], "wood": [8, 1], "plastic": [8, 1], "cloth": [7, 1], "glass": [5, 1],
	"parts": [5, 2], "electronics": [4, 3], "ammo": [18, 3], "fuel": [8, 4], "medkit": [1, 4],
}
const _REWARDS: Array[Dictionary] = [
	{"food": 2}, {"ammo": 20}, {"medkit": 1}, {"fuel": 12}, {"food": 3}, {"serum": 1}]
const _CUSTOMERS: Array[Array] = [
	["修表的老周", "钟楼得修，再不修谁都不知道几点了。"],
	["桥洞下的一家人", "想给孩子搭个不漏风的窝。"],
	["广播员小雨", "电台快没声了，帮帮忙。"],
	["赶路的货郎", "车散架了，就差这点东西。"],
	["学校的吴老师", "教室的窗户又破了。"],
	["渔村的阿海", "船底漏水，等着补。"],
	["诊所的方医生", "病人越来越多，什么都缺。"],
	["守塔人老韩", "塔上的灯不能灭。"],
]

var build: CarBuild
var experience := 0
var levels: Dictionary[String, int] = {}
## 玩家手动停掉的机器。
var paused: Dictionary[String, bool] = {}
## 正在做的一份：{"done": 做了多久, "need": 要多久, "item": 正在分解的垃圾}。
var jobs: Dictionary[String, Dictionary] = {}
## 后备箱里的垃圾，物件编号 -> 件数。
var trunk: Dictionary[String, int] = {}
## 玩家点名要先分解的那种，空的由机器自己挑。
var urgent := ""
## 空着等下一张时是 {"wait": 秒数}。
var orders: Array[Dictionary] = []
var delivered := 0
var ground := 0
## 每样东西一共做出过多少。
var totals: Dictionary[String, int] = {}

var _clock := 0.0
## 没活干的机器，到什么时刻再找一次。
var _resting: Dictionary[String, float] = {}
## 大山正要砍的那棵，机器别去抢。
var reserved := -1
## 正在补离开游戏的那段时间。
var _away := false
## 分解时不足一份的零头，攒着下次给。
var _crumbs: Dictionary[String, float] = {}
## 最近一分钟做出的东西：[时刻, 编号, 数量]。
var _recent: Array[Array] = []
var _random := RandomNumberGenerator.new()


func _init(car: CarBuild) -> void:
	build = car
	for id in MACHINES:
		levels[id] = 1
	_random.randomize()
	# 第一张订单简单，手把手教一遍。
	orders = [
		{"who": 0, "wants": {"scrap": 8}, "gives": {"ammo": 20}, "experience": 20},
		{"who": 1, "wants": {"wood": 8}, "gives": {"food": 2}, "experience": 20},
		{"who": 2, "wants": {"plastic": 8}, "gives": {"medkit": 1}, "experience": 20},
	]


# ---- 等级 ----

func level() -> int:
	return build.workshop


func gain_experience(amount: int) -> void:
	experience += amount
	while build.workshop < MAX_LEVEL and experience >= LEVELS[build.workshop]:
		build.workshop += 1


## 到下一级还差多少，满级返回 0。
func experience_left() -> int:
	return 0 if build.workshop >= MAX_LEVEL else LEVELS[build.workshop] - experience


func level_progress() -> float:
	if build.workshop >= MAX_LEVEL:
		return 1.0
	var start := LEVELS[build.workshop - 1]
	return float(experience - start) / (LEVELS[build.workshop] - start)


## 升到这一级会得到什么。
static func unlocks(_workshop: int) -> String:
	return "仓库上限 +%d，机器能再升一级" % STORAGE_PER_LEVEL


# ---- 机器 ----

## 立在营地里的，不是车里的。
static func is_rig(id: String) -> bool:
	return MACHINES[id].has("digs")


## 名字、说明和造价。
static func info(id: String) -> Dictionary:
	return Catalog.TRACKS[id]["levels"][0].merged({"name": Catalog.TRACKS[id]["name"]}) if is_rig(id) else Catalog.FACILITIES[id]


## 造好了还没摆的那一件，编号同 CarBuild.packed()，没有是空的。
func kit(id: String) -> String:
	var key := ("camp:" if is_rig(id) else "facility:") + id
	return key if build.packed().has(key) else ""


func craft_problem(id: String) -> String:
	return build.upgrade_problem(id) if is_rig(id) else build.craft_problem(id)


## 造一台，放进背包。
func craft(id: String) -> bool:
	return build.upgrade(id) if is_rig(id) else build.craft(id)


## 有没有摆好的这台机器。
func owns(id: String) -> bool:
	if is_rig(id):
		return build.camp.has(id)
	return build.has(id) or id in AT_SHOP and build.homestead.placed.has(id)


func speed(id: String) -> float:
	return pow(SPEED_STEP, levels[id] - 1)


func upgrade_cost(id: String) -> Dictionary:
	var scale := pow(1.4, levels[id] - 1)
	var cost := {"scrap": roundi(8 * scale), "plastic": roundi(5 * scale), "parts": roundi(3 * scale)}
	if levels[id] >= 3:
		cost["electronics"] = roundi(2 * scale)
	return cost


func upgrade_problem(id: String) -> String:
	if levels[id] >= MAX_LEVEL:
		return "已满级"
	if levels[id] >= build.workshop + 1:
		return "工坊先升到 %d 级" % levels[id]
	return build.cost_problem(upgrade_cost(id))


func upgrade(id: String) -> bool:
	if not owns(id) or upgrade_problem(id) != "":
		return false
	build.pay(upgrade_cost(id))
	levels[id] += 1
	return true


## 0 到 1，没有在做返回 0。
func progress(id: String) -> float:
	return jobs[id]["done"] / jobs[id]["need"] if jobs.has(id) else 0.0


func is_working(id: String) -> bool:
	return owns(id) and jobs.has(id) and not paused.has(id)


## 为什么开不了工，能开工返回空。
func stall(id: String, state: GameState) -> String:
	if paused.has(id):
		return "已停机"
	match id:
		"grinder":
			return "没有垃圾了，去捡一点" if trunk.is_empty() else ""
		"drone":
			if state.scout.is_null():
				return "停车后才能飞"
			if trunk_count() >= build.trunk():
				return "后备箱满了"
			return "" if _next_spot(state) != null else "附近捡光了"
	if is_rig(id):
		return _dig_stall(id, state)
	var info := MACHINES[id]
	for made: String in info["gives"]:
		if _is_full(made, state):
			return "%s够多了" % title(made)
	for material: String in info["takes"]:
		var left: int = build.materials[material] - info["takes"][material]
		if left < RESERVE:
			return "%s留底 %d，暂停" % [title(material), RESERVE]
		# 原料比成品还缺时先不做，各种东西就会一起慢慢涨上去。
		if float(left) / build.storage() < _fullness(info["gives"].keys()[0], state):
			return "%s更缺，先攒着" % title(material)
	return ""


## 锯木架和钻机为什么没在采。
func _dig_stall(id: String, state: GameState) -> String:
	if state.scout.is_null() or not state.camp_out:
		return "停好车、展开营地才干活"
	if state.clock.is_night() and not _away:
		return "天黑了，先停着"
	if MACHINES[id].has("burns") and state.fuel < FUEL_RESERVE + MACHINES[id]["burns"]:
		return "燃油留底 %d，暂停" % FUEL_RESERVE
	if _next_spot(state, id) != null:
		return ""
	var what := "树" if id == "sawmill" else "矿"
	if _next_spot(state, id, false) != null:
		return "料堆够满了，%s先留着" % what
	return "附近的%s砍完了，换个地方停" % what if id == "sawmill" else "附近的%s挖完了，换个地方停" % what


## 这件东西主要给什么：给得最多的那样材料；石头不多又藏着弹药的看弹药。
static func _main_yield(prop: String) -> String:
	if Props.ALL[prop].has("holds"):
		return Props.ALL[prop]["holds"][0]
	var best := ""
	var cost: Dictionary = Props.ALL[prop]["cost"]
	for material: String in cost:
		if best == "" or cost[material] > cost[best]:
			best = material
	return best


## 某样东西装了几成满。
func _fullness(id: String, state: GameState) -> float:
	if Catalog.MATERIALS.has(id):
		return float(build.materials[id]) / build.storage()
	if id == "fuel":
		return state.fuel / build.tank()
	return float(state.supplies[id]) / SUPPLY_LIMITS[id]


func _is_full(made: String, state: GameState) -> bool:
	if Catalog.MATERIALS.has(made):
		return build.materials[made] >= build.storage()
	if made == "fuel":
		return state.fuel >= build.tank()
	return state.supplies[made] >= SUPPLY_LIMITS[made]


## 让所有机器往前走 delta 秒。返回这段时间做好的东西：
## {"machine", "made": 产出, "item": 垃圾编号, "spot": 无人机捡走的物件编号}。
func tick(delta: float, state: GameState) -> Array[Dictionary]:
	_clock += delta
	while not _recent.is_empty() and _recent[0][0] < _clock - 60.0:
		_recent.pop_front()
	_run_orders(delta)
	var events: Array[Dictionary] = []
	for id in MACHINES:
		if owns(id) and not paused.has(id):
			_run(id, delta * speed(id), state, events)
	return events


## 离开游戏的这段时间，一段一段补上，机器之间才能互相供料。返回总产出。
func catch_up(seconds: float, state: GameState) -> Dictionary:
	var made := {}
	const STEP := 10.0
	_away = true
	for i in ceili(seconds / STEP):
		for event in tick(STEP, state):
			for id: String in event["made"]:
				made[id] = made.get(id, 0) + event["made"][id]
	_away = false
	return made


func _run(id: String, work: float, state: GameState, events: Array[Dictionary]) -> void:
	while work > 0.0:
		if not jobs.has(id) and not _start(id, state):
			return
		var job := jobs[id]
		var left: float = job["need"] - job["done"]
		if work < left:
			job["done"] += work
			return
		work -= left
		jobs.erase(id)
		_finish(id, job, state, events)


func _start(id: String, state: GameState) -> bool:
	if _resting.get(id, -INF) > _clock:
		return false
	if stall(id, state) != "":
		if id == "drone" or is_rig(id):
			_resting[id] = _clock + _LOOK_AGAIN
		return false
	_resting.erase(id)
	var job := {"done": 0.0, "need": MACHINES[id]["seconds"]}
	if id == "grinder":
		job["item"] = _next_junk()
		_take_junk(job["item"])
		# 越大件越费时间。
		var units := 0
		for material: String in Props.ALL[job["item"]]["cost"]:
			units += Props.ALL[job["item"]]["cost"][material]
		job["need"] += units * 0.7
	elif id != "drone" and not is_rig(id):
		build.pay(MACHINES[id]["takes"])
	jobs[id] = job
	return true


func _finish(id: String, job: Dictionary, state: GameState, events: Array[Dictionary]) -> void:
	var made := {}
	var event := {"machine": id, "made": made}
	match id:
		"grinder":
			event["item"] = job["item"]
			var cost: Dictionary = Props.ALL[job["item"]]["cost"]
			for material: String in cost:
				# 拆的时候已经掰下来的那份不再给一遍。
				var amount: float = cost[material] * (YIELD_BASE + YIELD_STEP * (levels[id] - 1)) - Props.chipped(job["item"]).get(material, 0) + _crumbs.get(material, 0.0)
				_crumbs[material] = amount - floorf(amount)
				made[material] = floori(amount)
			# 仓库装不下的送给过路的人，换成经验。
			var lost := build.gain(made)
			ground += 1
			gain_experience(1 + int(not lost.is_empty()))
		"drone":
			var spot := _next_spot(state)
			if spot == null or trunk_count() >= build.trunk():
				return
			build.gain(Props.chipped(spot.prop))
			state.take_spot(spot)
			event["spot"] = spot.id
			event["item"] = spot.prop
			store(spot.prop)
			for part in Props.components(spot.prop, spot.loot_seed, 0):
				state.gain_part(part)
		"sawmill", "drill":
			var spot := _next_spot(state, id)
			if spot == null or state.camp_out == false:
				return
			_dig(spot, made, state)
			state.fuel = maxf(0.0, state.fuel - MACHINES[id].get("burns", 0))
			event["spot"] = spot.id
			event["item"] = spot.prop
			gain_experience(1)
		_:
			made.assign(MACHINES[id]["gives"])
			for key: String in made:
				if Catalog.MATERIALS.has(key):
					build.gain({key: made[key]})
				else:
					state.gain_supplies({key: made[key]})
			gain_experience(1)
	for key: String in made:
		totals[key] = totals.get(key, 0) + made[key]
		_recent.append([_clock, key, made[key]])
	events.append(event)


## 采下一件，全进料堆。已经被人砍掉一半的只给剩下的。
func _dig(spot: ZonePlan.Spot, made: Dictionary, state: GameState) -> void:
	var left: float = 1.0 - state.cut.get(spot.id, 0.0)
	var cost: Dictionary = Props.ALL[spot.prop]["cost"]
	for material: String in cost:
		var amount := roundi(cost[material] * left)
		if amount > 0:
			made[material] = amount
	build.gain(made)
	var found := Props.supplies(spot.prop, spot.loot_seed)
	state.gain_supplies(found)
	made.merge(found)
	for part in Props.components(spot.prop, spot.loot_seed, 0):
		state.gain_part(part)
	state.take_spot(spot)


## 最近一分钟做出了多少。
func per_minute(key: String) -> int:
	var total := 0
	for entry in _recent:
		if entry[1] == key:
			total += entry[2]
	return total


# ---- 后备箱 ----

## 让分解机下一件就处理它。
func put_first(prop: String) -> void:
	urgent = prop


func throw_away(prop: String) -> void:
	if trunk.has(prop):
		_take_junk(prop)


func trunk_count() -> int:
	var total := 0
	for prop in trunk:
		total += trunk[prop]
	return total


## 放进一件垃圾，满了返回 false。
func store(prop: String) -> bool:
	if trunk_count() >= build.trunk():
		return false
	trunk[prop] = trunk.get(prop, 0) + 1
	return true


## 下一件要分解的：哪样材料缺就先拆含它多的。
func _next_junk() -> String:
	if trunk.has(urgent):
		return urgent
	var best := ""
	var best_worth := -1.0
	for prop in trunk:
		var worth := 0.0
		var units := 0.0
		var cost: Dictionary = Props.ALL[prop]["cost"]
		for material: String in cost:
			worth += cost[material] * maxf(0.0, 1.0 - float(build.materials[material]) / build.storage())
			units += cost[material]
		worth /= units
		if worth > best_worth:
			best = prop
			best_worth = worth
	return best


func _take_junk(prop: String) -> void:
	trunk[prop] -= 1
	if trunk[prop] == 0:
		trunk.erase(prop)


## 从离车最近的采起，藏着装饰的和造第一辆车要的留给玩家自己找。锯木架和钻机只认自己那几样，
## 而且只管 DIG_REACH 以内；wanted 是跳过已经够满的。
func _next_spot(state: GameState, id := "drone", wanted := true) -> ZonePlan.Spot:
	if state.scout.is_null():
		return null
	if is_rig(id):
		var digs: Array = MACHINES[id]["digs"]
		return find_spot(state, digs.filter(func(prop: String) -> bool:
			return not wanted or _fullness(_main_yield(prop), state) < DIG_STOP), DIG_REACH, {}, false)
	return find_spot(state, [], INF)


## 车周围 reach 米里最近的、能采的一个；props 空着是什么都行，skip 是不要的编号。别人正在砍的不算。
func find_spot(state: GameState, props: Array, reach: float, skip: Dictionary[int, bool] = {}, any := true) -> ZonePlan.Spot:
	if props.is_empty() and not any:
		return null
	var best: ZonePlan.Spot = null
	var best_distance := reach * reach
	for spot: ZonePlan.Spot in state.scout.call():
		if spot.id == reserved or skip.has(spot.id) or not (props.is_empty() or spot.prop in props):
			continue
		if spot.hidden != "" or spot.fixed or state.taken.has(spot.id) or Props.ALL[spot.prop]["cost"].is_empty() \
				or spot.prop == "blockade" or Tech.tool_problem(state.lit, spot.prop) != "":
			continue
		var distance := spot.position.distance_squared_to(state.car_pose.origin)
		if distance < best_distance:
			best = spot
			best_distance = distance
	return best


# ---- 订单 ----

static func title(id: String) -> String:
	if Components.ALL.has(id):
		return Components.ALL[id]["name"]
	return Catalog.MATERIALS[id] if Catalog.MATERIALS.has(id) else Props.SUPPLIES[id]


static func describe(amounts: Dictionary) -> String:
	var texts: Array[String] = []
	for id: String in amounts:
		texts.append("%s %d" % [title(id), amounts[id]])
	return "、".join(texts)


func customer(order: Dictionary) -> Array:
	return _CUSTOMERS[order["who"]]


func stock(id: String, state: GameState) -> int:
	if Catalog.MATERIALS.has(id):
		return build.materials[id]
	return floori(state.fuel) if id == "fuel" else state.supplies[id]


func order_problem(index: int, state: GameState) -> String:
	var order := orders[index]
	if order.has("wait"):
		return "下一张订单还有 %d 秒" % ceili(order["wait"])
	var missing := {}
	for id: String in order["wants"]:
		var short: int = order["wants"][id] - stock(id, state)
		if short > 0:
			missing[id] = short
	return "" if missing.is_empty() else "还缺" + describe(missing)


func deliver(index: int, state: GameState) -> bool:
	if order_problem(index, state) != "":
		return false
	var order := orders[index]
	for id: String in order["wants"]:
		if Catalog.MATERIALS.has(id):
			build.materials[id] -= order["wants"][id]
		elif id == "fuel":
			state.fuel -= order["wants"][id]
		else:
			state.supplies[id] -= order["wants"][id]
	state.gain_supplies(order["gives"])
	gain_experience(order["experience"])
	delivered += 1
	orders[index] = {"wait": _ORDER_WAIT}
	return true


func skip_order(index: int) -> void:
	if not orders[index].has("wait"):
		orders[index] = {"wait": _ORDER_WAIT}


func _run_orders(delta: float) -> void:
	for i in orders.size():
		if orders[i].has("wait"):
			orders[i]["wait"] -= delta
			if orders[i]["wait"] <= 0.0:
				orders[i] = _new_order()


func _new_order() -> Dictionary:
	var level := build.workshop
	var pool := _WANTED.keys().filter(func(id: String) -> bool: return _WANTED[id][1] <= level)
	var kinds := 1 + int(_random.randf() < 0.15 * level) + int(level >= 4 and _random.randf() < 0.4)
	var wants := {}
	for i in kinds:
		var id: String = pool.pop_at(_random.randi_range(0, pool.size() - 1))
		var amount: float = _WANTED[id][0] * (1.0 + 0.3 * (level - 1)) * _random.randf_range(0.8, 1.25)
		wants[id] = maxi(1, roundi(amount if id != "medkit" else 1.0 + level * 0.15))
	return {"who": _random.randi_range(0, _CUSTOMERS.size() - 1), "wants": wants,
		"gives": _REWARDS[_random.randi_range(0, _REWARDS.size() - 1)].duplicate(),
		"experience": roundi((14 + 6 * level) * (1.0 + 0.4 * (kinds - 1)))}


# ---- 存档 ----

func to_dict() -> Dictionary:
	return {"experience": experience, "levels": levels, "paused": paused.keys(), "jobs": jobs, "trunk": trunk,
		"orders": orders, "delivered": delivered, "ground": ground, "totals": totals}


func load_dict(data: Dictionary) -> void:
	experience = 0
	build.workshop = 1
	gain_experience(maxi(0, int(data.get("experience", 0))))
	var saved := _section(data, "levels")
	for id in MACHINES:
		levels[id] = clampi(int(saved.get(id, 1)), 1, MAX_LEVEL)
	for id: Variant in data.get("paused") if data.get("paused") is Array else []:
		if MACHINES.has(str(id)):
			paused[str(id)] = true
	saved = _section(data, "jobs")
	for id: String in saved:
		var job: Variant = saved[id]
		if MACHINES.has(id) and job is Dictionary and float(job.get("need", 0)) > 0.0 \
				and (id != "grinder" or Props.ALL.has(str(job.get("item")))):
			jobs[id] = {"done": clampf(float(job.get("done", 0)), 0.0, float(job["need"])), "need": float(job["need"])}
			if job.has("item"):
				jobs[id]["item"] = str(job["item"])
	saved = _section(data, "trunk")
	for prop: String in saved:
		if Props.ALL.has(prop) and int(saved[prop]) > 0:
			trunk[prop] = int(saved[prop])
	delivered = maxi(0, int(data.get("delivered", 0)))
	ground = maxi(0, int(data.get("ground", 0)))
	saved = _section(data, "totals")
	for id: String in saved:
		if Catalog.MATERIALS.has(id) or Props.SUPPLIES.has(id):
			totals[id] = int(saved[id])
	var saved_orders: Array = data.get("orders") if data.get("orders") is Array else []
	for i in mini(saved_orders.size(), ORDER_SLOTS):
		orders[i] = _load_order(saved_orders[i])


## 写坏的订单换成一张马上就来的新订单。
static func _load_order(data: Variant) -> Dictionary:
	if data is Dictionary and data.has("wait"):
		return {"wait": clampf(float(data["wait"]), 0.0, _ORDER_WAIT)}
	if not data is Dictionary or _section(data, "wants").is_empty():
		return {"wait": 0.0}
	var order := {"who": clampi(int(data.get("who", 0)), 0, _CUSTOMERS.size() - 1), "wants": {}, "gives": {},
		"experience": int(data.get("experience", 10))}
	for key: String in ["wants", "gives"]:
		for id: String in _section(data, key):
			if not Catalog.MATERIALS.has(id) and not Props.SUPPLIES.has(id):
				return {"wait": 0.0}
			order[key][id] = int(data[key][id])
	return order


static func _section(data: Dictionary, key: String) -> Dictionary:
	var value: Variant = data.get(key)
	return value if value is Dictionary else {}
