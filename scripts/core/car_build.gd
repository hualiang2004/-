class_name CarBuild
extends RefCounted
## 这辆车的全部改造状态和规则：材料、车体等级、车外挂件、车内摆放。不碰画面。
## 名字以 _problem 结尾的函数返回“为什么不行”，可以时返回空字符串；
## 对应的操作函数会先检查，不行就什么都不改并返回 false。


class Placement:
	var id: String
	var cell: Vector2i ## 左前角的格子；x 从左到右，y 从车头到车尾
	var turns: int ## 顺时针转了几个 90°

	func _init(facility: String, corner: Vector2i, quarter_turns: int) -> void:
		id = facility
		cell = corner
		turns = quarter_turns

	func area() -> Rect2i:
		return Rect2i(cell, Catalog.footprint(id, turns))


const _STEPS: Array[Vector2i] = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]

var materials: Dictionary[String, int] = {}
## 捡到但还没摆出来的装饰。
var found: Dictionary[String, int] = {}
var levels: Dictionary[String, int] = {}
var body := "taxi"
var paint := 0
## 挂载位 -> 挂件编号，空位不出现在里面。
var mounted: Dictionary[String, String] = {}
var placed: Array[Placement] = []
## 工坊等级，由 Factory 按经验算出，决定能造哪些机器和仓库多大。
var workshop := 1
## 焊在车壳上的部件。
var welded := Assembly.new()


func _init() -> void:
	for material in Catalog.MATERIALS:
		materials[material] = 0
	for track in Catalog.TRACKS:
		levels[track] = 0
	welded.limit = 30
	_update_shell()
	ensure_grinder()


# ---- 推算出来的数值，不写进存档 ----

func rows() -> int:
	var extra: int = _total("rows") if Catalog.BODIES[body]["walk"] else 0
	return Catalog.BODIES[body]["rows"] + extra


func columns() -> int:
	return Catalog.BODIES[body]["columns"]


func can_walk() -> bool:
	return Catalog.BODIES[body]["walk"]


## 后备箱能放几件垃圾。
func trunk() -> int:
	return Catalog.BODIES[body]["trunk"]


func tank() -> int:
	return Catalog.BODIES[body]["tank"]


## 撞上来的丧尸每次受到的伤害。
func thorns() -> float:
	return welded.sum("sharp") * Components.THORN_VALUE + (18.0 if "ram" in mounted.values() else 0.0) \
		+ (12.0 if levels["armor"] >= 3 else 0.0)


func storage() -> int:
	return Catalog.BASE_STORAGE + (workshop - 1) * Factory.STORAGE_PER_LEVEL + _total("storage")


func durability() -> int:
	return Catalog.BODIES[body]["durability"] + _total("durability") + roundi(welded.sum("plate") * Components.PLATE_VALUE)


## 同样的东西只算一次，鼓励把家布置得丰富，而不是堆十个暖炉。
func comfort() -> int:
	var total := 0
	for track in levels:
		for i in levels[track]:
			total += Catalog.TRACKS[track]["levels"][i].get("comfort", 0)
	var kinds := {}
	for id: String in mounted.values():
		kinds[id] = Catalog.MOUNTS[id]
	for item in placed:
		kinds[item.id] = Catalog.FACILITIES[item.id]
	for id: String in kinds:
		total += kinds[id].get("comfort", 0)
	return total + mini(8, roundi(welded.sum("comfort")))


func power_supply() -> int:
	return Catalog.BODIES[body]["power"] + _sum(func(info: Dictionary) -> int: return maxi(0, info.get("power", 0)))


func power_used() -> int:
	return _sum(func(info: Dictionary) -> int: return maxi(0, -info.get("power", 0)))


func roadside_count() -> int:
	return Catalog.BASE_ROADSIDE + _total("roadside")


func extra_salvage() -> int:
	return _total("salvage")


func cruise_seconds() -> float:
	return GameFlow.CRUISE_SECONDS - _total("seconds")


func sway() -> float:
	return Catalog.SWAY[levels["suspension"]]


func home_level() -> int:
	var level := 0
	for i in Catalog.HOME_LEVELS.size():
		if comfort() >= Catalog.HOME_LEVELS[i]["comfort"]:
			level = i
	return level


func slots() -> Array[String]:
	var result: Array[String] = []
	result.assign(Catalog.BODIES[body]["slots"])
	if can_walk():
		for i in levels["length"]:
			result.append("roof%d" % (i + 3))
	return result


# ---- 材料 ----

## 收下材料，返回因为超过上限没带走的部分。
func gain(amounts: Dictionary) -> Dictionary:
	var lost := {}
	for material: String in amounts:
		var room := maxi(0, storage() - materials[material])
		var taken := mini(room, amounts[material])
		materials[material] += taken
		if taken < amounts[material]:
			lost[material] = amounts[material] - taken
	return lost


## 材料够不够，不够时说明缺什么。
func cost_problem(cost: Dictionary) -> String:
	var missing := {}
	for material: String in cost:
		missing[material] = cost[material] - materials[material]
	var text := Catalog.describe(missing)
	return "" if text == "" else "还缺" + text


func pay(cost: Dictionary) -> void:
	for material: String in cost:
		materials[material] -= cost[material]


func gain_found(id: String) -> void:
	found[id] = found.get(id, 0) + 1


# ---- 车体 ----

func next_level(track: String) -> Dictionary:
	var all: Array = Catalog.TRACKS[track]["levels"]
	return all[levels[track]] if levels[track] < all.size() else {}


func upgrade_problem(track: String) -> String:
	if track == "length" and not can_walk():
		return "这辆车不能加长，先换面包车"
	var next := next_level(track)
	return "已满级" if next.is_empty() else _build_problem(next)


func upgrade(track: String) -> bool:
	if upgrade_problem(track) != "":
		return false
	_pay(next_level(track))
	levels[track] += 1
	if track == "length":
		_stretch(next_shift())
	return true


## 加长一级，车尾往后移多少米。
func next_shift() -> float:
	return 2 * Catalog.CELL


## 换车身：家具、挂件退成材料，焊上去的部件原样退回，机器直接搬过去。返回退回的部件。
func change_body(id: String) -> Array[String]:
	var returned: Array[String] = []
	if body_problem(id) != "":
		return returned
	_pay(Catalog.BODIES[id])
	for slot in mounted:
		_refund(Catalog.MOUNTS[mounted[slot]])
	mounted.clear()
	var machines: Array[String] = []
	for item in placed:
		if Catalog.is_machine(item.id):
			machines.append(item.id)
		elif Catalog.is_found_item(item.id):
			gain_found(item.id)
		else:
			_refund(Catalog.FACILITIES[item.id])
	placed.clear()
	for piece in welded.pieces:
		returned.append(piece.id)
	welded.pieces.clear()
	body = id
	paint = Catalog.BODIES[id]["paint"]
	_update_shell()
	ensure_grinder()
	for machine in machines:
		if machine == "grinder":
			continue
		var cell := suggest_cell(machine, 0)
		if place_problem(machine, cell, 0) == "" and power_used() - Catalog.FACILITIES[machine].get("power", 0) <= power_supply():
			placed.append(Placement.new(machine, cell, 0))
		else:
			_refund(Catalog.FACILITIES[machine])
	return returned


func body_problem(id: String) -> String:
	return "正在用这辆" if id == body else _build_problem(Catalog.BODIES[id])


func next_paint() -> void:
	paint = (paint + 1) % Catalog.PAINTS.size()


# ---- 车外挂件 ----

func mount_problem(id: String) -> String:
	if free_slot(id) == "":
		return "没有空位，先拆下一件"
	return _build_problem(Catalog.MOUNTS[id])


func mount(id: String) -> bool:
	if mount_problem(id) != "":
		return false
	_pay(Catalog.MOUNTS[id])
	mounted[free_slot(id)] = id
	return true


func unmount_problem(slot: String) -> String:
	return _removal_problem(Catalog.MOUNTS[mounted[slot]])


func unmount(slot: String) -> bool:
	if not mounted.has(slot) or unmount_problem(slot) != "":
		return false
	_refund(Catalog.MOUNTS[mounted[slot]])
	mounted.erase(slot)
	return true


## 这种挂件下一件会装在哪里，没有空位返回空。
func free_slot(id: String) -> String:
	for slot in slots():
		if not mounted.has(slot) and Catalog.slot_kind(slot) in Catalog.MOUNTS[id]["fits"]:
			return slot
	return ""


## 这种挂件装在哪些位置上。
func slots_with(id: String) -> Array[String]:
	return slots().filter(func(slot: String) -> bool: return mounted.get(slot, "") == id)


# ---- 车内摆放 ----

## 车里有没有这样东西。
func has(id: String) -> bool:
	return placed.any(func(item: Placement) -> bool: return item.id == id)


## 每辆车都自带一台分解机。实在放不下就先收起一件家具。
func ensure_grinder() -> void:
	while not has("grinder"):
		var cell := suggest_cell("grinder", 0)
		if place_problem("grinder", cell, 0) == "":
			placed.append(Placement.new("grinder", cell, 0))
			return
		if placed.is_empty():
			return
		var last: Placement = placed.pop_back()
		if Catalog.is_found_item(last.id):
			gain_found(last.id)
		else:
			_refund(Catalog.FACILITIES[last.id])


## 只看造不造得起，不看位置。
func craft_problem(id: String) -> String:
	if Catalog.FACILITIES[id].get("tall", false) and not can_walk():
		return "太高了，换面包车才放得下"
	if Catalog.is_found_item(id):
		return "" if found.get(id, 0) > 0 else "还没捡到"
	if Catalog.is_machine(id):
		if has(id):
			return "已经有一台了，在“工坊”里升级"
		if workshop < Factory.MACHINES[id]["level"]:
			return "工坊 %d 级解锁" % Factory.MACHINES[id]["level"]
	return _build_problem(Catalog.FACILITIES[id])


## 只看位置。ignore 是正在搬动的那一件，不和自己冲突。
func place_problem(id: String, cell: Vector2i, turns: int, ignore := -1) -> String:
	var area := Rect2i(cell, Catalog.footprint(id, turns))
	if not Rect2i(0, 0, columns(), rows()).encloses(area):
		return "放不下，超出车厢了"
	# 机器在“工坊”里操作，不用走过去，所以塞在角落里也行。
	var areas: Array[Rect2i] = [area]
	var must_reach: Array[Rect2i] = []
	if not Catalog.is_machine(id):
		must_reach.append(area)
	for i in placed.size():
		if i == ignore:
			continue
		if placed[i].area().intersects(area):
			return "和%s重叠了" % Catalog.FACILITIES[placed[i].id]["name"]
		areas.append(placed[i].area())
		if not Catalog.is_machine(placed[i].id):
			must_reach.append(placed[i].area())
	return "" if not can_walk() or _all_reachable(areas, must_reach) else "会堵住过道，有东西走不到"


func place(id: String, cell: Vector2i, turns: int) -> bool:
	if craft_problem(id) != "" or place_problem(id, cell, turns) != "":
		return false
	if Catalog.is_found_item(id):
		found[id] -= 1
		if found[id] == 0:
			found.erase(id)
	else:
		_pay(Catalog.FACILITIES[id])
	placed.append(Placement.new(id, cell, turns))
	return true


func move(index: int, cell: Vector2i, turns: int) -> bool:
	if place_problem(placed[index].id, cell, turns, index) != "":
		return false
	placed[index].cell = cell
	placed[index].turns = turns
	return true


func remove_problem(index: int) -> String:
	if placed[index].id == "grinder":
		return "车上得留一台分解机"
	return _removal_problem(Catalog.FACILITIES[placed[index].id])


func remove(index: int) -> bool:
	if remove_problem(index) != "":
		return false
	var id := placed[index].id
	placed.remove_at(index)
	if Catalog.is_found_item(id):
		gain_found(id)
	else:
		_refund(Catalog.FACILITIES[id])
	return true


## 这一格上是第几件设施，没有返回 -1。
func placement_at(cell: Vector2i) -> int:
	for i in placed.size():
		if placed[i].area().has_point(cell):
			return i
	return -1


## 推荐一个放得下的位置：从车尾往前，先靠两边墙，把中间留作过道。
## 找不到就返回靠车尾的一格，交给玩家自己挪。
func suggest_cell(id: String, turns: int) -> Vector2i:
	if Catalog.is_machine(id):
		# 机器靠左墙排成一排，排满了再去右前方，后半截留给床。
		for column: int in [0, columns() - 1]:
			for i in rows():
				var cell := Vector2i(column, rows() - 1 - i if column == 0 else i)
				if place_problem(id, cell, turns) == "":
					return cell
	for order: Array in [[0, columns() - 1], range(columns())]:
		for row in range(rows() - 1, -1, -1):
			for column: int in order:
				if place_problem(id, Vector2i(column, row), turns) == "":
					return Vector2i(column, row)
	return Vector2i(0, rows() - Catalog.footprint(id, turns).y)


# ---- 存档 ----

func to_dict() -> Dictionary:
	var items: Array[Dictionary] = []
	for item in placed:
		items.append({"id": item.id, "x": item.cell.x, "y": item.cell.y, "rot": item.turns})
	return {"body": body, "welded": welded.to_array(), "materials": materials, "found": found, "levels": levels, "paint": paint,
		"mounted": mounted, "placed": items}


## JSON 里的数字都是小数，这里转回整数。认不出的编号跳过；
## 放不下的设施退回材料，不让一条坏数据毁掉整个存档。
static func from_dict(data: Dictionary) -> CarBuild:
	var build := CarBuild.new()
	build.placed.clear()
	if Catalog.BODIES.has(str(data.get("body"))):
		build.body = str(data["body"])
	for material in Catalog.MATERIALS:
		build.materials[material] = maxi(0, int(_section(data, "materials").get(material, 0)))
	for track in Catalog.TRACKS:
		build.levels[track] = clampi(int(_section(data, "levels").get(track, 0)),
			0, Catalog.TRACKS[track]["levels"].size())
	build._update_shell()
	build.welded.from_array(data.get("welded"))
	build.paint = posmod(int(data.get("paint", 0)), Catalog.PAINTS.size())

	var stock := _section(data, "found")
	for id: String in stock:
		if Catalog.FACILITIES.has(id) and int(stock[id]) > 0:
			build.found[id] = int(stock[id])
	var fitted := _section(data, "mounted")
	for slot in build.slots():
		var id: String = str(fitted.get(slot, ""))
		if Catalog.MOUNTS.has(id) and Catalog.slot_kind(slot) in Catalog.MOUNTS[id]["fits"]:
			build.mounted[slot] = id

	var items: Variant = data.get("placed")
	for item: Variant in items if items is Array else []:
		if not item is Dictionary or not Catalog.FACILITIES.has(str(item.get("id"))):
			continue
		var id := str(item["id"])
		var spot := Placement.new(id, Vector2i(int(item.get("x", 0)), int(item.get("y", 0))),
			posmod(int(item.get("rot", 0)), 4))
		if build._fits(spot):
			build.placed.append(spot)
		elif Catalog.is_found_item(id):
			build.gain_found(id)
		else:
			build._refund(Catalog.FACILITIES[id])
	build.ensure_grinder()
	return build


static func _section(data: Dictionary, key: String) -> Dictionary:
	var value: Variant = data.get(key)
	return value if value is Dictionary else {}


# ---- 内部 ----

func _update_shell() -> void:
	welded.base = Catalog.body_boxes(body, rows())


## 加长以后，原来焊在车尾后面的部件跟着往后移。
func _stretch(shift: float) -> void:
	var old_back := welded.base[0].end.z
	for piece in welded.pieces:
		if piece.pose.origin.z > old_back - 0.05:
			piece.pose.origin.z += shift
	_update_shell()


## 读档时逐件放回，这时还没放完，所以不检查过道。
func _fits(spot: Placement) -> bool:
	return Rect2i(0, 0, columns(), rows()).encloses(spot.area()) \
		and not placed.any(func(other: Placement) -> bool: return other.area().intersects(spot.area()))


func _total(key: String) -> int:
	return _sum(func(info: Dictionary) -> int: return info.get(key, 0))


## 对车上每一样改造求和。
func _sum(value: Callable) -> int:
	var total := 0
	for track in levels:
		for i in levels[track]:
			total += value.call(Catalog.TRACKS[track]["levels"][i])
	for slot in mounted:
		total += value.call(Catalog.MOUNTS[mounted[slot]])
	for item in placed:
		total += value.call(Catalog.FACILITIES[item.id])
	return total


func _build_problem(info: Dictionary) -> String:
	var needed: int = info.get("home", 0)
	if home_level() < needed:
		return "先升到“%s”" % Catalog.HOME_LEVELS[needed]["name"]
	var short := cost_problem(info.get("cost", {}))
	if short != "":
		return short
	if power_used() - mini(0, info.get("power", 0)) > power_supply():
		return "供电不够，先装电瓶组或太阳能板"
	return ""


func _removal_problem(info: Dictionary) -> String:
	if power_used() > power_supply() - maxi(0, info.get("power", 0)):
		return "先拆掉用电的东西"
	return ""


func _pay(info: Dictionary) -> void:
	pay(info["cost"])


## 拆除全额返还，允许暂时超过上限，不会让玩家吃亏。
func _refund(info: Dictionary) -> void:
	var cost: Dictionary = info["cost"]
	for material: String in cost:
		materials[material] += cost[material]


## 从驾驶座往后走，每件设施旁边都必须站得到人。
func _all_reachable(areas: Array[Rect2i], must_reach: Array[Rect2i]) -> bool:
	var blocked := {}
	for i in areas.size():
		for x in areas[i].size.x:
			for y in areas[i].size.y:
				blocked[areas[i].position + Vector2i(x, y)] = i

	var touched := {}
	var queue: Array[Vector2i] = []
	var seen := {}
	# 第 -1 排是驾驶座后面的空地，永远能站人。
	for column in columns():
		queue.append(Vector2i(column, -1))
		seen[Vector2i(column, -1)] = true
	var bounds := Rect2i(0, 0, columns(), rows())
	while not queue.is_empty():
		var here: Vector2i = queue.pop_back()
		for step in _STEPS:
			var next := here + step
			if seen.has(next) or not bounds.has_point(next):
				continue
			if blocked.has(next):
				touched[areas[blocked[next]]] = true
				continue
			seen[next] = true
			queue.append(next)
	return must_reach.all(func(area: Rect2i) -> bool: return touched.has(area))
