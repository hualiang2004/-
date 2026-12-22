class_name GameState
extends RefCounted
## 整局游戏需要存档的一切：车、部件、武器、身体状态、任务和每个区域拆过什么。不碰画面。

const MAX_WEAPONS := 8
const TRIP_FUEL := 15
## 一整天（白天加夜里）要吃掉多少饱食。
const DAY_FOOD := 26.0
const SERUM_DOSE := 100.0
const TURN_AT := 100.0
const MEDKIT_HEAL := 50.0
const FOOD_VALUE := 30.0
## 背包能背几件垃圾，走到车边会自动倒进后备箱。
const BAG_SIZE := 14
## 修一次车，每片护栏顺带补多少。
const FENCE_MEND := 80.0
## 关掉游戏后，工坊最多替你干多久。
const MAX_AWAY := 4.0 * 3600.0
## 炉子一次最少、最多自动放几件部件。
const FORGE_PARTS := Vector2i(3, 6)
## 每过一夜，拆过的东西有多少会重新出现。
const REGROW := 0.4

## 不用拼装就能做的补给。
const RECIPES: Dictionary[String, Dictionary] = {
	"ammo": {"name": "弹药 ×15", "note": "枪和车上的炮台都要用", "gives": 15, "cost": {"scrap": 5, "parts": 1}},
	"medkit": {"name": "急救包", "note": "恢复 50 点生命", "gives": 1, "cost": {"cloth": 8, "glass": 3}},
	"serum": {"name": "血清", "note": "清除感染；变成丧尸后也能变回来", "gives": 1,
		"cost": {"glass": 10, "electronics": 4, "cloth": 6}},
	"fuel": {"name": "土制燃油 ×10", "note": "开去下一个区域用", "gives": 10, "cost": {"wood": 10, "scrap": 2}},
	"repair": {"name": "修车", "note": "车体耐久 +40，每片护栏也补 80", "gives": 40, "cost": {"scrap": 6}},
}

var build := CarBuild.new()
var factory := Factory.new(build)
var hero := Hero.new()
var clock := DayClock.new()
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
## 装到炮台上的武器，-1 用自带的机枪。
var turret_weapon := -1

var health := 100.0
var food := 80.0
var infection := 0.0
var is_zombie := false
var fuel := 30.0
var car_health := 100.0
var supplies: Dictionary[String, int] = {"food": 1, "medkit": 1, "serum": 0, "ammo": 40}
## 车外营地展开着。
var camp_out := false
## 被啃过的护栏还剩多少：第几片 -> 耐久，没写的是完好的。
var fence: Dictionary[int, float] = {}

var zone := 0
var step := 0
var flags: Dictionary[String, bool] = {}
var nights := 0
## 连着几夜没守住。下一夜来的丧尸会少一些，免得越输越起不来。
var beaten := 0
var kills := 0
var salvaged := 0
## 今晚的尸潮来过几波。
var waves_done := 0
## 今晚守着合成机，撑到天亮疫苗就好了。
var siege := false
## 每个区域拆掉的物件编号。
var taken: Array[Dictionary] = []

var _random := RandomNumberGenerator.new()


func _init() -> void:
	for zone_info in ZonePlan.ZONES:
		taken.append({})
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


## 装到炮台上的武器，没有就是 null。
func turret_gun() -> Weapon:
	return weapons[turret_weapon] if turret_weapon >= 0 and turret_weapon < weapons.size() else null


## 换到下一把武器。
func next_weapon() -> void:
	if not weapons.is_empty():
		equipped = (equipped + 1) % weapons.size()


## 把一把武器拆掉，随机收回一半部件。返回收回了什么。
func scrap_weapon(index: int) -> Array[String]:
	var pool := weapons[index].ids.duplicate()
	var got: Array[String] = []
	while got.size() < ceili(weapons[index].ids.size() * 0.5):
		got.append(pool.pop_at(_random.randi_range(0, pool.size() - 1)))
		gain_part(got[-1])
	_forget_weapon(index)
	return got


## 合成的运气：人物属性加上工作台。
func forge_luck() -> float:
	return hero.bonus("luck") + (0.25 if build.has("workbench") else 0.0)


## 随机合成一把武器。chosen 是玩家自己丢进炉子的，会从包里扣掉；空的就从包里随便抓几件。
## 部件不够或者武器架满了返回 null。
func synthesize(chosen: Array[String] = []) -> Weapon:
	if synthesize_problem(chosen) != "":
		return null
	var made := Weapon.new()
	for id in chosen:
		if use_part(id):
			made.add(id)
	if chosen.is_empty():
		for i in mini(part_count(), _random.randi_range(FORGE_PARTS.x, FORGE_PARTS.y)):
			var id: String = parts.keys()[_random.randi_range(0, parts.size() - 1)]
			use_part(id)
			made.add(id)
	made.roll(forge_luck(), _random)
	weapons.append(made)
	return made


func synthesize_problem(chosen: Array[String] = []) -> String:
	if weapons.size() >= MAX_WEAPONS:
		return "武器架满了，先拆掉一把"
	if chosen.is_empty() and part_count() < FORGE_PARTS.x:
		return "至少要 %d 件部件，去外面拆点东西" % FORGE_PARTS.x
	return ""


func part_count() -> int:
	return parts.values().reduce(func(total: int, count: int) -> int: return total + count, 0)


func strengthen_problem(index: int) -> String:
	var price := weapons[index].upgrade_cost()
	if price.is_empty():
		return "已经强化到顶"
	var short: int = price[1] - hero.crystals[price[0]]
	return "" if short <= 0 else "还缺%s %d 颗，打丧尸会掉" % [Hero.CRYSTALS[price[0]]["name"], short]


## 用晶体强化一把武器，有机会连品质一起升。返回品质升了没有。
func strengthen(index: int) -> bool:
	if strengthen_problem(index) != "":
		return false
	var price := weapons[index].upgrade_cost()
	hero.crystals[price[0]] -= price[1]
	return weapons[index].upgrade(forge_luck(), _random)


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
	_fill_up()
	factory.gain_experience(60)
	for id in Catalog.FACILITIES:
		if Catalog.is_found_item(id) and build.found.get(id, 0) == 0:
			build.gain_found(id)
	for id in Components.ALL:
		parts[id] = maxi(parts.get(id, 0), 2)
	for project in ["van", "fire"]:
		build.invest("body:" + project, Catalog.BODIES[project], parts)
	_fill_up()
	for tier in Hero.TIERS:
		hero.crystals[tier] += 10


func _fill_up() -> void:
	for material in Catalog.MATERIALS:
		build.materials[material] = maxi(build.materials[material], build.storage())


func max_health() -> float:
	var base := (160.0 if is_zombie else 100.0) + hero.bonus("body")
	return base * (0.5 if food <= 0.0 else 1.0)


func melee_damage() -> float:
	return (40.0 if is_zombie else weapon().melee_damage()) * (1.0 + hero.bonus("power"))


## 枪的伤害倍数，车顶的炮台不算人的枪法。
func gun_power() -> float:
	return 1.0 + hero.bonus("aim")


func swing_seconds() -> float:
	return (0.42 if is_zombie else weapon().swing_seconds()) / (1.0 + hero.bonus("speed"))


## 拆东西的速度倍数：手里的家伙越趁手越快，丧尸力气大。
func salvage_speed() -> float:
	return (1.8 if is_zombie else weapon().break_speed()) * (1.0 + hero.bonus("power"))


func gain_crystal(tier: String) -> void:
	hero.crystals[tier] += 1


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


## 从背包里丢掉一件垃圾。
func drop_junk(prop: String) -> void:
	bag.erase(prop)


## 部件用不上时敲碎成材料。返回得到了什么。
func crush_part(id: String) -> Dictionary:
	if not use_part(id):
		return {}
	var info := Components.ALL[id]
	var kind: String = "electronics" if info.has("shock") else ("wood" if id in ["plank", "table_leg", "cabinet_door"] else ("plastic" if info["weight"] < 0.8 else "scrap"))
	var made := {kind: maxi(1, roundi(info["weight"]))}
	build.gain(made)
	return made


## 把背包里的一种垃圾存进后备箱，装不下的留在背包。返回存了几件。
func store_junk(prop: String) -> int:
	var moved := 0
	while bag.has(prop) and factory.store(prop):
		bag.erase(prop)
		moved += 1
	return moved


## 从后备箱拿回背包，背不下的留在车上。返回拿了几件。
func take_back(prop: String) -> int:
	var moved := 0
	while factory.trunk.has(prop) and bag.size() < BAG_SIZE:
		factory.throw_away(prop)
		bag.append(prop)
		moved += 1
	return moved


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
	if id == "repair" and car_health >= build.durability() and fence.is_empty():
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
		mend_fence(FENCE_MEND)
	else:
		gain_supplies({id: gives})
	return true


## 每片护栏补一点，补满的从名单里去掉。
func mend_fence(amount: float) -> void:
	for index: int in fence.keys():
		fence[index] += amount
		if fence[index] >= build.camp_value("fence", "health"):
			fence.erase(index)


# ---- 身体 ----

## 受到攻击。丧尸咬伤会增加感染。
func hurt(damage: float, bite: float) -> void:
	health = maxf(0.0, health - damage)
	if not is_zombie:
		infection = minf(TURN_AT, infection + bite * maxf(0.2, 1.0 - hero.bonus("will")))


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
	siege = false
	camp_out = false
	car_pose = Transform3D.IDENTITY


## 时间往前走：肚子会饿。天黑或者天亮的那一刻返回 dusk、dawn。
func pass_time(delta: float) -> String:
	food = maxf(0.0, food - delta * DAY_FOOD / (DayClock.DAY_SECONDS + DayClock.NIGHT_SECONDS))
	health = minf(health, max_health())
	var turned := clock.tick(delta)
	if turned == "dusk":
		waves_done = 0
		siege = flags.has("synth") and not flags.has("vaccine") and zone == Quests.LAB_ZONE
	return turned


## 撑到了天亮。in_car 是人在车里，能睡个好觉。返回给玩家看的几行字。
func finish_night(in_car := true) -> Array[String]:
	var lines: Array[String] = []
	nights += 1
	beaten = 0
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
	if in_car:
		var rest := 60.0 if _has("bed") else 25.0
		health = minf(max_health(), health + rest)
		lines.append("%s，生命 +%d" % ["在床上打了个盹" if _has("bed") else "在座位上将就一夜", int(rest)])
	if in_car and not is_zombie and infection > 0.0 and _has("bed"):
		infection = maxf(0.0, infection - 20.0)
		lines.append("好好休息，感染 -20")
	if not fence.is_empty():
		fence.clear()
		lines.append("趁天亮把护栏修好了")
	if flags.has("can_joined"):
		car_health = minf(build.durability(), car_health + 60.0)
		lines.append("阿灿修了车，耐久 +60")
	return lines


## 车被拆烂了：丧尸抢走四分之一的材料，天亮了才散。返回丢了什么。
func wreck_car() -> Dictionary:
	var lost := {}
	for material in build.materials:
		var amount := build.materials[material] / 4
		if amount > 0:
			lost[material] = amount
			build.materials[material] -= amount
	car_health = build.durability() * 0.35
	beaten = mini(beaten + 1, 3)
	siege = false
	clock.skip_to_dawn()
	return lost


## 夜里有几波尸潮，每波几只。越往后越难，随车的级别变强。
func night_waves() -> Array[int]:
	var strength := maxi(4, 4 + floori(mini(nights, 12) * 1.6) + (2 if build.body == "fire" else 0) - beaten * 2)
	if siege:
		return [strength, strength, strength + 1, strength + 2, strength + 4]
	return [strength, strength + 2, strength + 4]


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
		"zone": zone, "step": Quests.STEPS[step]["id"], "flags": flags.keys(), "nights": nights, "beaten": beaten, "kills": kills,
		"salvaged": salvaged, "hero": hero.to_dict(), "hour": clock.hour, "day": clock.day, "waves": waves_done, "siege": siege,
		"camp": camp_out, "fence": fence,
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
	state.hero.load_dict(data.get("hero"))
	state.clock.hour = fposmod(float(data.get("hour", 8.0)), 24.0)
	state.clock.day = maxi(1, int(data.get("day", int(data.get("nights", 0)) + 1)))
	state.waves_done = maxi(0, int(data.get("waves", 0)))
	state.siege = data.get("siege", false) == true
	state.camp_out = data.get("camp", false) == true
	var worn: Variant = data.get("fence")
	if worn is Dictionary:
		for index: Variant in worn:
			state.fence[int(str(index))] = maxf(0.0, float(worn[index]))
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
	state.beaten = clampi(int(data.get("beaten", 0)), 0, 3)
	state.kills = maxi(0, int(data.get("kills", 0)))
	state.salvaged = maxi(0, int(data.get("salvaged", 0)))
	var saved := _list(data, "taken")
	for i in mini(saved.size(), state.taken.size()):
		for id: Variant in saved[i] if saved[i] is Array else []:
			state.taken[i][int(id)] = true
	return state


static func _list(data: Dictionary, key: String) -> Array:
	var value: Variant = data.get(key)
	return value if value is Array else []
