class_name Quests
extends RefCounted
## 主线一步接一步，屏幕上永远告诉玩家下一步做什么、往哪走。
## 每一步写清楚目标、所在区域和要找的东西；是否完成由 _is_done 判断。

const STEPS: Array[Dictionary] = [
	{"id": "salvage", "text": "拆 6 样东西：靠近发蓝光的物件，按“拆”", "zone": 0},
	{"id": "craft", "text": "回车上点“武器”，用拆下的部件拼一把武器"},
	{"id": "sample", "text": "去诊所，从冷柜里取出病毒样本", "zone": 0, "target": "sample"},
	{"id": "van", "text": "攒废铁和零件，在“改造”里换成面包车"},
	{"id": "night", "text": "回到车里点“过夜”，守住你的车"},
	{"id": "farm", "text": "开车去农场，找林婶", "zone": 1, "target": "lin"},
	{"id": "filter", "text": "去工地找净水滤芯，和林婶换草药", "zone": 2, "target": "filter"},
	{"id": "deliver", "text": "把滤芯送回农场，交给林婶", "zone": 1, "target": "lin"},
	{"id": "lab", "text": "开往研究所，把样本和草药放进合成机", "zone": 3, "target": "synth"},
	{"id": "final", "text": "回到车里点“过夜”，守住合成机到天亮", "zone": 3},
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


static func index_of(id: String) -> int:
	for i in STEPS.size():
		if STEPS[i]["id"] == id:
			return i
	return -1


## 区域能不能去，不能时说明原因。
static func zone_problem(state: GameState, zone: int) -> String:
	if zone in [1, 2] and state.nights == 0:
		return "先守过第一夜"
	if zone == 3 and not state.flags.has("herb"):
		return "先拿到草药"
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
		"craft":
			return state.weapons.any(func(weapon: Weapon) -> bool: return weapon.pieces.size() >= 2)
		"sample":
			return state.flags.has("sample")
		"van":
			return state.build.body != "taxi"
		"night":
			return state.nights >= 1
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
