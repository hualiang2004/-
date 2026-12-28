class_name GuardLog
extends RefCounted
## 守一夜的记录：车是谁砸的，缺了什么。只在守输以后说给玩家听，夜里不提示。

## 弹药空了几秒、炮台哑火加起来几秒，才算是原因。
const _DRY := 3.0
const _JAMMED := 8.0
## 天黑时车体不到几成，算是没修好就守。
const _WORN := 0.6
## 营地展开的时间不到这一夜的几成，算是没展开。
const _FOLDED := 0.35
## 护甲有炮台一发伤害的几成，打上去就大半被挡掉。
const _TOUGH := 0.5
## 最多说几条，说多了没人看。
const _MOST := 2

## 记的是哪天天黑的那一夜，-1 是还没开始。
var evening := -1
## 天黑时车体还有几成。
var health := 1.0
## 过了几秒，其中营地展开着几秒、弹药空着几秒；弹药第一次打光是几点，-1 是没有。
var seconds := 0.0
var camped := 0.0
var dry := 0.0
var dry_at := -1.0
## 炮台被酸堵住，加起来几秒。
var jammed := 0.0
## 每种丧尸让车掉了多少血。
var hits: Dictionary[String, float] = {}


## 新的一夜从头记，同一夜读档回来接着记。
func begin(day: int, state: GameState) -> void:
	if evening == day:
		return
	evening = day
	health = state.car_health / state.build.durability()
	seconds = 0.0
	camped = 0.0
	dry = 0.0
	dry_at = -1.0
	jammed = 0.0
	hits.clear()


func tick(delta: float, state: GameState, camp_out: bool, stuck: int) -> void:
	seconds += delta
	camped += delta if camp_out else 0.0
	jammed += delta * stuck
	if state.supplies["ammo"] <= 0 and _is_thirsty(state):
		dry += delta
		if dry_at < 0.0:
			dry_at = state.clock.hour


func hit(kind: String, amount: float) -> void:
	if kind != "":
		hits[kind] = hits.get(kind, 0.0) + amount


## 车是谁砸的，一句话。没记到是空的。
func culprit() -> String:
	var worst := _worst()
	if worst == "":
		return ""
	var share := hits[worst] / _total()
	var title: String = Foes.info(worst)["name"]
	if share > 0.95:
		return "车几乎全是%s砸烂的。" % title
	return "砸得最狠的是%s，%d 成的伤是它们干的。" % [title, maxi(1, roundi(share * 10.0))]


## 最要紧的一两条原因，每条带一句下次怎么办，不超过二十五个字，弹窗里刚好一行。要在车被拆烂、材料被抢走之前问。
func reasons(state: GameState) -> Array[String]:
	var build := state.build
	var guns := build.armed_slots()
	var found: Array[String] = []
	if guns.is_empty():
		found.append("一座炮台都没有，没东西拦它们。先装一座。")
	if dry >= _DRY:
		found.append("弹药 %02d:%02d 就打光了，炮台只能点射。天黑前多备些。" % [int(dry_at), int(fposmod(dry_at, 1.0) * 6.0) * 10])
	if build.has_camp() and camped < seconds * _FOLDED:
		found.append("营地大半夜都收着，没派上用场。天黑前展开。")
	if health < _WORN:
		found.append("天黑时车体只剩 %d 成，经不起砸。先修好再守。" % maxi(1, roundi(health * 10.0)))
	if jammed >= _JAMMED:
		found.append("炮台被酸堵哑了 %d 秒。先打掉靠近的吐酸者。" % roundi(jammed))
	if not guns.is_empty() and _is_too_tough(state):
		found.append("%s护甲厚，炮台大半打不动。升级炮台。" % Foes.info(_worst())["name"])
	if build.levels["fence"] == 0:
		found.append("车外没有护栏，丧尸贴着车砸。造一圈围上。")
	elif not build.camp.has("fence"):
		found.append("护栏还收在背包里。天黑前摆出来。")
	elif state.fence.values().has(0.0):
		found.append("护栏被砸出了口子。守的时候留意缺口那边。")
	if guns.size() == 1:
		found.append("只有一座炮台，顾不过来。想办法再装一座。")
	if found.is_empty():
		found.append("东西都备了，火力差一点。炮台或护栏再升一级。")
	return found.slice(0, _MOST)


func to_dict() -> Dictionary:
	return {"evening": evening, "health": health, "seconds": seconds, "camped": camped, "dry": dry, "dry_at": dry_at, "jammed": jammed, "hits": hits}


## 旧存档没有这一项，坏的也当没记过。
func load_dict(data: Variant) -> void:
	if not data is Dictionary:
		return
	evening = int(data.get("evening", -1))
	health = float(data.get("health", 1.0))
	seconds = float(data.get("seconds", 0.0))
	camped = float(data.get("camped", 0.0))
	dry = float(data.get("dry", 0.0))
	dry_at = float(data.get("dry_at", -1.0))
	jammed = float(data.get("jammed", 0.0))
	var saved: Variant = data.get("hits")
	if saved is Dictionary:
		for kind: Variant in saved:
			if Foes.ALL.has(str(kind)) or Bosses.ALL.has(str(kind)):
				hits[str(kind)] = float(saved[kind])


func _total() -> float:
	return hits.values().reduce(func(sum: float, amount: float) -> float: return sum + amount, 0.0)


func _worst() -> String:
	var worst := ""
	for kind in hits:
		if worst == "" or hits[kind] > hits[worst]:
			worst = kind
	return worst


## 有没有吃弹药的炮台。电弧塔不吃。
func _is_thirsty(state: GameState) -> bool:
	return state.build.armed_slots().any(func(slot: String) -> bool: return Catalog.MOUNTS[state.build.mounted[slot]]["gun"]["ammo"] > 0.0)


## 砸得最狠的那种，现有的炮台打不打得动。装着自己拼的枪就不下结论。
func _is_too_tough(state: GameState) -> bool:
	var worst := _worst()
	if worst == "" or state.turret_gun() != null:
		return false
	var best := 0.0
	for slot in state.build.armed_slots():
		best = maxf(best, state.build.gun_damage(slot))
	return float(Foes.info(worst).get("armor", 0.0)) >= best * _TOUGH
