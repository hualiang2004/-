class_name Roadside
extends RefCounted
## 开着车在路上碰到的事：什么时候来、先来哪件、做到哪一步、给什么。不碰画面，数值全在这个文件里。
## 场上怎么演见 scripts/game/wayside.gd，能放的路段见 RoadSites。
## 从不弹提示，靠烟、声音和人影让人自己发现；开过去不管也不罚。

## name 只给测试和日志看    hours 几点到几点才有，没写是白天都行
const ALL: Dictionary[String, Dictionary] = {
	"truck": {"name": "翻倒的货车", "hours": Vector2(6.0, 18.0)},
	"siege": {"name": "被围的人", "hours": Vector2(6.0, 18.0)},
	"herd": {"name": "过路的尸群", "hours": Vector2(16.0, 18.0)},
}

## 车几级、守过几夜以后才有。
const CAR_LEVEL := 3
const NIGHTS := 2
## 上一件过去以后，日子要过几个钟头、真的要玩几秒、要开多少米。睡觉快进只算日子，所以两样都要。
const GAP_HOURS := 48.0
const GAP_SECONDS := 1800.0
const GAP_METERS := 400.0
## 轮到的那件不合钟点，多等这么久就先来别的，免得只在白天开车的人什么都碰不到。
const PATIENCE_HOURS := 24.0
## 出现在车前方多远；离开多远就没了；走到多近算碰到过；离首领、营地和要去的地方多远才放。
const AHEAD := Vector2(135.0, 200.0)
const GONE := 250.0
const MET := 95.0
const CLEAR := 150.0
## 同一段路一天只算一次，每段几米。
const STRETCH := 30.0

# ---- 翻倒的货车 ----

## 从车厢口往里数。撬第几个就来几只：越往里的箱子越重，越响，fat 是里头几只胖子。
const CRATES: Array[Dictionary] = [
	{"materials": {"cloth": 6}}, {"materials": {"scrap": 8}}, {"supplies": {"food": 2}}, {"supplies": {"ammo": 16}, "fat": 1}, {"materials": {"parts": 8}, "fat": 2}]
const PRY_SECONDS := 4.0
## 来的丧尸从多远冒出来，里头几成是跑者。
const CALL_FROM := 25.0
const CALL_RUNNERS := 0.3

# ---- 被围的人 ----

const SIEGE_FOES := 8
## 没人管的话，底下多这么几只。
const FALLEN := 2
const HEARD := 80.0
## 第一次听见以后，还能撑几秒。
const HOLD_OUT := 180.0
const THANKS: Array[Dictionary] = [{"food": 2}, {"medkit": 1}]

# ---- 过路的尸群 ----

const HERD: Array[String] = ["walker", "walker", "walker", "worker", "walker", "walker", "walker", "walker", "fat", "walker", "walker", "worker", "walker", "walker", "walker", "walker", "worker", "walker"]
## 一秒走几米；最近的离停着的车几米。
const HERD_PACE := 1.05
const HERD_GAP := 10.0
## 最前和最后一排离路口几米。
const HERD_COLUMN := Vector2(8.0, 34.0)
## 躲着等它们走完的时候钟停住，最多停几秒：一小时才 55 秒，不停就等到天黑了。
const HERD_HOLD := 120.0
## 亮着灯开到多近、照了几秒以后被发现；下车的人离多近被看见。
const HERD_SEES := 38.0
const HERD_SECONDS := 1.0
const HERD_SMELLS := 9.0
## 停稳几秒以后熄灯。
const LIGHTS_OUT := 1.2
## 被发现以后追上来几成。
const HERD_CHASE := 0.5
const HERD_LEFT := {"white": 3, "blue": 1}

## 正在发生的，空的是没有；在 RoadSites 的第几段；人碰到过没有。
var now := ""
var site := -1
var met := false
## 做完了：货车撬空了、人救了或者没了、尸群走光了。东西还留在那儿，走远才收。
var over := false
## 货车撬开的箱子，或者围着的丧尸倒下的几只。
var done: Array[int] = []
## 从第一次听见算起过了几秒，负的是还没听见。
var heard := -1.0
## 车顶上的人没了。
var fallen := false
## 救下来的人去了哪个据点，空的是还没救过。
var guests := ""
## 哪件来过几次。
var times: Dictionary[String, int] = {}
var meters := 0.0

var _last_hour := -INF
var _seconds := GAP_SECONDS
var _last_site := -1
## 哪段路今天算过了。
var _driven: Dictionary[Vector2i, int] = {}


static func _hours(state: GameState) -> float:
	return state.clock.day * 24.0 + state.clock.hour


## 开着车经过这里。
func drove(at: Vector3, day: int) -> void:
	var stretch := Vector2i((Vector2(at.x, at.z) / STRETCH).round())
	if _driven.get(stretch, 0) != day:
		_driven[stretch] = day
		meters += STRETCH


func tick(delta: float) -> void:
	_seconds += delta


## 这会儿能不能来一件，能来的是哪件，不能是空的。
func due(state: GameState) -> String:
	if now != "" and not fallen or state.build.car_level < CAR_LEVEL or state.threat < NIGHTS or meters < GAP_METERS or _seconds < GAP_SECONDS \
		or state.siege or state.jobs.now != "" or Quests.hauling(state) != "" or state.is_zombie or state.flags.has("synth") and not state.flags.has("vaccine"):
		return ""
	var waited := _hours(state) - _last_hour - GAP_HOURS
	if waited < 0.0:
		return ""
	var order := ALL.keys()
	order.sort_custom(func(a: String, b: String) -> bool:
		var gap: int = times.get(a, 0) - times.get(b, 0)
		return gap < 0 if gap != 0 else ALL.keys().find(a) < ALL.keys().find(b))
	for id: String in order:
		var hours: Vector2 = ALL[id]["hours"]
		if state.clock.hour >= hours.x and state.clock.hour < hours.y:
			return id
		if waited < PATIENCE_HOURS:
			return ""
	return ""


## 这一段现在能不能放：离还没打的首领、没清掉的营地和要去的地方都够远，也不是上回那一段。
func is_clear(state: GameState, index: int, goals: Array[Vector3]) -> bool:
	if index == _last_site:
		return false
	var at := RoadSites.road(index)
	for id in Bosses.waiting(state):
		if Bosses.place(id).distance_to(at) < CLEAR:
			return false
	for id: String in RaiderCamps.ALL:
		if not state.flags.has(id + "_clear") and RaiderCamps.points(id, "gate")[0].origin.distance_to(at) < CLEAR:
			return false
	return not goals.any(func(goal: Vector3) -> bool: return Vector2(goal.x - at.x, goal.z - at.z).length() < CLEAR)


func start(id: String, index: int) -> void:
	now = id
	site = index
	met = false
	over = false
	fallen = false
	heard = -1.0
	done.clear()


## 碰到了才算来过，从这时候起算下一件。
func meet(state: GameState) -> void:
	if met:
		return
	met = true
	times[now] = times.get(now, 0) + 1
	_last_hour = _hours(state)
	_last_site = site
	_seconds = 0.0
	meters = 0.0


## 收掉。没碰到就走开的不算来过，换个地方再来。
func clear() -> void:
	now = ""
	site = -1
	met = false
	over = false
	fallen = false
	done.clear()


## 第一次给全份，以后减半。
func share(amounts: Dictionary) -> Dictionary:
	var result := {}
	for id: String in amounts:
		result[id] = amounts[id] if times.get(now, 0) <= 1 else ceili(amounts[id] * 0.5)
	return result


## 撬开第几个箱子，返回 [材料, 补给]。
func open(state: GameState, index: int) -> Array[Dictionary]:
	done.append(index)
	over = done.size() >= CRATES.size()
	var materials := share(CRATES[index].get("materials", {}))
	var supplies := share(CRATES[index].get("supplies", {}))
	state.build.gain(materials)
	state.gain_supplies(supplies)
	return [materials, supplies]


## 围着的都倒了。急救包不多了就给急救包，不然给吃的。
func rescue(state: GameState, home: String) -> Dictionary:
	over = true
	guests = home
	var gift := share(THANKS[1 if state.supplies.get("medkit", 0) < 2 else 0])
	state.gain_supplies(gift)
	return gift


# ---- 存档 ----

func to_dict() -> Dictionary:
	return {"now": now, "site": site, "met": met, "over": over, "done": done, "heard": heard, "fallen": fallen, "guests": guests, "times": times,
		"meters": meters, "last": _last_hour if is_finite(_last_hour) else -1.0, "seconds": minf(_seconds, GAP_SECONDS), "last_site": _last_site}


func load_dict(data: Variant) -> void:
	if not data is Dictionary:
		return
	var seen: Variant = data.get("times")
	if seen is Dictionary:
		for id: Variant in seen:
			if ALL.has(str(id)):
				times[str(id)] = int(seen[id])
	guests = str(data.get("guests", ""))
	meters = maxf(0.0, float(data.get("meters", 0.0)))
	_last_hour = float(data.get("last", -1.0))
	if _last_hour < 0.0:
		_last_hour = -INF
	_seconds = float(data.get("seconds", GAP_SECONDS))
	_last_site = int(data.get("last_site", -1))
	var id := str(data.get("now", ""))
	var index := int(data.get("site", -1))
	# 走到一半的尸群不接着走，读档就当它们已经过去了。
	if not ALL.has(id) or id == "herd" or index < 0 or index >= RoadSites.count():
		return
	now = id
	site = index
	met = bool(data.get("met", false))
	over = bool(data.get("over", false))
	fallen = bool(data.get("fallen", false))
	heard = float(data.get("heard", -1.0))
	var saved: Variant = data.get("done")
	if saved is Array:
		for i: Variant in saved:
			if int(i) >= 0 and not int(i) in done:
				done.append(int(i))
