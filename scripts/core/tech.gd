class_name Tech
extends RefCounted
## 解锁树：从两手空空到一辆会打仗的房车。想调成长快慢，只改这个文件。
## 每个节点要先点亮前面的，再往里投材料，可以分很多次。不碰画面。

const LINES: Dictionary[String, String] = {
	"car": "车", "tool": "工具", "shop": "工坊", "fight": "武器和防御", "life": "生存",
}
const ERAS: Array[String] = ["徒手", "铁器", "机械", "电力"]

## line 哪一条线    era 哪个时代    needs 要先点亮哪些    cost、comps 投多少材料和部件
## plan 要先找到的图纸，是 GameState.flags 里的名字    auto 不用投料，条件到了自己亮
## icon 图标编号，见 Icons    gives 点亮以后有什么
const NODES: Dictionary[String, Dictionary] = {
	# ---- 工坊 ----
	"bench": {"name": "木工作台", "line": "shop", "era": 0, "needs": [], "icon": "facility:workbench",
		"cost": {"wood": 8, "stone": 2}, "gives": "修车铺里支起一张台子，能做工具了"},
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
	"stone": {"name": "石斧石镐", "line": "tool", "era": 0, "needs": ["bench"], "icon": "tool:stone",
		"cost": {"wood": 4, "stone": 6}, "gives": "能砍树、砸木家具、敲矿石"},
	"crowbar": {"name": "铁斧和撬棍", "line": "tool", "era": 1, "needs": ["stone"], "icon": "tool:iron",
		"cost": {"scrap": 10, "wood": 6}, "gives": "砍得快一倍，一棵树多得一半木头；能撬铁皮柜、家电、轮胎"},
	"wrench": {"name": "扳手", "line": "tool", "era": 1, "needs": ["crowbar"], "icon": "tool:wrench",
		"cost": {"scrap": 14, "stone": 6}, "gives": "能拆报废车，卸下发动机和电瓶"},
	"power": {"name": "电锯和切割机", "line": "tool", "era": 2, "needs": ["wrench", "furnace"], "icon": "tool:power",
		"cost": {"steel": 12, "parts": 12, "electronics": 8}, "gives": "眨眼放倒一棵树；能拆发电机、钢筋和堵路的废车"},
	"drone": {"name": "拾荒无人机", "line": "tool", "era": 3, "needs": ["power", "circuit"], "icon": "facility:drone",
		"cost": {"steel": 10, "electronics": 24, "plastic": 24}, "gives": "车里能造无人机，自己飞出去捡东西"},
	# ---- 车 ----
	"cart": {"name": "手推车", "line": "car", "era": 0, "needs": ["bench"], "icon": "tool:cart",
		"cost": {"wood": 20, "scrap": 4}, "gives": "一次多背 14 件，发动机这样的大件也拉得动"},
	"frame": {"name": "骨架车", "line": "car", "era": 1, "needs": ["cart"], "icon": "tool:frame", "auto": true,
		"cost": {}, "gives": "找齐 7 样部件，在车棚里拼起来就能开"},
	"hut": {"name": "铁皮小屋", "line": "car", "era": 2, "needs": ["frame"], "icon": "body:taxi",
		"cost": {"scrap": 44, "wood": 40, "glass": 8, "cloth": 10}, "gives": "给骨架装上墙和门，能进去、能住人、能布置"},
	"van": {"name": "面包车", "line": "car", "era": 2, "needs": ["hut", "furnace"], "icon": "body:van", "plan": "plan_van",
		"cost": {"steel": 16, "scrap": 40, "parts": 10}, "gives": "“改造”里能换面包车，车厢也能加长"},
	"storey": {"name": "加盖楼层", "line": "car", "era": 2, "needs": ["van"], "icon": "track:storey",
		"cost": {"steel": 14, "wood": 60, "glass": 10}, "gives": "“改造”里能在车顶上盖第二层"},
	"fire": {"name": "消防车", "line": "car", "era": 3, "needs": ["van"], "icon": "body:fire", "plan": "plan_fire",
		"cost": {"steel": 40, "parts": 30, "electronics": 16}, "gives": "“改造”里能换消防车，还能盖到三层"},
	# ---- 武器和防御 ----
	"spear": {"name": "木矛", "line": "fight", "era": 0, "needs": ["bench"], "icon": "tool:spear",
		"cost": {"wood": 6, "stone": 3}, "gives": "一根够得着丧尸、丧尸够不着你的矛"},
	"board": {"name": "木板封门", "line": "fight", "era": 0, "needs": ["bench"], "icon": "tool:board",
		"cost": {"wood": 14}, "gives": "修车铺的门封上，夜里丧尸得先砸门"},
	"forge": {"name": "合成炉", "line": "fight", "era": 1, "needs": ["crowbar", "spear"], "icon": "facility:forge",
		"cost": {"stone": 16, "scrap": 12}, "gives": "把部件丢进炉子，随机合成近战武器"},
	"fence": {"name": "护栏和地刺", "line": "fight", "era": 1, "needs": ["board", "crowbar"], "icon": "track:fence",
		"cost": {"wood": 30, "scrap": 14}, "gives": "有了小屋以后，“改造”里能造折叠护栏和地刺"},
	"turret": {"name": "机枪塔", "line": "fight", "era": 2, "needs": ["forge", "hut"], "icon": "mount:turret",
		"cost": {"scrap": 24, "parts": 8}, "gives": "车顶架起第一座机枪塔，自动开火；还能合成枪"},
	"scatter": {"name": "霰弹炮和炮架", "line": "fight", "era": 2, "needs": ["turret", "furnace"], "icon": "mount:scatter",
		"cost": {"steel": 8, "scrap": 30, "parts": 10}, "gives": "“改造”里能装霰弹炮，营地能立炮架"},
	"steel_fence": {"name": "钢护栏和升降架", "line": "fight", "era": 2, "needs": ["fence", "furnace"], "icon": "track:lift",
		"cost": {"steel": 14, "scrap": 30}, "gives": "护栏换成钢的，营地多一座升降高台"},
	"flamer": {"name": "喷火塔和榴弹炮", "line": "fight", "era": 3, "needs": ["scatter"], "icon": "mount:mortar",
		"cost": {"steel": 20, "parts": 20, "plastic": 20}, "gives": "“改造”里能装喷火塔和榴弹炮"},
	"tesla": {"name": "电弧塔和电网", "line": "fight", "era": 3, "needs": ["scatter", "circuit"], "icon": "mount:tesla", "plan": "plan_tesla",
		"cost": {"steel": 24, "electronics": 30, "glass": 16}, "gives": "电弧塔、通电地刺；合成能出传说武器"},
	# ---- 生存 ----
	"fire_pit": {"name": "篝火", "line": "life", "era": 0, "needs": [], "icon": "track:campfire",
		"cost": {"wood": 5, "stone": 4}, "gives": "修车铺门口生一堆火，站在旁边慢慢回血"},
	"straw": {"name": "草床", "line": "life", "era": 0, "needs": ["fire_pit"], "icon": "facility:bed",
		"cost": {"wood": 8, "cloth": 2}, "gives": "夜里能在修车铺睡觉，时间过得快"},
	"pack": {"name": "大背包", "line": "life", "era": 1, "needs": ["straw"], "icon": "tool:pack",
		"cost": {"cloth": 14, "wood": 6}, "gives": "身上多背 8 件"},
	"train": {"name": "人物属性", "line": "life", "era": 1, "needs": ["straw"], "icon": "stat:body",
		"cost": {"wood": 12, "cloth": 6}, "gives": "打丧尸掉的晶体能用来练力量、体质、枪法"},
	"kitchen": {"name": "厨房和净水器", "line": "life", "era": 2, "needs": ["hut", "furnace"], "icon": "facility:kitchen",
		"cost": {"steel": 6, "glass": 14, "scrap": 16}, "gives": "车里能造厨房、冰箱、净水器，每天早上有热饭"},
	"solar": {"name": "太阳能和种植箱", "line": "life", "era": 3, "needs": ["kitchen", "circuit"], "icon": "mount:solar",
		"cost": {"steel": 10, "glass": 24, "electronics": 16}, "gives": "车顶铺太阳能板，车里种粮食"},
}

## 骨架车的七样部件，按装上去的顺序。comp 是背包里的部件，cost 是用材料现做，kit 是独一份的大件。
const CAR_PARTS: Dictionary[String, Dictionary] = {
	"frame": {"name": "车架", "kit": true, "where": "修车铺后院的废铁堆，要撬棍"},
	"engine": {"name": "发动机", "comp": "engine", "count": 1, "where": "镇子北口的黄色轿车，要扳手"},
	"battery": {"name": "电瓶", "comp": "battery", "count": 1, "where": "镇子北口的蓝色皮卡，要扳手"},
	"wheels": {"name": "4 个轮子", "comp": "tire", "count": 4, "where": "修车铺后墙边的轮胎堆，要撬棍"},
	"steering": {"name": "方向盘", "comp": "steering", "count": 1, "where": "随便哪辆报废轿车，要扳手"},
	"seat": {"name": "座椅", "cost": {"wood": 6, "cloth": 8}, "where": "木头和布料现做"},
	"tank": {"name": "油箱", "cost": {"scrap": 12}, "where": "废铁现敲一个"},
}
## 没有手推车搬不动的部件。
const BULKY: Array[String] = ["engine"]

## 工具有几档，每档砍树、敲石头一次得几成材料、动手多快。
const TIER_NAMES: Array[String] = ["徒手", "石斧石镐", "铁斧和撬棍", "电锯和切割机"]
const YIELDS: Array[float] = [1.0, 1.0, 1.5, 2.5]
const SPEEDS: Array[float] = [1.0, 1.0, 2.0, 5.0]
## 物件表里的 time 乘上这个，就是用石斧要几秒。
const _PACE := 2.4

## 合成武器的品质，到第几个时代最高能出到哪一档。
const FORGE_CAPS: Array[int] = [1, 1, 2, 3]


static func title(id: String) -> String:
	return NODES[id]["name"]


## 现在用的是第几档工具。
static func tier(lit: Dictionary) -> int:
	return 3 if lit.has("power") else (2 if lit.has("crowbar") else (1 if lit.has("stone") else 0))


## 这件东西现在拆不拆得动，拆不动时说要什么。
static func tool_problem(lit: Dictionary, prop: String) -> String:
	var needed: int = Props.TOOL.get(prop, 1)
	if tier(lit) < needed:
		return "要%s才拆得动" % TIER_NAMES[needed]
	if prop in Props.WRENCH and not lit.has("wrench"):
		return "螺丝锈死了，要一把扳手"
	return ""


## 用现在的家伙拆这件东西要几秒。boost 是武器和力气加的倍数。
static func salvage_seconds(lit: Dictionary, prop: String, boost: float) -> float:
	return Props.ALL[prop]["time"] * _PACE / (SPEEDS[tier(lit)] * boost)


## 前面的都点亮了没有。
static func is_open(lit: Dictionary, id: String) -> bool:
	return NODES[id]["needs"].all(func(other: String) -> bool: return lit.has(other))


## 为什么还不能点亮，投满了返回空。
static func problem(state: GameState, id: String) -> String:
	var info := NODES[id]
	if state.lit.has(id):
		return "已经点亮"
	for other: String in info["needs"]:
		if not state.lit.has(other):
			return "先点亮“%s”" % title(other)
	if info.has("plan") and not state.flags.has(info["plan"]):
		return "还缺图纸：%s" % plan_hint(info["plan"])
	if info.get("auto", false):
		return "去车棚装车，还差 %d 样" % state.car_parts_left().size()
	var left := state.build.project_left("tech:" + id, info)
	return "" if left.is_empty() else "还差" + Catalog.describe(left)


static func plan_hint(plan: String) -> String:
	return {"plan_van": "在荒野公路的加油站里", "plan_fire": "在烂尾工地的工具棚里", "plan_tesla": "在生物研究所的机房里"}[plan]


## 往里投手上有的材料，满了就点亮。返回投了什么；点亮了的话 state.lit 里就有它了。
static func invest(state: GameState, id: String) -> Dictionary:
	var info := NODES[id]
	if state.lit.has(id) or not is_open(state.lit, id) or info.get("auto", false) or info.has("plan") and not state.flags.has(info["plan"]):
		return {}
	var put := state.build.invest("tech:" + id, info, state.parts)
	if state.build.project_left("tech:" + id, info).is_empty():
		light(state, id)
	return put


## 点亮，当场给出它带来的东西。
static func light(state: GameState, id: String) -> void:
	state.lit[id] = true
	state.build.invested.erase("tech:" + id)
	match id:
		"spear":
			state.gain_weapon(Weapon.of(["sign_pole", "knife"]))
		"hut":
			state.build.stage = CarBuild.Stage.HOME
			state.build.on_tech()
			state.car_health = state.build.durability()
		"turret":
			state.build.give_turret()
		"grinder":
			state.build.on_tech()


## 现在够得着、还没点亮的节点，材料越齐的越靠前。
static func reachable(state: GameState) -> Array[String]:
	var result: Array[String] = []
	for id in NODES:
		if not state.lit.has(id) and is_open(state.lit, id) and not NODES[id].get("auto", false) \
				and (not NODES[id].has("plan") or state.flags.has(NODES[id]["plan"])):
			result.append(id)
	return result


## 手上的材料一口气投满就能点亮的节点有几个，界面上用来亮小红点。
static func ready_count(state: GameState) -> int:
	return reachable(state).filter(func(id: String) -> bool:
		var left := state.build.project_left("tech:" + id, NODES[id])
		return left.keys().all(func(item: String) -> bool:
			return (state.build.materials if Catalog.MATERIALS.has(item) else state.parts).get(item, 0) >= left[item])).size()
