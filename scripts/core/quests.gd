class_name Quests
extends RefCounted
## 主线一步接一步，屏幕上永远告诉玩家下一步做什么、往哪走。
## 每一步写清楚目标和要去的地方；是否完成由 _is_done 判断。

## 合成机在哪个大地方。
const LAB_ZONE := 3

## at 是要去的地方，编号见 WorldMap.LANDMARKS；没写的就在手边做。
const STEPS: Array[Dictionary] = [
	{"id": "radio", "text": "停电了，床头的收音机还有声音，过去听听", "at": "radio"},
	{"id": "gather", "text": "把屋里的椅子拆了，再去外面捡树枝和石头：走到旁边，按住攻击键"},
	{"id": "unload", "text": "背着的东西带回家，靠近就会倒进料堆", "at": "bay"},
	{"id": "bench", "text": "点“成长”，往“木工作台”里投料。做好了点“摆放”，自己挑个地方摆下"},
	{"id": "stone", "text": "在“成长”里点亮“石斧”，拿在手上就能砍树"},
	{"id": "pick", "text": "再点亮“石镐”，石头矿和铁矿要用它敲"},
	{"id": "trees", "text": "想致富先撸树：点快捷栏拿起斧头，砍倒 3 棵树，木头带回家"},
	{"id": "fire", "text": "点亮“篝火”，在屋外找个地方摆下，再把床修好，夜里才睡得着"},
	{"id": "board", "text": "天黑前点亮“木板封门”，丧尸就进不来"},
	{"id": "night", "text": "门封好了，去床边睡到天亮", "at": "straw"},
	{"id": "cart", "text": "点亮“木矛”防身，再造一辆“手推车”，一次能多背 24 件"},
	{"id": "crowbar", "text": "拿镐子敲铁矿和矿石堆，攒废铁点亮“铁工具”"},
	{"id": "chassis", "text": "用撬棍撬开后院的废铁堆，底下压着车架", "at": "scrap"},
	{"id": "wrench", "text": "点亮“扳手”，才拆得动报废车"},
	{"id": "engine", "text": "沿主街往南，拆黄色轿车里的发动机", "at": "engine"},
	{"id": "battery", "text": "旁边的蓝色皮卡里还有一块好电瓶", "at": "battery"},
	{"id": "frame", "text": "凑齐 7 样部件，在车棚里一样样装上去", "at": "bay"},
	{"id": "drive", "text": "上车，沿着马路开一段试试"},
	{"id": "sample", "text": "开车往南去诊所，从冷柜里取出病毒样本", "at": "sample"},
	{"id": "forge", "text": "回家点亮“合成炉”，摆好以后把部件丢进去，合成一把武器"},
	{"id": "last_night", "text": "回家关好门睡一觉，醒了就走", "at": "straw"},
	{"id": "city_exit", "text": "这里不能再待了。开车沿主街往北，离开城市", "at": "city_exit"},
	{"id": "hut", "text": "在草坡营地停下，砍松树攒料，把车升到 2 级：铁皮小屋", "at": "camp_field"},
	{"id": "turret", "text": "点“改造”，在防御页做一座机枪塔，再点“摆放”选个炮位装上"},
	{"id": "camp", "text": "点“改造”，在防御页造好护栏，点“摆放”定好围多大，停车后展开营地。没有它，车挡不住尸潮"},
	{"id": "defend", "text": "造够弹药，在车里坐着等天黑，守着车撑过一波波尸潮"},
	{"id": "farm", "text": "往北开去绿谷农场，找林婶", "at": "lin"},
	{"id": "filter", "text": "去烂尾工地找净水滤芯，和林婶换草药", "at": "filter"},
	{"id": "deliver", "text": "把滤芯送回农场，交给林婶", "at": "lin"},
	{"id": "sturdy", "text": "用林婶给的钢材把车升到 3 级：加固小屋。升完就能在“成长”里造小拖斗，挂在车后多装东西"},
	{"id": "power", "text": "熔炉炼钢，点亮“电动工具”，隧道才切得开"},
	{"id": "van", "text": "去荒野公路的加油站找图纸，把车升到 4 级：面包车", "at": "plan_van"},
	{"id": "tunnel", "text": "开到采石岭隧道，把堵路的废车切开", "at": "tunnel"},
	{"id": "lab", "text": "进研究所，把样本和草药放进合成机", "at": "synth"},
	{"id": "roof_kit", "text": "合成机过热跳闸了。先回农场，谷仓里有整套屋架", "at": "roof_kit"},
	{"id": "double", "text": "把车升到 5 级：双层面包车，才拉得动能住人的车厢"},
	{"id": "old_trailer", "text": "修好农场的旧拖车，挂在车后面", "at": "old_trailer"},
	{"id": "cooler", "text": "把温室里的冷却机装上车", "at": "cooler"},
	{"id": "cooler_pad", "text": "把冷却机拉回研究所。一路上丧尸会追着响声来", "at": "cooler_pad"},
	{"id": "plan_fire", "text": "接上了，可是电不够。去烂尾工地的工具棚找消防车图纸", "at": "plan_fire"},
	{"id": "wreck_fire", "text": "工地停着一辆报废消防车，用电锯把车壳切下来", "at": "wreck_fire"},
	{"id": "fire_truck", "text": "把车升到 6 级：消防车，才拉得动大发电机"},
	{"id": "big_gen", "text": "把工地的大发电机装上车", "at": "big_gen"},
	{"id": "gen_pad", "text": "把大发电机拉回研究所，接到合成机上", "at": "gen_pad"},
	{"id": "blast_plate", "text": "来电了，研究所的防爆门开了，去拿防爆钢板", "at": "blast_plate"},
	{"id": "fort", "text": "把车升到 7 级：移动堡垒。今晚要靠它"},
	{"id": "blood", "text": "疫苗要五份血样。打倒地图上标着的大家伙，一份份凑齐"},
	{"id": "synth", "text": "都备好了，启动合成机", "at": "synth"},
	{"id": "final", "text": "合成机要响一整夜。车停在研究所，守到天亮", "at": "synth"},
	{"id": "free", "text": "疫苗做好了，世界在恢复。继续把车养成你的家"},
]

## 合成机跳闸以后，农场和工地的大件才拿得动。
const BIG_PARTS := "big_parts"
## 装上车以后要拉回研究所的两样：大件 -> 放到哪儿。
const HAULS: Dictionary[String, String] = {"cooler": "cooler_pad", "big_gen": "gen_pad"}

## 送回滤芯，林婶给的钢材和零件，正好把车升到 3 级。
const LIN_GIFT: Dictionary[String, int] = {"steel": 28, "parts": 28}

## 诊所里顺手带走的一包，造小屋最缺的玻璃和布料。
const CLINIC_GIFT: Dictionary[String, int] = {"cloth": 20, "glass": 16, "scrap": 28}

## 支线：救出机械师阿灿。
const CAN_COST := {"electronics": 6}


static func step(state: GameState) -> Dictionary:
	return STEPS[clampi(state.step, 0, STEPS.size() - 1)]


## 完成了就推进，返回新完成的步数。
static func advance(state: GameState) -> int:
	var before := state.step
	while state.step < STEPS.size() - 1 and _is_done(state, STEPS[state.step]["id"]):
		state.step += 1
	return state.step - before


## 存档里存的是这一步的编号，以后插入新步骤也不会错位。
## 样本后来挪到了造小屋前面：已经走过那里却没拿的旧存档，回头补上这一步。
static func load_step(saved: Variant, flags: Dictionary) -> int:
	var at := maxi(0, index_of(str(saved)))
	if flags.has("synth"):
		return at
	# 血样这一步是后来加的，停在“启动合成机”的旧存档回头看一眼凑齐没有。
	return mini(at, index_of("blood") if flags.has("sample") else index_of("sample"))


## 骨架车造好以后在家过的夜，天亮时记下来。
static func spend_night(state: GameState) -> void:
	if state.flags.has("drove") and not state.build.is_home():
		state.flags["last_night"] = true


static func index_of(id: String) -> int:
	for i in STEPS.size():
		if STEPS[i]["id"] == id:
			return i
	return -1


## 这一步要去的地方，世界坐标；不用去哪儿就是 null。
static func target(state: GameState) -> Variant:
	var now := step(state)
	if now["id"] == "van" and state.flags.has("plan_van"):
		return null
	if now["id"] == "blood":
		var here := state.car_pose.origin
		var places := Bosses.missing(state).map(Bosses.place)
		return places.reduce(func(best: Vector3, at: Vector3) -> Vector3: return at if at.distance_to(here) < best.distance_to(here) else best) if not places.is_empty() else null
	if now.get("at") == "straw":
		var bed := state.build.homestead.placed
		return bed["straw"].origin if bed.has("straw") else null
	return WorldMap.LANDMARKS[now["at"]] if now.has("at") else null


## 车上正拉着哪件大件，没有返回空。
static func hauling(state: GameState) -> String:
	for id in HAULS:
		if state.flags.has(id) and not state.flags.has(HAULS[id]):
			return id
	return ""


## 这件大件现在为什么动不了，能动返回空。
static func big_problem(state: GameState, id: String) -> String:
	var level := state.build.car_level
	match id:
		"old_trailer":
			return "" if level >= 5 else "要双层面包车（5 级）才拉得动它"
		"cooler":
			return "" if state.build.levels["trailer"] >= 2 and state.build.hitched else "这么大一台，得有一节生活车厢来拉。旧拖车就在农场里"
		"wreck_fire":
			return "" if state.lit.has("power") else "车壳要用电锯切，先点亮“电动工具”"
		"big_gen":
			return "" if level >= 6 else "要消防车（6 级）才拉得动它"
		"cooler_pad", "gen_pad":
			var load: String = HAULS.find_key(id)
			return "" if hauling(state) == load else "这里要接上%s" % ("冷却机" if load == "cooler" else "大发电机")
		"blast_plate":
			return "" if state.flags.has("gen_pad") else "防爆门没电，打不开"
	return ""

## 第二行提示：正在凑的部件，还缺的血样，或者支线。接了据点的活，下面再多一行。
static func side_text(state: GameState) -> String:
	return "\n".join([_side(state), state.jobs.line()].filter(func(line: String) -> bool: return line != ""))


static func _side(state: GameState) -> String:
	if state.build.stage == CarBuild.Stage.PARTS and state.step >= index_of("chassis"):
		var names: Array[String] = []
		for id in state.car_parts_left():
			names.append(Tech.CAR_PARTS[id]["name"])
		return "车还差：" + "、".join(names)
	var short := Bosses.missing(state)
	var now: String = step(state)["id"]
	if now == "blood" and not short.is_empty() or Bosses.HINTS.get(now, "") in short:
		return "疫苗还差%s的血样" % (Bosses.names(short) if now == "blood" else str(Bosses.ALL[Bosses.HINTS[now]]["name"]))
	if state.flags.has("met_can") and not state.flags.has("can_joined"):
		return "支线：带 %d 个电子件去工地救阿灿，车里要有一张床" % CAN_COST["electronics"]
	return ""


static func _is_done(state: GameState, id: String) -> bool:
	if id == "forge" and not Weapon.forging:
		return true
	if state.lit.has(id) and id in ["stone", "pick", "board", "crowbar", "wrench", "power"]:
		return true
	match id:
		"radio":
			return state.flags.has("radio") or state.salvaged > 0
		"last_night", "city_exit":
			return state.flags.has(id) or state.build.is_home()
		"gather":
			return state.salvaged >= 4
		"bench":
			# 后面的工具都点亮了还没摆，就不催了。
			return state.build.homestead.placed.has("bench") or state.lit.has("bench") and state.lit.has("crowbar")
		"unload":
			return state.build.materials["wood"] + state.build.materials["stone"] >= 4 or state.lit.has("bench")
		"trees":
			return state.flags.get("trees", false) or state.lit.has("crowbar")
		"fire":
			return state.lit.has("fire_pit") and state.lit.has("straw") and (state.build.homestead.placed.has("fire") or state.clock.day >= 2)
		"night":
			return state.clock.day >= 2
		"cart":
			return state.lit.has("cart")
		"chassis":
			return state.flags.has("kit_frame")
		"engine":
			return state.parts.get("engine", 0) > 0 or state.build.fitted.has("engine")
		"battery":
			return state.parts.get("battery", 0) > 0 or state.build.fitted.has("battery")
		"frame":
			return state.build.stage != CarBuild.Stage.PARTS
		"drive":
			return state.flags.has("drove") or state.build.is_home()
		"forge":
			return state.lit.has("forge") and state.weapons.any(func(weapon: Weapon) -> bool: return weapon.ids.size() >= 3) or not state.build.armed_slots().is_empty()
		"defend":
			return state.threat >= 1
		"camp":
			return state.flags.has("camp")
		"sample", "filter":
			return state.flags.has(id)
		"farm":
			return state.flags.has("met_lin")
		"deliver":
			return state.flags.has("herb")
		"hut":
			return state.build.car_level >= 2
		"turret":
			return not state.build.armed_slots().is_empty()
		"sturdy":
			return state.build.car_level >= 3
		"van":
			return state.build.car_level >= 4
		"double", "roof_kit":
			return state.build.car_level >= 5 or state.flags.has(id) or state.flags.has("synth")
		"old_trailer":
			return state.build.levels["trailer"] >= 2 or state.flags.has("synth")
		"cooler", "cooler_pad", "big_gen", "gen_pad":
			return state.flags.has(id) or state.flags.has("synth")
		"fire_truck", "plan_fire", "wreck_fire":
			return state.build.car_level >= 6 or state.flags.has(id) or state.flags.has("synth")
		"fort", "blast_plate":
			return state.build.car_level >= 7 or state.flags.has(id) or state.flags.has("synth")
		"tunnel":
			return state.flags.has("tunnel")
		"lab":
			return state.flags.has(BIG_PARTS) or state.flags.has("synth")
		"blood":
			return Bosses.missing(state).is_empty() or state.flags.has("synth")
		"synth":
			return state.flags.has("synth")
		"final":
			return state.flags.has("vaccine")
	return false
