class_name Crew
extends RefCounted
## 上车一起过日子的伙伴：谁、要什么才肯来、吃多少、干多快。阿灿是更早的，规则在 Quests，不占这里的床位也不吃饭。
## 每人一份记录放在 GameState.crew：hungry 今天没吃上饭    rest 歇到第几天    load 扛在肩上还没卸的料。
## 不碰画面，人在哪儿、怎么走见 Mates。

## lines 走到跟前说话时说的：白天、夜里、下酸雨。
const ALL: Dictionary[String, Dictionary] = {
	"xiaoman": {"name": "小满", "job": "每天早上做一顿热饭", "lines": {
		"day": "“锅里还有，趁热。别站着吃，坐下！”",
		"night": "“外头闹它们的，我这灶上的火不能灭。”",
		"rain": "“下酸雨呢，窗缝我都拿布塞上了，喝口汤暖暖。”"}},
	"dashan": {"name": "大山", "job": "白天停车时去砍树", "lines": {
		"day": "“这片林子还行。……嗯，走了。”",
		"night": "“听见没有。……没事，有我。”",
		"rain": "“这雨烂木头。等停了再去。”"}},
	"baizhi": {"name": "白芷", "job": "每天早上用药草做血清", "lines": {
		"day": "“手伸出来我看看。……嗯，还是热的，好事。”",
		"night": "“睡吧。我听着你喘气呢，不对劲我叫你。”",
		"rain": "“别把手伸出去接。这雨落在伤口上，三天都收不了口。”",
		"mist": "“进雾之前先把罐子歇满。喘起来了就往回走，别逞强。”"}},
}
## 一人一天吃几份，没得吃干活慢一半。
const MEALS := 1
const HUNGRY := 0.5
## 家布置得最差和最好时，干活快慢差多少。
const PACE := Vector2(0.8, 1.3)
## 小满的热饭：饱食加多少，当天生命上限加多少；种植箱每天多收几份。
const HOT_MEAL := 30.0
const HOT_HEALTH := 10.0
const HARVEST := 2
## 冷库门外守着几只。
const COLD_GUARD := 4
## 救大山要用掉的。
const DASHAN_COST := {"medkit": 1}
## 白芷每天早上用几份药草做一支血清，车上存够几支就停；她在车上，睡一觉多退多少感染。
const SERUM_HERBS := 3
const SERUM_KEEP := 3
const NURSED := 20.0


static func aboard(state: GameState, id: String) -> bool:
	return state.crew.has(id)


static func beds(state: GameState) -> int:
	return state.build.placed.filter(func(item: Placement) -> bool: return item.id == "bed").size()


## 再上来一个人，床够不够；够了返回空。自己也要睡一张。
static func bed_problem(state: GameState) -> String:
	var short := state.crew.size() + 2 - beds(state)
	return "" if short <= 0 else "车里还差 %d 张床，一人一张" % short


static func join(state: GameState, id: String) -> void:
	state.crew[id] = {}


## 干活有多快，1 是平常。
static func pace(state: GameState, id: String) -> float:
	var home := state.build.home_level() / float(Catalog.HOME_LEVELS.size() - 1)
	return lerpf(PACE.x, PACE.y, home) * (HUNGRY if state.crew[id].get("hungry", false) else 1.0)


## 被打倒了，今天歇着。
static func is_resting(state: GameState, id: String) -> bool:
	return state.crew[id].get("rest", 0) > state.clock.day


static func knock_out(state: GameState, id: String) -> void:
	state.crew[id]["rest"] = state.clock.day + 1


## 说一句话，看是白天、夜里、在下酸雨，还是车停在沼泽里。
static func line(id: String, night: bool, rain: bool, mire := false) -> String:
	var lines: Dictionary = ALL[id]["lines"]
	if mire and lines.has("mist") and not night and not rain:
		return lines["mist"]
	return lines["night" if night else ("rain" if rain else "day")]


## 早上：小满先收菜，大家吃饭，再端上热饭；白芷吃饱了才做血清。返回说给玩家听的几行。
static func morning(state: GameState, lines: Array[String]) -> void:
	state.hot_meal = false
	if state.crew.is_empty():
		return
	if state.crew.has("xiaoman") and state.build.has("planter"):
		state.supplies["food"] += HARVEST
		lines.append("小满从种植箱里多收了 %d 份食物" % HARVEST)
	var eaten := 0
	var hungry: Array[String] = []
	for id: String in state.crew:
		var fed: bool = state.supplies["food"] >= MEALS
		if fed:
			state.supplies["food"] -= MEALS
			eaten += MEALS
			state.crew[id].erase("hungry")
		else:
			state.crew[id]["hungry"] = true
			hungry.append(ALL[id]["name"])
	if eaten > 0:
		lines.append("伙伴们吃掉 %d 份食物" % eaten)
	if not hungry.is_empty():
		lines.append("食物不够，%s饿着，干活慢一半" % "、".join(hungry))
	if state.crew.has("xiaoman") and state.build.has("kitchen"):
		state.hot_meal = not state.crew["xiaoman"].get("hungry", false)
		var filling := HOT_MEAL if state.hot_meal else HOT_MEAL * HUNGRY
		state.food = minf(100.0, state.food + filling)
		lines.append("小满做了热饭，饱食 +%d%s" % [int(filling), "，今天生命上限 +%d" % int(HOT_HEALTH) if state.hot_meal else ""])
	if state.crew.has("baizhi") and not state.crew["baizhi"].get("hungry", false) and state.supplies["serum"] < SERUM_KEEP and state.build.materials["herb"] >= SERUM_HERBS:
		state.build.materials["herb"] -= SERUM_HERBS
		state.supplies["serum"] += 1
		lines.append("白芷用 %d 份药草做了一支血清" % SERUM_HERBS)


# ---- 存档 ----

static func load_dict(state: GameState, data: Variant) -> void:
	state.crew.clear()
	for id: Variant in data if data is Dictionary else {}:
		if not ALL.has(str(id)) or not data[id] is Dictionary:
			continue
		var saved: Dictionary = data[id]
		var one := {}
		if saved.get("hungry", false) == true:
			one["hungry"] = true
		if int(saved.get("rest", 0)) > 0:
			one["rest"] = int(saved["rest"])
		var load: Variant = saved.get("load")
		if load is Dictionary:
			one["load"] = {}
			for material: String in load:
				if Catalog.MATERIALS.has(material):
					one["load"][material] = clampi(int(load[material]), 0, 99)
		state.crew[str(id)] = one
