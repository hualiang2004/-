class_name CarBuild
extends RefCounted
## 这辆车的全部改造状态和规则：材料、车体等级、车外挂件、车内摆放。不碰画面。
## 名字以 _problem 结尾的函数返回“为什么不行”，可以时返回空字符串；
## 对应的操作函数会先检查，不行就什么都不改并返回 false。


## 车造到哪一步了：还在拼、只有骨架、能进去住。
enum Stage { PARTS, FRAME, HOME }

var materials: Dictionary[String, int] = {}
## 车辆几级，见 Catalog.CAR_LEVELS。0 是还在拼，1 是骨架车，2 级起能住人。
var car_level := 0
var stage: Stage:
	get:
		return mini(car_level, Stage.HOME) as Stage
	set(value):
		car_level = maxi(car_level, value) if value == Stage.HOME else int(value)
## 用哪种车身，跟着车辆等级走。
var body: String:
	get:
		return level_info()["body"]
	set(value):
		if value != body or car_level < 2:
			car_level = maxi(2, Catalog.CAR_LEVELS.find_custom(func(info: Dictionary) -> bool: return info["body"] == value) + 1)
## 旧存档里的车比现在这一级更长、更高时，照旧的来，不缩水。
var kept_rows := 0
var kept_storeys := 0
## 做过、拿到过的事，整局共用。大件和图纸的名字见 Catalog.FINDS。
var flags: Dictionary[String, bool] = {}
## 骨架车已经装上去的部件，编号见 Tech.CAR_PARTS。
var fitted: Dictionary[String, bool] = {}
## 解锁树上点亮了哪些，见 Tech。
var lit: Dictionary[String, bool] = {}
## 背包里还没摆出来的摆设：捡到的、做好的、收起来的。
var found: Dictionary[String, int] = {}
## 背包里还没装上车的炮台和挂件，"编号/几级" -> 几件。
var kits: Dictionary[String, int] = {}
## 家里的工作台、炉子这些摆在哪儿。
var homestead := Homestead.new()
## 车外营地怎么摆。
var camp := CampPlan.new()
var levels: Dictionary[String, int] = {}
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
## 后面的车厢正挂着。卸在路边时不算载重，也不拖慢车。
var hitched := true
## 大工程已经投进去的材料和部件：工程编号（车身，或者“track:storey”）-> {编号: 数量}。
var invested: Dictionary[String, Dictionary] = {}
## 读旧存档时退回来的部件，GameState 会收进包里。
var returned: Dictionary[String, int] = {}


func _init() -> void:
	for material in Catalog.MATERIALS:
		materials[material] = 0
	for track in Catalog.TRACKS:
		levels[track] = 0
	welded.limit = 30
	_update_shell()


## 能进去住了没有。
func is_home() -> bool:
	return stage == Stage.HOME


## 有了小屋又点亮了分解机，白送一台车上用的，放进背包。
func on_tech() -> void:
	if is_home() and lit.has("grinder") and not owns("grinder"):
		gain_found("grinder")


# ---- 推算出来的数值，不写进存档 ----

## 这一级的车是什么样，见 Catalog.CAR_LEVELS。还在拼的时候按骨架车算。
func level_info() -> Dictionary:
	return Catalog.CAR_LEVELS[maxi(1, car_level) - 1]


func rows() -> int:
	return maxi(level_info()["rows"], kept_rows)


func columns() -> int:
	return Catalog.BODIES[body]["columns"]


## 一共几层。
func storeys() -> int:
	return maxi(level_info()["storeys"], kept_storeys)


## 层数从这个数往上，是后面挂的第几节车厢。
const WAGON := 10


## 后面有哪几节车厢，编号见 Catalog.WAGONS。卸在路边的也算。
func wagons() -> Array[String]:
	var result: Array[String] = []
	if levels["trailer"] > 0:
		result.assign(Catalog.TRACKS["trailer"]["levels"][levels["trailer"] - 1]["wagons"])
	return result


## 正拖在车后面的有几节。
func towed() -> int:
	return wagons().size() if hitched else 0


## 能摆东西的地方：车里每一层，再加上每节能住人的车厢。
func rooms() -> Array[int]:
	var result: Array[int] = []
	result.assign(range(storeys()))
	var all := wagons()
	for i in all.size():
		if Catalog.WAGONS[all[i]].has("rows"):
			result.append(WAGON + i)
	return result


## 这个地方叫什么。
func room_name(storey: int) -> String:
	return "第 %d 层" % (storey + 1) if storey < WAGON else "车厢 %d" % (storey - WAGON + 1)


## 能摆东西的空间，坐标见 Placement。车里每一层都一样大，车厢另算。
func room(storey := 0) -> AABB:
	if storey >= WAGON:
		var info := Catalog.WAGONS["cabin"]
		var wide: float = info["columns"] * Catalog.CELL
		return AABB(Vector3(-wide * 0.5, 0, 0), Vector3(wide, info["room"], info["rows"] * Catalog.CELL))
	var width := columns() * Catalog.CELL
	return AABB(Vector3(-width * 0.5, 0, 0), Vector3(width, Catalog.BODIES[body]["height"], rows() * Catalog.CELL))


## 后备箱能放几件垃圾。
func trunk() -> int:
	var own: int = Catalog.BODIES[body]["trunk"] if is_home() else Catalog.FRAME_TRUNK
	for id in wagons() if hitched else []:
		own += Catalog.WAGONS[id]["trunk"]
	return own


func tank() -> int:
	return Catalog.BODIES[body]["tank"]


## 撞上来的丧尸每次受到的伤害。
func thorns() -> float:
	return welded.sum("sharp") * Components.THORN_VALUE + (18.0 if "ram" in mounted.values() else 0.0) \
		+ (12.0 if levels["armor"] >= 3 else 0.0)


func storage() -> int:
	return Catalog.BASE_STORAGE + (workshop - 1) * Factory.STORAGE_PER_LEVEL + _total("storage")


func soak() -> float:
	return level_info().get("soak", 0.0)


func durability() -> int:
	if not is_home():
		return Catalog.FRAME_DURABILITY
	return level_info()["durability"] + _total("durability") + roundi(welded.sum("plate") * Components.PLATE_VALUE)


## 每多盖一层，温馨度加多少。
const _STOREY_COMFORT := 7


## 同样的东西只算一次，鼓励把家布置得丰富，而不是堆十个暖炉。
func comfort() -> int:
	var total := 0
	for track in levels:
		for i in levels[track]:
			total += Catalog.TRACKS[track]["levels"][i].get("comfort", 0)
	total += (storeys() - 1) * _STOREY_COMFORT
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


func extra_salvage() -> int:
	return _total("salvage")


## 开得有多快，米每秒。
func top_speed() -> float:
	return (Catalog.TOP_SPEED + _total("speed") if is_home() else Catalog.FRAME_SPEED) * (1.0 - towed() * Catalog.WAGON_DRAG)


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
	# 车厢比刚换上时长多少，就多几个车顶位。
	for i in clampi((rows() - Catalog.BODIES[body]["rows"]) / 2, 0, 2):
		result.append("roof%d" % (i + 3))
	# 炮架立起来了，上面才有炮位。
	for id in CampPlan.pieces("posts", levels["posts"]):
		if camp.has(id):
			result.append(id)
	if rooms()[-1] >= WAGON:
		result.append("gun5")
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


## 有没有能展开的营地。护栏、灯这些摆好了一样就算。
func has_camp() -> bool:
	return not camp.is_empty()


## 营地里某一样现在的数值，还没造或者还收在背包里时是 0。
func camp_value(track: String, key: String) -> float:
	return Catalog.TRACKS[track]["levels"][levels[track] - 1][key] if levels[track] > 0 and camp.has(track) else 0.0


# ---- 背包里等着摆的 ----

## 做好了、收起来了，还没摆出去的全部东西："哪一类:编号" -> 几件。
## home 家里的设施    camp 营地    mount 炮台和挂件，编号是“哪种/几级”    facility 车里的摆设
func packed() -> Dictionary[String, int]:
	var result: Dictionary[String, int] = {}
	for id in homestead.packed(lit):
		result["home:" + id] = 1
	for track in Catalog.TRACKS:
		if Catalog.is_camp(track):
			for id in CampPlan.pieces(track, levels[track]):
				if not camp.has(id):
					result["camp:" + id] = 1
	for kit in kits:
		result["mount:" + kit] = kits[kit]
	for id in found:
		result["facility:" + id] = found[id]
	return result


## 这样摆设有没有，摆着的和背包里的都算。
func owns(id: String) -> bool:
	return has(id) or found.get(id, 0) > 0


## 背包里这件能不能拆成材料，key 见 packed()。
func recycle_problem(key: String) -> String:
	var id := key.get_slice(":", 1)
	match key.get_slice(":", 0):
		"mount":
			return "" if kits.get(id, 0) > 0 else "背包里没有"
		"facility":
			if found.get(id, 0) == 0:
				return "背包里没有"
			return "只有这一件，留着吧" if Catalog.is_found_item(id) or id == "grinder" else ""
	return "造好的营地和设施不能拆，收着就行"


## 拆成材料，花了多少还多少。
func recycle(key: String) -> bool:
	if recycle_problem(key) != "":
		return false
	var id := key.get_slice(":", 1)
	if key.begins_with("facility:"):
		_take_one(found, id)
		_refund(Catalog.FACILITIES[id])
		return true
	_take_one(kits, id)
	var kind := id.get_slice("/", 0)
	_refund(Catalog.MOUNTS[kind])
	# 升级花掉的材料也还。
	for level in range(1, int(id.get_slice("/", 1))):
		_refund({"cost": _gun_price(kind, level)})
	return true


static func _take_one(stock: Dictionary[String, int], id: String) -> void:
	stock[id] -= 1
	if stock[id] <= 0:
		stock.erase(id)


## 收起营地里的一件。炮架上的炮台先拆下来，一起进背包。
func take_camp(id: String) -> void:
	if mounted.has(id):
		_pack_mount(id)
	camp.ring.erase(id)
	camp.spots.erase(id)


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
	if next.is_empty():
		return "已满级"
	var problem := _build_problem(next, "track:" + track)
	return _power_problem(next) if problem == "" and next.get("power", 0) < 0 else problem


func upgrade(track: String) -> bool:
	if upgrade_problem(track) != "":
		return false
	_pay(next_level(track), "track:" + track)
	levels[track] += 1
	return true


# ---- 车辆等级 ----

## 下一级的说明，满级是空的。
func next_car() -> Dictionary:
	return Catalog.CAR_LEVELS[car_level] if car_level < Catalog.CAR_LEVELS.size() else {}


## 往下一级投的材料记在这个名字下面。
func car_project() -> String:
	return "car:%d" % (car_level + 1)


## 为什么还不能升到下一级，能升返回空。
func raise_problem() -> String:
	if car_level == 0:
		return "先在车棚里把 7 样部件装齐"
	var next := next_car()
	if next.is_empty():
		return "已经是最高级"
	for flag: String in next.get("flags", []):
		if not flags.has(flag):
			return "还缺%s：%s" % [Catalog.FINDS[flag]["name"], Catalog.FINDS[flag]["where"]]
	var left := project_left(car_project(), next)
	return "" if left.is_empty() else "还差" + Catalog.describe(left)


## 升一级。返回因为换了车身而拆下来的焊接部件。
func raise() -> Array[String]:
	if raise_problem() != "":
		return []
	invested.erase(car_project())
	return grow_to(car_level + 1)


## 直接变成第几级，不收材料。
func grow_to(level: int) -> Array[String]:
	if is_home() and Catalog.CAR_LEVELS[level - 1]["body"] != body:
		return _change_body(level)
	var was_home := is_home()
	var old_shell := welded.base
	var old_length := room().size.z
	car_level = level
	_update_shell()
	if was_home:
		_stretch(room().size.z - old_length, old_length, old_shell)
	on_tech()
	return []


## 换车身：挂件收回背包，焊上去的部件原样退回；车里的东西照原样搬过去，
## 靠哪边墙的还靠哪边墙，实在放不下的才收回背包。返回退回的部件。
func _change_body(level: int) -> Array[String]:
	var returned: Array[String] = []
	# 炮台直接搬到新车上，其他挂件收回背包，重新选地方装。
	for slot: String in mounted.keys():
		if not Catalog.is_gun(mounted[slot]):
			_pack_mount(slot)
	for piece in welded.pieces:
		returned.append(piece.id)
	welded.pieces.clear()
	var old_room := room()
	# 后面车厢里的东西不动。
	var moving := placed.filter(func(item: Placement) -> bool: return item.storey < WAGON)
	placed = placed.filter(func(item: Placement) -> bool: return item.storey >= WAGON)
	car_level = level
	paint = Catalog.BODIES[body]["paint"]
	_update_shell()
	_settle(moving, old_room)
	on_tech()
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
				gain_found(item.id)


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

## 造不造得起，做好先进背包。
func mount_problem(id: String) -> String:
	return _build_problem(Catalog.MOUNTS[id])


## 做一件挂件或者炮台，放进背包。
func make_mount(id: String) -> bool:
	if mount_problem(id) != "":
		return false
	_pay(Catalog.MOUNTS[id])
	_gain_kit(id, 1)
	return true


func _gain_kit(id: String, level: int) -> void:
	var kit := "%s/%d" % [id, level]
	kits[kit] = kits.get(kit, 0) + 1


## 背包里这种挂件级别最高的一件，没有返回空。
func best_kit(id: String) -> String:
	var best := ""
	for kit in kits:
		if kit.get_slice("/", 0) == id and (best == "" or int(kit.get_slice("/", 1)) > int(best.get_slice("/", 1))):
			best = kit
	return best


## 这种挂件现在能装在哪些位置上。
func open_slots(id: String) -> Array[String]:
	return slots().filter(func(slot: String) -> bool:
		return not mounted.has(slot) and Catalog.slot_kind(slot) in Catalog.MOUNTS[id]["fits"])


## 背包里的一件为什么装不到这个位置上。slot 空着就只问还有没有地方装。
func fit_problem(kit: String, slot := "") -> String:
	var id := kit.get_slice("/", 0)
	if kits.get(kit, 0) == 0:
		return "背包里没有"
	if open_slots(id).is_empty():
		return "没有空位，先拆下一件"
	if slot != "" and not slot in open_slots(id):
		return "这儿装不了"
	return _power_problem(Catalog.MOUNTS[id])


## 从背包里拿一件装到选好的位置上。
func fit(kit: String, slot: String) -> bool:
	if slot == "" or fit_problem(kit, slot) != "":
		return false
	_take_one(kits, kit)
	mounted[slot] = kit.get_slice("/", 0)
	if Catalog.is_gun(mounted[slot]):
		gun_levels[slot] = int(kit.get_slice("/", 1))
	return true


# ---- 炮台 ----

## 升下一级的造价，满级是空的。
func gun_cost(slot: String) -> Dictionary:
	return _gun_price(mounted[slot], gun_levels[slot])


static func _gun_price(id: String, level: int) -> Dictionary:
	if level > Catalog.GUN_COSTS.size():
		return {}
	var cost := {}
	var base: Dictionary = Catalog.MOUNTS[id]["cost"]
	for material: String in base:
		cost[material] = ceili(base[material] * Catalog.GUN_COSTS[level - 1])
	return cost


func gun_problem(slot: String) -> String:
	var cost := gun_cost(slot)
	if cost.is_empty():
		return "已满级"
	if gun_levels[slot] >= level_info()["guns"]:
		return _needs_car(Catalog.CAR_LEVELS.find_custom(func(info: Dictionary) -> bool: return info["guns"] > gun_levels[slot]) + 1)
	return cost_problem(cost)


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
	_pack_mount(slot)
	return true


## 拆下来收进背包，炮台升过的级都还在。
func _pack_mount(slot: String) -> void:
	_gain_kit(mounted[slot], gun_levels.get(slot, 1))
	mounted.erase(slot)
	gun_levels.erase(slot)


## 这种挂件装在哪些位置上。
func slots_with(id: String) -> Array[String]:
	return slots().filter(func(slot: String) -> bool: return mounted.get(slot, "") == id)


# ---- 车内摆放 ----

## 车里有没有这样东西。
func has(id: String) -> bool:
	return placed.any(func(item: Placement) -> bool: return item.id == id)


## 只看造不造得起，不看位置。
func craft_problem(id: String) -> String:
	if Catalog.is_found_item(id):
		return "这是人家送的，造不了" if Catalog.FACILITIES[id].has("gift") else "这是捡来的，造不了"
	if Catalog.is_machine(id) and owns(id):
		return "已经有一台了，在“工坊”里升级" if has(id) else "已经有一台了，在背包里"
	return _build_problem(Catalog.FACILITIES[id])


## 做一件摆设，放进背包。
func craft(id: String) -> bool:
	if craft_problem(id) != "":
		return false
	_pay(Catalog.FACILITIES[id])
	gain_found(id)
	return true


## 背包里有没有、带不带得动，不看位置。
func carry_problem(id: String) -> String:
	return _power_problem(Catalog.FACILITIES[id]) if found.get(id, 0) > 0 else "背包里没有"


## 差这么一点点不计较。
const _EDGE := 0.02


## 只看位置。skip 里的编号当作不存在，搬动时把自己和上面摆的东西放进去。
func place_problem(id: String, at: Vector3, turn: float, skip := {}, storey := 0, slack := Placement.SLACK) -> String:
	var item := Placement.new(id, at, turn, storey)
	if not storey in rooms():
		return "还没有这一层"
	var space := room(storey)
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
		if not skip.has(i) and placed[i].overlaps(item, slack):
			return "和%s撞上了" % Catalog.FACILITIES[placed[i].id]["name"]
	return ""


func _sticks_out(item: Placement) -> bool:
	var reach := item.extents()
	var own := item.box()
	return not room(item.storey).grow(_EDGE).encloses(AABB(item.at + Vector3(reach.position.x, own.position.y, reach.position.y),
		Vector3(reach.size.x, own.size.y, reach.size.y)))


## 挂在哪面墙上：left、right、back，没贴着墙返回空。
func wall_of(item: Placement) -> String:
	var space := room(item.storey)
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


## 从背包里拿一件摆进车里。
func place(id: String, at: Vector3, turn: float, storey := 0) -> bool:
	if carry_problem(id) != "" or place_problem(id, at, turn, {}, storey) != "":
		return false
	_take_one(found, id)
	placed.append(Placement.new(id, at, turn, storey))
	return true


## 在同一层里搬动一件，台面上的小东西跟着走。
func move(index: int, at: Vector3, turn: float) -> bool:
	if move_problem(index, at, turn) != "":
		return false
	var item := placed[index]
	var target := Placement.new(item.id, at, turn)
	var change := target.pose() * item.pose().affine_inverse()
	for i in riders(index):
		# 和搬之前核对时一样精确到毫米，不然刚好挨着的会差一点点变成撞上。
		placed[i].at = (change * placed[i].at).snappedf(0.001)
		placed[i].turn = fposmod(placed[i].turn + turn - item.turn, 360.0)
	item.at = target.at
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
	return _removal_problem(Catalog.FACILITIES[placed[index].id])


## 收回背包，台面上的小东西一起收。
func remove(index: int) -> bool:
	if remove_problem(index) != "":
		return false
	var gone := riders(index)
	gone.append(index)
	gone.sort()
	gone.reverse()
	for i in gone:
		gain_found(placed.pop_at(i).id)
	return true


## 推荐一个放得下的位置，找不到就放在车厢中间，交给玩家自己挪。
func suggest(id: String, storey := 0) -> Placement:
	for spot in _candidates(id, storey):
		# 推荐的地方不挤到头，不然夹在中间的收音机走不到跟前。
		if place_problem(spot.id, spot.at, spot.turn, {}, storey, 0.0299) == "":
			spot.storey = storey
			return spot
	var space := room(storey)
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
	for storey in rooms():
		var spot := suggest(id, storey)
		if place_problem(id, spot.at, spot.turn, {}, storey) == "":
			return spot
	return suggest(id)


## 按“好看又不挡路”的顺序列出可以试的位置。
func _candidates(id: String, storey: int) -> Array[Placement]:
	var result: Array[Placement] = []
	var space := room(storey)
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
	return {"car_level": car_level, "kept": [kept_rows, kept_storeys], "fitted": fitted.keys(), "lit": lit.keys(), "welded": welded.to_array(), "materials": materials, "found": found, "levels": levels, "paint": paint,
		"wallpaper": wallpaper, "flooring": flooring, "invested": invested, "hitched": hitched,
		"mounted": mounted, "guns": gun_levels, "placed": items, "kits": kits, "homestead": homestead.to_dict(), "camp": camp.to_dict()}


## JSON 里的数字都是小数，这里转回整数。认不出的编号跳过；
## 放不下的东西收回背包，不让一条坏数据毁掉整个存档。
static func from_dict(data: Dictionary) -> CarBuild:
	var build := CarBuild.new()
	build.placed.clear()
	for id: Variant in data.get("fitted") if data.get("fitted") is Array else []:
		if Tech.CAR_PARTS.has(str(id)):
			build.fitted[str(id)] = true
	for id: Variant in data.get("lit") if data.get("lit") is Array else []:
		if Tech.NODES.has(str(id)):
			build.lit[str(id)] = true
	if data.has("car_level"):
		build.car_level = clampi(int(data["car_level"]), 0, Catalog.CAR_LEVELS.size())
		var kept: Variant = data.get("kept")
		if kept is Array and kept.size() == 2:
			build.kept_rows = clampi(int(kept[0]), 0, 14)
			build.kept_storeys = clampi(int(kept[1]), 0, 3)
	else:
		Garage.read_old(build, data)
	for material in Catalog.MATERIALS:
		build.materials[material] = maxi(0, int(_section(data, "materials").get(material, 0)))
	for track in Catalog.TRACKS:
		build.levels[track] = clampi(int(_section(data, "levels").get(track, 0)),
			0, Catalog.TRACKS[track]["levels"].size())
	build.hitched = data.get("hitched", true) == true
	build._update_shell()
	build.welded.from_array(data.get("welded"))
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
	if not data.has("car_level"):
		Garage.refund_old(build, data)

	var stock := _section(data, "found")
	for id: String in stock:
		if Catalog.FACILITIES.has(id) and int(stock[id]) > 0:
			build.found[id] = int(stock[id])
	var spare := _section(data, "kits")
	for kit: String in spare:
		var kind := kit.get_slice("/", 0)
		if Catalog.MOUNTS.has(kind) and int(spare[kit]) > 0:
			build.kits["%s/%d" % [kind, clampi(int(kit.get_slice("/", 1)), 1, Catalog.GUN_POWER.size() if Catalog.is_gun(kind) else 1)]] = int(spare[kit])
	build.homestead.load_dict(data.get("homestead"), build.lit)
	build.camp.load_dict(data.get("camp"), build.levels)
	build.mounted.clear()
	build.gun_levels.clear()
	var fitted := _section(data, "mounted")
	for slot in build.slots():
		var id: String = str(fitted.get(slot, ""))
		if Catalog.MOUNTS.has(id) and Catalog.slot_kind(slot) in Catalog.MOUNTS[id]["fits"]:
			build.mounted[slot] = id
			if Catalog.is_gun(id):
				build.gun_levels[slot] = clampi(int(_section(data, "guns").get(slot, 1)), 1, Catalog.GUN_POWER.size())
	var items: Variant = data.get("placed")
	var fresh: Array[Placement] = []
	for item: Variant in items if items is Array else []:
		if not item is Dictionary or not Catalog.FACILITIES.has(str(item.get("id"))):
			continue
		var id := str(item["id"])
		var at: Variant = item.get("at")
		if not at is Array or at.size() != 3:
			continue
		var spot := Placement.new(id, Vector3(float(at[0]), float(at[1]), float(at[2])), float(item.get("turn", 0)),
			int(item.get("storey", 0)))
		if not spot.storey in build.rooms():
			spot.storey = build.storeys() - 1
		spot.off = item.get("off", false) == true
		if spot.on() == "ceiling":
			spot.at.y = build.room(spot.storey).size.y
		fresh.append(spot)
	# 台面上的小东西等家具都放好了再放，最后恢复原来的顺序。
	for small: bool in [false, true]:
		for spot in fresh:
			if (spot.on() == "small") != small:
				continue
			if build.place_problem(spot.id, spot.at, spot.turn, {}, spot.storey) == "":
				build.placed.append(spot)
			else:
				build.gain_found(spot.id)
	build.placed.sort_custom(func(a: Placement, b: Placement) -> bool: return fresh.find(a) < fresh.find(b))
	build.on_tech()
	return build


static func _section(data: Dictionary, key: String) -> Dictionary:
	var value: Variant = data.get(key)
	return value if value is Dictionary else {}


# ---- 内部 ----

func _update_shell() -> void:
	welded.base = Catalog.body_boxes(body, rows(), storeys())


## 车厢变长变高以后，焊在车尾和车顶上的部件、靠着后墙的家具都跟着挪。
func _stretch(shift: float, old_length: float, old_shell: Array[AABB]) -> void:
	var old_back := old_shell[0].end.z
	var old_top := old_shell[-1].end.y
	var rise := welded.base[-1].end.y - old_top
	for piece in welded.pieces:
		if piece.pose.origin.z > old_back - 0.05:
			piece.pose.origin.z += shift
		if piece.pose.origin.y > old_top - 0.05:
			piece.pose.origin.y += rise
	var moving := {}
	for i in placed.size():
		if placed[i].storey < WAGON and placed[i].on() != "small" and placed[i].at.z + placed[i].extents().end.y > old_length - 0.03:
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
	if info.has("where"):
		return info["where"]
	if car_level < info.get("car", 0):
		return _needs_car(info["car"])
	if info.has("flag") and not flags.has(info["flag"]):
		return "还缺%s：%s" % [Catalog.FINDS[info["flag"]]["name"], Catalog.FINDS[info["flag"]]["where"]]
	for key: String in ["tech", "also"]:
		if info.has(key) and not lit.has(info[key]):
			return "先在“成长”里点亮“%s”" % Tech.title(info[key])
	if info.get("project", false):
		var left := project_left(project, info)
		return "" if left.is_empty() else "还差" + Catalog.describe(left)
	var short := cost_problem(info.get("cost", {}))
	if short != "":
		return short
	return ""


## 做的时候不看电，摆上去、装上去的时候才看。
func _power_problem(info: Dictionary) -> String:
	return "供电不够，先装电瓶组或太阳能板" if power_used() - mini(0, info.get("power", 0)) > power_supply() else ""


static func _needs_car(level: int) -> String:
	return "车辆 %d 级（%s）解锁" % [level, Catalog.CAR_LEVELS[level - 1]["name"]]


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
