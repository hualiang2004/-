class_name GameState
extends RefCounted
## 整局游戏需要存档的一切：车、部件、武器、身体状态、任务和每个区域拆过什么。不碰画面。

const MAX_WEAPONS := 8
const TRIP_FUEL := 15
const TRIP_FOOD := 20
const SERUM_DOSE := 100.0
const TURN_AT := 100.0
const MEDKIT_HEAL := 50.0
const FOOD_VALUE := 30.0
## 背包能背几件垃圾，走到车边会自动倒进后备箱。
const BAG_SIZE := 14
## 关掉游戏后，工坊最多替你干多久。
const MAX_AWAY := 4.0 * 3600.0
## 每过一夜，拆过的东西有多少会重新出现。
const REGROW := 0.4

## 不用拼装就能做的补给。
const RECIPES: Dictionary[String, Dictionary] = {
	"ammo": {"name": "弹药 ×15", "note": "枪和机枪塔用", "gives": 15, "cost": {"scrap": 5, "parts": 1}},
	"medkit": {"name": "急救包", "note": "恢复 50 点生命", "gives": 1, "cost": {"cloth": 8, "glass": 3}},
	"serum": {"name": "血清", "note": "清除感染；变成丧尸后也能变回来", "gives": 1,
		"cost": {"glass": 10, "electronics": 4, "cloth": 6}},
	"fuel": {"name": "土制燃油 ×10", "note": "开去下一个区域用", "gives": 10, "cost": {"wood": 10, "scrap": 2}},
	"repair": {"name": "修车", "note": "车体耐久 +40", "gives": 40, "cost": {"scrap": 6}},
}

var build := CarBuild.new()
var factory := Factory.new(build)
## 背在身上的垃圾，物件编号。
var bag: Array[String] = []
## 车停在区域里的位置和朝向。
var car_pose := Transform3D.IDENTITY
## 当前区域的平面图，开在路上时是 null。不存档。
var plan: ZonePlan
## 上次存档的时刻，读档时用来补上离开这段时间的产出。
var saved_at := 0.0
var parts: Dictionary[String, int] = {}
var weapons: Array[Weapon] = []
var equipped := -1
## 装到炮塔上的武器，-1 用自带的机枪。
var turret_weapon := -1

var health := 100.0
var food := 80.0
var infection := 0.0
var is_zombie := false
var fuel := 30.0
var car_health := 100.0
var supplies: Dictionary[String, int] = {"food": 1, "medkit": 1, "serum": 0, "ammo": 20}

var zone := 0
var step := 0
var flags: Dictionary[String, bool] = {}
var nights := 0
var kills := 0
var salvaged := 0
## 这次停车以后守过夜了没有，守过才能开走。
var rested := false
## 每个区域拆掉的物件编号。
var taken: Array[Dictionary] = [{}, {}, {}, {}]


func _init() -> void:
	# 开局手里有一根水管，不至于赤手空拳。
	var weapon := Weapon.new()
	weapon.add("pipe")
	weapons.append(weapon)
	equipped = 0
	car_health = build.durability()


func weapon() -> Weapon:
	if is_zombie or equipped < 0 or equipped >= weapons.size():
		return Weapon.fists()
	return weapons[equipped]


## 装到炮塔上的武器，没有就是 null。
func turret_gun() -> Weapon:
	return weapons[turret_weapon] if turret_weapon >= 0 and turret_weapon < weapons.size() else null


## 换到下一把武器。
func next_weapon() -> void:
	if not weapons.is_empty():
		equipped = (equipped + 1) % weapons.size()


## 把一把武器拆回部件。
func scrap_weapon(index: int) -> void:
	for id in weapons[index].ids:
		gain_part(id)
	_forget_weapon(index)


## 没拼东西的空武器不留着。
func drop_empty_weapons() -> void:
	for i in range(weapons.size() - 1, -1, -1):
		if weapons[i].is_empty():
			_forget_weapon(i)


func _forget_weapon(index: int) -> void:
	weapons.remove_at(index)
	if turret_weapon == index:
		turret_weapon = -1
	elif turret_weapon > index:
		turret_weapon -= 1
	if equipped >= index:
		equipped = maxi(equipped - 1, 0 if not weapons.is_empty() else -1)


## 换车身，拆下来的部件放回包里。
func change_body(id: String) -> void:
	var ratio := car_health / maxf(1.0, build.durability())
	for part in build.change_body(id):
		gain_part(part)
	car_health = maxf(1.0, build.durability() * ratio)
	fuel = minf(fuel, build.tank())


## 测试包里的“测试加料”。
func gift() -> void:
	for material in Catalog.MATERIALS:
		build.materials[material] = build.storage()
	factory.gain_experience(60)
	for id in Catalog.FACILITIES:
		if Catalog.is_found_item(id) and build.found.get(id, 0) == 0:
			build.gain_found(id)
	for id in Components.ALL:
		parts[id] = maxi(parts.get(id, 0), 2)


func max_health() -> float:
	var base := 160.0 if is_zombie else 100.0
	return base * (0.5 if food <= 0.0 else 1.0)


func melee_damage() -> float:
	return 34.0 if is_zombie else weapon().melee_damage()


func swing_seconds() -> float:
	return 0.42 if is_zombie else weapon().swing_seconds()


## 拆东西的速度倍数：手里的家伙越趁手越快，丧尸力气大。
func salvage_speed() -> float:
	return 1.8 if is_zombie else weapon().break_speed()


# ---- 拆东西 ----

## 背包满了就先别拆，免得垃圾白白丢掉。
func bag_problem(prop: String) -> String:
	if Props.ALL[prop]["cost"].is_empty() or bag.size() < BAG_SIZE:
		return ""
	return "背包满了，回车边倒进后备箱"


## 拆掉一件物件，返回 {junk, comps, supplies, found}。剩下的壳是垃圾，
## 放进背包，in_car 时直接放进后备箱；junk 表示有没有带上垃圾。
func salvage(prop: String, loot_seed: int, hidden := "", in_car := false) -> Dictionary:
	salvaged += 1
	var junk: bool = not Props.ALL[prop]["cost"].is_empty()
	if junk and in_car:
		junk = factory.store(prop)
	elif junk:
		bag.append(prop)
	var result := {
		"junk": junk,
		"comps": Props.components(prop, loot_seed, build.extra_salvage()),
		"supplies": Props.supplies(prop, loot_seed),
		"found": hidden,
	}
	for id: String in result["comps"]:
		gain_part(id)
	gain_supplies(result["supplies"])
	if hidden != "":
		build.gain_found(hidden)
	return result


## 把背包倒进后备箱，返回倒进去的垃圾。
func unload() -> Array[String]:
	var moved: Array[String] = []
	while not bag.is_empty() and factory.store(bag[0]):
		moved.append(bag.pop_front())
	return moved


func gain_part(id: String, count := 1) -> void:
	parts[id] = parts.get(id, 0) + count


func use_part(id: String) -> bool:
	if parts.get(id, 0) <= 0:
		return false
	parts[id] -= 1
	if parts[id] == 0:
		parts.erase(id)
	return true


func gain_supplies(amounts: Dictionary) -> void:
	for kind: String in amounts:
		if kind == "fuel":
			fuel = minf(build.tank(), fuel + amounts[kind])
		else:
			supplies[kind] = supplies.get(kind, 0) + amounts[kind]


static func describe_supplies(amounts: Dictionary) -> String:
	var texts: Array[String] = []
	for kind: String in amounts:
		texts.append("%s %d" % [Props.SUPPLIES[kind], amounts[kind]])
	return "、".join(texts)


# ---- 做补给 ----

func recipe_problem(id: String) -> String:
	if id == "repair" and car_health >= build.durability():
		return "车没有损坏"
	if id == "fuel" and fuel >= build.tank():
		return "油箱满了"
	return build.cost_problem(RECIPES[id]["cost"])


func make(id: String) -> bool:
	if recipe_problem(id) != "":
		return false
	build.pay(RECIPES[id]["cost"])
	var gives: int = RECIPES[id]["gives"]
	if id == "repair":
		car_health = minf(build.durability(), car_health + gives)
	else:
		gain_supplies({id: gives})
	return true


# ---- 身体 ----

## 受到攻击。丧尸咬伤会增加感染。
func hurt(damage: float, bite: float) -> void:
	health = maxf(0.0, health - damage)
	if not is_zombie:
		infection = minf(TURN_AT, infection + bite)


func must_choose() -> bool:
	return not is_zombie and infection >= TURN_AT


func use_serum() -> bool:
	if supplies["serum"] <= 0 or infection <= 0.0 and not is_zombie:
		return false
	supplies["serum"] -= 1
	infection = 0.0
	is_zombie = false
	health = minf(health, max_health())
	return true


func turn_into_zombie() -> void:
	is_zombie = true
	infection = TURN_AT
	health = max_health()


## 先用急救包；丧尸不能用急救包，吃东西回血。
func heal() -> bool:
	if health >= max_health():
		return false
	if not is_zombie and supplies["medkit"] > 0:
		supplies["medkit"] -= 1
		health = minf(max_health(), health + MEDKIT_HEAL)
		return true
	return is_zombie and eat()


func eat() -> bool:
	if supplies["food"] <= 0 or food >= 100.0 and health >= max_health():
		return false
	supplies["food"] -= 1
	food = minf(100.0, food + FOOD_VALUE)
	health = minf(max_health(), health + (30.0 if is_zombie else 10.0))
	return true


# ---- 出车和过夜 ----

## 出发。油不够也能开到，但会伤车。
func start_trip() -> void:
	if fuel < TRIP_FUEL:
		car_health = maxf(10.0, car_health - 20.0)
	fuel = maxf(0.0, fuel - TRIP_FUEL)
	rested = false
	car_pose = Transform3D.IDENTITY


## 守到天亮：吃饭、睡觉、修车。返回给玩家看的几行字。
func finish_night() -> Array[String]:
	var lines: Array[String] = []
	nights += 1
	rested = true
	food = maxf(0.0, food - TRIP_FOOD)
	if _regrow() > 0:
		lines.append("夜里的风又吹来一些废品")
	var kitchen := _has("kitchen") or _has("water")
	var grown := (1 if _has("planter") else 0) + (1 if _has("fridge") else 0)
	if grown > 0:
		supplies["food"] += grown
		lines.append("种植箱和冰箱给了 %d 份食物" % grown)
	if kitchen:
		food = minf(100.0, food + 12.0)
		lines.append("热水热饭，饱食 +12")
	var rest := 60.0 if _has("bed") else 25.0
	health = minf(max_health(), health + rest)
	lines.append("%s，生命 +%d" % ["在床上睡了一觉" if _has("bed") else "在座位上将就一夜", int(rest)])
	if not is_zombie and infection > 0.0 and _has("bed"):
		infection = maxf(0.0, infection - 20.0)
		lines.append("好好休息，感染 -20")
	if flags.has("can_joined"):
		car_health = minf(build.durability(), car_health + 60.0)
		lines.append("阿灿修了车，耐久 +60")
	return lines


## 夜里有几波，每波几只。越往后越难，随车的级别变强。
func night_waves() -> Array[int]:
	var strength := 4 + mini(nights, 8) * 5 / 2 + (2 if build.body == "fire" else 0)
	if flags.has("synth") and not flags.has("vaccine"):
		return [strength + 1, strength + 2, strength + 3, strength + 4, strength + 6]
	return [strength, strength + 1, strength + 3]


func _has(id: String) -> bool:
	return build.has(id)


## 每个区域都有一部分东西重新出现，藏着装饰的不会再来。返回一共几件。
func _regrow() -> int:
	var count := 0
	for index in taken.size():
		if taken[index].is_empty():
			continue
		var spots := ZonePlan.new(index).spots
		for id: int in taken[index].keys():
			if id < spots.size() and spots[id].hidden == "" and hash([nights, index, id]) % 100 < REGROW * 100.0:
				taken[index].erase(id)
				count += 1
	return count


# ---- 存档 ----

func to_dict() -> Dictionary:
	return {
		"car": build.to_dict(), "parts": parts,
		"weapons": weapons.map(func(item: Weapon) -> Dictionary: return item.to_dict()),
		"equipped": equipped, "turret": turret_weapon,
		"health": health, "food": food, "infection": infection, "zombie": is_zombie,
		"fuel": fuel, "car_health": car_health, "supplies": supplies,
		"factory": factory.to_dict(), "bag": bag, "saved_at": Time.get_unix_time_from_system(),
		"car_at": [car_pose.origin.x, car_pose.origin.z, car_pose.basis.get_euler().y],
		"zone": zone, "step": Quests.STEPS[step]["id"], "flags": flags.keys(), "nights": nights, "kills": kills,
		"salvaged": salvaged, "rested": rested,
		"taken": taken.map(func(ids: Dictionary) -> Array: return ids.keys()),
	}


## JSON 里的数字都是小数，这里转回整数；缺的、坏的内容用初始值。
static func from_dict(data: Dictionary) -> GameState:
	var state := GameState.new()
	if data.is_empty():
		return state
	var saved_car: Variant = data.get("car")
	state.build = CarBuild.from_dict(saved_car if saved_car is Dictionary else {})
	for id in state.build.loose:
		state.gain_part(id)
	state.build.loose.clear()
	state.factory = Factory.new(state.build)
	var saved_factory: Variant = data.get("factory")
	if saved_factory is Dictionary:
		state.factory.load_dict(saved_factory)
	for prop: Variant in _list(data, "bag"):
		if Props.ALL.has(str(prop)):
			state.bag.append(str(prop))
	var at := _list(data, "car_at")
	if at.size() == 3:
		state.car_pose = Transform3D(Basis(Vector3.UP, float(at[2])), Vector3(float(at[0]), 0, float(at[1])))
	var pockets: Variant = data.get("parts")
	if pockets is Dictionary:
		for id: String in pockets:
			if Components.ALL.has(id) and int(pockets[id]) > 0:
				state.gain_part(id, int(pockets[id]))
	state.weapons.clear()
	for item: Variant in _list(data, "weapons"):
		var weapon := Weapon.new()
		for id in weapon.load_data(item):
			state.gain_part(id)
		if not weapon.is_empty() and state.weapons.size() < MAX_WEAPONS:
			state.weapons.append(weapon)
	state.equipped = clampi(int(data.get("equipped", -1)), -1, state.weapons.size() - 1)
	state.turret_weapon = clampi(int(data.get("turret", -1)), -1, state.weapons.size() - 1)
	state.is_zombie = data.get("zombie", false) == true
	state.food = clampf(float(data.get("food", 80)), 0, 100)
	state.health = clampf(float(data.get("health", 100)), 1, state.max_health())
	state.infection = clampf(float(data.get("infection", 0)), 0, 100)
	state.fuel = clampf(float(data.get("fuel", 30)), 0, state.build.tank())
	state.car_health = clampf(float(data.get("car_health", 100)), 1, state.build.durability())
	var stock: Variant = data.get("supplies")
	if stock is Dictionary:
		for kind in state.supplies:
			state.supplies[kind] = maxi(0, int(stock.get(kind, 0)))
	state.zone = clampi(int(data.get("zone", 0)), 0, state.taken.size() - 1)
	state.saved_at = float(data.get("saved_at", 0.0))
	state.step = Quests.load_step(data.get("step"))
	for flag: Variant in _list(data, "flags"):
		state.flags[str(flag)] = true
	state.nights = maxi(0, int(data.get("nights", 0)))
	state.kills = maxi(0, int(data.get("kills", 0)))
	state.salvaged = maxi(0, int(data.get("salvaged", 0)))
	state.rested = data.get("rested", false) == true
	var saved := _list(data, "taken")
	for i in mini(saved.size(), state.taken.size()):
		for id: Variant in saved[i] if saved[i] is Array else []:
			state.taken[i][int(id)] = true
	return state


static func _list(data: Dictionary, key: String) -> Array:
	var value: Variant = data.get(key)
	return value if value is Array else []
