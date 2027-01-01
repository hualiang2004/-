class_name GameState
extends RefCounted
## 整局游戏需要存档的一切：车、部件、武器、身体状态、任务和地图上拆过什么。不碰画面。

const MAX_WEAPONS := 8
## 开一公里用多少油。没油了只能慢慢挪。
const FUEL_PER_KM := 9.0
## 一整天（白天加夜里）要吃掉多少饱食。
const DAY_FOOD := 26.0
const SERUM_DOSE := 100.0
const TURN_AT := 100.0
const MEDKIT_HEAL := 50.0
## 急救包顺带消毒，压下去多少感染。
const MEDKIT_CLEAN := 15.0
## 住进小屋以前做不了血清，感染最多涨到这儿，不会把人逼成丧尸。
const SAFE_INFECTION := 90.0
## 还没有小屋的头几天手无寸铁，丧尸下手轻一些，咬了也不容易感染。
const EARLY_DAMAGE := 0.6
const EARLY_BITE := 0.35
const FOOD_VALUE := 30.0
## 空手能背几件，走到车边或者修车铺会自动倒进料堆。
const POCKETS := 12
## 抡工具打丧尸，算成拿着哪一件部件在打。
const _TOOL_HITS: Dictionary[String, String] = {"axe": "rebar", "pick": "rebar", "crowbar": "pipe", "wrench": "pipe"}
const CART_ROOM := 24
const PACK_ROOM := 12
## 修一次车，每片护栏顺带补多少。
const FENCE_MEND := 80.0
## 关掉游戏后，工坊最多替你干多久。
const MAX_AWAY := 4.0 * 3600.0
## 炉子一次最少、最多自动放几件部件。
const FORGE_PARTS := Vector2i(3, 6)
## 拆过的东西过几夜长回来：地里长的快，屋里的家具慢。
const REGROW_NIGHTS := 3
## 占矿营地坑里那六处矿长得慢。
const PIT_NIGHTS := 5
const RESTOCK_NIGHTS := 6
## 夜里最凶到哪一档，看车几级：料攒得慢、多过了几夜，不会被越来越凶的尸潮甩在后面。换大车才接着变难。
const THREAT_CAPS: Array[int] = [0, 2, 3, 5, 8, 99, 99]
## 头几夜没有尸潮，只有零星几只来敲门。
const QUIET_NIGHTS := 4
## 睡得好第二天有精神，每一级多几成手速、多几点生命。
const VIGOR_SPEED := 0.06
const VIGOR_HEALTH := 6.0
const DOOR_HEALTH := 160.0
## 第一座炮台做好时送的弹药。
const FIRST_AMMO := 40
## 车里有弹药架，炮台打得快多少、每发省多少。
const RACK_SPEED := 1.4
const RACK_THRIFT := 0.5
## 最后一夜的丧尸最凶到第几夜的样子，和每一波来几只。
const SIEGE_DANGER := 2
## 守过这么多夜以后，涨得慢一半。
const SLOW_FROM := 6
const SIEGE_WAVES: Array[int] = [3, 3, 4, 5, 5]
## 开局站在修车铺对面的马路上。
## 连输两夜以后，门口箱子里有什么。
const RELIEF: Dictionary[String, int] = {"ammo": 90, "medkit": 2}
## 车越大一夜打得越多，弹药跟着车的等级给；没写到的照上面的数。
const RELIEF_AMMO: Dictionary[int, int] = {5: 120, 6: 150, 7: 150}
const FAINT_HEALTH := 40.0
const START := Vector3(17.6, 0, -5.0)

## 不用拼装就能做的补给。
const RECIPES: Dictionary[String, Dictionary] = {
	"ammo": {"name": "弹药 ×20", "note": "枪和车上的炮台都要用", "gives": 20, "cost": {"scrap": 5, "parts": 1}},
	"medkit": {"name": "急救包", "note": "恢复 50 点生命，感染 -15", "gives": 1, "cost": {"cloth": 8, "glass": 3}},
	"herb_medkit": {"name": "草药急救包", "note": "药草捣烂敷上，和急救包一样用", "gives": 1, "as": "medkit", "cost": {"herb": 3, "glass": 1}},
	"serum": {"name": "血清", "note": "清除感染；变成丧尸后也能变回来", "gives": 1,
		"cost": {"glass": 10, "electronics": 4, "cloth": 6}},
	"fuel": {"name": "土制燃油 ×10", "note": "车跑一公里用 9 份", "gives": 10, "cost": {"wood": 10, "scrap": 2}},
	"repair": {"name": "修车", "note": "车体耐久 +80，每片护栏也补 80", "gives": 80, "cost": {"scrap": 10}},
}

var build := CarBuild.new()
var factory := Factory.new(build)
var hero := Hero.new()
var skills := Skills.new()
## 据点派的活。
var jobs := Jobs.new()
var roadside := Roadside.new()
var clock := DayClock.new()
## 背在身上的垃圾，物件编号。
var bag: Array[String] = []
## 边砍边装进背包的散料：材料 -> 几个。chip_load 是这些木头石头占几格，砍完一棵占一格。
var chips: Dictionary[String, int] = {}
var chip_load := 0.0
## 防毒面罩的罐子还剩几成，见 Miasma。
var canister := 1.0
## 车停在哪儿、朝哪边。开局是车棚底下那个空位。
var car_pose := bay_pose()
## 车走过的路，挂着的车厢沿着它走。
var trail := Trail.new()
## 车厢卸在路边时，每节停在哪儿。
var wagons_at: Array[Transform3D] = []
## 解锁树上点亮了哪些，和车一起存档。
var lit: Dictionary[String, bool]:
	get:
		return build.lit
## 人在外面时站在哪儿，INF 是在车里。
var foot := START
## 问附近还有哪些没拆的东西，返回 Array[ZonePlan.Spot]，由 World 提供。不存档。
var scout := Callable()
## 上次存档的时刻，读档时用来补上离开这段时间的产出。
var saved_at := 0.0
var parts: Dictionary[String, int] = {}
var weapons: Array[Weapon] = []
var equipped := -1
## 手上拿着的工具，编号见 Tech.TOOLS。空的是拿着武器，equipped 一直记着换回哪一把。
var tool := ""
## 屏幕底部那排快捷格放着什么。
var quick := QuickBar.new()
## 装到炮台上的武器，-1 用自带的机枪。
var turret_weapon := -1

var health := 100.0
var food := 80.0
var infection := 0.0
var is_zombie := false
var fuel := 15.0
var car_health := 120.0
var supplies: Dictionary[String, int] = {"food": 2, "medkit": 1, "serum": 0, "ammo": 0}
## 车外营地展开着。
var camp_out := false
## 被啃过的护栏还剩多少：第几片 -> 耐久，没写的是完好的。
var fence: Dictionary[int, float] = {}

## 昏倒时背包掉在哪儿：{"at": [x, z], "bag": [...], "chips": {...}, "load": 占几格}，没有是空的。
var dropped: Dictionary = {}
## 连着输了两夜，有人留在车门口的箱子在哪，没有就是 INF。
var relief := Vector3.INF
## 踏进过的格子，地图上才看得见。
var seen: Dictionary[int, bool] = {}
## 玩家在地图上标的目的地，没有是 INF。
var pin := Vector3.INF
## 修车铺的门板还剩多少耐久。
var door := DOOR_HEALTH
## 昨晚在家睡得多好，0 是没睡好。
var vigor := 0
## 上车的伙伴，见 Crew。
var crew: Dictionary[String, Dictionary] = {}
## 今天早上吃过小满的热饭。
var hot_meal := false
## 有了能住的车以后守过几夜，尸潮按这个变强。
var threat := 0
var step := 0
## 做过、拿到过的事。升车要看有没有大件和图纸，所以放在 build 里。
var flags: Dictionary[String, bool]:
	get:
		return build.flags
var nights := 0
## 连着几夜没守住。下一夜来的丧尸会少一些，免得越输越起不来。
var beaten := 0
## 最后一夜输过几次。一直记到赢为止，每输一次，下一次就少来一些。
var siege_losses := 0
var kills := 0
var salvaged := 0
## 今晚的尸潮来过几波。
var waves_done := 0
## 今晚守得怎么样，守输了拿来说明原因。
var guard := GuardLog.new()
## 场上这一波还没打完的都是谁，读档以后它们重新赶过来。
var wave_left: Array[String] = []
## 今晚守着合成机，撑到天亮疫苗就好了。
var siege := false
## 身上穿的防具：head、body 两格，没穿的不出现在里面。见 Gear。
var worn: Dictionary[String, String] = {}
## 做出来的防具 -> 强化几级。
var armor: Dictionary[String, int] = {}
## 人物等级之外额外给的经验，现在只有测试包的“测试加料”会给。
var extra_xp := 0
## 首领：打赢过的、亲眼见过的；没镶上去的特殊晶体、拿到的特殊图纸、几份抗体。见 Bosses。
var felled: Dictionary[String, bool] = {}
var met: Dictionary[String, bool] = {}
var gems: Dictionary[String, int] = {}
var plans: Dictionary[String, bool] = {}
var antibody := 0
## 输给每个首领几次，打赢就不记了。
var boss_losses: Dictionary[String, int] = {}
## 拆掉的物件编号 -> 第几夜过后长回来，-1 是不会再来。
var taken: Dictionary[int, int] = {}
## 砍到一半的物件编号 -> 已经给到几成，走开或者读档都接着砍，不会重复给。
var cut: Dictionary[int, float] = {}

var _random := RandomNumberGenerator.new()
var _tool_hits: Dictionary[String, Weapon] = {}


func _init() -> void:
	car_health = build.durability()


## 车棚里那个空位，车头朝马路。
static func bay_pose() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, PI * 0.5), WorldMap.LANDMARKS["bay"])


## 现在拿什么打：拿着工具就抡工具，单手一件，一下只打得到一个。
func weapon() -> Weapon:
	if tool != "" and not is_zombie:
		if not _tool_hits.has(tool):
			_tool_hits[tool] = Weapon.of([_TOOL_HITS[tool]])
		return _tool_hits[tool]
	return own_weapon()


## 不管手上是不是工具，配着的那把武器。
func own_weapon() -> Weapon:
	if is_zombie or equipped < 0 or equipped >= weapons.size():
		return Weapon.fists()
	return weapons[equipped]


func has_tool(id: String) -> bool:
	return Tech.TOOLS.has(id) and Tech.tool_level(lit, id) > 0


## 把工具拿在手上，空文字是换回武器。返回换成了没有。
func hold_tool(id: String) -> bool:
	if is_zombie or id == tool or id != "" and not has_tool(id):
		return false
	tool = id
	return true


## 拆这件东西现在该换成哪件工具。手上这件就行、徒手能拆，或者那件还没做出来，都是空的。
func tool_for(prop: String) -> String:
	var wanted := Props.tool_of(prop)
	return "" if is_zombie or wanted == tool or Tech.tool_problem(lit, prop) != "" else wanted


## 手上拿的不对时说一句该拿什么，不缺工具才问这个。
func hand_problem(prop: String) -> String:
	var wanted := tool_for(prop)
	return "" if wanted == "" else "要拿%s才%s" % [Tech.tool_name(self, wanted), Tech.TOOLS[wanted]["verb"]]


## 装到炮台上的武器，没有就是 null。
func turret_gun() -> Weapon:
	return weapons[turret_weapon] if turret_weapon >= 0 and turret_weapon < weapons.size() else null


## 把第几把武器拿在手上，返回换成了没有。
func hold(index: int) -> bool:
	if is_zombie or index == equipped and tool == "" or index < 0 or index >= weapons.size():
		return false
	take_up(index)
	return true


## 拿在手上，快捷栏里没有它就补进去。返回 false 表示快捷栏没地方了。
func take_up(index: int) -> bool:
	var before := "weapon:%d" % equipped
	equipped = index
	tool = ""
	return quick.take_up(self, before)


## 把一把武器拆掉，随机收回一半部件。返回收回了什么。
func scrap_weapon(index: int) -> Array[String]:
	Bosses.take_out(self, index)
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
		for i in _random.randi_range(FORGE_PARTS.x, FORGE_PARTS.y):
			var pool := parts.keys().filter(can_forge)
			if pool.is_empty():
				break
			var id: String = pool[_random.randi_range(0, pool.size() - 1)]
			use_part(id)
			made.add(id)
	made.roll(forge_luck(), _random, Gear.known_kinds(self))
	made.quality = mini(made.quality, forge_cap())
	made.trim_perks()
	gain_weapon(made)
	return made


## 合成最好能出到哪一档品质，跟着车和工具走。
func forge_cap() -> int:
	return Weapon.QUALITIES.size() - 1 if build.car_level >= 5 else (3 if lit.has("power") else (2 if build.is_home() else 1))


## 这件部件现在能不能丢进炉子：还没有铁皮小屋时不会造枪。
func can_forge(id: String) -> bool:
	return build.is_home() or not Components.ALL[id].has("core")


func synthesize_problem(chosen: Array[String] = []) -> String:
	if not Weapon.forging:
		return "合成先收起来了，照配方做"
	if not lit.has("forge"):
		return "先在“成长”里点亮“合成炉”"
	if not chosen.all(can_forge):
		return "还不会造枪，先把车升到 2 级（铁皮小屋）"
	if weapons.size() >= MAX_WEAPONS:
		return "武器架满了，先拆掉一把"
	if chosen.is_empty() and parts.keys().filter(can_forge).reduce(func(total: int, id: String) -> int: return total + parts[id], 0) < FORGE_PARTS.x:
		return "至少要 %d 件部件，去外面拆点东西" % FORGE_PARTS.x
	return ""


func part_count() -> int:
	return parts.values().reduce(func(total: int, count: int) -> int: return total + count, 0)


func strengthen_problem(index: int) -> String:
	var price := weapons[index].upgrade_cost()
	if price.is_empty():
		return "已经强化到顶"
	var short: int = price[1] - hero.crystals[price[0]]
	return build.cost_problem(weapons[index].upgrade_materials()) if short <= 0 else "还缺%s %d 颗，打丧尸会掉" % [Hero.CRYSTALS[price[0]]["name"], short]


## 用晶体和材料强化一把武器，每级固定多一成。返回品质升了没有。
func strengthen(index: int) -> bool:
	if strengthen_problem(index) != "":
		return false
	var price := weapons[index].upgrade_cost()
	hero.crystals[price[0]] -= price[1]
	build.pay(weapons[index].upgrade_materials())
	return weapons[index].upgrade(forge_luck(), _random)


## 直接得到一把武器，手上空着就拿起来。
func gain_weapon(made: Weapon) -> void:
	weapons.append(made)
	if equipped < 0:
		equipped = weapons.size() - 1


func _forget_weapon(index: int) -> void:
	weapons.remove_at(index)
	if turret_weapon == index:
		turret_weapon = -1
	elif turret_weapon > index:
		turret_weapon -= 1
	if equipped >= index:
		var lost := equipped == index
		equipped = maxi(equipped - 1, 0 if not weapons.is_empty() else -1)
		if lost:
			quick.take_up(self, "")


# ---- 等级 ----

## 人物几级，从 1 开始。经验由做过的事算出来，不单独存。
func hero_level() -> int:
	return Hero.level_at(hero_xp())


## 一共攒了多少经验：拆东西、打丧尸、走到新地方、做完任务都算。
func hero_xp() -> int:
	return Hero.XP["salvage"] * salvaged + Hero.XP["kill"] * kills + Hero.XP["place"] * seen.size() + Hero.XP["step"] * step + extra_xp


## 这一级已经攒了多少、一共要多少。满级时 y 是 0。
func hero_progress() -> Vector2i:
	var level := hero_level()
	if level >= Hero.LEVELS.size():
		return Vector2i.ZERO
	return Vector2i(hero_xp() - Hero.LEVELS[level - 1], Hero.LEVELS[level] - Hero.LEVELS[level - 1])


## 车升一级，材料已经投满。
func raise_car() -> void:
	if build.raise_problem() == "":
		build.invested.erase(build.car_project())
		grow_car(build.car_level + 1)


## 直接变成第几级车。拆下来的部件放回包里，车损坏的程度不变；刚装上墙和门的小屋是新的。
func grow_car(level: int) -> void:
	var ratio := car_health / maxf(1.0, build.durability()) if build.is_home() else 1.0
	var moving_in := not build.is_home()
	for part in build.grow_to(level):
		gain_part(part)
	car_health = maxf(1.0, build.durability() * ratio)
	fuel = minf(fuel, build.tank())
	# 家里的合成炉搬上车，变成一张工作台，收在背包里等着摆。
	if moving_in and build.is_home() and lit.has("forge") and not build.owns("workbench"):
		build.gain_found("workbench")


## 林婶送的旧熔炉，放在背包里等着摆进车里，“熔炉”也算学会了。车上已经有一台就不给。返回给了没有。
func gain_lin_furnace() -> bool:
	if flags.has("lin_furnace"):
		return false
	flags["lin_furnace"] = true
	if not lit.has("furnace"):
		Tech.light(self, "furnace")
	if build.owns("furnace"):
		return false
	build.gain_found("furnace")
	return true


## 测试包里的“测试加料”：工坊全点亮，材料装满，人满级，车能一级级往上升。
func gift() -> void:
	for id in Tech.CAR_PARTS:
		build.fitted[id] = true
	for id in Tech.NODES:
		if not lit.has(id) and Tech.is_open_now(id):
			Tech.light(self, id)
	_fill_up()
	factory.gain_experience(60)
	for id in Catalog.FACILITIES:
		if Catalog.is_found_item(id) and build.found.get(id, 0) == 0:
			build.gain_found(id)
	for id in Components.ALL:
		parts[id] = maxi(parts.get(id, 0), 2)
	if build.car_level < 2:
		grow_car(2)
	for flag in Catalog.FINDS:
		flags[flag] = true
	extra_xp = maxi(extra_xp, Hero.LEVELS[-1])
	_fill_up()
	supplies["ammo"] = maxi(supplies["ammo"], 120)
	for tier in Hero.TIERS:
		hero.crystals[tier] += 10


func _fill_up() -> void:
	for material in Catalog.MATERIALS:
		build.materials[material] = maxi(build.materials[material], build.storage())


func max_health() -> float:
	var base := (160.0 if is_zombie else 100.0) + hero.bonus("body") + vigor * VIGOR_HEALTH + (Crew.HOT_HEALTH if hot_meal else 0.0)
	return base * (0.5 if food <= 0.0 else 1.0)


func melee_damage() -> float:
	return (36.0 if is_zombie else weapon().melee_damage()) * (1.0 + hero.bonus("power"))


## 枪的伤害倍数，车顶的炮台不算人的枪法。
func gun_power() -> float:
	return 1.0 + hero.bonus("aim")


func swing_seconds() -> float:
	return (0.78 if is_zombie else weapon().swing_seconds()) / ((1.0 + hero.bonus("speed")) * (1.0 + skills.haste()))


## 用做得出的最好的工具拆完这件东西要几秒。
func salvage_seconds(prop: String, loot_seed := 1) -> float:
	return Tech.salvage_seconds(lit, prop, piece_count(prop, loot_seed), _vigour())


## 抡一下几秒。大力气、睡得饱都更快，丧尸力气大。
func chop_seconds(prop: String) -> float:
	return Tech.beat(lit, prop, _vigour())


func _vigour() -> float:
	return (1.5 if is_zombie else 1.0) * (1.0 + hero.bonus("power") + vigor * VIGOR_SPEED)


## 这件东西一共能掉几份，至少算一份。一下掉几份见 Tech.PER_HIT。
func piece_count(prop: String, loot_seed: int) -> int:
	return maxi(1, _pieces(prop, loot_seed).size())


## 已经砍到 done 成，再砍一下到几成。
func next_cut(prop: String, loot_seed: int, done: float) -> float:
	var all := piece_count(prop, loot_seed)
	return minf(1.0, float(roundi(done * all) + Tech.per_hit(lit, prop)) / all)


func gain_crystal(tier: String) -> void:
	hero.crystals[tier] += 1


# ---- 拆东西 ----

## 身上能背几件。手推车推着走，有了车以后就留在车上了。
func bag_size() -> int:
	return POCKETS + (PACK_ROOM if lit.has("pack") else 0) + (CART_ROOM if has_cart() else 0)


## 背包已经占了几格，散料砍满一整件才算一格。
func bag_used() -> int:
	return bag.size() + floori(chip_load + 0.01)


func is_loaded() -> bool:
	return not bag.is_empty() or not chips.is_empty()


## 背包里装的都是什么，散料按最多的那样算成木头堆或者石头。手推车上照这个摆。
func cargo() -> Array[String]:
	var result := bag.duplicate()
	for i in floori(chip_load + 0.01):
		result.append("log_pile" if chips.get("wood", 0) >= chips.get("stone", 0) else "stones")
	return result


## 背包整个丢下或者倒空。
func empty_bag() -> void:
	bag.clear()
	chips.clear()
	chip_load = 0.0


## 手推车还在用。
func has_cart() -> bool:
	return lit.has("cart") and not build.is_home()


## 现在拆不了的原因：工具不够、东西太沉，或者背包满了，免得垃圾白白丢掉。
func bag_problem(prop: String) -> String:
	var tool := Tech.tool_problem(lit, prop)
	if tool != "" and not is_zombie:
		return tool
	if prop == "dead_sedan" and build.stage == CarBuild.Stage.PARTS and not lit.has("cart"):
		return "发动机太沉，先造一辆手推车来拉"
	if Props.ALL[prop]["cost"].is_empty() or bag_used() < bag_size():
		return ""
	return "背满了，回%s倒进料堆" % ("车边" if build.stage != CarBuild.Stage.PARTS else "家里")


## 拆走一件，记下哪一夜以后长回来。
func take_spot(spot: ZonePlan.Spot) -> void:
	var gone := spot.hidden != "" or spot.fixed or spot.prop in ["blockade", "fallen_trunk"]
	if spot.prop == "fallen_trunk":
		# 三棵都锯开，车才进得了沼泽。
		var left := ["mire_log1", "mire_log2", "mire_road"].filter(func(flag: String) -> bool: return not flags.has(flag))
		if not left.is_empty():
			flags[left[0]] = true
	if spot.prop == "blockade":
		# 两辆都切开，隧道才算通。
		flags["tunnel" if flags.has("tunnel_half") else "tunnel_half"] = true
	cut.erase(spot.id)
	var pit := Props.VEINS.has(spot.prop) and Yard.pit().has_point(Vector2(spot.position.x, spot.position.z))
	taken[spot.id] = -1 if gone else nights + (PIT_NIGHTS if pit else REGROW_NIGHTS if spot.prop in Props.RAW else RESTOCK_NIGHTS)


## 一件东西总共能掰下来什么，按掰的先后排：[哪一类, 编号, 几个]。木头石头全是散料；
## 别的是部件、补给和一半的材料，剩下一半在壳里。补给一次给整份，材料和部件一件一件掉。
func _pieces(prop: String, loot_seed: int) -> Array[Array]:
	var amounts: Dictionary = Props.ALL[prop]["cost"] if prop in Props.RAW else Props.chipped(prop)
	var groups: Array[Array] = []
	for material: String in amounts:
		groups.append(["materials", material, amounts[material]])
	for id in Props.components(prop, loot_seed, build.extra_salvage()):
		groups.append(["comps", id, 1])
	var rows: Array[Array] = []
	for group in groups:
		for i: int in group[2]:
			rows.append([(i + 0.5) / group[2], rows.size(), group[0], group[1], 1])
	var supplies := Props.supplies(prop, loot_seed)
	for id: String in supplies:
		rows.append([0.5, rows.size(), "supplies", id, supplies[id]])
	rows.sort()
	return rows


## 砍中一下：从 from 成砍到 to 成，掰下来的马上装进背包，in_car 时直接进料堆。
## 返回 {materials, comps, supplies}，都是编号 -> 几个。分几下砍，加起来都一样多。
func chip(prop: String, loot_seed: int, from: float, to: float, in_car := false) -> Dictionary:
	var result := {"materials": {}, "comps": {}, "supplies": {}}
	var pieces := _pieces(prop, loot_seed)
	for piece in pieces.slice(floori(pieces.size() * from + 0.001), floori(pieces.size() * to + 0.001)):
		var got: Dictionary = result[piece[2]]
		got[piece[3]] = got.get(piece[3], 0) + piece[4]
	for id: String in result["comps"]:
		gain_part(id, result["comps"][id])
	gain_supplies(result["supplies"])
	if in_car:
		build.gain(result["materials"])
	else:
		for material: String in result["materials"]:
			chips[material] = chips.get(material, 0) + result["materials"][material]
		if prop in Props.RAW:
			chip_load += to - from
	return result


## 拆掉一件物件，前面已经掰下来 done 成。返回 {junk, materials, comps, supplies, found}。
## 剩下的壳是垃圾，放进背包，in_car 时直接放进后备箱；junk 表示有没有带上垃圾。
func salvage(prop: String, loot_seed: int, hidden := "", in_car := false, done := 0.0) -> Dictionary:
	salvaged += 1
	var result := chip(prop, loot_seed, done, 1.0, in_car)
	var junk: bool = not Props.ALL[prop]["cost"].is_empty() and not prop in Props.RAW
	if junk and in_car:
		junk = stow(prop)
	elif junk:
		bag.append(prop)
	result["junk"] = junk
	result["found"] = hidden
	if hidden != "":
		build.gain_found(hidden)
	if Props.ALL[prop].has("kit"):
		flags["kit_" + str(Props.ALL[prop]["kit"])] = true
	return result


## 一件垃圾倒进料堆：木头石头直接变成材料；
## 别的有分解机就排队等它拆，没有就自己动手拆开。放不下返回 false。
## whole 是没有一下一下砸过的整件，比如开车撞下来的。
func stow(prop: String, whole := false) -> bool:
	if prop in Props.RAW or not factory.owns("grinder"):
		var made: Dictionary = Props.ALL[prop]["cost"].duplicate()
		if not prop in Props.RAW:
			for material: String in {} if whole else Props.chipped(prop):
				made[material] -= Props.chipped(prop)[material]
		if made.keys().all(func(material: String) -> bool: return build.materials[material] >= build.storage()):
			return false
		build.gain(made)
		for material: String in made:
			factory.totals[material] = factory.totals.get(material, 0) + made[material]
		return true
	if not factory.store(prop):
		return false
	if whole:
		build.gain(Props.chipped(prop))
	return true


## 把背着的一种散料全丢掉。
func drop_chips(material: String) -> void:
	var total := 0
	for id in chips:
		total += chips[id]
	chip_load *= 1.0 - float(chips.get(material, 0)) / maxi(1, total)
	chips.erase(material)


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
	while bag.has(prop) and stow(prop):
		bag.erase(prop)
		moved += 1
	return moved


## 从后备箱拿回背包，背不下的留在车上。返回拿了几件。
func take_back(prop: String) -> int:
	var moved := 0
	while factory.trunk.has(prop) and bag_used() < bag_size():
		factory.throw_away(prop)
		bag.append(prop)
		moved += 1
	return moved


## 把背包倒进料堆，返回倒进去的垃圾。放不下的留在身上。
func unload() -> Array[String]:
	var moved: Array[String] = []
	var before := 0
	for material in chips:
		before += chips[material]
	if before > 0:
		var lost := build.gain(chips)
		var after := 0
		for material: String in chips.keys():
			var left: int = lost.get(material, 0)
			factory.totals[material] = factory.totals.get(material, 0) + chips[material] - left
			after += left
			chips[material] = left
			if left == 0:
				chips.erase(material)
		chip_load *= float(after) / before
	for prop: String in bag.duplicate():
		if stow(prop):
			bag.erase(prop)
			moved.append(prop)
	return moved


# ---- 拼第一辆车 ----

## 还没装上去的部件编号，按装的顺序。
func car_parts_left() -> Array[String]:
	var left: Array[String] = []
	left.assign(Tech.CAR_PARTS.keys().filter(func(id: String) -> bool: return not build.fitted.has(id)))
	return left


## 这样部件为什么还装不上，手上有就返回空。
func car_part_problem(id: String) -> String:
	var info := Tech.CAR_PARTS[id]
	if info.has("kit"):
		return "" if flags.has("kit_" + id) else info["where"]
	if info.has("cost"):
		var short := build.cost_problem(info["cost"])
		return "" if short == "" else "%s，%s" % [info["where"], short]
	var have: int = parts.get(info["comp"], 0)
	return "" if have >= info["count"] else info["where"] + (" %d / %d" % [have, info["count"]] if info["count"] > 1 else "")


## 接下来能装哪一样，没有返回空。车架要第一个装。
func next_car_part() -> String:
	for id in car_parts_left():
		if car_part_problem(id) == "":
			return id
		if id == "frame":
			return ""
	return ""


## 装上一样，七样齐了车就能开。
func fit_car_part(id: String) -> bool:
	if build.fitted.has(id) or car_part_problem(id) != "" or id != "frame" and not build.fitted.has("frame"):
		return false
	var info := Tech.CAR_PARTS[id]
	if info.has("cost"):
		build.pay(info["cost"])
	elif info.has("comp"):
		for i: int in info["count"]:
			use_part(info["comp"])
	build.fitted[id] = true
	if car_parts_left().is_empty():
		grow_car(1)
		fuel = maxf(fuel, 15.0)
	return true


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


## 做一件挂件或者炮台。第一座炮台带着一箱弹药，只送一次。返回送了几发。
func make_mount(id: String) -> int:
	var first := not flags.has("first_gun") and build.armed_slots().is_empty() and not build.kits.keys().any(func(kit: String) -> bool: return Catalog.is_gun(kit.get_slice("/", 0)))
	if not build.make_mount(id) or not Catalog.is_gun(id):
		return 0
	flags["first_gun"] = true
	if not first:
		return 0
	gain_supplies({"ammo": FIRST_AMMO})
	return FIRST_AMMO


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
		gain_supplies({RECIPES[id].get("as", id): gives})
	return true


## 每片护栏补一点，补满的从名单里去掉。
func mend_fence(amount: float) -> void:
	for index: int in fence.keys():
		fence[index] += amount
		if fence[index] >= build.camp_value("fence", "health"):
			fence.erase(index)


# ---- 身体 ----

## 受到攻击。丧尸咬伤会增加感染，防具两样都挡一些。acid 是被酸液喷到。
func hurt(damage: float, bite: float, acid := false) -> void:
	var home := build.is_home()
	var cut := Gear.totals(self)
	health = maxf(0.0, health - damage * (1.0 if home else EARLY_DAMAGE) * (1.0 - cut["damage"]) * (Gear.acid_share(self) if acid else 1.0) * skills.hurt_share())
	if not is_zombie:
		var worse := infection + bite * (1.0 if home else EARLY_BITE) * maxf(0.2, (1.0 - hero.bonus("will")) * (1.0 - cut["infection"]))
		infection = maxf(infection, minf(infection_cap(), worse))


## 感染最多涨到多少。手上有血清，或者住进小屋做得了血清，才会涨满。
func infection_cap() -> float:
	return TURN_AT if build.is_home() or supplies["serum"] > 0 else SAFE_INFECTION


func must_choose() -> bool:
	return not is_zombie and infection >= TURN_AT and infection_cap() >= TURN_AT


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
	skills.drop()
	health = max_health()


## 先用急救包，没受伤也能拿来压感染；丧尸不能用急救包，吃东西回血。
func heal() -> bool:
	if health >= max_health() and (is_zombie or infection <= 0.0):
		return false
	if not is_zombie and supplies["medkit"] > 0:
		supplies["medkit"] -= 1
		health = minf(max_health(), health + MEDKIT_HEAL)
		infection = maxf(0.0, infection - MEDKIT_CLEAN)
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

## 开出去一段路，烧油。没油了返回 false。
func burn_fuel(meters: float) -> bool:
	fuel = maxf(0.0, fuel - meters * FUEL_PER_KM * 0.001)
	return fuel > 0.0


## 时间往前走：肚子会饿。天黑或者天亮的那一刻返回 dusk、dawn。
func pass_time(delta: float) -> String:
	food = maxf(0.0, food - delta * DAY_FOOD / (DayClock.DAY_SECONDS + DayClock.NIGHT_SECONDS))
	health = minf(health, max_health())
	var turned := clock.tick(delta)
	if turned == "dusk":
		waves_done = 0
		siege = flags.has("synth") and not flags.has("vaccine") and is_near_lab()
	return turned


## 车停在研究所，夜里才守得住合成机。
func is_near_lab() -> bool:
	return build.is_home() and WorldMap.zone_of(WorldMap.index_at(car_pose.origin)) == Quests.LAB_ZONE


## 撑到了天亮。in_car 是人在车里，能睡个好觉。返回给玩家看的几行字。
func finish_night(in_car := true) -> Array[String]:
	var lines: Array[String] = []
	nights += 1
	beaten = 0
	Quests.spend_night(self)
	if build.is_home():
		threat = maxi(threat, mini(threat + 1, THREAT_CAPS[build.car_level - 1]))
	door = DOOR_HEALTH
	vigor = home_rest(in_car)
	if in_car:
		skills.rest()
	if _regrow() > 0:
		lines.append("一些树和废品又长了出来")
	var kitchen := _has("kitchen") or _has("water")
	var grown := (1 if _has("planter") else 0) + (1 if _has("fridge") else 0)
	if grown > 0:
		supplies["food"] += grown
		lines.append("种植箱和冰箱给了 %d 份食物" % grown)
	Crew.morning(self, lines)
	if kitchen and not (crew.has("xiaoman") and _has("kitchen")):
		food = minf(100.0, food + 12.0)
		lines.append("热水热饭，饱食 +12")
	if in_car and build.is_home():
		var rest := 60.0 if _has("bed") else 25.0
		health = minf(max_health(), health + rest)
		lines.append("%s，生命 +%d" % ["在床上打了个盹" if _has("bed") else "在座位上将就一夜", int(rest)])
	if not build.is_home() and lit.has("straw") and not is_zombie and infection > 0.0:
		infection = maxf(0.0, infection - 15.0)
		lines.append("在床上歇了一夜，感染 -15")
	if in_car and not is_zombie and infection > 0.0 and _has("bed"):
		var better := 20.0 + (Crew.NURSED if crew.has("baizhi") else 0.0)
		infection = maxf(0.0, infection - better)
		lines.append("%s，感染 -%d" % ["白芷守了你一夜" if crew.has("baizhi") else "好好休息", int(better)])
	if vigor > 0:
		lines.append("在“%s”里醒来精神很好：手快 %d%%，生命上限 +%d" % [Catalog.HOME_LEVELS[vigor]["name"], roundi(vigor * VIGOR_SPEED * 100), int(vigor * VIGOR_HEALTH)])
	if not fence.is_empty():
		fence.clear()
		lines.append("趁天亮把护栏修好了")
	if flags.has("can_joined"):
		car_health = minf(build.durability(), car_health + 100.0)
		lines.append("阿灿修了车，耐久 +100")
	return lines


## 今晚睡一觉，明天精神有几级。车里得有床，家布置得越好越高。
func home_rest(in_car: bool) -> int:
	return build.home_level() if in_car and build.is_home() and _has("bed") else 0


## 车被拆烂了：丧尸抢走四分之一的材料，钢材除外，天亮了才散。返回丢了什么。
## 守合成机输了不抢东西。平时连着输，从第二夜起也不再抢，车剩得多一些，免得越输越没法再来。
## door 是车门口，刚好连输两夜的早上那里多一只箱子，一轮连输只有一次。
func wreck_car(door := Vector3.INF) -> Dictionary:
	var lost := {}
	var again := beaten > 0 and not siege
	for material in build.materials if not siege and not again else {}:
		# 钢材太沉，它们搬不动；不然林婶给的那几块被抢走，还没有熔炉的人就卡住了。
		var amount := build.materials[material] / 4 if material != "steel" else 0
		if amount > 0:
			lost[material] = amount
			build.materials[material] -= amount
	car_health = build.durability() * (0.8 if again else 0.6)
	if beaten == 1 and again and door != Vector3.INF:
		relief = door
	if siege:
		lose_siege()
	else:
		beaten = mini(beaten + 1, 3)
	clock.skip_to_dawn()
	return lost


## 车门口那只箱子里有什么。
func relief_box() -> Dictionary[String, int]:
	var box := RELIEF.duplicate()
	box["ammo"] = RELIEF_AMMO.get(build.car_level, RELIEF["ammo"])
	return box


## 打开车门口那只箱子。
func take_relief() -> void:
	gain_supplies(relief_box())
	relief = Vector3.INF


## 倒下以后醒来，至少有多少生命。连着输了两夜就多缓一缓，守合成机的那一夜照旧。
func wake_health(after_siege := false) -> float:
	return max_health() * 0.6 if beaten >= 2 and not after_siege else minf(FAINT_HEALTH, max_health())


## 合成机停了：车烂了、人倒下了，或者走开了。下一个夜晚才会重新响起来。
func lose_siege() -> void:
	siege = false
	siege_losses = mini(siege_losses + 1, 3)


## 今晚的丧尸有多凶。最后一夜不跟着天数涨，回头多攒几天再来只会更轻松。
## 平时一夜比一夜凶，后来慢一些，也不会凶过车的等级：车还小的时候慢慢来，不会被天数追着打。
func danger() -> int:
	if siege:
		return mini(threat, SIEGE_DANGER)
	# 首领要一个个磨，后面得多熬几夜，过了这一夜就两夜才凶一档。
	var late := threat if threat <= SLOW_FROM else SLOW_FROM + (threat - SLOW_FROM) / 2
	return late if build.car_level >= Catalog.CAR_LEVELS.size() else mini(late, build.car_level)


## 刚输过，这一夜该手下留情几分。
func leniency() -> int:
	return siege_losses if siege else beaten


## 最后一夜该备多少弹药：这几座炮台从天黑打到天亮的用量。那一夜丧尸不断，炮台几乎不停，试下来差不多就是这个数。
func siege_ammo() -> int:
	var second := 0.0
	for slot in build.armed_slots():
		var gun: Dictionary = Catalog.MOUNTS[build.mounted[slot]]["gun"]
		var custom := turret_gun() if slot == build.custom_slot() else null
		second += custom.ammo_per_shot() * 0.5 / custom.fire_seconds() if custom != null else float(gun["ammo"]) / float(gun["seconds"])
	if build.has("ammo"):
		second *= RACK_SPEED * RACK_THRIFT
	return maxi(90, ceili(second * DayClock.NIGHT_SECONDS / 10.0) * 10)


## 守最后一夜该备好哪些东西：每项写着现在有多少，ready 是够不够。
func siege_checklist() -> Array[Dictionary]:
	var guns := build.armed_slots()
	var best := 0
	for slot in guns:
		best = maxi(best, build.gun_levels[slot])
	var ammo := siege_ammo()
	return [
		{"text": "弹药 %d / %d，够炮台打到天亮" % [supplies["ammo"], ammo], "ready": supplies["ammo"] >= ammo},
		{"text": "车体 %d / %d" % [int(car_health), int(build.durability())], "ready": car_health >= build.durability() * 0.8},
		{"text": "护栏 %s" % ("还没造" if build.levels["fence"] == 0 else ("%d 级" % build.levels["fence"] if build.camp.has("fence") else "还在背包里")), "ready": build.camp.has("fence")},
		{"text": "炮台 %d 座，最高 %d 级" % [guns.size(), best], "ready": guns.size() >= 2 or best >= 3},
	]


## 今晚的来法，见 Foes.KINDS，空的是平常的一夜。没守住的话 threat 不涨，重来还是同一种，能照着准备。
func night_kind() -> String:
	return "" if siege or not build.is_home() else Foes.KINDS.get(threat, "")


## 车不到 6 级，第 8 夜就少来几只。
func small_car() -> bool:
	return build.car_level < 6


## 换上消防车以后，后两波从几只开始涨。
const _FIRE_FROM := 7


## 夜里有几波尸潮，每波几只。没有车的头几夜没有；骨架车的发动机声会引来一小波；
## 住进小屋以后每守一夜就更难。
func night_waves() -> Array[int]:
	if build.stage == CarBuild.Stage.PARTS or not build.is_home() and nights < QUIET_NIGHTS:
		return []
	if not build.is_home() or threat == 0 and build.armed_slots().is_empty():
		return [2, 3]
	var bigger := 2 if build.body == "fire" else 0
	if siege:
		var waves: Array[int] = []
		for count in SIEGE_WAVES:
			waves.append(maxi(2, count + bigger - leniency()))
		# 每放进去一份抗体少守一波，少的是前面的，零号跟着的那一波不会少。
		for i in antibody:
			waves.remove_at(1)
		return waves
	var strength := maxi(2, 2 + floori(mini(danger(), 12) * 1.4) + bigger - leniency() * 2)
	match night_kind():
		"both":
			return [2, strength, strength]
		"guns":
			return [2, maxi(2, strength - 2), maxi(2, strength - 1)]
		"heavy":
			return [1, 2, 2 if leniency() == 0 else 1]
		"mixed":
			var fewer := int(small_car())
			return [maxi(2, strength - 6), maxi(2, strength - 4 - fewer), maxi(2, strength - 2 - fewer)]
	# 第 8 夜来得少而精，再往后几夜一只一只加回来，不然一夜之间多出一倍，刚换上大车的人接不住。
	var spare := 5 - 2 * maxi(0, threat - Foes.KINDS.keys().max() - 1)
	if threat > Foes.KINDS.keys().max() and spare > 0:
		strength = maxi(mini(strength, 4), strength - spare)
	if bigger > 0:
		# 刚换上消防车那几夜也一只一只加，第一次就有一半机会守得住。
		# 连着输的那几只从封顶以后再减，不然封顶一挡就等于没减。
		strength = mini(strength, maxi(_FIRE_FROM, threat - 3) - leniency())
	# 头一波只来一半，听见动静还来得及收拾，真正凶的在后半夜。
	# 头一回守车，最后一波也少一只。
	return [maxi(2, ceili(strength * 0.5)), strength, strength + (2 if danger() > 0 else 1)]


func _has(id: String) -> bool:
	return build.has(id)


## 到日子的东西长回来。返回一共几件。
func _regrow() -> int:
	var count := 0
	for id: int in taken.keys():
		if taken[id] >= 0 and nights >= taken[id]:
			taken.erase(id)
			count += 1
	return count


# ---- 存档 ----

func to_dict() -> Dictionary:
	return {
		"car": build.to_dict(), "parts": parts,
		"weapons": weapons.map(func(item: Weapon) -> Dictionary: return item.to_dict()),
		"equipped": equipped, "tool": tool, "turret": turret_weapon,
		"health": health, "food": food, "infection": infection, "zombie": is_zombie,
		"fuel": fuel, "car_health": car_health, "supplies": supplies,
		"factory": factory.to_dict(), "bag": bag, "chips": chips, "chip_load": chip_load, "canister": canister, "cut": cut, "saved_at": Time.get_unix_time_from_system(),
		"car_at": [car_pose.origin.x, car_pose.origin.z, car_pose.basis.get_euler().y],
		"trail": trail.to_array() if not build.wagons().is_empty() else [],
		"wagons_at": wagons_at.map(func(pose: Transform3D) -> Array: return [pose.origin.x, pose.origin.z, pose.basis.get_euler().y]),
		"step": Quests.STEPS[step]["id"], "flags": flags.keys(), "nights": nights, "beaten": beaten, "siege_losses": siege_losses, "kills": kills,
		"salvaged": salvaged, "hero": hero.to_dict(), "skills": skills.to_dict(), "jobs": jobs.to_dict(), "roadside": roadside.to_dict(), "hour": clock.hour, "day": clock.day, "waves": waves_done, "wave_left": wave_left, "siege": siege, "guard": guard.to_dict(),
		"camp": camp_out, "fence": fence, "crew": crew, "hot_meal": hot_meal,
		"worn": worn, "armor": armor, "extra_xp": extra_xp, "pace": 2, "bosses": Bosses.to_dict(self), "quick": quick.to_dict(self),
		"map": WorldMap.EDITION, "taken": taken, "seen": seen.keys(), "dropped": dropped, "relief": [relief.x, relief.z] if relief != Vector3.INF else [], "door": door, "vigor": vigor, "threat": threat,
		"foot": [foot.x, foot.z] if foot != Vector3.INF else [],
		"pin": [pin.x, pin.z] if pin != Vector3.INF else [],
	}


## JSON 里的数字都是小数，这里转回整数；缺的、坏的内容用初始值。
static func from_dict(data: Dictionary) -> GameState:
	var state := GameState.new()
	if data.is_empty():
		return state
	var saved_car: Variant = data.get("car")
	state.build = CarBuild.from_dict(saved_car if saved_car is Dictionary else {})
	for flag: Variant in _list(data, "flags"):
		state.flags[str(flag)] = true
	# 旧存档的合成机已经响过，回农场和工地那两趟不用跑，大件照样能去拿。
	if state.flags.has("synth"):
		state.flags[Quests.BIG_PARTS] = true
	state.factory = Factory.new(state.build)
	var saved_factory: Variant = data.get("factory")
	if saved_factory is Dictionary:
		state.factory.load_dict(saved_factory)
	for prop: Variant in _list(data, "bag"):
		if Props.ALL.has(str(prop)):
			state.bag.append(str(prop))
	state.chips.assign(_materials(data.get("chips")))
	state.canister = clampf(float(data.get("canister", 1.0)), 0.0, 1.0)
	state.chip_load = clampf(float(data.get("chip_load", 0.0)), 0.0, state.bag_size()) if not state.chips.is_empty() else 0.0
	var at := _list(data, "car_at")
	if at.size() == 3:
		state.car_pose = Transform3D(Basis(Vector3.UP, float(at[2])), Vector3(float(at[0]), 0, float(at[1])))
	state.trail.from_array(data.get("trail"), state.car_pose)
	for item: Variant in _list(data, "wagons_at"):
		if item is Array and item.size() == 3:
			state.wagons_at.append(Transform3D(Basis(Vector3.UP, float(item[2])), Vector3(float(item[0]), 0, float(item[1]))))
	if state.wagons_at.size() < state.build.wagons().size():
		state.build.hitched = true
	var pockets: Variant = data.get("parts")
	if pockets is Dictionary:
		for id: String in pockets:
			if Components.ALL.has(id) and int(pockets[id]) > 0:
				state.gain_part(id, int(pockets[id]))
	# 旧存档里投到一半的工程，部件退回包里。
	for id in state.build.returned:
		state.gain_part(id, state.build.returned[id])
	state.build.returned.clear()
	state.weapons.clear()
	for item: Variant in _list(data, "weapons"):
		var weapon := Weapon.new()
		for id in weapon.load_data(item):
			state.gain_part(id)
		if not weapon.is_empty() and state.weapons.size() < MAX_WEAPONS:
			state.weapons.append(weapon)
	state.equipped = clampi(int(data.get("equipped", -1)), -1, state.weapons.size() - 1)
	# 以前石斧石镐是一起做的。
	if not data.has("tool") and state.lit.has("stone"):
		state.lit["pick"] = true
	state.hold_tool(str(data.get("tool", "")))
	# 林婶的熔炉是后来加的，以前就交过滤芯的补上。
	if state.flags.has("herb"):
		state.gain_lin_furnace()
	state.turret_weapon = clampi(int(data.get("turret", -1)), -1, state.weapons.size() - 1)
	state.hero.load_dict(data.get("hero"))
	state.skills.load_dict(data.get("skills"))
	state.jobs.load_dict(data.get("jobs"))
	state.roadside.load_dict(data.get("roadside"))
	state.clock.hour = fposmod(float(data.get("hour", 8.0)), 24.0)
	state.clock.day = maxi(1, int(data.get("day", int(data.get("nights", 0)) + 1)))
	state.waves_done = maxi(0, int(data.get("waves", 0)))
	for kind: Variant in _list(data, "wave_left"):
		if (Foes.ALL.has(str(kind)) or str(kind) == "zero") and state.wave_left.size() < 40:
			state.wave_left.append(str(kind))
	state.siege = data.get("siege", false) == true
	state.guard.load_dict(data.get("guard"))
	state.camp_out = data.get("camp", false) == true
	var worn: Variant = data.get("fence")
	if worn is Dictionary:
		for index: Variant in worn:
			state.fence[int(str(index))] = maxf(0.0, float(worn[index]))
	Crew.load_dict(state, data.get("crew"))
	state.hot_meal = data.get("hot_meal", false) == true
	state.is_zombie = data.get("zombie", false) == true
	state.food = clampf(float(data.get("food", 80)), 0, 100)
	state.health = clampf(float(data.get("health", 100)), 1, state.max_health())
	state.infection = clampf(float(data.get("infection", 0)), 0, 100)
	state.fuel = clampf(float(data.get("fuel", 15)), 0, state.build.tank())
	state.car_health = clampf(float(data.get("car_health", 100)), 1, state.build.durability())
	var stock: Variant = data.get("supplies")
	if stock is Dictionary:
		for kind in state.supplies:
			state.supplies[kind] = maxi(0, int(stock.get(kind, 0)))
	state.door = clampf(float(data.get("door", DOOR_HEALTH)), 0.0, DOOR_HEALTH)
	state.vigor = clampi(int(data.get("vigor", 0)), 0, Catalog.HOME_LEVELS.size() - 1)
	state.threat = maxi(0, int(data.get("threat", 0)))
	for index: Variant in _list(data, "seen"):
		state.seen[clampi(int(index), 0, WorldMap.count() - 1)] = true
	var marked := _list(data, "pin")
	if marked.size() == 2:
		state.pin = Vector3(float(marked[0]), 0, float(marked[1]))
	if data.has("foot"):
		var stood := _list(data, "foot")
		state.foot = Vector3(float(stood[0]), 0, float(stood[1])) if stood.size() == 2 else Vector3.INF
	if not state.build.is_home() and state.foot == Vector3.INF:
		state.foot = START
	var bag_left: Variant = data.get("dropped")
	if bag_left is Dictionary and bag_left.get("at") is Array and bag_left["at"].size() == 2 and bag_left.get("bag") is Array:
		state.dropped = {"at": [float(bag_left["at"][0]), float(bag_left["at"][1])],
			"bag": bag_left["bag"].filter(func(prop: Variant) -> bool: return Props.ALL.has(str(prop))),
			"chips": _materials(bag_left.get("chips")), "load": maxf(0.0, float(bag_left.get("load", 0.0)))}
	var left := _list(data, "relief")
	if left.size() == 2:
		state.relief = Vector3(float(left[0]), 0, float(left[1]))
	state.saved_at = float(data.get("saved_at", 0.0))
	state.step = Quests.load_step(data.get("step"), state.flags)
	state.nights = maxi(0, int(data.get("nights", 0)))
	state.beaten = clampi(int(data.get("beaten", 0)), 0, 3)
	state.siege_losses = clampi(int(data.get("siege_losses", 0)), 0, 3)
	state.kills = maxi(0, int(data.get("kills", 0)))
	state.salvaged = maxi(0, int(data.get("salvaged", 0)))
	state.extra_xp = maxi(0, int(data.get("extra_xp", 0)))
	Gear.load_armor(state, data)
	Bosses.load_dict(state, data.get("bosses"))
	# 以前的版本守赢最后一夜却没拿到零号的东西，最后一夜不会再来，补上。
	if state.flags.has("vaccine"):
		Bosses.fell(state, "zero")
	var gone: Variant = data.get("taken")
	if gone is Dictionary:
		for id: Variant in gone:
			state.taken[int(str(id))] = int(gone[id])
	var half: Variant = data.get("cut")
	if half is Dictionary:
		for id: Variant in half:
			state.cut[int(str(id))] = clampf(float(half[id]), 0.0, 1.0)
	if int(data.get("map", 1)) != WorldMap.EDITION:
		state._move_to_new_map()
	state.quick.load_dict(state, data.get("quick"))
	if not data.has("pace"):
		# 那时的车没这么结实，伤了几成还是几成。
		state.car_health = minf(state.car_health * 1.65, state.build.durability())
		# 升级改慢以前的存档：按原来的算几级就还是几级。
		var had := Hero.OLD_LEVELS.filter(func(needed: int) -> bool: return state.hero_xp() >= needed).size()
		state.extra_xp += maxi(0, Hero.LEVELS[had - 1] - state.hero_xp())
	return state


static func _materials(saved: Variant) -> Dictionary:
	var result := {}
	for id: Variant in saved if saved is Dictionary else {}:
		if Catalog.MATERIALS.has(str(id)) and int(saved[id]) > 0:
			result[str(id)] = int(saved[id])
	return result


## 存档是在旧地图上存的：拆过的东西对不上号，原来停车的地方可能盖了房子。
## 车挪到最近的马路上，人回到车里，还没有小屋就回家。
func _move_to_new_map() -> void:
	taken.clear()
	cut.clear()
	pin = Vector3.INF
	foot = Vector3.INF if build.is_home() else START
	relief = Vector3.INF
	wave_left.clear()
	if not dropped.is_empty():
		var lost := WorldMap.route(Vector3(dropped["at"][0], 0, dropped["at"][1]), START)[0]
		dropped["at"] = [lost.x, lost.z]
	if build.stage == CarBuild.Stage.PARTS:
		car_pose = bay_pose()
		return
	var way := WorldMap.route(car_pose.origin, WorldMap.LANDMARKS["bay"])
	var heading := way[1] - way[0] if way.size() > 1 else Vector3.FORWARD
	car_pose = Transform3D(Basis.looking_at(heading.normalized() if heading.length() > 0.5 else Vector3.FORWARD), way[0])
	trail.reset(car_pose)
	wagons_at.clear()
	camp_out = false
	if not build.wagons().is_empty():
		build.hitched = true


static func _list(data: Dictionary, key: String) -> Array:
	var value: Variant = data.get(key)
	return value if value is Array else []
