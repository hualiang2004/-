class_name Bosses
extends RefCounted
## 六个首领：在哪里、多厚的血、每一招摆多久架势、打多重，和打完给什么。不碰画面，调首领只改这个文件。
## 怎么走、怎么出招在 scripts/game/boss.gd。

## look 还没有专门的模型时借谁的    damage 最重那一招，穿好当级防具挨四下才倒    guns 炮台打它算几成
## turn 转身多快，每秒几弧度    blood 做疫苗要的血样，note 有什么用    leaves 另外掉什么
## moves 每一招：wind 摆多久架势    power 是 damage 的几成    near、far 离多远才用    act 用哪一招的动作，不写就是自己
##    open 打空了露多久破绽，不写就不露    more 完好、破一层、破两层时各接着再来几下    next 接着的那几下摆多久架势
##    then 破了一层以后接着出哪一招
const ALL: Dictionary[String, Dictionary] = {
	"captain": {"name": "防暴队长", "look": "captain", "health": 12000.0, "speed": 1.9, "damage": 36.0, "bite": 8.0, "scale": 1.5, "guns": 0.15, "turn": 1.6,
		"blood": {"name": "原始毒株", "note": "能拿来比对病毒"},
		"leaves": {"gem": "pierce", "plan": "riot_maul", "crystals": {"white": 6, "blue": 2}},
		"moves": {"charge": {"wind": 1.0, "power": 1.0, "near": 4.0, "far": 13.0, "open": 1.8, "more": [0, 1, 1], "next": 0.7},
			"smash": {"wind": 1.2, "power": 0.9, "near": 0.0, "far": 2.6, "open": 1.8, "more": [0, 0, 1], "next": 0.8}}},
	"croaker": {"name": "鼓喉", "look": "croaker", "health": 10500.0, "speed": 1.6, "damage": 38.0, "bite": 10.0, "scale": 1.7, "guns": 0.15, "turn": 3.0,
		"blood": {"name": "酸囊血", "note": "让疫苗不怕酸"},
		"leaves": {"gem": "leech", "crystals": {"white": 8, "blue": 3}},
		"moves": {"spit": {"wind": 0.9, "power": 0.6, "near": 3.0, "far": 13.0}, "slam": {"wind": 1.2, "power": 1.0, "near": 0.0, "far": 3.0, "open": 2.0, "more": [0, 1, 2], "next": 0.75},
			"hop": {"wind": 1.1, "power": 0.9, "near": 3.0, "far": 11.0, "act": "slam", "open": 2.2}}},
	"alpha": {"name": "狼王", "look": "alpha", "health": 7000.0, "speed": 5.2, "damage": 40.0, "bite": 8.0, "scale": 1.6, "guns": 0.15, "turn": 5.0,
		"blood": {"name": "狼血清", "note": "天生带着抵抗力"},
		"leaves": {"gem": "quick", "plan": "fang_gloves", "crystals": {"white": 8, "blue": 4}},
		"moves": {"pounce": {"wind": 0.8, "power": 1.0, "near": 1.6, "far": 10.0, "open": 1.8, "more": [1, 1, 2], "next": 0.5},
			"bite": {"wind": 0.8, "power": 0.5, "near": 0.0, "far": 1.6, "open": 1.0}, "howl": {"wind": 1.2, "power": 0.0}}},
	"oiler": {"name": "火油尸", "look": "oiler", "health": 11500.0, "speed": 2.2, "damage": 48.0, "bite": 8.0, "scale": 1.5, "guns": 0.15, "turn": 4.0,
		"blood": {"name": "耐热血", "note": "让疫苗不怕高温"},
		"leaves": {"gem": "blast", "plan": "oil_thrower", "crystals": {"blue": 6, "purple": 1}},
		"moves": {"claw": {"wind": 1.1, "power": 0.55, "near": 0.0, "far": 1.6, "open": 1.4, "more": [0, 1, 2], "next": 0.6},
			"dash": {"wind": 1.0, "power": 0.7, "near": 3.0, "far": 10.0, "act": "claw", "open": 1.8}, "blast": {"wind": 1.2, "power": 1.0, "open": 3.5}}},
	"foreman": {"name": "工头", "look": "foreman", "health": 14500.0, "speed": 1.8, "damage": 52.0, "bite": 8.0, "scale": 1.8, "guns": 0.15, "turn": 2.4,
		"blood": {"name": "骨髓", "note": "能长出抗体"},
		"leaves": {"gem": "crit", "crystals": {"blue": 8, "purple": 2}},
		"moves": {"sweep": {"wind": 1.3, "power": 0.7, "near": 0.0, "far": 3.4, "open": 1.2, "then": "smash"},
			"smash": {"wind": 1.2, "power": 1.0, "near": 0.0, "far": 4.6, "open": 3.0, "next": 0.9}, "throw": {"wind": 0.9, "power": 0.6, "near": 6.0, "far": 18.0}}},
	"zero": {"name": "零号", "look": "zero", "health": 8500.0, "speed": 1.6, "damage": 42.0, "bite": 14.0, "scale": 2.2, "guns": 0.6, "turn": 1.2,
		"blood": {"name": "零号的血", "note": "疫苗的最后一滴"},
		"leaves": {"gem": "zap", "plan": "zero_arc", "crystals": {"purple": 4, "gold": 2}},
		"moves": {"slam": {"wind": 1.2, "power": 1.0, "near": 0.0, "far": 2.8, "open": 2.0, "more": [0, 0, 1], "next": 0.8}, "shove": {"wind": 0.9, "power": 1.0}, "rip": {"wind": 1.5, "power": 0.0}}},
}

## 不进主线的首领：不掉血样，不算在“打倒过几个”里，打没打赢只看 flag 这面旗子。
## 菌母长在沼泽巢穴正中，不会走。它的四招在 scripts/game/mire_mother.gd，near、far 从它身子边上算起。act 是 BossActs 里的招式名。
const SIDE: Dictionary[String, Dictionary] = {
	"mire_mother": {"name": "菌母", "look": "mire_mother", "health": 14000.0, "speed": 0.0, "damage": 44.0, "bite": 8.0, "scale": 3.0, "guns": 0.15, "turn": 1.4, "flag": Mire.NEST_FLAG,
		"leaves": {"crystals": {"blue": 6, "purple": 1}},
		"moves": {"sweep": {"wind": 1.0, "power": 1.0, "near": 0.0, "far": 3.5, "act": "sweep", "open": 2.0},
			"burrow": {"wind": 0.9, "power": 0.8, "near": 3.5, "far": 16.5, "act": "burrow", "more": [0, 0, 2], "next": 0.7},
			"spore": {"wind": 1.0, "power": 0.5, "near": 6.5, "far": 18.5, "act": "spit"},
			"call": {"wind": 1.5, "power": 0.0, "act": "call"}}},
	"mire_sac": {"name": "菌囊", "look": "walker", "health": 1500.0, "speed": 0.0, "damage": 0.0, "bite": 0.0, "scale": 1.0, "push": 0.0},
}
## 菌囊还在的时候，打菌母只剩几成。
const LOCKED := 0.1
## 破一个菌囊，菌母软下来几秒，那边几米内的雾散掉。旗子后面接第几个。
const SOFT := 8.0
const SAC_FLAG := "mire_sac"
## 菌母发现人的距离；人离它这么远它就歇着，每秒长回几成血。
const MOTHER_SIGHT := 15.0
const MOTHER_REST := 40.0
const MOTHER_HEALS := 0.01
## 叫出来几只，同时最多几只；孢子团留下的雾多大一片、几秒。
const MOTHER_CALLS := 3
const MOTHER_CROWD := 4
const SPORE_REACH := 3.2
const SPORE_SECONDS := 6.0

## 主线走到这一步，提一句还缺谁的血样，地图上也标出来。可以先不打，启动合成机以前凑齐就行。
const HINTS: Dictionary[String, String] = {"power": "croaker", "van": "oiler", "roof_kit": "alpha", "double": "alpha",
	"old_trailer": "captain", "cooler": "captain", "plan_fire": "foreman", "wreck_fire": "foreman"}
## 被它放倒以后说一句怎么打，不超过二十五个字。
const TIPS: Dictionary[String, String] = {
	"captain": "它正面有盾。引它撞上墙，或者等它砸空再打。",
	"croaker": "喉囊鼓起来的时候打它，酸就吐不出来。",
	"alpha": "背靠着树等它扑，闪开它就撞晕了。",
	"oiler": "它越来越亮就快躲远，炸完那一下再上。",
	"foreman": "别站着硬拼。等它砸空了，那几秒最疼。",
	"zero": "背后的气罐最怕打，等它砸空绕过去。",
	"mire_mother": "先打破三个菌囊它才怕疼，扫空了再上。",
}
## 输给它一次，它的血少几成，最多少几成。
const EASIER := 0.1
const EASIEST := 0.3

## 离它这么近，它就发现人；离开它守的地方这么远，它就不追了。
const SIGHT := 16.0
const LEASH := 60.0
## 首领砸在车上只算几成。它打得久了，照原样砸车撑不到天亮。
const CAR := 0.55
## 走到这么近，地图上从此有它的记号。
const MEET := 30.0
## 血掉到几成时换一次样子。
const STAGES: Array[float] = [2.0 / 3.0, 1.0 / 3.0]
## 撞上树、墙、车，或者吐酸前被打断，晕这么久。
const DAZE := 3.5
## 没露破绽的时候皮厚，只打得进几成；血厚的首领要等它打空、撞晕了再下手。零号有炮台一起打，薄一些。
const HIDE := 0.3
const HIDE_ZERO := 0.6
## 队长没盾的那一面。
const BACK := 0.7
## 完好、破一层、破两层时，两招之间歇得有多短，架势最多拖长几成。拖长是让人不能掐着秒数躲。
const PACE: Array[float] = [1.0, 0.8, 0.65]
const STALL: Array[float] = [0.0, 0.2, 0.35]
## 越残连招越长，躲完全套露的破绽也越久，是原来的几倍。
const GASP: Array[float] = [1.0, 1.2, 1.5]
## 人躲得越久它追得越快，最快一秒几米。比人走路慢一点，站住喝药、开枪就会被追上。
const CHASE := 4.0
## 露破绽时打它多疼几成。
## 鼓喉吐酸以前喉囊鼓着，这时挨够这么多就吐不出来。
const CHOKE := 25.0
const WEAK := 1.5
## 人拿枪打破绽另算。子弹一发发要花钱，边退边打的人得看得出效果。
const WEAK_SHOT := 5.0
## 打倒过零个、一个、两个、三个以上首领，下一个的血是原定的几倍。
const SEASONED: Array[float] = [1.0, 1.0, 1.2, 1.4]
## 从正面打在盾上，只剩几成。
const SHIELD := 0.1
## 打在零号背后的气罐上。
const TANKS := 1.8


## 守在哪里，地盘怎么摆见 Lairs。
static func place(id: String) -> Vector3:
	var nest := Mire.MIASMA[Mire.NEST_CLOUD]
	return Vector3(nest.x, 0, nest.y) if SIDE.has(id) else WorldMap.LAIRS[id]


static func info(id: String) -> Dictionary:
	return SIDE[id] if SIDE.has(id) else ALL[id]


## 是不是首领，菌囊不算。
static func is_boss(id: String) -> bool:
	return ALL.has(id) or SIDE.has(id) and SIDE[id].has("flag")


static func is_down(state: GameState, id: String) -> bool:
	return state.flags.has(SIDE[id]["flag"]) if SIDE.has(id) else state.felled.has(id)


## 还剩几个菌囊没破。
static func sacs(state: GameState) -> int:
	return range(3).filter(func(i: int) -> bool: return not state.flags.has(SAC_FLAG + str(i))).size()


## 在自己地盘上等人的首领，打过的不再来。零号没有地盘，最后一夜才来。
static func waiting(state: GameState) -> Array[String]:
	return ALL.keys().filter(func(id: String) -> bool: return id != "zero" and not state.felled.has(id))


## 启动合成机还缺谁的血样，按主线走到的先后排。零号的最后一夜才拿得到，不算在里面。
static func missing(state: GameState) -> Array[String]:
	var result: Array[String] = []
	for id: String in HINTS.values():
		if not state.felled.has(id) and not id in result:
			result.append(id)
	return result


## 手上拿着谁的血样。启动合成机时都倒进去了。
static func samples(state: GameState) -> Array[String]:
	return state.felled.keys().filter(func(id: String) -> bool: return not state.flags.has("synth"))


## 地图上标出来的：碰见过的、打赢过的，还有主线提过的。零号没有固定的地盘，不标。
static func known(state: GameState) -> Array[String]:
	var hinted: Array[String] = []
	for step in HINTS:
		if state.step >= Quests.index_of(step):
			hinted.append(HINTS[step])
	return ALL.keys().filter(func(id: String) -> bool: return id != "zero" and (state.met.has(id) or state.felled.has(id) or id in hinted)) \
		+ SIDE.keys().filter(func(id: String) -> bool: return state.met.has(id))


## 几个首领的名字连成一句。
static func names(ids: Array[String]) -> String:
	return "、".join(ids.map(func(id: String) -> String: return ALL[id]["name"]))


## 倒在它手里一次，下回它的血少一些。零号另算，见 GameState.leniency()。
static func lose_to(state: GameState, id: String) -> void:
	if id != "zero" and is_boss(id) and not is_down(state, id):
		state.boss_losses[id] = state.boss_losses.get(id, 0) + 1


## 血剩几成。
static func toughness(state: GameState, id: String) -> float:
	return maxf(1.0 - EASIEST, 1.0 - EASIER * state.boss_losses.get(id, 0))


## 冒出来的时候血是原定的几倍，输过打折。不跟着人物等级涨：武器差就得多磨一会儿，武器好了再来自然轻松。
## 打倒过的首领多了，剩下的更经打，后期的好武器才不会一分钟就打完。
static func health_scale(state: GameState, id: String) -> float:
	if id == "zero":
		return 1.0 - state.leniency() * 0.2
	return toughness(state, id) * SEASONED[mini(state.felled.size(), SEASONED.size() - 1)]


## 打赢了：东西一定给，每个只给一次。返回给玩家看的几样东西的图标键。
static func fell(state: GameState, id: String) -> Array[String]:
	if SIDE.has(id):
		state.flags[SIDE[id]["flag"]] = true
		state.boss_losses.erase(id)
		return []
	if state.felled.has(id):
		return []
	state.felled[id] = true
	state.boss_losses.erase(id)
	var leaves: Dictionary = ALL[id]["leaves"]
	state.gems[leaves["gem"]] = state.gems.get(leaves["gem"], 0) + 1
	if leaves.has("plan"):
		state.plans[leaves["plan"]] = true
	return spoils(id)


## 打赢它给哪几样，图标键。
static func spoils(id: String) -> Array[String]:
	var leaves: Dictionary = ALL[id]["leaves"]
	var got: Array[String] = ["blood:" + id, "gem:" + leaves["gem"]]
	if leaves.has("plan"):
		got.append("plan:" + leaves["plan"])
	return got


## 图标键对应的名字。
static func title(thing: String) -> String:
	var id := thing.get_slice(":", 1)
	match thing.get_slice(":", 0):
		"blood":
			return ALL[id]["blood"]["name"]
		"gem":
			return gem_name(id)
		"plan":
			return Gear.PLANS[id]["name"] + "图纸"
	return "抗体"


# ---- 特殊晶体 ----

static func gem_name(gem: String) -> String:
	return Weapon.PERKS[gem]["name"] + "晶体"


## 为什么镶不上，能镶返回空。
static func fit_problem(state: GameState, index: int, gem: String) -> String:
	if state.gems.get(gem, 0) <= 0:
		return "还没有" + gem_name(gem)
	if state.weapons[index].has_perk(gem):
		return "这把武器已经有“%s”了" % Weapon.PERKS[gem]["name"]
	return ""


## 镶进去。原来镶着的那颗退回来。
static func fit(state: GameState, index: int, gem: String) -> bool:
	if fit_problem(state, index, gem) != "":
		return false
	take_out(state, index)
	state.gems[gem] -= 1
	state.weapons[index].gem = gem
	return true


static func take_out(state: GameState, index: int) -> void:
	var gem := state.weapons[index].gem
	if gem != "":
		state.gems[gem] = state.gems.get(gem, 0) + 1
		state.weapons[index].gem = ""


# ---- 存档 ----

static func to_dict(state: GameState) -> Dictionary:
	return {"felled": state.felled.keys(), "met": state.met.keys(), "gems": state.gems, "plans": state.plans.keys(), "antibody": state.antibody, "losses": state.boss_losses}


static func load_dict(state: GameState, data: Variant) -> void:
	if not data is Dictionary:
		return
	for pair: Array in [["felled", state.felled, ALL], ["met", state.met, ALL.merged(SIDE)], ["plans", state.plans, Gear.PLANS]]:
		var saved: Variant = data.get(pair[0])
		for id: Variant in saved if saved is Array else []:
			if pair[2].has(str(id)):
				pair[1][str(id)] = true
	var gems: Variant = data.get("gems")
	for id: Variant in gems if gems is Dictionary else {}:
		if Weapon.PERKS.has(str(id)):
			state.gems[str(id)] = maxi(0, int(gems[id]))
	var losses: Variant = data.get("losses")
	for id: Variant in losses if losses is Dictionary else {}:
		if is_boss(str(id)) and not is_down(state, str(id)):
			state.boss_losses[str(id)] = clampi(int(losses[id]), 0, 9)
	# 抗体以前也是首领掉的，现在不掉了，手上有的照样用。
	state.antibody = clampi(int(data.get("antibody", 0)), 0, 2)
