class_name Gear
extends RefCounted
## 人的装备：每一级学会哪些武器和防具、怎么做、穿上挡多少。不碰画面，想调数值只改这个文件。
## 等级怎么涨见 Hero.XP 和 Hero.LEVELS。

## 固定配方，做出来的都是普通品质，想更强就用晶体和材料强化。
## level 人物几级学会    parts 放进去的部件    cost 另外要的材料
const WEAPONS: Dictionary[String, Dictionary] = {
	"club": {"level": 1, "parts": {"pipe": 1}},
	"staff": {"level": 1, "parts": {"pipe": 2}},
	"spear": {"level": 1, "parts": {"sign_pole": 1, "knife": 1}},
	"machete": {"level": 3, "parts": {"knife": 1}, "cost": {"cloth": 2}},
	"axe": {"level": 5, "parts": {"saw_blade": 1, "pipe": 1}},
	"hammer": {"level": 5, "parts": {"hammer": 1, "pipe": 1}},
	"pistol": {"level": 6, "parts": {"nailer": 1, "pipe": 1}},
	"mace": {"level": 7, "parts": {"nails": 1, "pipe": 1}},
	"gauntlet": {"level": 7, "parts": {"boxing": 1}},
	"shotgun": {"level": 8, "parts": {"receiver": 1, "pipe": 1}},
	"scythe": {"level": 9, "parts": {"sickle": 1, "pipe": 1}},
	"baton": {"level": 9, "parts": {"battery": 1, "pipe": 1}},
	"smg": {"level": 10, "parts": {"nailer": 1, "pipe": 2}},
	"flamer": {"level": 10, "parts": {"burner": 1, "pipe": 1}},
	"chainsaw": {"level": 10, "parts": {"saw_blade": 1, "engine": 1}},
	"greatsword": {"level": 11, "parts": {"sheet": 1, "pipe": 1}},
	"rifle": {"level": 11, "parts": {"nailer": 1, "pipe": 1, "scope": 1}},
	"gatling": {"level": 12, "parts": {"nailer": 1, "pipe": 4}},
	"arc": {"level": 12, "parts": {"coil": 1, "pipe": 1}},
}

## 特殊武器，照首领掉的图纸做，品质和词条都是定死的，不看人物等级。
## force 伤害再乘多少
const PLANS: Dictionary[String, Dictionary] = {
	"riot_maul": {"name": "防暴长锤", "kind": "hammer", "quality": 2, "perks": ["long"], "note": "队长的盾牌钉在锤头上",
		"parts": {"hammer": 1, "pipe": 1, "sheet": 1}, "cost": {"cloth": 8}},
	"fang_gloves": {"name": "狼牙拳套", "kind": "gauntlet", "quality": 3, "perks": ["leech", "crit"], "note": "指节上镶着狼王的牙",
		"parts": {"boxing": 1, "nails": 2}, "cost": {"cloth": 12, "plastic": 10}},
	"oil_thrower": {"name": "火油喷枪", "kind": "flamer", "quality": 3, "force": 1.5, "perks": ["burn", "long"], "note": "烧的是火油尸身上的油",
		"parts": {"burner": 1, "pipe": 1, "gas_can": 1}, "cost": {"plastic": 20}},
	"zero_arc": {"name": "零号电弧枪", "kind": "arc", "quality": 4, "perks": ["zap", "blast", "seeker"], "note": "零号背上的线圈还在响",
		"parts": {"coil": 1, "pipe": 2}, "cost": {"electronics": 40, "glass": 20}},
	"toll_bow": {"name": "弹簧弩", "kind": "rifle", "quality": 2, "perks": ["pierce"], "note": "钢板弹簧做的弓，射出去没声音",
		"parts": {"nailer": 1, "pipe": 1, "sheet": 1}, "cost": {"steel": 6, "wood": 20}},
}

## 防具，头和身体各穿一件，不会坏。damage 少受几成伤    infection 少染几成    acid 酸液再打几折
const ARMOR: Dictionary[String, Dictionary] = {
	"cloth_coat": {"name": "厚布衣", "slot": "body", "level": 2, "damage": 0.08, "infection": 0.10,
		"cost": {"cloth": 12}, "note": "几层布缝在一起，咬起来费点劲"},
	"pot_helmet": {"name": "铁锅盔", "slot": "head", "level": 4, "damage": 0.04, "infection": 0.0,
		"parts": {"pan": 1}, "cost": {"cloth": 8}, "note": "平底锅扣在头上，垫一圈布"},
	"tire_vest": {"name": "轮胎护甲", "slot": "body", "level": 6, "damage": 0.16, "infection": 0.20,
		"parts": {"tire": 2}, "cost": {"cloth": 20}, "note": "轮胎皮剪成的背心，牙咬不穿"},
	"weld_mask": {"name": "焊工面罩", "slot": "head", "level": 8, "damage": 0.08, "infection": 0.05, "acid": 0.5,
		"cost": {"glass": 12, "plastic": 20, "cloth": 8}, "note": "挡住整张脸，酸液只剩一半"},
	"gas_mask": {"name": "防毒面罩", "slot": "head", "level": 9, "damage": 0.04, "infection": 0.05,
		"cost": {"plastic": 14, "glass": 6, "cloth": 6}, "note": "毒雾里靠它喘气。罐子离开雾自己会透干净"},
	"tin_plate": {"name": "铁皮甲", "slot": "body", "level": 9, "damage": 0.24, "infection": 0.25,
		"parts": {"sheet": 2}, "cost": {"cloth": 24}, "note": "前后两块铁皮，走起来叮当响"},
	"riot_helmet": {"name": "防暴头盔", "slot": "head", "level": 11, "damage": 0.12, "infection": 0.10,
		"cost": {"plastic": 40, "glass": 20, "steel": 4}, "note": "带透明面罩的硬壳头盔"},
	"riot_suit": {"name": "防暴甲", "slot": "body", "level": 12, "damage": 0.32, "infection": 0.35,
		"parts": {"sheet": 2}, "cost": {"steel": 12, "plastic": 60, "cloth": 32}, "note": "钢板夹层的全身护甲"},
}
const SLOTS: Dictionary[String, String] = {"head": "头", "body": "身体"}
## 每强化一级，伤害和感染再多挡多少，和每一级要什么晶体。
const STRENGTH := 0.02
const STRENGTH_COSTS: Array[Array] = [["white", 6], ["white", 10], ["blue", 3]]
## 枪要有了铁皮小屋才造得出来。
const GUN_CAR := 2


# ---- 学会了什么 ----

## 升到这一级学会哪些：武器种类和防具编号。
static func learns(level: int) -> Array[String]:
	var result: Array[String] = []
	for book: Dictionary in [WEAPONS, ARMOR]:
		for id: String in book:
			if book[id]["level"] == level:
				result.append(id)
	return result


static func level_of(id: String) -> int:
	return recipe(id).get("level", 1)


static func name_of(id: String) -> String:
	return recipe(id).get("name", Weapon.KINDS[id]["name"] if WEAPONS.has(id) else "")


## 编号对应的配方，防具、武器种类和特殊图纸都认得。
static func recipe(id: String) -> Dictionary:
	return ARMOR[id] if ARMOR.has(id) else (PLANS[id] if PLANS.has(id) else WEAPONS[id])


static func is_known(state: GameState, id: String) -> bool:
	return state.plans.has(id) if PLANS.has(id) else state.hero_level() >= level_of(id)


## 学会了的武器种类，合成炉只出这些。
static func known_kinds(state: GameState) -> Array[String]:
	return WEAPONS.keys().filter(func(id: String) -> bool: return is_known(state, id))


## 这堆部件现在丢进炉子，会不会因为还没学会而白白变成短棍。没事返回空。
static func forge_warning(state: GameState, weapon: Weapon) -> String:
	if weapon.is_empty() or weapon.options().any(func(id: String) -> bool: return is_known(state, id)):
		return ""
	var id := weapon.options()[0]
	return "%s %d 级学会，现在合只会出短棍" % [name_of(id), level_of(id)]


# ---- 给界面看 ----

## 一件武器或者防具的全部说明。
static func card(state: GameState, id: String) -> Dictionary:
	var is_armor := ARMOR.has(id)
	var info := recipe(id)
	return {
		"id": id, "name": name_of(id), "group": info["slot"] if is_armor else "weapon",
		"note": info["note"] if info.has("note") else Weapon.KINDS[id]["note"],
		"icon": "armor:" + id if is_armor else ("plan:" + id if PLANS.has(id) else "part:" + sample(id).main_part()),
		"level": level_of(id), "known": is_known(state, id),
		"owned": state.armor.has(id) if is_armor else state.weapons.any(func(weapon: Weapon) -> bool: return weapon.plan == id if PLANS.has(id) else weapon.kind() == id),
		"stats": _armor_stats(state, id) if is_armor else _weapon_stats(state, id),
		"cost": info.get("parts", {}).merged(info.get("cost", {})),
		"problem": problem(state, id),
	}


static func _armor_stats(state: GameState, id: String) -> Array:
	var worn: String = state.worn.get(ARMOR[id]["slot"], "")
	var stats: Array = []
	for pair: Array in [["damage", "减伤"], ["infection", "减感染"]]:
		var value := roundi(value_of(state, id, pair[0]) * 100.0)
		var now := roundi(value_of(state, worn, pair[0]) * 100.0) if worn != "" else 0
		stats.append([pair[1], "%d%%" % value, value - now])
	return stats


static func _weapon_stats(state: GameState, id: String) -> Array:
	var made := sample(id)
	var held := state.own_weapon()
	var stats: Array = [
		["近战", str(roundi(made.melee_damage())), roundi(made.melee_damage() - held.melee_damage())],
		["够到", "%.1f 米" % made.reach(), snappedf(made.reach() - held.reach(), 0.1)],
	]
	if made.is_gun():
		stats.push_front(["每秒", str(roundi(made.gun_dps())), roundi(made.gun_dps() - held.gun_dps())])
	else:
		stats.insert(1, ["每秒", "%.1f 下" % (1.0 / made.swing_seconds()), snappedf(1.0 / made.swing_seconds() - 1.0 / held.swing_seconds(), 0.1)])
	return stats


# ---- 做 ----

## 现在为什么做不了，能做返回空。
static func problem(state: GameState, id: String) -> String:
	var info := recipe(id)
	if not is_known(state, id):
		return "还没找到图纸" if PLANS.has(id) else "人物 %d 级学会" % info["level"]
	if not state.lit.has("bench"):
		return "先点亮“木工作台”"
	if state.armor.has(id):
		return "已经有一件了"
	if not ARMOR.has(id):
		if state.build.car_level < GUN_CAR and sample(id).is_gun():
			return "车辆 %d 级（%s）以后才造得了枪" % [GUN_CAR, Catalog.CAR_LEVELS[GUN_CAR - 1]["name"]]
		if state.weapons.size() >= GameState.MAX_WEAPONS:
			return "武器架满了，先拆掉一把"
	var short := {}
	for part: String in info.get("parts", {}):
		short[part] = info["parts"][part] - state.parts.get(part, 0)
	for material: String in info.get("cost", {}):
		short[material] = info["cost"][material] - state.build.materials[material]
	var text := Catalog.describe(short)
	return "" if text == "" else "还缺" + text


## 做一件。武器放上武器架；防具那一格空着，或者身上那件不如它，就直接穿上。
static func make(state: GameState, id: String) -> bool:
	if problem(state, id) != "":
		return false
	var info := recipe(id)
	for part: String in info.get("parts", {}):
		for i: int in info["parts"][part]:
			state.use_part(part)
	state.build.pay(info.get("cost", {}))
	if ARMOR.has(id):
		state.armor[id] = 0
		var now: String = state.worn.get(info["slot"], "")
		if now == "" or value_of(state, now, "damage") < info["damage"]:
			wear(state, id)
	else:
		state.gain_weapon(sample(id))
	return true


## 按配方做出来的那一把。
static func sample(id: String) -> Weapon:
	var made := Weapon.new()
	var info := recipe(id)
	for part: String in info["parts"]:
		for i: int in info["parts"][part]:
			made.add(part)
	made.style = info.get("kind", id)
	if PLANS.has(id):
		made.plan = id
		made.quality = info["quality"]
		made.perks.assign(info["perks"])
	return made


# ---- 穿和强化 ----

static func wear(state: GameState, id: String) -> void:
	if state.armor.has(id):
		state.worn[ARMOR[id]["slot"]] = id


static func take_off(state: GameState, slot: String) -> void:
	state.worn.erase(slot)


## 下一级要的晶体：[种类, 几颗]，满级是空的。
static func strengthen_cost(state: GameState, id: String) -> Array:
	var level: int = state.armor.get(id, 0)
	return STRENGTH_COSTS[level] if level < STRENGTH_COSTS.size() else []


static func strengthen_problem(state: GameState, id: String) -> String:
	if not state.armor.has(id):
		return "还没做出来"
	var price := strengthen_cost(state, id)
	if price.is_empty():
		return "已经强化到顶"
	var short: int = price[1] - state.hero.crystals[price[0]]
	return "" if short <= 0 else "还缺%s %d 颗，打丧尸会掉" % [Hero.CRYSTALS[price[0]]["name"], short]


static func strengthen(state: GameState, id: String) -> bool:
	if strengthen_problem(state, id) != "":
		return false
	var price := strengthen_cost(state, id)
	state.hero.crystals[price[0]] -= price[1]
	state.armor[id] += 1
	return true


## 一件防具挡几成，key 是 damage 或者 infection，算上强化。
static func value_of(state: GameState, id: String, key: String) -> float:
	return ARMOR[id][key] + state.armor.get(id, 0) * STRENGTH


## 身上两件一共挡几成。变成丧尸以后穿不了。
static func totals(state: GameState) -> Dictionary:
	var result := {"damage": 0.0, "infection": 0.0}
	for slot in state.worn if not state.is_zombie else {}:
		for key: String in result:
			result[key] += value_of(state, state.worn[slot], key)
	return result


## 酸液打在身上算几成。
static func acid_share(state: GameState) -> float:
	var share := 1.0
	for slot in state.worn if not state.is_zombie else {}:
		share *= ARMOR[state.worn[slot]].get("acid", 1.0)
	return share


# ---- 存档 ----

static func load_armor(state: GameState, data: Dictionary) -> void:
	var saved: Variant = data.get("armor")
	if saved is Dictionary:
		for id: Variant in saved:
			if ARMOR.has(str(id)):
				state.armor[str(id)] = clampi(int(saved[id]), 0, STRENGTH_COSTS.size())
	var worn: Variant = data.get("worn")
	if worn is Dictionary:
		for slot: Variant in worn:
			var id := str(worn[slot])
			if state.armor.has(id) and ARMOR[id]["slot"] == str(slot):
				wear(state, id)
