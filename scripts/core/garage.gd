class_name Garage
extends RefCounted
## 车辆等级和后面的车厢：给界面看的数据、投料，还有旧存档怎么折算。规则和数值在 Catalog、CarBuild。不碰画面。

## 以前要在解锁树上点亮、现在并进车辆等级的节点：造价，和现在归哪一级管。
## 旧存档点亮过、但车还没到那一级的，材料退回去。
const _OLD_NODES: Dictionary[String, Dictionary] = {
	"scatter": {"car": 3, "cost": {"steel": 8, "scrap": 30, "parts": 10}},
	"steel_fence": {"car": 3, "cost": {"steel": 14, "scrap": 30}},
	"flamer": {"car": 4, "cost": {"steel": 20, "parts": 20, "plastic": 20}},
	"tesla": {"car": 5, "cost": {"steel": 24, "electronics": 30, "glass": 16}},
	"van": {"car": 4, "cost": {"steel": 8, "parts": 8}},
	"storey": {"car": 5, "cost": {"steel": 14, "wood": 60, "glass": 10}},
	"fire": {"car": 6, "cost": {"steel": 40, "parts": 30, "electronics": 16}},
}
## 两样投料的东西，编号直接写进界面的信号里。
const CAR := "car"
const WAGON := "wagon"


# ---- 给界面看 ----

## 第几级的车长什么样、开放什么、还差什么。
static func card(state: GameState, level: int) -> Dictionary:
	var build := state.build
	var info := Catalog.CAR_LEVELS[level - 1]
	var body: Dictionary = Catalog.BODIES[info["body"]]
	var size := Vector2(body["columns"], info["rows"]) * Catalog.CELL
	var slots: int = body["slots"].filter(func(slot: String) -> bool: return Catalog.slot_kind(slot) == "gun").size()
	var is_next := level == build.car_level + 1
	var plan := ""
	for flag: String in info.get("flags", []):
		if not state.flags.has(flag):
			plan = "%s：%s" % [Catalog.FINDS[flag]["name"], Catalog.FINDS[flag]["where"]]
			break
	return {
		"level": level, "name": info["name"], "note": info["note"], "icon": "car:%d" % level,
		"space": "没有车厢，能带 %d 件" % Catalog.FRAME_TRUNK if level == 1 else "%s×%s 米%s" % [_short(size.x), _short(size.y), ["", "，两层", "，三层"][info["storeys"] - 1]],
		"durability": info["durability"], "soak": roundi(info.get("soak", 0.0) * 100), "slots": slots if level > 1 else 0, "gun_level": info["guns"],
		"gives": gives(level), "cost": info["cost"].merged(info.get("comps", {})),
		"left": build.project_left(build.car_project(), info) if is_next else {},
		"plan": plan, "done": build.car_level >= level,
		"problem": "" if build.car_level >= level else (build.raise_problem() if is_next else "先升到 %d 级" % (level - 1)),
	}


static func _short(number: float) -> String:
	return str(snappedf(number, 0.1)).trim_suffix(".0")


## 升到这一级新开放什么：[名字, 图标编号]。
static func gives(level: int) -> Array:
	var result: Array = []
	for id in Catalog.MOUNTS:
		if Catalog.MOUNTS[id].get("car", 0) == level:
			result.append([Catalog.MOUNTS[id]["name"], "mount:" + id])
	for track in Catalog.TRACKS:
		var steps: Array = Catalog.TRACKS[track]["levels"]
		for i in steps.size():
			if steps[i].get("car", 0) == level:
				result.append([steps[i].get("name", Catalog.TRACKS[track]["name"] + (" %d 级" % (i + 1) if i > 0 else "")), "wagon:" + steps[i]["wagons"][-1] if track == "trailer" else "track:" + track])
	return result


## 后面能挂的车厢：现在有哪几节，下一节要什么。
static func wagon_card(state: GameState) -> Dictionary:
	var build := state.build
	var result := {"limit": 0 if build.car_level < 3 else (1 if build.car_level < 6 else 2), "hitched": build.hitched, "wagons": [], "next": {}}
	for id in build.wagons():
		result["wagons"].append({"name": Catalog.WAGONS[id]["name"], "icon": "wagon:" + id, "note": Catalog.WAGONS[id]["note"]})
	var next := build.next_level("trailer")
	if not next.is_empty():
		result["next"] = {"name": next["name"], "icon": "wagon:" + next["wagons"][-1], "note": next["note"], "level": next.get("car", 5),
			"cost": next["cost"].merged(next.get("comps", {})), "left": build.project_left("track:trailer", next), "problem": build.upgrade_problem("trailer")}
	return result


# ---- 投料 ----

## 往下一级车投手上有的东西，投满了、大件也齐了就升级。返回投了什么。
static func invest(state: GameState) -> Dictionary:
	var build := state.build
	if build.car_level == 0 or build.next_car().is_empty():
		return {}
	var put := build.invest(build.car_project(), build.next_car(), state.parts)
	if build.raise_problem() == "":
		state.raise_car()
	return put


## 往下一节车厢投料，投满就挂上。
static func invest_wagon(state: GameState) -> Dictionary:
	var next := state.build.next_level("trailer")
	if next.is_empty() or next.has("where") or state.build.car_level < next.get("car", 0):
		return {}
	var put := state.build.invest("track:trailer", next, state.parts)
	state.build.upgrade("trailer")
	return put


# ---- 旧存档 ----

## 1.0.0 和更早的存档没有车辆等级：按开的车和楼层折算，原来更长更高的照旧。
static func read_old(build: CarBuild, data: Dictionary) -> void:
	var stage := clampi(int(data.get("stage", 0)), 0, 2)
	if stage < CarBuild.Stage.HOME:
		build.car_level = stage
		return
	var saved: Dictionary = data.get("levels") if data.get("levels") is Dictionary else {}
	var length := clampi(int(saved.get("length", 0)), 0, 2)
	var storey := clampi(int(saved.get("storey", 0)), 0, 2)
	match str(data.get("body")):
		"van":
			build.car_level = 5 if storey > 0 else 4
		"fire":
			build.car_level = 7 if storey > 1 else 6
		_:
			build.car_level = 3 if length > 0 else 2
	build.kept_rows = Catalog.BODIES[build.body]["rows"] + length * 2
	build.kept_storeys = 1 + storey


## 投进旧工程的材料退回来，点亮过的旧节点还没用上的也退。大件部件由 GameState 收进包里。
static func refund_old(build: CarBuild, data: Dictionary) -> void:
	for key: String in build.invested.keys():
		var id := key.get_slice(":", 1)
		if key.begins_with("body:") or key in ["track:storey", "track:length"] or key.begins_with("tech:") and not Tech.NODES.has(id):
			for item: String in build.invested[key]:
				if Catalog.MATERIALS.has(item):
					build.materials[item] += build.invested[key][item]
				else:
					build.returned[item] = build.returned.get(item, 0) + build.invested[key][item]
			build.invested.erase(key)
	for id: Variant in data.get("lit") if data.get("lit") is Array else []:
		if _OLD_NODES.has(str(id)) and build.car_level < _OLD_NODES[str(id)]["car"]:
			var cost: Dictionary = _OLD_NODES[str(id)]["cost"]
			for item: String in cost:
				build.materials[item] += cost[item]
