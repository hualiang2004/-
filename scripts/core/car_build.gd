class_name CarBuild
extends RefCounted
## 这辆车的全部改造状态和规则：材料、车体等级、车外挂件、车内摆放。不碰画面。
## 名字以 _problem 结尾的函数返回“为什么不行”，可以时返回空字符串；
## 对应的操作函数会先检查，不行就什么都不改并返回 false。


## 0.4.0 及更早的存档按半米的格子摆，那时每辆车几格宽、每件东西占几格。
const _OLD_COLUMNS: Dictionary[String, int] = {"taxi": 2, "van": 3, "fire": 4}
const _OLD_SIZES: Dictionary[String, Vector2i] = {
	"bed": Vector2i(2, 4), "sofa": Vector2i(1, 2), "kitchen": Vector2i(1, 2), "planter": Vector2i(1, 2), "workbench": Vector2i(1, 2)}

var materials: Dictionary[String, int] = {}
## 捡到但还没摆出来的装饰。
var found: Dictionary[String, int] = {}
var levels: Dictionary[String, int] = {}
var body := "taxi"
var paint := 0
## 墙纸和地板的花色，见 Catalog。
var wallpaper := 0
var flooring := 0
## 挂载位 -> 挂件编号，空位不出现在里面。
var mounted: Dictionary[String, String] = {}
## 炮位 -> 炮台几级，从 1 开始。
var gun_levels: Dictionary[String, int] = {}
var placed: Array[Placement] = []
## 工坊等级，由 Factory 按经验算出，决定能造哪些机器和仓库多大。
var workshop := 1
## 焊在车壳上的部件。
var welded := Assembly.new()
## 读旧存档时车身变大了，焊的部件对不上位置，退给玩家。
var loose: Array[String] = []
## 大工程已经投进去的材料和部件：工程编号（车身，或者“track:storey”）-> {编号: 数量}。
var invested: Dictionary[String, Dictionary] = {}


func _init() -> void:
	for material in Catalog.MATERIALS:
		materials[material] = 0
	for track in Catalog.TRACKS:
		levels[track] = 0
	welded.limit = 30
	_update_shell()
	ensure_grinder()
	# 出租车顶上本来就焊着一座机枪塔，不会用也看得见。
	_fit("gun1", "turret")


# ---- 推算出来的数值，不写进存档 ----

func rows() -> int:
	return Catalog.BODIES[body]["rows"] + _total("rows")


func columns() -> int:
	return Catalog.BODIES[body]["columns"]


## 一共几层。
func storeys() -> int:
	return 1 + levels["storey"]


## 车厢里能摆东西的空间，坐标见 Placement。每一层都一样大。
func room() -> AABB:
	var width := columns() * Catalog.CELL
	return AABB(Vector3(-width * 0.5, 0, 0), Vector3(width, Catalog.BODIES[body]["height"], rows() * Catalog.CELL))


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
	for i in levels["length"]:
		result.append("roof%d" % (i + 3))
	for i in levels["posts"]:
		result.append("post%d" % (i + 1))
	return result


## 装炮台的位置，营地里的炮架也算。
func gun_slots() -> Array[String]:
	return slots().filter(func(slot: String) -> bool: return Catalog.slot_kind(slot) in ["gun", "post"])


## 已经装了炮台的炮位。
func armed_slots() -> Array[String]:
	return gun_slots().filter(func(slot: String) -> bool: return mounted.has(slot))


## 能换上合成武器的那座：车上第一座机枪塔，没有是空的。
func custom_slot() -> String:
	for slot in armed_slots():
		if mounted[slot] == "turret" and Catalog.slot_kind(slot) == "gun":
			return slot
	return ""


## 有没有能展开的营地。护栏、灯这些有一样就算。
func has_camp() -> bool:
	return levels.keys().any(func(track: String) -> bool: return levels[track] > 0 and Catalog.is_camp(track))


## 营地里某一样现在的数值，还没装时是 0。
func camp_value(track: String, key: String) -> float:
	return Catalog.TRACKS[track]["levels"][levels[track] - 1][key] if levels[track] > 0 else 0.0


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
	var next := next_level(track)
	return "已满级" if next.is_empty() else _build_problem(next, "track:" + track)


func upgrade(track: String) -> bool:
	if upgrade_problem(track) != "":
		return false
	_pay(next_level(track), "track:" + track)
	levels[track] += 1
	if track == "length":
		_stretch(next_shift())
	elif track == "storey":
		_raise_roof()
	return true


## 加长一级，车尾往后移多少米。
func next_shift() -> float:
	return 2 * Catalog.CELL


## 换车身：挂件退成材料，焊上去的部件原样退回；车里的东西照原样搬过去，
## 靠哪边墙的还靠哪边墙，实在放不下的才拆掉退回。返回退回的部件。
func change_body(id: String) -> Array[String]:
	var returned: Array[String] = []
	if body_problem(id) != "":
		return returned
	_pay(Catalog.BODIES[id], "body:" + id)
	# 炮台直接搬到新车上，其他挂件退成材料。
	for slot: String in mounted.keys():
		if not Catalog.is_gun(mounted[slot]):
			_refund(Catalog.MOUNTS[mounted[slot]])
			mounted.erase(slot)
	for piece in welded.pieces:
		returned.append(piece.id)
	welded.pieces.clear()
	var old_room := room()
	var moving := placed.duplicate()
	placed = []
	body = id
	paint = Catalog.BODIES[id]["paint"]
	_update_shell()
	_settle(moving, old_room)
	ensure_grinder()
	return returned


## 把一批东西搬进现在的车厢。old_room 是它们原来所在的车厢。
func _settle(items: Array[Placement], old_room: AABB) -> void:
	var space := room()
	# 先放大件，再放挂墙的，最后把小东西摆回台面上。
	var order: Array[String] = ["floor", "rug", "wall", "ceiling", "small"]
	for kind in order:
		for item: Placement in items.filter(func(one: Placement) -> bool: return one.on() == kind):
			var info := Catalog.FACILITIES[item.id]
			var reach := item.extents()
			var wide := (space.size.x - old_room.size.x) * 0.5
			var gap := minf(item.at.x + reach.position.x - old_room.position.x, old_room.end.x - item.at.x - reach.end.x)
			if gap < 0.3 or kind == "small":
				item.at.x += wide * signf(item.at.x)
			item.storey = mini(item.storey, storeys() - 1)
			if old_room.end.z - item.at.z - reach.end.y < 0.05 and kind != "small":
				item.at.z += space.size.z - old_room.size.z
			if kind == "ceiling":
				item.at.y = space.size.y
			elif kind == "small":
				item.at.y = support_at(Vector2(item.at.x, item.at.z), {}, item.storey)
			var spot := item
			if place_problem(item.id, item.at, item.turn, {}, item.storey) != "":
				spot = suggest(item.id, item.storey)
				spot.off = item.off
			var powered: bool = power_used() - mini(0, info.get("power", 0)) <= power_supply()
			if powered and place_problem(spot.id, spot.at, spot.turn, {}, spot.storey) == "":
				placed.append(spot)
			else:
				_return_item(item.id)


func _return_item(id: String) -> void:
	if Catalog.is_found_item(id):
		gain_found(id)
	else:
		_refund(Catalog.FACILITIES[id])


func body_problem(id: String) -> String:
	return "正在用这辆" if id == body else _build_problem(Catalog.BODIES[id], "body:" + id)


# ---- 大工程：材料分很多次往里投 ----

## 这项工程还差什么，材料和部件写在一起；空的表示投满了。
func project_left(key: String, info: Dictionary) -> Dictionary:
	var paid: Dictionary = invested.get(key, {})
	var left := {}
	for list: String in ["cost", "comps"]:
		for id: String in info.get(list, {}):
			var short: int = info[list][id] - paid.get(id, 0)
			if short > 0:
				left[id] = short
	return left


## 投了几成，0 到 1。每一样材料算一份。
func project_progress(key: String, info: Dictionary) -> float:
	var paid: Dictionary = invested.get(key, {})
	var total := 0.0
	var count := 0
	for list: String in ["cost", "comps"]:
		for id: String in info.get(list, {}):
			total += minf(1.0, float(paid.get(id, 0)) / info[list][id])
			count += 1
	return total / maxi(1, count)


## 把手上有的都投进去。parts 是包里的部件，会直接扣掉。返回投了什么。
func invest(key: String, info: Dictionary, parts: Dictionary) -> Dictionary:
	var put := {}
	var left := project_left(key, info)
	for id: String in left:
		var stock: Dictionary = materials if Catalog.MATERIALS.has(id) else parts
		var amount := mini(left[id], stock.get(id, 0))
		if amount <= 0:
			continue
		stock[id] -= amount
		if stock[id] == 0 and is_same(stock, parts):
			parts.erase(id)
		put[id] = amount
	if not put.is_empty():
		var paid: Dictionary = invested.get_or_add(key, {})
		for id: String in put:
			paid[id] = paid.get(id, 0) + put[id]
	return put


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
	_fit(free_slot(id), id)
	return true


func _fit(slot: String, id: String) -> void:
	mounted[slot] = id
	if Catalog.is_gun(id):
		gun_levels[slot] = 1


# ---- 炮台 ----

## 升下一级的造价，满级是空的。
func gun_cost(slot: String) -> Dictionary:
	var level := gun_levels[slot]
	if level > Catalog.GUN_COSTS.size():
		return {}
	var cost := {}
	var base: Dictionary = Catalog.MOUNTS[mounted[slot]]["cost"]
	for material: String in base:
		cost[material] = ceili(base[material] * Catalog.GUN_COSTS[level - 1])
	return cost


func gun_problem(slot: String) -> String:
	var cost := gun_cost(slot)
	return "已满级" if cost.is_empty() else cost_problem(cost)


func upgrade_gun(slot: String) -> bool:
	if gun_problem(slot) != "":
		return false
	pay(gun_cost(slot))
	gun_levels[slot] += 1
	return true


## 这座炮台每发的伤害。
func gun_damage(slot: String) -> float:
	return Catalog.MOUNTS[mounted[slot]]["gun"]["damage"] * Catalog.GUN_POWER[gun_levels[slot] - 1]


func unmount_problem(slot: String) -> String:
	return _removal_problem(Catalog.MOUNTS[mounted[slot]])


func unmount(slot: String) -> bool:
	if not mounted.has(slot) or unmount_problem(slot) != "":
		return false
	_refund(Catalog.MOUNTS[mounted[slot]])
	# 升级花掉的材料也还。
	for level in range(1, gun_levels.get(slot, 1)):
		gun_levels[slot] = level
		_refund({"cost": gun_cost(slot)})
	mounted.erase(slot)
	gun_levels.erase(slot)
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
		var spot := suggest_anywhere("grinder")
		if place_problem(spot.id, spot.at, spot.turn, {}, spot.storey) == "":
			placed.append(spot)
			return
		if placed.is_empty():
			return
		_return_item(placed.pop_back().id)


## 只看造不造得起，不看位置。
func craft_problem(id: String) -> String:
	if Catalog.is_found_item(id):
		return "" if found.get(id, 0) > 0 else "还没捡到"
	if Catalog.is_machine(id):
		if has(id):
			return "已经有一台了，在“工坊”里升级"
		if workshop < Factory.MACHINES[id]["level"]:
			return "工坊 %d 级解锁" % Factory.MACHINES[id]["level"]
	return _build_problem(Catalog.FACILITIES[id])


## 差这么一点点不计较。
const _EDGE := 0.02


## 只看位置。skip 里的编号当作不存在，搬动时把自己和上面摆的东西放进去。
func place_problem(id: String, at: Vector3, turn: float, skip := {}, storey := 0) -> String:
	var item := Placement.new(id, at, turn, storey)
	if storey < 0 or storey >= storeys():
		return "还没有这一层"
	var space := room()
	if _sticks_out(item):
		return "超出车厢了"
	match item.on():
		"wall":
			if wall_of(item) == "":
				return "要挂在墙上"
		"ceiling":
			if not is_equal_approx(at.y, space.end.y):
				return "要吊在车顶"
		"small":
			if absf(at.y) > _EDGE and not _rests_on_top(at, skip, storey):
				return "要摆在地上或者台面上"
		_:
			if absf(at.y) > _EDGE:
				return "要放在地上"
	for i in placed.size():
		if not skip.has(i) and placed[i].overlaps(item):
			return "和%s撞上了" % Catalog.FACILITIES[placed[i].id]["name"]
	return ""


func _sticks_out(item: Placement) -> bool:
	var reach := item.extents()
	var own := item.box()
	return not room().grow(_EDGE).encloses(AABB(item.at + Vector3(reach.position.x, own.position.y, reach.position.y),
		Vector3(reach.size.x, own.size.y, reach.size.y)))


## 挂在哪面墙上：left、right、back，没贴着墙返回空。
func wall_of(item: Placement) -> String:
	var space := room()
	for wall: String in ["left", "right", "back"]:
		var gap := absf(item.at.x - space.position.x) if wall == "left" else \
			(absf(item.at.x - space.end.x) if wall == "right" else absf(item.at.z - space.end.z))
		if gap < 0.02 and absf(angle_difference(deg_to_rad(item.turn), deg_to_rad(WALL_TURNS[wall]))) < 0.02:
			return wall
	return ""


## 贴着每面墙时，正面朝车厢里的角度。
const WALL_TURNS: Dictionary[String, float] = {"left": 0.0, "right": 180.0, "back": 90.0}


func _rests_on_top(at: Vector3, skip: Dictionary, storey: int) -> bool:
	for i in placed.size():
		if not skip.has(i) and placed[i].storey == storey and absf(top_of(i) - at.y) < _EDGE and placed[i].covers(Vector2(at.x, at.z)):
			return true
	return false


## 俯视时这一点最高的台面有多高，没有台面就是地板。
func support_at(point: Vector2, skip := {}, storey := 0) -> float:
	var best := 0.0
	for i in placed.size():
		var top := top_of(i)
		if not skip.has(i) and placed[i].storey == storey and top > best and placed[i].covers(point):
			best = top
	return best


## 第几件的台面离地多高，不能放东西的返回 0。
func top_of(index: int) -> float:
	var info := Catalog.FACILITIES[placed[index].id]
	return placed[index].at.y + info["top"] if info.has("top") else 0.0


## 摆在这件家具台面上的小东西。
func riders(index: int) -> Array[int]:
	var result: Array[int] = []
	var top := top_of(index)
	if top <= 0.0:
		return result
	for i in placed.size():
		if placed[i].storey == placed[index].storey and placed[i].on() == "small" and absf(placed[i].at.y - top) < 0.03 and placed[index].covers(Vector2(placed[i].at.x, placed[i].at.z)):
			result.append(i)
	return result


func place(id: String, at: Vector3, turn: float, storey := 0) -> bool:
	if craft_problem(id) != "" or place_problem(id, at, turn, {}, storey) != "":
		return false
	if Catalog.is_found_item(id):
		found[id] -= 1
		if found[id] == 0:
			found.erase(id)
	else:
		_pay(Catalog.FACILITIES[id])
	placed.append(Placement.new(id, at, turn, storey))
	return true


## 在同一层里搬动一件，台面上的小东西跟着走。
func move(index: int, at: Vector3, turn: float) -> bool:
	if move_problem(index, at, turn) != "":
		return false
	var item := placed[index]
	var change := Placement.new(item.id, at, turn).pose() * item.pose().affine_inverse()
	for i in riders(index):
		placed[i].at = change * placed[i].at
		placed[i].turn = fposmod(placed[i].turn + turn - item.turn, 360.0)
	item.at = at
	item.turn = fposmod(turn, 360.0)
	return true


func move_problem(index: int, at: Vector3, turn: float) -> String:
	var skip := {index: true}
	for i in riders(index):
		skip[i] = true
	var storey := placed[index].storey
	var problem := place_problem(placed[index].id, at, turn, skip, storey)
	if problem != "":
		return problem
	# 台面上的东西搬过去也不能撞到别的。
	var change := Placement.new(placed[index].id, at, turn).pose() * placed[index].pose().affine_inverse()
	for i in riders(index):
		var rider := Placement.new(placed[i].id, change * placed[i].at, placed[i].turn + turn - placed[index].turn, storey)
		if _sticks_out(rider):
			return "台面上的%s超出车厢了" % Catalog.FACILITIES[rider.id]["name"]
		for j in placed.size():
			if not skip.has(j) and placed[j].overlaps(rider):
				return "台面上的%s会撞到%s" % [Catalog.FACILITIES[rider.id]["name"], Catalog.FACILITIES[placed[j].id]["name"]]
	return ""


func remove_problem(index: int) -> String:
	if placed[index].id == "grinder":
		return "车上得留一台分解机"
	return _removal_problem(Catalog.FACILITIES[placed[index].id])


## 收起一件，台面上的小东西一起收回去。
func remove(index: int) -> bool:
	if remove_problem(index) != "":
		return false
	var gone := riders(index)
	gone.append(index)
	gone.sort()
	gone.reverse()
	for i in gone:
		_return_item(placed.pop_at(i).id)
	return true


## 推荐一个放得下的位置，找不到就放在车厢中间，交给玩家自己挪。
func suggest(id: String, storey := 0) -> Placement:
	for spot in _candidates(id, storey):
		if place_problem(spot.id, spot.at, spot.turn, {}, storey) == "":
			spot.storey = storey
			return spot
	var space := room()
	var item := Placement.new(id, Vector3(0, 0, space.size.z * 0.5), 0.0, storey)
	if item.on() == "ceiling":
		item.at.y = space.size.y
	elif item.on() == "wall":
		item.at = Vector3(space.position.x, _HANG_HEIGHT, space.size.z * 0.5)
	return item


## 挂墙的东西默认挂多高。
const _HANG_HEIGHT := 1.30
const _STEP := 0.1


## 从底层往上找，哪层放得下就放哪层。
func suggest_anywhere(id: String) -> Placement:
	for storey in storeys():
		var spot := suggest(id, storey)
		if place_problem(id, spot.at, spot.turn, {}, storey) == "":
			return spot
	return suggest(id)


## 按“好看又不挡路”的顺序列出可以试的位置。
func _candidates(id: String, storey: int) -> Array[Placement]:
	var result: Array[Placement] = []
	var space := room()
	var length := space.size.z
	var kind: String = Catalog.FACILITIES[id].get("on", "floor")
	var steps := ceili(length / _STEP)
	match kind:
		"wall":
			var high := _HANG_HEIGHT if Catalog.bounds(id).size.y > 0.2 else 1.62
			for wall: String in ["back", "left", "right"]:
				for i in steps + 1:
					if wall == "back":
						var x := (i + 1) / 2 * _STEP * (1 if i % 2 == 1 else -1)
						result.append(Placement.new(id, Vector3(x, high, length), WALL_TURNS[wall]))
					else:
						result.append(Placement.new(id, Vector3(space.position.x if wall == "left" else space.end.x, high, length - i * _STEP), WALL_TURNS[wall]))
			return result
		"ceiling", "rug":
			for i in steps + 1:
				var z := length * 0.5 + (i + 1) / 2 * _STEP * (1 if i % 2 == 1 else -1)
				result.append(Placement.new(id, Vector3(0, space.size.y if kind == "ceiling" else 0.0, z), 0.0))
			return result
		"small":
			# 先找空着的台面，每个台面试几个点。
			for i in placed.size():
				var top := top_of(i)
				if top <= 0.0 or placed[i].storey != storey or not placed[i].on() in ["floor", "wall"]:
					continue
				var own := placed[i].box()
				for along: float in [0.5, 0.25, 0.75, 0.1, 0.9]:
					var at := placed[i].pose() * Vector3(own.get_center().x, 0, lerpf(own.position.z, own.end.z, along))
					result.append(Placement.new(id, Vector3(at.x, top, at.z), placed[i].turn))
	# 贴着左墙从车尾往前，再贴右墙，然后是车尾，最后才摆到中间。机器排在车头，把车尾留给床。
	var probe := Placement.new(id, Vector3.ZERO, 0.0).extents()
	for wall: String in ["left", "right"]:
		for i in steps + 1:
			var x := space.position.x - probe.position.x if wall == "left" else space.end.x + probe.position.x
			var z := i * _STEP - probe.position.y if Catalog.is_machine(id) else length - i * _STEP - probe.end.y
			result.append(Placement.new(id, Vector3(x, 0, z), WALL_TURNS[wall]))
	var turned := Placement.new(id, Vector3.ZERO, 90.0).extents()
	for i in ceili(space.size.x / _STEP):
		result.append(Placement.new(id, Vector3(space.position.x - turned.position.x + i * _STEP, 0, length - turned.end.y), 90.0))
	for i in ceili(length / 0.25):
		for j in ceili(space.size.x / 0.25):
			result.append(Placement.new(id, Vector3(space.position.x + j * 0.25, 0, length - i * 0.25), 0.0))
	return result


# ---- 存档 ----

func to_dict() -> Dictionary:
	var items: Array[Dictionary] = []
	for item in placed:
		items.append({"id": item.id, "at": [snappedf(item.at.x, 0.001), snappedf(item.at.y, 0.001), snappedf(item.at.z, 0.001)],
			"turn": snappedf(item.turn, 0.01), "off": item.off, "storey": item.storey})
	return {"body": body, "welded": welded.to_array(), "materials": materials, "found": found, "levels": levels, "paint": paint,
		"wallpaper": wallpaper, "flooring": flooring, "invested": invested,
		"mounted": mounted, "guns": gun_levels, "placed": items}


## JSON 里的数字都是小数，这里转回整数。认不出的编号跳过；
## 放不下的东西退回材料，不让一条坏数据毁掉整个存档。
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
	if not data.has("wallpaper"):
		# 0.4.0 及更早的车窄一些，焊的部件会陷进车里。
		for piece in build.welded.pieces:
			build.loose.append(piece.id)
		build.welded.pieces.clear()
	build.paint = posmod(int(data.get("paint", 0)), Catalog.PAINTS.size())
	build.wallpaper = posmod(int(data.get("wallpaper", 0)), Catalog.WALLPAPERS.size())
	build.flooring = posmod(int(data.get("flooring", 0)), Catalog.FLOORINGS.size())

	var projects := _section(data, "invested")
	for key: String in projects:
		var paid := {}
		for id: String in _section(projects, key):
			if Catalog.MATERIALS.has(id) or Components.ALL.has(id):
				paid[id] = maxi(0, int(projects[key][id]))
		build.invested[key] = paid

	var stock := _section(data, "found")
	for id: String in stock:
		if Catalog.FACILITIES.has(id) and int(stock[id]) > 0:
			build.found[id] = int(stock[id])
	build.mounted.clear()
	build.gun_levels.clear()
	var fitted := _section(data, "mounted")
	for slot in build.slots():
		var id: String = str(fitted.get(slot, ""))
		if Catalog.MOUNTS.has(id) and Catalog.slot_kind(slot) in Catalog.MOUNTS[id]["fits"]:
			build.mounted[slot] = id
			if Catalog.is_gun(id):
				build.gun_levels[slot] = clampi(int(_section(data, "guns").get(slot, 1)), 1, Catalog.GUN_POWER.size())
	if not data.has("guns"):
		# 0.6.0 及更早没有专门的炮位，机枪塔占着车顶。搬到炮位上，搬不下的退成材料；一座都没有的送一座。
		for old_slot: String in fitted:
			if str(fitted[old_slot]) == "turret":
				if build.free_slot("turret") != "":
					build._fit(build.free_slot("turret"), "turret")
				else:
					build._refund(Catalog.MOUNTS["turret"])
		if build.armed_slots().is_empty():
			build._fit("gun1", "turret")

	var items: Variant = data.get("placed")
	var old: Array[Placement] = []
	var fresh: Array[Placement] = []
	for item: Variant in items if items is Array else []:
		if not item is Dictionary or not Catalog.FACILITIES.has(str(item.get("id"))):
			continue
		var id := str(item["id"])
		var at: Variant = item.get("at")
		if not at is Array or at.size() != 3:
			old.append(_from_cells(id, item, build.body))
			continue
		var spot := Placement.new(id, Vector3(float(at[0]), float(at[1]), float(at[2])), float(item.get("turn", 0)),
			clampi(int(item.get("storey", 0)), 0, build.storeys() - 1))
		spot.off = item.get("off", false) == true
		if spot.on() == "ceiling":
			spot.at.y = build.room().size.y
		fresh.append(spot)
	# 台面上的小东西等家具都放好了再放，最后恢复原来的顺序。
	for small: bool in [false, true]:
		for spot in fresh:
			if (spot.on() == "small") != small:
				continue
			if build.place_problem(spot.id, spot.at, spot.turn, {}, spot.storey) == "":
				build.placed.append(spot)
			else:
				build._return_item(spot.id)
	build.placed.sort_custom(func(a: Placement, b: Placement) -> bool: return fresh.find(a) < fresh.find(b))
	if not old.is_empty():
		var width := _OLD_COLUMNS[build.body] * Catalog.CELL
		build._settle(old, AABB(Vector3(-width * 0.5, 0, 0), Vector3(width, 2.0, build.rows() * Catalog.CELL)))
	build.ensure_grinder()
	return build


## 旧存档里按格子摆的一件换算成现在的位置。
static func _from_cells(id: String, item: Dictionary, on_body: String) -> Placement:
	var turns := posmod(int(item.get("rot", 0)), 4)
	var size: Vector2i = _OLD_SIZES.get(id, Vector2i.ONE)
	if turns % 2 == 1:
		size = Vector2i(size.y, size.x)
	return Placement.new(id, Vector3((float(item.get("x", 0)) + size.x * 0.5 - _OLD_COLUMNS[on_body] * 0.5) * Catalog.CELL, 0,
		(float(item.get("y", 0)) + size.y * 0.5) * Catalog.CELL), -90.0 * turns)


static func _section(data: Dictionary, key: String) -> Dictionary:
	var value: Variant = data.get(key)
	return value if value is Dictionary else {}


# ---- 内部 ----

func _update_shell() -> void:
	welded.base = Catalog.body_boxes(body, rows(), storeys())


## 加盖一层以后，原来焊在车顶上的部件跟着升上去。
func _raise_roof() -> void:
	var old_top := welded.base[-1].end.y
	for piece in welded.pieces:
		if piece.pose.origin.y > old_top - 0.05:
			piece.pose.origin.y += Catalog.storey_step(body)
	_update_shell()


## 加长以后，原来焊在车尾后面的部件跟着往后移。
func _stretch(shift: float) -> void:
	var old_back := welded.base[0].end.z
	for piece in welded.pieces:
		if piece.pose.origin.z > old_back - 0.05:
			piece.pose.origin.z += shift
	_update_shell()
	# 靠着后墙的家具和墙上的东西也跟着退。
	var old_length := room().size.z - shift
	var moving := {}
	for i in placed.size():
		if placed[i].on() != "small" and placed[i].at.z + placed[i].extents().end.y > old_length - 0.03:
			moving[i] = true
			for rider in riders(i):
				moving[rider] = true
	for i: int in moving:
		placed[i].at.z += shift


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


## 大工程要给出 project，看的是还差多少没投。
func _build_problem(info: Dictionary, project := "") -> String:
	var needed: int = info.get("home", 0)
	if home_level() < needed:
		return "先升到“%s”" % Catalog.HOME_LEVELS[needed]["name"]
	if info.get("project", false):
		var left := project_left(project, info)
		return "" if left.is_empty() else "还差" + Catalog.describe(left)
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


func _pay(info: Dictionary, project := "") -> void:
	if info.get("project", false):
		invested.erase(project)
	else:
		pay(info["cost"])


## 拆除全额返还，允许暂时超过上限，不会让玩家吃亏。
func _refund(info: Dictionary) -> void:
	var cost: Dictionary = info["cost"]
	for material: String in cost:
		materials[material] += cost[material]
