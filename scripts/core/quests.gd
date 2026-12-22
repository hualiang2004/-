class_name Quests
extends RefCounted
## 主线一步接一步，屏幕上永远告诉玩家下一步做什么、往哪走。
## 每一步写清楚目标、所在区域和要找的东西；是否完成由 _is_done 判断。

## 合成机在哪个区域。
const LAB_ZONE := 3

const STEPS: Array[Dictionary] = [
	{"id": "salvage", "text": "拆 6 样东西：走到东西旁边，按住攻击键砸开", "zone": 0},
	{"id": "grind", "text": "回到车上点“工坊”，等分解机把垃圾变成材料"},
	{"id": "order", "text": "在“工坊”里交掉第一张订单"},
	{"id": "gun", "text": "点“改造”，在炮台页把车顶的机枪塔升到 2 级"},
	{"id": "craft", "text": "回车上点“武器”，把部件丢进炉子，随机合成一把"},
	{"id": "stat", "text": "打丧尸捡晶体，点右上角的背包，升一级人物属性"},
	{"id": "sample", "text": "去诊所，从冷柜里取出病毒样本", "zone": 0, "target": "sample"},
	{"id": "camp", "text": "在“改造”的营地页造折叠护栏，停好车点右上角“展开营地”"},
	{"id": "night", "text": "天黑后丧尸又多又凶。守着车，撑到天亮"},
	{"id": "lathe", "text": "工坊升到 2 级，造一台零件车床"},
	{"id": "farm", "text": "开车去农场，找林婶", "zone": 1, "target": "lin"},
	{"id": "filter", "text": "去工地找净水滤芯，和林婶换草药", "zone": 2, "target": "filter"},
	{"id": "deliver", "text": "把滤芯送回农场，交给林婶", "zone": 1, "target": "lin"},
	{"id": "van", "text": "在“改造”里一点点投材料，把出租车换成面包车"},
	{"id": "lab", "text": "开往研究所，把样本和草药放进合成机", "zone": 3, "target": "synth"},
	{"id": "final", "text": "合成机要响一整夜。天黑后守在研究所，撑到天亮", "zone": 3},
	{"id": "free", "text": "疫苗做好了，世界在恢复。继续把车养成你的家"},
]

## 支线：救出机械师阿灿。
const CAN_COST := {"electronics": 10}


static func step(state: GameState) -> Dictionary:
	return STEPS[clampi(state.step, 0, STEPS.size() - 1)]


## 完成了就推进，返回新完成的步数。
static func advance(state: GameState) -> int:
	var before := state.step
	while state.step < STEPS.size() - 1 and _is_done(state, STEPS[state.step]["id"]):
		state.step += 1
	return state.step - before


## 0.3.0 及更早的存档里存的是第几步，那时还没有工坊这几步。
const _OLD_ORDER: Array[String] = ["salvage", "craft", "sample", "van", "night", "farm", "filter", "deliver", "lab", "final", "free"]


## 存档里存的是这一步的编号，以后插入新步骤也不会错位。
static func load_step(saved: Variant) -> int:
	if saved is float or saved is int:
		saved = _OLD_ORDER[clampi(int(saved), 0, _OLD_ORDER.size() - 1)]
	return maxi(0, index_of(str(saved)))


static func index_of(id: String) -> int:
	for i in STEPS.size():
		if STEPS[i]["id"] == id:
			return i
	return -1


## 区域能不能去，不能时说明原因。
static func zone_problem(state: GameState, zone: int) -> String:
	if zone in [1, 2, 5] and state.clock.day < 2:
		return "先撑过第一夜"
	if zone == LAB_ZONE and not state.flags.has("herb"):
		return "先拿到草药"
	if zone == LAB_ZONE and state.build.body == "taxi":
		return "路被废车堵死，出租车闯不过去"
	return ""


## 第二行提示：支线。
static func side_text(state: GameState) -> String:
	if state.flags.has("met_can") and not state.flags.has("can_joined"):
		return "支线：带 10 个电子件去工地救阿灿，车里要有一张床"
	return ""


static func _is_done(state: GameState, id: String) -> bool:
	match id:
		"salvage":
			return state.salvaged >= 6
		"grind":
			return state.factory.ground >= 4
		"order":
			return state.factory.delivered >= 1
		"gun":
			return state.build.armed_slots().size() >= 2 or state.build.gun_levels.values().any(func(level: int) -> bool: return level >= 2)
		"camp":
			return state.flags.has("camp")
		"lathe":
			return state.build.has("lathe")
		"craft":
			return state.weapons.any(func(weapon: Weapon) -> bool: return weapon.ids.size() >= 2)
		"stat":
			return state.hero.total_level() > 1
		"sample":
			return state.flags.has("sample")
		"van":
			return state.build.body != "taxi"
		"night":
			# 车被拆烂也算熬过来了，不卡主线。
			return state.clock.day >= 2
		"farm":
			return state.flags.has("met_lin")
		"filter":
			return state.flags.has("filter")
		"deliver":
			return state.flags.has("herb")
		"lab":
			return state.flags.has("synth")
		"final":
			return state.flags.has("vaccine")
	return false
