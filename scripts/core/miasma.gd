class_name Miasma
extends RefCounted
## 毒雾的规则：吸进去涨多少感染、面罩的罐子怎么用怎么补。不碰画面，想调数值只改这个文件。
## 哪儿有雾、多浓见 Mire.poison，从 0 到 1。

const MASK := "gas_mask"
const FILTER := "filter"
## 车顶的净化塔，停着车时清掉周围几米的雾。
const PURIFIER := "purifier"
const CLEAR_REACH := 18.0
## 淡到这个数以下就当没有。
const FAINT := 0.15
## 最浓的地方每秒涨多少感染。坐在车里只漏进来几成。
const HARM := 1.0
const LEAK := 0.25
## 罐子在最浓的地方够用几秒，没有雾的地方几秒补满，装了过滤器的车里几秒补满。
const LAST := 150.0
const AIR_FILL := 45.0
const CAR_FILL := 20.0
## 装了过滤器的车里每秒退多少感染，退到多少为止。
const CLEAN := 0.5
const CLEAN_TO := 20.0
## 罐子剩这么多就开始喘。
const LOW := 0.35
## 伙伴不去这么浓的地方干活。
const MATE_FEAR := 0.2
## 人在这么浓的地方，丧尸和掠夺者只看得见平时几成远。
const HIDE := 0.5
const HIDDEN_SIGHT := 0.5
## 蹚水走得多慢，水声传多远。
const WADE := 0.6
const WADE_NOISE := 15.0
## 慢慢蹚，掠夺者只在这么近才听得见；丧尸照旧。
const WADE_QUIET := 5.0


static func has_mask_on(state: GameState) -> bool:
	return not state.is_zombie and state.worn.get("head", "") == MASK


## 站在这么浓的雾里过了 delta 秒。防具的减感染对雾没用。返回这会儿是不是正往肺里吸。
static func breathe(state: GameState, thick: float, in_car: bool, delta: float) -> bool:
	var filtered := in_car and state.build.has(FILTER)
	if thick < FAINT or filtered:
		state.canister = minf(1.0, state.canister + delta / (CAR_FILL if filtered else AIR_FILL))
		if filtered and not state.is_zombie and state.infection > CLEAN_TO:
			state.infection = maxf(CLEAN_TO, state.infection - CLEAN * delta)
		return false
	if state.is_zombie:
		return false
	var dose := thick * (LEAK if in_car else 1.0)
	if has_mask_on(state) and state.canister > 0.0:
		state.canister = maxf(0.0, state.canister - dose * delta / LAST)
		return false
	state.infection = maxf(state.infection, minf(state.infection_cap(), state.infection + dose * HARM * delta))
	return true


## 喘得多厉害：0 是平常，1 是罐子空了。只在雾里、戴着面罩时算。
static func strain(state: GameState, thick: float) -> float:
	if thick < FAINT or not has_mask_on(state):
		return 0.0
	return clampf(1.0 - state.canister / LOW, 0.0, 1.0)


## 人在这么浓的地方，别人看得见平时几成远。
static func sight_share(thick: float) -> float:
	return HIDDEN_SIGHT if thick > HIDE else 1.0
