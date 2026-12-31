class_name Raiders
extends RefCounted
## 掠夺者：三种人的本事、哨兵看多远听多远、过路费、清掉营地给什么、据点做什么买卖。不碰画面，想调难度只改这个文件。
## 人站哪儿、掩体在哪儿归地图，见 RaiderCamps；怎么打见 Raider，整座营地怎么配合见 Stronghold。

## windup 出手前摆    pause 打完隔多久再打    reach 够多远    foe 打丧尸时重几倍    crystal 掉晶体的机会，种类见 Hero
const KINDS: Dictionary[String, Dictionary] = {
	"raider_blade": {"name": "砍刀手", "look": "raider_blade", "health": 360.0, "speed": 3.0, "damage": 14.0, "windup": 0.65, "pause": 1.6, "reach": 1.35,
		"bite": 0.0, "push": 0.6, "scale": 1.12, "car": 0.5, "foe": 2.2, "crystal": {"white": 0.8, "blue": 0.2}},
	"raider_bow": {"name": "弩手", "look": "raider_bow", "health": 220.0, "speed": 2.6, "damage": 12.0, "windup": 0.9, "pause": 3.0, "reach": 26.0,
		"bite": 0.0, "push": 0.9, "scale": 1.10, "car": 0.6, "foe": 2.0, "crystal": {"white": 0.8, "blue": 0.2}},
	"raider_boss": {"name": "收费站头目", "look": "raider_boss", "health": 1800.0, "speed": 2.8, "damage": 21.0, "windup": 0.9, "pause": 2.0, "reach": 1.6,
		"bite": 0.0, "push": 0.25, "scale": 1.36, "car": 0.8, "foe": 3.0, "crystal": {"white": 1.0, "blue": 1.0, "purple": 0.5}, "chief": true},
	# 顶着一扇车门往前推，正面几乎打不动。
	"raider_shield": {"name": "盾牌手", "look": "raider_shield", "health": 420.0, "speed": 2.2, "damage": 18.0, "windup": 0.8, "pause": 2.2, "reach": 1.4,
		"bite": 0.0, "push": 0.2, "scale": 1.16, "car": 0.6, "foe": 2.0, "crystal": {"white": 0.9, "blue": 0.3}},
	"raider_miner": {"name": "矿上的头目", "look": "raider_miner", "health": 1600.0, "speed": 2.6, "damage": 22.0, "windup": 0.95, "pause": 1.9, "reach": 1.9,
		"bite": 0.0, "push": 0.2, "scale": 1.36, "car": 0.9, "foe": 3.0, "crystal": {"white": 1.0, "blue": 1.0, "purple": 0.5}, "chief": true},
	# 躲在垛子后面等人走进来，吹一声哨七个人一起出来。
	"raider_logger": {"name": "木料堆的头目", "look": "raider_logger", "health": 1500.0, "speed": 2.9, "damage": 20.0, "windup": 0.9, "pause": 2.0, "reach": 1.7,
		"bite": 0.0, "push": 0.25, "scale": 1.30, "car": 0.8, "foe": 3.0, "crystal": {"white": 1.0, "blue": 1.0, "purple": 0.5}, "chief": true},
}

## 谁站哪儿：[种类, 站位名, 第几个]。站位见 RaiderCamps。
const CREWS: Dictionary[String, Array] = {
	"toll": [["raider_bow", "guard", 0], ["raider_blade", "guard", 1], ["raider_blade", "guard", 2], ["raider_blade", "loot", 0], ["raider_bow", "bow", 1], ["raider_boss", "boss", 0]],
	# 前七个在外面，后五个在大屋里睡觉。
	"stilts": [["raider_blade", "guard", 0], ["raider_blade", "guard", 1], ["raider_blade", "guard", 2], ["raider_blade", "guard", 3], ["raider_bow", "bow", 0], ["raider_bow", "bow", 1], ["raider_boss", "boss", 0],
		["raider_blade", "asleep", 0], ["raider_blade", "asleep", 1], ["raider_blade", "asleep", 2], ["raider_bow", "asleep", 3], ["raider_bow", "asleep", 4]],
	"yard": [["raider_shield", "shield", 0], ["raider_shield", "shield", 1], ["raider_blade", "guard", 0], ["raider_blade", "guard", 1], ["raider_bow", "bow", 0], ["raider_miner", "boss", 0]],
	"timber": [["raider_blade", "guard", 0], ["raider_blade", "guard", 1], ["raider_blade", "guard", 2], ["raider_bow", "bow", 0], ["raider_bow", "bow", 1], ["raider_bow", "bow", 2], ["raider_logger", "boss", 0]],
	# 下面两拨是据点派的活里的，见 Jobs。来抢的人后面多写一个 "chief" 的是领头的。
	"block": [["raider_blade", "guard", 0], ["raider_blade", "guard", 1], ["raider_bow", "bow", 0]],
	"raid": [["raider_blade", "first", 0], ["raider_blade", "first", 1], ["raider_bow", "first", 2],
		["raider_blade", "second", 0], ["raider_blade", "second", 1], ["raider_bow", "second", 2], ["raider_blade", "second", 3, "chief"]],
}
## 各座营地不一样的：叫什么、血和伤害是收费站的几倍、同时冲几个、跑出多远算跑掉、据点能护住多远的车、站位和零碎离头目最远多少、清掉给什么。volley 是弩手轮着射隔几秒，没写就各射各的。
const CAMPS: Dictionary[String, Dictionary] = {
	"toll": {"name": "收费站", "health": 1.0, "damage": 1.0, "rushers": 2, "give_up": 48.0, "shelter": 40.0, "wide": 40.0,
		"loot": {"materials": {"steel": 15, "parts": 10}, "supplies": {"ammo": 30, "medkit": 2, "fuel": 20}, "plan": "toll_bow"}},
	"stilts": {"name": "木台寨子", "health": 1.25, "damage": 1.15, "rushers": 3, "give_up": 70.0, "shelter": 135.0, "wide": 48.0,
		"loot": {"materials": {"steel": 25, "parts": 18, "herb": 10}, "supplies": {"ammo": 50, "fuel": 30}}},
	"yard": {"name": "占矿的营地", "health": 1.1, "damage": 1.05, "rushers": 2, "give_up": 56.0, "shelter": 50.0, "wide": 40.0,
		"loot": {"materials": {"steel": 18, "parts": 12}, "supplies": {"ammo": 35, "medkit": 2}}},
	"timber": {"name": "木料堆", "volley": 2.2, "health": 1.15, "damage": 1.1, "rushers": 2, "give_up": 56.0, "shelter": 50.0, "wide": 46.0,
		"loot": {"materials": {"wood": 60, "parts": 12}, "supplies": {"ammo": 35, "fuel": 20}}},
	"block": {"name": "路障", "health": 1.0, "damage": 1.0, "rushers": 2, "give_up": 48.0, "shelter": 0.0, "wide": 24.0},
	"raid": {"name": "来抢的人", "drum": 240.0, "health": 1.3, "damage": 1.15, "rushers": 1, "give_up": 70.0, "shelter": 0.0, "wide": 40.0},
}

## 营地外头几处总有丧尸晃荡，可以引进来。打掉的不再补，站位见 RaiderCamps 的 wander。
const STRAYS: Dictionary[String, Array] = {"toll": [0, 1, 2, 3, 4], "stilts": [0, 1, 2, 3, 4], "yard": [0, 1, 2, 3, 4, 5], "timber": [0, 1, 2, 3, 4, 5], "block": [], "raid": []}

# ---- 看见和听见 ----

## 正前方看多远、左右各多少度；慢慢走、站着不动只在这么近才看得见。
const SIGHT := 18.0
const SIGHT_SLOW := 9.0
const HALF_VIEW := 50.0
## 走多快以下算慢慢走。
const SLOW := 2.5
## 跑动的脚步声多远听得见，听见了只是转过来看；这么近就直接知道有人。
const EARS := 25.0
const EARS_CLOSE := 5.0
## 看见以后多久才喊出声。
const NOTICE := 0.8
## 喊一嗓子叫得醒多远的人，头目吹哨叫得醒所有人。
const SHOUT := 14.0
## 打起来以后隔多久再喊一嗓子，附近还站着的听见就来。
const SHOUT_AGAIN := 4.0
const WHISTLE_SECONDS := 2.0
const WHISTLE_REST := 14.0
## 背后偷袭一下放倒，头目皮厚，只掉这么多成血，还会把附近的人喊起来。
const BOSS_STAB := 0.4
## 正面要砍这么多下才破得了防，破了以后露空几秒。
const BLOCKS := 3
const OPEN_SECONDS := 1.2
const BLOCKED := 0.15
## 站在窄栈道上时，同时只冲上来几个。
const RUSH_NARROW := 1
## 拿刀的血少于几成，退到掩体后面缠绷带，几秒缠好，回几成血。每人一次，追上去打断就白缠。
const PATCH_AT := 0.4
const PATCH_SECONDS := 5.0
const PATCH_HEAL := 0.4
const PATCH_SPEED := 1.6
## 车从跟前冲过去时，弩手站着不动连着射：射得到多远，歇多久再射。
const PASS_REACH := 36.0
const PASS_REST := 0.8
## 迎面撞上来的箭扎得深几倍。
const PASS_HARD := 2.3
## 弩手离人多近就换地方。
const TOO_CLOSE := 6.0
## 换过一次以后至少待这么久。
const STAY_SECONDS := 5.0
## 头目倒下后，血少于几成的扔下武器；多久没人理就自己跑。
const YIELD_AT := 0.3
const YIELD_SECONDS := 10.0
## 跑出营地多久就不打了，回去的人伤也好了。
const GIVE_UP_SECONDS := 8.0

# ---- 油桶和大门 ----

const DRUM_REACH := 3.0
const DRUM_DAMAGE := 120.0
const DRUM_FUSE := 1.0
## 没装防撞刺要撞几下才撞开，每下掉多少血。
const GATE_HITS := 3
const GATE_HURT := 14.0

# ---- 毒气桶 ----

## 打破以后毒雾盖多大一片、冒几秒。没戴面罩的掠夺者在里面咳得不能还手，每秒掉几滴血。
const GAS_REACH := 5.0
const GAS_SECONDS := 12.0
const GAS_HURT := 8.0
const GAS_CHOKE := 0.4
## 睡着的人，跑到这么近才吵得醒。
const EARS_ASLEEP := 2.0

# ---- 盾牌手 ----

## 正面挨打只吃这么多成；绕到背后、车撞、东西炸，门歪开几秒，这时候打多少吃多少。
const SHIELD_FRONT := 0.1
const SHIELD_OPEN := 2.0
## 推一下把人顶退几米。转身比别人慢几倍，绕得过去。
const SHIELD_PUSH := 1.5
const SHIELD_TURN := 0.32

# ---- 占矿的营地 ----

## 钻机响几秒、停几秒。响的时候脚步声、打斗声、落地声都没人听见，喊人也只喊得动这么近的。
const RIG_ON := 20.0
const RIG_OFF := 10.0
const SHOUT_LOUD := 5.0
## 从台阶上跳下来，这么高就有一声响，多远的人听得见。
const DROP_HIGH := 1.6
const DROP_NOISE := 12.0
## 柴油机关了以后，隔几秒来一个人看，看几秒，最多来几个。灯灭了，夜里看人只有几成远。
const CHECK_EVERY := 15.0
const CHECK_SECONDS := 6.0
const CHECK_MOST := 2
## 头目溜达过去看斗，走得慢。
const STROLL := 0.7
const DARK_SIGHT := 0.6
## 矿石斗砸下来：多大一片、多重、响多远（钻机响着的时候近得多）。
const BUCKET_REACH := 3.0
const BUCKET_DAMAGE := 150.0
const BUCKET_DAZE := 2.0
const BUCKET_NOISE := 30.0
const BUCKET_NOISE_LOUD := 10.0

# ---- 木料堆 ----

## 离火堆这么近，或者动了他们摆出来的箱子，头目就吹哨，哨子响这么久人才出来。开着车的话远一点就算进来了。
const AMBUSH_NEAR := 3.0
const AMBUSH_CAR := 8.0
const AMBUSH_WHISTLE := 1.0
## 藏着的时候只留神身边，看得到平常的几成远。
const AMBUSH_SIGHT := 0.35
## 有丧尸摸到一个人跟前，多远以内的同伙都跳出来打。
const AMBUSH_HELP := 16.0
## 悄悄放倒一个，这么近还有同伙就听见闷响，头目吹哨。滚木响着、开枪时不算。
const AMBUSH_THUD := 5.0
## 捕兽夹：踩中掉多少血、站住几秒、多大一圈、夹上那一声多远的人听见。
const TRAP_DAMAGE := 12.0
const TRAP_HOLD := 2.0
const TRAP_REACH := 0.5
const TRAP_NOISE := 8.0
## 滚木：压着多少血、倒地几秒、从中间往两边压到多宽、从坡顶滚到停要几秒、轰隆声多远的人听见。
## 还没发觉的小弟让它从背后压着，和背后偷袭一样当场放倒。
const ROLL_DAMAGE := 180.0
const ROLL_DAZE := 2.0
const ROLL_HALF := 3.6
const ROLL_SECONDS := 3.4
const ROLL_NOISE := 60.0
const ROLL_CAR := 60.0
## 住上人以后，每天头一次来白拿的木头。
const WOOD_GIFT := 20

# ---- 过路费和清掉以后 ----

const FEE := {"fuel": 10, "food": 2}
## 离开多远再回来，或者睡过一觉，就有人住进来了。
const MOVE_IN := 150.0
## 据点每天换的：给什么、拿什么。
const TRADES: Array[Array] = [
	[{"wood": 30}, {"parts": 4}], [{"food": 2}, {"ammo": 24}], [{"medkit": 1}, {"parts": 6, "steel": 2}],
	[{"cloth": 16}, {"ammo": 16}], [{"stone": 30}, {"steel": 3}], [{"food": 3}, {"electronics": 4}],
]
const OFFERS := 2
## 寨子的人每天都换血清，别的照上面轮着来。编号接在后面。
const SERUM_TRADE: Array = [{"herb": 4, "glow_cap": 3}, {"serum": 1}]
## 占矿那边住下来的人每天收石头，给的是铜矿里炼出来的东西。
const COPPER_TRADE: Array = [{"stone": 24}, {"parts": 3, "electronics": 3}]
## 帮忙给林婶捎一箱罐头。
const ERRAND_PAY := {"materials": {"steel": 8, "electronics": 8}, "supplies": {"medkit": 1, "fuel": 10}}


static func is_raider(kind: String) -> bool:
	return KINDS.has(kind)


static func is_chief(kind: String) -> bool:
	return KINDS[kind].has("chief")


## 站在 from 朝 facing 看，多远以内看得见 speed 这么快的人。看不见返回 false，隔没隔墙另外算。
static func notices(from: Vector3, facing: Vector3, target: Vector3, speed: float, share := 1.0) -> bool:
	var way := (target - from) * Vector3(1, 0, 1)
	var far := way.length()
	if far > (SIGHT_SLOW if speed < SLOW else SIGHT) * share:
		return false
	return far < 1.2 or rad_to_deg((facing * Vector3(1, 0, 1)).angle_to(way)) < HALF_VIEW


## 交不起差什么，交得起返回空。
static func fee_problem(state: GameState) -> String:
	if state.fuel < FEE["fuel"]:
		return "燃油不够"
	return "食物不够" if state.supplies["food"] < FEE["food"] else ""


static func pay_fee(state: GameState) -> void:
	state.fuel -= FEE["fuel"]
	state.supplies["food"] -= FEE["food"]


## 营地清掉了，返回拿到什么。
static func clear(state: GameState, camp: String) -> String:
	state.flags[camp + "_clear"] = true
	for i in CREWS[camp].size():
		state.flags.erase("%s_down%d" % [camp, i])
	var loot: Dictionary = CAMPS[camp]["loot"]
	state.build.gain(loot["materials"])
	state.gain_supplies(loot["supplies"])
	var text := "%s，%s" % [Catalog.describe(loot["materials"]), GameState.describe_supplies(loot["supplies"])]
	if loot.has("plan"):
		state.plans[loot["plan"]] = true
		text += "，%s的图纸" % Gear.PLANS[loot["plan"]]["name"]
	return text


# ---- 据点的买卖 ----

static func deal(index: int) -> Array:
	return SERUM_TRADE if index == TRADES.size() else COPPER_TRADE if index == TRADES.size() + 1 else TRADES[index]


## 今天换哪几样，同一天看几次都一样。
static func offers(day: int, camp := "toll", count := OFFERS) -> Array[int]:
	var result: Array[int] = []
	for i in count:
		result.append((day * OFFERS + i + ["toll", "stilts", "yard", "timber"].find(camp)) % TRADES.size())
	if camp == "stilts":
		result[0] = TRADES.size()
	elif camp == "yard":
		result[0] = TRADES.size() + 1
	return result


## 木料堆每天头一次来白拿的木头，领过了是 false。
static func wood_gift(state: GameState, camp: String) -> bool:
	var today := "trade%d_wood" % state.clock.day
	if camp != "timber" or state.flags.has(today):
		return false
	_forget_trades(state)
	state.flags[today] = true
	state.build.gain({"wood": WOOD_GIFT})
	return true


static func traded(state: GameState, index: int) -> bool:
	return state.flags.has("trade%d_%d" % [state.clock.day, index])


static func _have(state: GameState, id: String) -> int:
	return state.supplies[id] if state.supplies.has(id) else state.build.materials[id]


static func title(id: String) -> String:
	return Props.SUPPLIES[id] if Props.SUPPLIES.has(id) else Catalog.MATERIALS[id]


static func describe(amounts: Dictionary) -> String:
	return "、".join(amounts.keys().map(func(id: String) -> String: return "%d %s" % [amounts[id], title(id)]))


static func trade_problem(state: GameState, index: int) -> String:
	if traded(state, index):
		return "今天换过了"
	for id: String in deal(index)[0]:
		if _have(state, id) < deal(index)[0][id]:
			return "%s不够" % title(id)
	return ""


## 前几天换过什么不用再记着。
static func _forget_trades(state: GameState) -> void:
	for key: String in state.flags.keys():
		if key.begins_with("trade") and not key.begins_with("trade%d_" % state.clock.day):
			state.flags.erase(key)


static func trade(state: GameState, index: int) -> void:
	_forget_trades(state)
	state.flags["trade%d_%d" % [state.clock.day, index]] = true
	for id: String in deal(index)[0]:
		if state.supplies.has(id):
			state.supplies[id] -= deal(index)[0][id]
		else:
			state.build.materials[id] -= deal(index)[0][id]
	_give(state, deal(index)[1])


static func _give(state: GameState, amounts: Dictionary) -> void:
	for id: String in amounts:
		if state.supplies.has(id):
			state.supplies[id] += amounts[id]
		else:
			state.build.gain({id: amounts[id]})
