class_name Weapon
extends RefCounted
## 部件扔进炉子合成的武器。变成哪一种、什么品质、带什么词条，全是随机的（见 roll）：
## 能变成哪些种类由 options() 按部件判断，外形在 WeaponModels 里。
## 一下打多重每种武器写死一个数（KINDS 的 hit 和 dps），再乘品质和强化；放进去的部件只管外形、快慢和带电带火。

## 把部件随机合成武器的玩法开没开。花凉 2026-12-30 说先去掉，代码都留着，改成 true 就回来。
## 关着的时候武器只照固定配方做，见 Gear；以前合成的照样能用。
static var forging := false

const LIMIT := 8

## 品质。weight 出现的份量    power 伤害倍数    perks 带几条词条
const QUALITIES: Array[Dictionary] = [
	{"name": "普通", "weight": 50.0, "power": 1.0, "perks": 0, "color": Color(0.82, 0.84, 0.84)},
	{"name": "精良", "weight": 28.0, "power": 1.2, "perks": 1, "color": Color(0.45, 0.88, 0.42)},
	{"name": "稀有", "weight": 14.0, "power": 1.45, "perks": 1, "color": Color(0.36, 0.70, 1.00)},
	{"name": "史诗", "weight": 6.0, "power": 1.75, "perks": 2, "color": Color(0.78, 0.45, 1.00)},
	{"name": "传说", "weight": 2.0, "power": 2.2, "perks": 3, "color": Color(1.00, 0.70, 0.18)},
]
## 词条。能叠在任何武器上。
const PERKS: Dictionary[String, Dictionary] = {
	"leech": {"name": "吸血", "note": "打中回一点生命"},
	"crit": {"name": "暴击", "note": "四分之一的机会伤害翻倍"},
	"quick": {"name": "轻快", "note": "出手快两成"},
	"long": {"name": "加长", "note": "够得更远，射得更远"},
	"burn": {"name": "烈火", "note": "点着丧尸"},
	"zap": {"name": "雷电", "note": "把丧尸电麻"},
	"blast": {"name": "爆裂", "note": "打死的丧尸会炸开"},
	"pierce": {"name": "破甲", "note": "无视护甲"},
	"seeker": {"name": "寻晶", "note": "掉晶体的机会多一半"},
}
## 最多强化几级。以前的存档里有强化到 10 级的，照样算数。
const MAX_LEVEL := 5
const _OLD_MAX_LEVEL := 10
## 出手放慢以后，每一下相应打得更重，一秒打掉的血和原来差不多。
const HEFT := 1.75
## 挥一下最快、最慢要几秒，含起手和收招。
const SWING_LIMITS := Vector2(0.5, 1.6)
## 每强化一级伤害加多少。
const LEVEL_POWER := 0.1

## 适合当手柄的长条部件。
const HANDLES: Array[String] = ["pipe", "plank", "table_leg", "mop", "sign_pole", "rebar", "hoe", "umbrella"]
## 尖的，配长杆是长矛。
const _TIPS: Array[String] = ["knife", "glass_shard"]

## 每一种武器的特点。hit 一下打多少血    dps 枪全打中时每秒多少    pace 出手时间倍数    reach 够到几米
## targets 一下最多打几个    shock、stun 自带的效果
const KINDS: Dictionary[String, Dictionary] = {
	"fists": {"name": "拳头", "hit": 8.0, "targets": 1, "pace": 1.0, "reach": 1.6, "note": "赤手空拳"},
	"club": {"name": "短棍", "hit": 12.0, "targets": 1, "pace": 0.9, "reach": 1.9, "note": "顺手"},
	"staff": {"name": "长棍", "hit": 14.0, "targets": 3, "pace": 0.9, "reach": 2.5, "note": "够得远，一扫一片"},
	"machete": {"name": "砍刀", "hit": 20.0, "targets": 1, "pace": 0.75, "reach": 1.9, "note": "出手快"},
	"axe": {"name": "战斧", "hit": 34.0, "targets": 2, "pace": 1.0, "reach": 2.1, "note": "砍得狠"},
	"hammer": {"name": "战锤", "hit": 38.0, "targets": 2, "pace": 1.1, "reach": 2.1, "stun": 0.4, "note": "能砸晕"},
	"mace": {"name": "狼牙棒", "hit": 44.0, "targets": 2, "pace": 1.0, "reach": 2.0, "note": "又重又扎"},
	"spear": {"name": "长矛", "hit": 18.0, "targets": 1, "pace": 0.85, "reach": 2.8, "note": "离得远也能捅到"},
	"scythe": {"name": "大镰刀", "hit": 52.0, "targets": 4, "pace": 1.1, "reach": 2.5, "note": "一下割倒一片"},
	"greatsword": {"name": "巨剑", "hit": 85.0, "targets": 5, "pace": 1.2, "reach": 2.6, "note": "大范围横扫"},
	"chainsaw": {"name": "链锯", "hit": 45.0, "targets": 2, "pace": 0.55, "reach": 1.9, "note": "不停地锯"},
	"baton": {"name": "电棍", "hit": 44.0, "targets": 2, "pace": 0.8, "reach": 1.9, "shock": 5.0, "note": "一碰就麻"},
	"gauntlet": {"name": "拳套", "hit": 20.0, "targets": 1, "pace": 0.6, "reach": 1.7, "stun": 0.3, "note": "连打带晕"},
	"pistol": {"name": "手枪", "hit": 10.0, "targets": 1, "dps": 20.0, "pace": 0.9, "reach": 1.8, "note": "轻便"},
	"smg": {"name": "冲锋枪", "hit": 12.0, "targets": 1, "dps": 45.0, "pace": 0.9, "reach": 1.8, "note": "几根管子一起打"},
	"gatling": {"name": "加特林", "hit": 16.0, "targets": 1, "dps": 80.0, "pace": 1.2, "reach": 1.9, "note": "火力最猛，也最费弹药"},
	"rifle": {"name": "狙击枪", "hit": 14.0, "targets": 1, "dps": 45.0, "pace": 1.0, "reach": 2.0, "note": "打得最远"},
	"shotgun": {"name": "霰弹枪", "hit": 14.0, "targets": 1, "dps": 40.0, "pace": 1.0, "reach": 2.0, "note": "近处一喷一片"},
	"flamer": {"name": "喷火器", "hit": 12.0, "targets": 1, "dps": 35.0, "pace": 1.1, "reach": 1.9, "note": "烧成一片"},
	"arc": {"name": "电弧枪", "hit": 14.0, "targets": 1, "dps": 40.0, "pace": 1.0, "reach": 1.9, "note": "电一个，麻一串"},
}


## 一根能开火的枪管。
class Muzzle:
	var pose: Transform3D ## 枪口位置，+Z 朝外
	var core: String


## 放进去的部件，按放的先后排。
var ids: Array[String] = []
## 合成时随机出来的种类；空的，或者部件变了做不成这种，就用最合适的那种。
var style := ""
var quality := 0
var perks: Array[String] = []
## 强化到几级。
var level := 0
## 镶着的特殊晶体，编号和词条一样，空的是没镶。
var gem := ""
## 照哪张特殊图纸做的，见 Gear.PLANS；平常是空的。
var plan := ""


## 赤手空拳。
static func fists() -> Weapon:
	return Weapon.new()


static func of(parts: Array[String]) -> Weapon:
	var weapon := Weapon.new()
	for id in parts:
		weapon.add(id)
	return weapon


func is_empty() -> bool:
	return ids.is_empty()


func is_full() -> bool:
	return ids.size() >= LIMIT


func add(id: String) -> bool:
	if is_full() or not Components.ALL.has(id):
		return false
	ids.append(id)
	return true


func remove(index: int) -> String:
	return ids.pop_at(index)


func copy() -> Weapon:
	var result := Weapon.of(ids)
	result.style = style
	result.quality = quality
	result.perks = perks.duplicate()
	result.level = level
	result.gem = gem
	result.plan = plan
	return result


# ---- 随机合成 ----

## 部件放好以后掷骰子：种类、品质、词条全随机。luck 是运气，0.3 表示好品质的机会多三成；
## 部件放得越多，机会也越大。
## known 是已经学会的种类，一种都没学会的就只能打成短棍；空的表示什么都会。
func roll(luck: float, random: RandomNumberGenerator, known: Array[String] = []) -> void:
	var all := options()
	if not known.is_empty():
		all = all.filter(func(id: String) -> bool: return id in known)
	style = all[random.randi_range(0, all.size() - 1)] if not all.is_empty() else "club"
	quality = roll_quality(luck + maxi(0, ids.size() - 2) * 0.12, random)
	_roll_perks(random)
	level = 0


static func roll_quality(luck: float, random: RandomNumberGenerator) -> int:
	var weights: Array[float] = []
	var total := 0.0
	for i in QUALITIES.size():
		# 越好的品质受运气影响越大。
		weights.append(QUALITIES[i]["weight"] * (1.0 + luck * i))
		total += weights[i]
	var pick := random.randf() * total
	for i in weights.size():
		pick -= weights[i]
		if pick <= 0.0:
			return i
	return 0


## 品质被压低以后，多出来的词条去掉。
func trim_perks() -> void:
	while perks.size() > QUALITIES[quality]["perks"]:
		perks.pop_back()


func _roll_perks(random: RandomNumberGenerator) -> void:
	while perks.size() > QUALITIES[quality]["perks"]:
		perks.pop_back()
	var left := PERKS.keys().filter(func(id: String) -> bool: return not id in perks and id != gem)
	while perks.size() < QUALITIES[quality]["perks"]:
		perks.append(left.pop_at(random.randi_range(0, left.size() - 1)))


## 强化要的晶体：[种类, 几颗]，满级是空的。
func upgrade_cost() -> Array:
	if level >= MAX_LEVEL:
		return []
	return [Hero.TIERS[mini(level / 3, 3)], 2 + level % 3 * 2]


## 晶体以外还要的材料：前几级要废铁，后几级要钢材。
func upgrade_materials() -> Dictionary:
	if level >= MAX_LEVEL:
		return {}
	return {"scrap": 15 * (level + 1)} if level < 3 else {"steel": 8 * (level - 2)}


## 强化一级。开着合成的时候，运气好品质也跟着升。返回品质升了没有。
func upgrade(luck: float, random: RandomNumberGenerator) -> bool:
	level += 1
	if not forging or quality >= QUALITIES.size() - 1 or random.randf() > (0.30 - quality * 0.05) * (1.0 + luck):
		return false
	quality += 1
	_roll_perks(random)
	return true


func has_perk(id: String) -> bool:
	return id in perks or id == gem and gem != ""


## 品质和强化一共乘多少，近战和枪都算。
func power() -> float:
	return QUALITIES[quality]["power"] * (1.0 + level * LEVEL_POWER) * (Gear.PLANS[plan].get("force", 1.0) if plan != "" else 1.0)


func color() -> Color:
	return QUALITIES[quality]["color"]


# ---- 变成什么 ----

func kind() -> String:
	var all := options()
	return style if style in all or style == "club" and not is_empty() else all[0]


func info() -> Dictionary:
	return KINDS[kind()]


## 这堆部件能变成的种类，最合适的排最前面。
func options() -> Array[String]:
	if is_empty():
		return ["fists"]
	var tubes := tube_ids().size()
	var cores := _with("core")
	if tubes > 0 and not cores.is_empty():
		return _guns(Components.ALL[cores[0]]["core"], tubes)
	var result: Array[String] = []
	var long := ids.filter(func(id: String) -> bool: return id in HANDLES).size()
	var blades := ids.filter(func(id: String) -> bool: return Components.ALL[id].get("sharp", 0) >= 9)
	var plates := _with("plate").filter(func(id: String) -> bool: return id != "tire")
	var heads := ids.filter(func(id: String) -> bool: return not id in HANDLES and not id in blades and not id in plates)
	if "saw_blade" in ids and "engine" in ids:
		result.append("chainsaw")
	if "sickle" in ids and long > 0:
		result.append("scythe")
	if "boxing" in ids:
		result.append("gauntlet")
	if long == 0:
		if not blades.is_empty():
			result.append("machete")
		if not heads.is_empty() or not plates.is_empty():
			result.append("hammer")
		return result
	if "nails" in ids or blades.size() >= 2 and not heads.is_empty():
		result.append("mace")
	if not plates.is_empty():
		result.append("greatsword")
	if not blades.is_empty():
		var tipped := blades.any(func(id: String) -> bool: return id in _TIPS)
		result.append("spear" if tipped else "axe")
		result.append("axe" if tipped else "spear")
	# 除了电瓶还有别的重东西时，先当锤头。
	var powered := heads.filter(func(id: String) -> bool: return id in ["battery", "coil"])
	if not powered.is_empty() and powered.size() == heads.size():
		result.append("baton")
	if not heads.is_empty():
		result.append("hammer")
	if not powered.is_empty() and not "baton" in result:
		result.append("baton")
	if long >= 2:
		result.append("staff")
	if result.is_empty():
		result.append("club")
	return result


static func _guns(core: String, tubes: int) -> Array[String]:
	match core:
		"shotgun":
			return ["shotgun"]
		"flame":
			return ["flamer"]
		"shock":
			return ["arc"]
	if tubes >= 4:
		return ["gatling", "smg"]
	if tubes >= 2:
		return ["smg", "rifle"]
	return ["rifle", "pistol"]


# ---- 数值 ----

func sum(key: String) -> float:
	var total := 0.0
	for id in ids:
		total += Components.ALL[id].get(key, 0.0)
	return total


func weight() -> float:
	return sum("weight")


## 够得到多远。
func reach() -> float:
	return info()["reach"] + (0.5 if has_perk("long") else 0.0)


## 一下打掉多少血。
func melee_damage() -> float:
	return info()["hit"] * power()


## 挥一次要多少秒。越重越慢，弹簧能加快。
func swing_seconds() -> float:
	return clampf((0.76 + weight() * 0.07 - sum("speed") * HEFT) * info()["pace"] * _pace(), SWING_LIMITS.x, SWING_LIMITS.y)


func _pace() -> float:
	return 0.8 if has_perk("quick") else 1.0


## 一下最多打几个。前期的武器只打得到一个，被围住就得靠炮台。
func targets() -> int:
	return info()["targets"]


func shock() -> float:
	return sum("shock") + info().get("shock", 0.0) + (8.0 if has_perk("zap") else 0.0)


func fire() -> float:
	return sum("fire") + (8.0 if has_perk("burn") else 0.0)


func stun() -> float:
	return minf(sum("stun") + info().get("stun", 0.0), 2.0)


# ---- 枪 ----

func tube_ids() -> Array[String]:
	return ids.filter(func(id: String) -> bool: return Components.ALL[id].get("tube", false))


## 枪管长度，模型和枪口位置都按它来。
func barrel_length() -> float:
	return {"rifle": 0.95, "gatling": 0.70, "shotgun": 0.72, "pistol": 0.26, "smg": 0.40}.get(kind(), 0.55)


## 每根枪管离中轴多远：加特林围成一圈，其他的并排，多了叠两层。
func barrel_offsets() -> Array[Vector2]:
	var count := tube_ids().size()
	var result: Array[Vector2] = []
	for i in count:
		if kind() == "gatling":
			result.append(Vector2.from_angle(TAU * i / count + PI * 0.5) * 0.085)
			continue
		var per_row := count if count <= 3 else ceili(count / 2.0)
		var row := i / per_row
		var in_row := mini(per_row, count - row * per_row)
		result.append(Vector2((i % per_row - (in_row - 1) * 0.5) * 0.085, row * 0.085))
	return result


## 每根管子配一个机构：机构不够时，几根管子共用。多接几根管子，一次就多打几发。
func muzzles() -> Array[Muzzle]:
	var cores := _with("core")
	var result: Array[Muzzle] = []
	if cores.is_empty() or style == "club":
		return result
	for offset in barrel_offsets():
		var muzzle := Muzzle.new()
		muzzle.core = Components.ALL[cores[result.size() % cores.size()]]["core"]
		muzzle.pose = Transform3D(Basis.IDENTITY, Vector3(offset.x, WeaponModels.BARREL_Y + offset.y, WeaponModels.BARREL_Z + barrel_length()))
		result.append(muzzle)
	return result


func is_gun() -> bool:
	return style != "club" and not tube_ids().is_empty() and not _with("core").is_empty()


## 开一次火的间隔，取最慢的机构。
func fire_seconds() -> float:
	var slowest := 0.0
	for muzzle in muzzles():
		slowest = maxf(slowest, Components.CORES[muzzle.core]["cooldown"])
	return maxf(0.08, slowest * (1.0 - minf(0.5, sum("speed"))) * _pace())


func ammo_per_shot() -> float:
	var total := 0.0
	for muzzle in muzzles():
		total += Components.CORES[muzzle.core]["ammo"]
	return total


func fire_range() -> float:
	var longest := 0.0
	for muzzle in muzzles():
		longest = maxf(longest, Components.CORES[muzzle.core]["range"])
	return longest + sum("range") + (8.0 if kind() == "rifle" else 0.0) + (4.0 if has_perk("long") else 0.0)


## 全部打中时每秒的伤害。
func gun_dps() -> float:
	return info()["dps"] * power() / _pace() if is_gun() else 0.0


## 每颗子弹的伤害乘多少，才正好是这种枪写死的每秒伤害。多接管子只是多打几发，不会更疼。
func shot_scale() -> float:
	var raw := 0.0
	for muzzle in muzzles():
		var core := Components.CORES[muzzle.core]
		raw += core["damage"] * core["shots"]
	return info()["dps"] * fire_seconds() / _pace() / raw if raw > 0.0 else 0.0


# ---- 名字和说明 ----

## 按部件和种类起名，例如“带电圆锯片战斧”“双管霰弹枪”。
func title() -> String:
	if is_empty():
		return "拳头"
	if plan != "":
		return Gear.PLANS[plan]["name"]
	var name := ""
	if sum("shock") >= 5.0 and not kind() in ["baton", "arc"]:
		name += "带电"
	if sum("fire") >= 5.0 and kind() != "flamer":
		name += "燃烧"
	if is_gun():
		var counts: Array[String] = ["", "", "双管", "三管", "四管", "五管", "六管", "七管"]
		return name + counts[mini(tube_ids().size(), counts.size() - 1)] + info()["name"]
	if kind() in ["chainsaw", "scythe", "gauntlet", "baton"]:
		return name + info()["name"]
	if ids.size() == 1 and kind() == "club":
		return name + Components.ALL[ids[0]]["name"]
	return name + Components.ALL[main_part()]["name"] + info()["name"]


## 当头的那一件：名字和外形都看它。
func main_part() -> String:
	match kind():
		"chainsaw":
			return "saw_blade"
		"scythe":
			return "sickle"
		"gauntlet":
			return "boxing"
	var wanted := func(id: String) -> float:
		var part := Components.ALL[id]
		var sharp: float = part.get("sharp", 0)
		match kind():
			"axe", "machete":
				return sharp
			"spear":
				return sharp + (20.0 if id in _TIPS else 0.0)
			"greatsword":
				return part.get("plate", 0) * 10.0 + part["damage"]
			"baton":
				return part.get("shock", 0)
			"club", "staff":
				return 0.0
		return -1.0 if id in HANDLES else part["damage"] - sharp * 0.5
	var best := ids[0]
	for id in ids:
		if wanted.call(id) > wanted.call(best):
			best = id
	return best


## 当手柄的那一件，没有就是空的。
func handle_part() -> String:
	for id in ids:
		if id in HANDLES:
			return id
	return ""


## 带品质和强化等级的全名，例如“精良 双管霰弹枪 +2”。
func full_title() -> String:
	if is_empty():
		return "拳头"
	return "%s %s%s" % [QUALITIES[quality]["name"], title(), " +%d" % level if level > 0 else ""]


## 词条说明，一条一行。
func perk_text() -> String:
	var lines: Array[String] = []
	for id in perks:
		lines.append("%s：%s" % [PERKS[id]["name"], PERKS[id]["note"]])
	if gem != "":
		lines.append("%s（晶体）：%s" % [PERKS[gem]["name"], PERKS[gem]["note"]])
	return "\n".join(lines)


## 数值说明，给合成界面用。
func summary() -> String:
	var texts: Array[String] = [
		"近战伤害 %d" % roundi(melee_damage()),
		"%.1f 下/秒" % (1.0 / swing_seconds()),
		"够到 %.1f 米" % reach(),
	]
	if is_gun():
		texts.push_front("枪：每秒伤害 %d，射程 %d 米，每次耗弹 %s" % [
			roundi(gun_dps()), roundi(fire_range()), str(snappedf(ammo_per_shot(), 0.5))])
	if shock() > 0.0:
		texts.append("电击 %d" % roundi(shock()))
	if fire() > 0.0:
		texts.append("点燃 %d" % roundi(fire()))
	if stun() > 0.0:
		texts.append("震晕 %.1f 秒" % stun())
	return "  ".join(texts)


# ---- 存档 ----

func to_dict() -> Dictionary:
	return {"ids": ids, "style": style, "quality": quality, "perks": perks, "level": level, "gem": gem, "plan": plan}


## 0.4.0 及更早的存档里是一串带位置的部件，只取编号。返回装不下、要退给玩家的部件。
func load_data(data: Variant) -> Array[String]:
	var spare: Array[String] = []
	ids.clear()
	if data is Dictionary:
		style = str(data.get("style", ""))
		quality = clampi(int(data.get("quality", 0)), 0, QUALITIES.size() - 1)
		level = clampi(int(data.get("level", 0)), 0, _OLD_MAX_LEVEL)
		perks.clear()
		for perk: Variant in data.get("perks") if data.get("perks") is Array else []:
			if PERKS.has(str(perk)) and not str(perk) in perks and perks.size() < QUALITIES[quality]["perks"]:
				perks.append(str(perk))
		gem = str(data.get("gem", "")) if PERKS.has(str(data.get("gem", ""))) else ""
		plan = str(data.get("plan", "")) if Gear.PLANS.has(str(data.get("plan", ""))) else ""
		data = data.get("ids")
	for item: Variant in data if data is Array else []:
		var id := str(item.get("id")) if item is Dictionary else str(item)
		if Components.ALL.has(id) and not add(id):
			spare.append(id)
	return spare


func _with(key: String) -> Array[String]:
	return ids.filter(func(id: String) -> bool: return Components.ALL[id].has(key))
