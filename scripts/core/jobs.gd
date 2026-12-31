class_name Jobs
extends RefCounted
## 清掉的营地住上人以后派的活：什么时候给、做到哪一步、做成了给什么。不碰画面，数值全在这个文件里。
## 每件只做一次，一件件写死，不做随机派活。场上怎么演见 scripts/game/errands.gd，地方在 JobSites。
## 以后新营地带自己的活：在 ALL 里接着写，camp 写营地编号，先后就是写的次序。

## camp 谁派的    kind 找到、送到还是守住    perk 做完以后据点多什么    souvenir 给的纪念品，见 Catalog.FACILITIES
## steps 做到哪一步 -> 任务下面那行字
const ALL: Dictionary[String, Dictionary] = {
	"boy": {"camp": "toll", "kind": "find", "name": "没回来的少年", "souvenir": "boy_drawing", "perk": "每天能多换一样东西",
		"steps": {"look": "收费站的活：去伐木站一带找找那个少年", "ride": "收费站的活：把少年送回收费站"}},
	"patient": {"camp": "toll", "kind": "carry", "name": "路上的病人", "souvenir": "lin_cushion", "perk": "每天头一次来，白送 15 燃油",
		"steps": {"ride": "收费站的活：送病人去绿谷农场找林婶，车开稳点"}},
	"raid": {"camp": "toll", "kind": "hold", "name": "他们回来了", "souvenir": "boss_keys", "perk": "车停在旁边过夜，有两个人帮着打",
		"steps": {"ready": "收费站的活：把车和营地摆好，再去门口说一声“可以了”", "wait": "收费站的活：他们快到了，守住大门",
			"fight": "收费站的活：守住大门，别让他们砸开", "won": "收费站的活：他们跑了，去门口说一声"}},
}

## 住上人以后第几天有第一件，做完一件再过几天有下一件，放下或者做砸了几天后能重来。
const FIRST_DAYS := 1
const NEXT_DAYS := 2
const RETRY_DAYS := 1
## 做成一件给的，只给一次。
const PAY := {"materials": {"steel": 8, "electronics": 6}, "supplies": {"ammo": 20}}
const PAY_XP := 40

# ---- 找少年 ----

## 底下围着的，从他脚边算起几米。敲桶几秒一下，多远听得见。
const BOY_FOES: Array[String] = ["walker", "walker", "walker", "walker", "walker", "runner"]
const BOY_BEAT := 6.0
const BOY_HEARD := 50.0

# ---- 送病人 ----

## 从接上人到交给林婶，车一共掉多少血以内给全份、给一半。
const CARRY_FULL := 60.0
const CARRY_HALF := 150.0
## 接人、交人时车要停在多近。
const CAR_NEAR := 45.0
## 路障的人看得见开过来的车，多远。
const BLOCK_SIGHT := 30.0

# ---- 守大门 ----

## 说了“可以了”以后几秒来；几点以后不能说。
const RAID_WAIT := 60.0
const RAID_LATEST := 16.0
const DOOR := 300.0
## 头一拨倒完几秒，或者头一拨来了几秒以后，第二拨来。
const RAID_REST := 8.0
const RAID_LONGEST := 90.0
## 领头的血是砍刀手的几倍。
const RAID_CHIEF := 1.5
## 人离得这么近才冲人，不然就去砸门。
const RAID_TEMPT := 9.0

# ---- 据点的好处 ----

const FUEL_GIFT := 15
## 帮忙的人火力是阿灿的几成。
const HELPERS := 2
const HELPER_SHARE := 0.5

## 正在做的，空的是没有；做到哪一步，步骤见 ALL 的 steps。
var now := ""
var step := ""
## 送病人时车掉了多少血。
var hurt := 0.0
## 找少年时底下倒了几只，编号见 BOY_FOES。
var down: Array[int] = []
var door := DOOR
var _done: Array[String] = []
## 营地 -> 第几天起能给下一件。
var _ready_day: Dictionary[String, int] = {}
## 哪件做砸过几次，对面就少几个人。
var _lost: Dictionary[String, int] = {}
var _gift_day := 0


## 每天看一眼：哪座营地住上人了还没记日子。旧存档也从这里接上。
func watch(state: GameState) -> void:
	for id: String in ALL:
		var camp: String = ALL[id]["camp"]
		if state.flags.has(camp + "_home") and not _ready_day.has(camp):
			_ready_day[camp] = state.clock.day + FIRST_DAYS


## 这座营地接下来该派哪件，都做完了是空的。
func next(camp: String) -> String:
	for id: String in ALL:
		if ALL[id]["camp"] == camp and not id in _done:
			return id
	return ""


## 这会儿门口等着人接的活，没有是空的。
func offer(state: GameState, camp: String) -> String:
	if now != "" or state.siege or Quests.hauling(state) != "" or not _ready_day.has(camp) or state.clock.day < _ready_day[camp]:
		return ""
	return next(camp)


func is_done(id: String) -> bool:
	return id in _done


func camp() -> String:
	return ALL[now]["camp"] if now != "" else ""


## 做砸过几次。
func lost(id: String) -> int:
	return _lost.get(id, 0)


## 场地换样子用的旗子，见 JobSites。
static func flag(id: String) -> String:
	return "job_" + id


func take(state: GameState, id: String) -> void:
	now = id
	step = ALL[id]["steps"].keys()[0]
	hurt = 0.0
	down.clear()
	door = DOOR
	state.flags[flag(id)] = true


## 不做了，明天还能接。
func put_down(state: GameState) -> void:
	_ready_day[camp()] = state.clock.day + RETRY_DAYS
	_stop(state)


## 做砸了：东西和人都不丢，明天重来，对面少一个。
func fail(state: GameState) -> void:
	_lost[now] = lost(now) + 1
	put_down(state)


## 做成了，返回给了什么。
func finish(state: GameState) -> String:
	var id := now
	var share := pay_share()
	_done.append(id)
	_ready_day[camp()] = state.clock.day + NEXT_DAYS
	_stop(state)
	state.build.gain_found(ALL[id]["souvenir"])
	var lines: Array[String] = []
	if share > 0.0:
		var materials := _part(PAY["materials"], share)
		var supplies := _part(PAY["supplies"], share)
		state.build.gain(materials)
		state.gain_supplies(supplies)
		state.extra_xp += roundi(PAY_XP * share)
		lines.append("%s，%s" % [Catalog.describe(materials), GameState.describe_supplies(supplies)])
	lines.append("%s，在背包里，摆到车里吧" % Catalog.FACILITIES[ALL[id]["souvenir"]]["name"])
	return "\n".join(lines)


## 报酬给几成。只有送病人看车开得稳不稳。
func pay_share() -> float:
	if now != "patient" or hurt <= CARRY_FULL:
		return 1.0
	return 0.5 if hurt <= CARRY_HALF else 0.0


static func _part(amounts: Dictionary, share: float) -> Dictionary:
	var result := {}
	for id: String in amounts:
		result[id] = roundi(amounts[id] * share)
	return result


func _stop(state: GameState) -> void:
	state.flags.erase(flag(now))
	for key: String in state.flags.keys():
		if key.begins_with("block_") or key.begins_with("raid_"):
			state.flags.erase(key)
	now = ""
	step = ""


## 任务下面那一行，没接活是空的。
func line() -> String:
	if now == "":
		return ""
	var text: String = ALL[now]["steps"][step]
	return text + "（门还剩 %d 成）" % ceili(door / DOOR * 10.0) if step == "fight" and door < DOOR else text


## 要去的地方，世界坐标。找人那一步只说大概方向，没有标记，返回 null。
func target() -> Variant:
	match [now, step]:
		["", _], ["boy", "look"]:
			return null
		["patient", _]:
			return WorldMap.LANDMARKS["lin"]
	return JobSites.gate(camp())


## 路障和来抢的人里，这回少来的几个：编号排在前面的先不来。
func absent(id: String, crew: Array) -> Array[int]:
	var result: Array[int] = []
	for i in crew.size():
		if result.size() < mini(lost(id), crew.size() - 1) and crew[i][0] == "raider_blade" and crew[i].size() < 4:
			result.append(i)
	return result


# ---- 据点的好处 ----

func trades(camp_id: String) -> int:
	return Raiders.OFFERS + (1 if camp_id == "toll" and is_done("boy") else 0)


## 每天头一次来白送的燃油，领过了是 0。
func gift(state: GameState, camp_id: String) -> int:
	if camp_id != "toll" or not is_done("patient") or _gift_day == state.clock.day:
		return 0
	_gift_day = state.clock.day
	state.gain_supplies({"fuel": FUEL_GIFT})
	return FUEL_GIFT


## 夜里有几个人出来帮着打。
func helpers(camp_id: String) -> int:
	return HELPERS if camp_id == "toll" and is_done("raid") else 0


# ---- 存档 ----

func to_dict() -> Dictionary:
	return {"now": now, "step": step, "hurt": hurt, "down": down, "done": _done, "ready": _ready_day, "lost": _lost, "gift": _gift_day}


func load_dict(data: Variant) -> void:
	if not data is Dictionary:
		return
	for id: Variant in _items(data, "done"):
		if ALL.has(str(id)) and not str(id) in _done:
			_done.append(str(id))
	for pair: Array in [["ready", _ready_day], ["lost", _lost]]:
		var saved: Variant = data.get(pair[0])
		if saved is Dictionary:
			for key: Variant in saved:
				pair[1][str(key)] = int(saved[key])
	_gift_day = int(data.get("gift", 0))
	var id := str(data.get("now", ""))
	if not ALL.has(id) or id in _done:
		return
	now = id
	step = str(data.get("step", ""))
	if not ALL[id]["steps"].has(step):
		step = ALL[id]["steps"].keys()[0]
	if step in ["wait", "fight"]:
		# 打到一半存的档，回来从摆车那一步接着，不算做砸。
		step = "ready"
	hurt = maxf(0.0, float(data.get("hurt", 0.0)))
	for i: Variant in _items(data, "down"):
		if int(i) >= 0 and int(i) < BOY_FOES.size() and not int(i) in down:
			down.append(int(i))


static func _items(data: Dictionary, key: String) -> Array:
	return data[key] if data.get(key) is Array else []
