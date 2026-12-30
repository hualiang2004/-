class_name Tech
extends RefCounted
## 工坊的解锁树：工具、机器和过日子的东西，只看材料。车和车载武器看车辆等级，见 Garage；
## 人的武器和防具看人物等级，见 Gear。想调成长快慢，改这三个文件。
## 每个节点要先点亮前面的，再往里投材料，可以分很多次。不碰画面。

const LINES: Dictionary[String, String] = {
	"car": "搬运", "tool": "工具", "shop": "工坊", "fight": "武器", "life": "生存",
}
const ERAS: Array[String] = ["徒手", "铁器", "机械", "电力"]

## 造价乘几倍：先看 PRICES 里有没有点名，没有就按时代。下面写的是底数。调前期快慢只改这里。
const PRICES: Dictionary[String, int] = {"bench": 3, "stone": 4, "pick": 4, "fire_pit": 2, "cart": 4, "crowbar": 6, "wrench": 6}
const ERA_PRICES: Array[int] = [3, 4, 5, 6]
const CAR_PART_PRICE := 8

## line 哪一条线    era 哪个时代    needs 要先点亮哪些    cost、comps 投多少材料和部件
## icon 图标编号，见 Icons    gives 点亮以后有什么
static var NODES: Dictionary[String, Dictionary] = _priced({
	# ---- 工坊 ----
	"bench": {"name": "木工作台", "line": "shop", "era": 0, "needs": [], "icon": "facility:workbench",
		"cost": {"wood": 8, "stone": 2}, "gives": "支起一张台子，能做工具了"},
	"grinder": {"name": "分解机", "line": "shop", "era": 1, "needs": ["crowbar"], "icon": "facility:grinder",
		"cost": {"scrap": 20, "parts": 3, "wood": 10}, "gives": "机器拆垃圾，比手拆多得三成材料，关掉游戏也在干"},
	"furnace": {"name": "熔炉", "line": "shop", "era": 1, "needs": ["crowbar"], "icon": "facility:furnace",
		"cost": {"stone": 30, "scrap": 8}, "gives": "废铁加木头炼成钢材，后面的机械都靠它"},
	"lathe": {"name": "车床和弹药机", "line": "shop", "era": 2, "needs": ["grinder", "furnace"], "icon": "facility:lathe",
		"cost": {"steel": 6, "parts": 8, "scrap": 16}, "gives": "车里能造零件车床和弹药机"},
	"circuit": {"name": "电子台", "line": "shop", "era": 2, "needs": ["lathe"], "icon": "facility:circuit",
		"cost": {"steel": 6, "electronics": 12, "plastic": 14}, "gives": "车里能造电子台，电瓶组也能再升"},
	"refinery": {"name": "炼油炉", "line": "shop", "era": 3, "needs": ["lathe"], "icon": "facility:refinery",
		"cost": {"steel": 14, "parts": 14, "glass": 12}, "gives": "车里能造炼油炉，不用再满地找油"},
	"lab": {"name": "制药台", "line": "shop", "era": 3, "needs": ["circuit"], "icon": "facility:lab",
		"cost": {"steel": 10, "glass": 24, "electronics": 14}, "gives": "车里能造制药台，自己做急救包"},
	# ---- 工具 ----
	"stone": {"name": "石斧", "line": "tool", "era": 0, "needs": ["bench"], "icon": "tool:axe1",
		"cost": {"wood": 2, "stone": 3}, "gives": "拿在手上砍树、劈木头家具"},
	"pick": {"name": "石镐", "line": "tool", "era": 0, "needs": ["stone"], "icon": "tool:pick1",
		"cost": {"wood": 2, "stone": 3}, "gives": "拿在手上敲石头矿、铁矿和碎墙"},
	"crowbar": {"name": "铁工具", "line": "tool", "era": 1, "needs": ["stone", "pick"], "icon": "tool:crowbar",
		"cost": {"scrap": 10, "wood": 6}, "gives": "铁斧和铁镐一下掉两份，敲得动铜矿和硫磺矿；撬棍能撬铁皮柜、家电、轮胎"},
	"wrench": {"name": "扳手", "line": "tool", "era": 1, "needs": ["crowbar"], "icon": "tool:wrench",
		"cost": {"scrap": 14, "stone": 6}, "gives": "能拆报废车，卸下发动机和电瓶"},
	"power": {"name": "电动工具", "line": "tool", "era": 2, "needs": ["wrench", "furnace"], "icon": "tool:axe3",
		"cost": {"steel": 12, "parts": 12, "electronics": 5}, "gives": "电锯、风镐一下掉四份；切割机能拆发电机、钢筋和堵路的废车"},
	"drone": {"name": "拾荒无人机", "line": "tool", "era": 3, "needs": ["power", "circuit"], "icon": "facility:drone",
		"cost": {"steel": 10, "electronics": 24, "plastic": 24}, "gives": "车里能造无人机，自己飞出去捡东西"},
	# ---- 车 ----
	"cart": {"name": "手推车", "line": "car", "era": 0, "needs": ["bench"], "icon": "tool:cart",
		"cost": {"wood": 20, "scrap": 4}, "gives": "一次多背 24 件，发动机这样的大件也拉得动"},
	# ---- 武器和防御 ----
	"spear": {"name": "木矛", "line": "fight", "era": 0, "needs": ["bench"], "icon": "tool:spear",
		"cost": {"wood": 6, "stone": 3}, "gives": "一根够得着丧尸、丧尸够不着你的矛"},
	"board": {"name": "木板封门", "line": "fight", "era": 0, "needs": ["bench"], "icon": "tool:board",
		"cost": {"wood": 14}, "gives": "家门封上，夜里丧尸得先砸门"},
	"forge": {"name": "合成炉", "line": "fight", "era": 1, "needs": ["crowbar", "spear"], "icon": "tool:forge",
		"cost": {"stone": 16, "scrap": 12}, "gives": "把部件丢进炉子，随机合成近战武器；车有了小屋再给一张车上用的工作台"},
	# ---- 生存 ----
	"fire_pit": {"name": "篝火", "line": "life", "era": 0, "needs": [], "icon": "track:campfire",
		"cost": {"wood": 5, "stone": 4}, "gives": "在屋外生一堆火，站在旁边慢慢回血"},
	"straw": {"name": "修好床", "line": "life", "era": 0, "needs": ["fire_pit"], "icon": "tool:straw",
		"cost": {"wood": 8, "cloth": 2}, "gives": "把塌了的床修好，夜里能在家睡觉，时间过得快"},
	"pack": {"name": "大背包", "line": "life", "era": 1, "needs": ["straw"], "icon": "tool:pack",
		"cost": {"cloth": 14, "wood": 6}, "gives": "身上多背 12 件"},
	"train": {"name": "人物属性", "line": "life", "era": 1, "needs": ["straw"], "icon": "stat:body",
		"cost": {"wood": 12, "cloth": 6}, "gives": "打丧尸掉的晶体能用来练力量、体质、枪法"},
	"kitchen": {"name": "厨房和净水器", "line": "life", "era": 2, "needs": ["furnace"], "icon": "facility:kitchen",
		"cost": {"steel": 6, "glass": 14, "scrap": 16}, "gives": "车里能造厨房、冰箱、净水器，每天早上有热饭"},
	"solar": {"name": "种植箱", "line": "life", "era": 3, "needs": ["kitchen", "circuit"], "icon": "facility:planter",
		"cost": {"steel": 10, "glass": 24, "electronics": 16}, "gives": "车里能种粮食，电瓶组能升到最高"},
})

## 骨架车的七样部件，按装上去的顺序。comp 是背包里的部件，cost 是用材料现做，kit 是独一份的大件。
static var CAR_PARTS: Dictionary[String, Dictionary] = _priced_parts({
	"frame": {"name": "车架", "kit": true, "where": "家后院的废铁堆，要撬棍"},
	"engine": {"name": "发动机", "comp": "engine", "count": 1, "where": "镇子北口的黄色轿车，要扳手"},
	"battery": {"name": "电瓶", "comp": "battery", "count": 1, "where": "镇子北口的蓝色皮卡，要扳手"},
	"wheels": {"name": "4 个轮子", "comp": "tire", "count": 4, "where": "家后墙边的轮胎堆，要撬棍"},
	"steering": {"name": "方向盘", "comp": "steering", "count": 1, "where": "随便哪辆报废轿车，要扳手"},
	"seat": {"name": "座椅", "cost": {"wood": 6, "cloth": 8}, "where": "木头和布料现做"},
	"tank": {"name": "油箱", "cost": {"scrap": 12}, "where": "废铁现敲一个"},
})
## 没有手推车搬不动的部件。
const BULKY: Array[String] = ["engine"]

## 四件工具，拿在手上才用得了。哪样东西要哪一件见 Props.tool_of()。
## names、icons、models 按档次排，空的是这一档还没有。升级在原处换，不多占格子。    verb 用它干活怎么说
## swing 用它干活的招式，见 ActorModel.swing()
const TOOLS: Dictionary[String, Dictionary] = {
	"axe": {"names": ["", "石斧", "铁斧", "电锯"], "icons": ["", "tool:axe1", "tool:axe2", "tool:axe3"], "models": ["", "tool_axe_1", "tool_axe_2", "tool_axe_3"], "verb": "砍得动", "swing": "chop_tree"},
	"pick": {"names": ["", "石镐", "铁镐", "风镐"], "icons": ["", "tool:pick1", "tool:pick2", "tool:pick3"], "models": ["", "tool_pick_1", "tool_pick_2", "tool_pick_3"], "verb": "敲得动", "swing": "mine"},
	"crowbar": {"names": ["", "", "撬棍", "切割机"], "icons": ["", "", "tool:crowbar", "tool:cutter"], "models": ["", "", "tool_crowbar", "tool_cutter"], "verb": "拆得动", "swing": "pry"},
	"wrench": {"names": ["", "", "扳手", "扳手"], "icons": ["", "", "tool:wrench", "tool:wrench"], "models": ["", "", "tool_wrench", "tool_wrench"], "verb": "拆得动", "swing": "pry"},
}
## 点亮这几个节点，新做好的那件当场拿在手上。
const MAKES: Dictionary[String, String] = {"stone": "axe", "pick": "pick", "crowbar": "crowbar", "wrench": "wrench"}
## 每一档抡一下掉几份东西、一下几秒。工具越好砍完得越快，同一棵树给的一样多。
const PER_HIT: Array[int] = [1, 1, 2, 4]
const BEATS: Array[float] = [1.2, 1.2, 1.0, 0.8]
## 抡到几成的时候打中，和 ActorModel.HIT_AT 一样。
const _HIT_AT := 0.45


static func _priced(all: Dictionary) -> Dictionary[String, Dictionary]:
	var result: Dictionary[String, Dictionary] = {}
	for id: String in all:
		result[id] = Catalog.priced(all[id], PRICES.get(id, ERA_PRICES[all[id]["era"]]))
	return result


static func _priced_parts(all: Dictionary) -> Dictionary[String, Dictionary]:
	var result: Dictionary[String, Dictionary] = {}
	for id: String in all:
		result[id] = Catalog.priced(all[id], CAR_PART_PRICE)
	return result


static func title(id: String) -> String:
	return NODES[id]["name"]


## 现在用的是第几档工具。
static func tier(lit: Dictionary) -> int:
	return 3 if lit.has("power") else (2 if lit.has("crowbar") else (1 if lit.has("stone") else 0))


## 这件工具现在是第几档，0 是还没有。
static func tool_level(lit: Dictionary, id: String) -> int:
	var now := tier(lit)
	match id:
		"axe":
			return now
		"pick":
			return now if lit.has("pick") or now >= 2 else 0
		"crowbar":
			return now if now >= 2 else 0
		"wrench":
			return maxi(2, now) if lit.has("wrench") else 0
	return 0


static func tool_name(state: GameState, id: String) -> String:
	return TOOLS[id]["names"][tool_level(state.lit, id)]


## 拿在手里的样子，给 ActorModel.hold_tool()。
static func tool_model(lit: Dictionary, id: String) -> String:
	return TOOLS[id]["models"][tool_level(lit, id)]


## 拿它干活用哪一招，三档的机器都是端着一直抵着。
static func tool_swing(lit: Dictionary, id: String) -> String:
	return "" if id == "" else ("grind" if tool_level(lit, id) >= 3 and id != "wrench" else TOOLS[id]["swing"])


static func tool_icon(state: GameState, id: String) -> String:
	return TOOLS[id]["icons"][tool_level(state.lit, id)]


## 拆这件东西用第几档的家伙。空手就能拆的，跟着手上最好的工具走。
static func level_for(lit: Dictionary, prop: String) -> int:
	var id := Props.tool_of(prop)
	return tier(lit) if id == "" else tool_level(lit, id)


## 这件东西现在有没有工具拆得动，没有时说要做什么。手上拿没拿对看 GameState.hand_problem()。
static func tool_problem(lit: Dictionary, prop: String) -> String:
	var id := Props.tool_of(prop)
	var needed: int = Props.TOOL.get(prop, 1)
	if id == "" or tool_level(lit, id) >= needed:
		return ""
	return "螺丝锈死了，要一把扳手" if id == "wrench" else "要%s才%s，去“成长”里做" % [TOOLS[id]["names"][needed], TOOLS[id]["verb"]]


## 用现在的家伙拆这件东西，抡一下几秒。boost 是力气加的倍数。
static func beat(lit: Dictionary, prop: String, boost: float) -> float:
	return BEATS[level_for(lit, prop)] / boost


## 抡一下掉几份。
static func per_hit(lit: Dictionary, prop: String) -> int:
	return PER_HIT[level_for(lit, prop)]


## 还剩 pieces 份东西，从头抡到拆完要几秒。
static func salvage_seconds(lit: Dictionary, prop: String, pieces: int, boost: float) -> float:
	return (ceili(maxi(1, pieces) / float(per_hit(lit, prop))) - 1 + _HIT_AT) * beat(lit, prop, boost)


## 这个节点现在有没有用，没用的不在成长页上出现。
static func is_open_now(id: String) -> bool:
	return id != "forge" or Weapon.forging


## 前面的都点亮了没有。
static func is_open(lit: Dictionary, id: String) -> bool:
	return NODES[id]["needs"].all(func(other: String) -> bool: return lit.has(other))


## 为什么还不能点亮，投满了返回空。
static func problem(state: GameState, id: String) -> String:
	var info := NODES[id]
	if state.lit.has(id):
		return "已经点亮"
	if not is_open_now(id):
		return "先收起来了"
	for other: String in info["needs"]:
		if not state.lit.has(other):
			return "先点亮“%s”" % title(other)
	var left := state.build.project_left("tech:" + id, info)
	return "" if left.is_empty() else "还差" + Catalog.describe(left)


## 往里投手上有的材料，满了就点亮。返回投了什么；点亮了的话 state.lit 里就有它了。
static func invest(state: GameState, id: String) -> Dictionary:
	var info := NODES[id]
	if state.lit.has(id) or not is_open_now(id) or not is_open(state.lit, id):
		return {}
	var put := state.build.invest("tech:" + id, info, state.parts)
	if state.build.project_left("tech:" + id, info).is_empty():
		light(state, id)
		if MAKES.has(id):
			state.hold_tool(MAKES[id])
	return put


## 点亮，当场给出它带来的东西。
static func light(state: GameState, id: String) -> void:
	state.lit[id] = true
	state.build.invested.erase("tech:" + id)
	match id:
		"spear":
			state.gain_weapon(Weapon.of(["sign_pole", "knife"]))
		"grinder":
			state.build.on_tech()
		"straw":
			# 修的是屋里那张，不用重新摆。
			state.build.homestead.put_back("straw")


## 现在够得着、还没点亮的节点，材料越齐的越靠前。
static func reachable(state: GameState) -> Array[String]:
	var result: Array[String] = []
	for id in NODES:
		if not state.lit.has(id) and is_open_now(id) and is_open(state.lit, id):
			result.append(id)
	return result


## 手上的材料一口气投满就能点亮的节点有几个，界面上用来亮小红点。
static func ready_count(state: GameState) -> int:
	return reachable(state).filter(func(id: String) -> bool:
		var left := state.build.project_left("tech:" + id, NODES[id])
		return left.keys().all(func(item: String) -> bool:
			return (state.build.materials if Catalog.MATERIALS.has(item) else state.parts).get(item, 0) >= left[item])).size()
