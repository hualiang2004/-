class_name QuickBar
extends RefCounted
## 屏幕底部的快捷格，两排，一次露出一排。每格记着一样东西：武器记的是那把武器本身，别的记编号，
## 例如 tool:axe、supply:medkit、kit:home:bench（kit: 后面的写法见 CarBuild.packed()）。
## 新得到的东西自己进空格；玩家拿掉过的不会再自己跑回来。

## 一排几格。
const ROW := 8
const SIZE := ROW * 2

## 新东西先往哪几格放。第一排是出门最常用的：两把武器、四件工具、急救包和食物。
## 多的武器和等着摆的东西去第二排；第五、第六格在撬棍和扳手做出来以前先借给等着摆的。
const _HOMES: Dictionary[String, Array] = {
	"weapon": [0, 1, 8, 9, 10, 11], "tool:axe": [2], "tool:pick": [3], "tool:crowbar": [4], "tool:wrench": [5],
	"supply:medkit": [6], "supply:food": [7], "supply": [15, 14, 13, 12], "kit": [5, 4, 12, 13, 14, 15]}
## 工具自己的那格被占了，就在第一排照这个先后另找一格。
const _TOOL_ROW: Array[int] = [5, 4, 7, 6, 3, 2, 1, 0]
const _SUPPLIES: Array[String] = ["supply:medkit", "supply:food", "supply:serum"]

var _slots: Array = []
## 已经给它找过格子的东西，不管后来有没有被拿掉。
var _noted: Dictionary = {}
## 玩家亲手放进来的，别的东西不许把它们挤掉。
var _mine: Dictionary = {}
## 新武器没有格子可放。提醒过玩家就改回 false。
var left_out := false


func _init() -> void:
	_slots.resize(SIZE)


## 第几格是什么，空格是空文字。武器写成 weapon:第几把，和背包里的编号一样。
func key(state: GameState, index: int) -> String:
	var held: Variant = _slots[index]
	if held is Weapon:
		var at := state.weapons.find(held)
		return "weapon:%d" % at if at >= 0 else ""
	return held if held is String else ""


## 这样东西在第几格，不在快捷栏里是 -1。
func find(state: GameState, wanted: String) -> int:
	for i in SIZE:
		if wanted != "" and key(state, i) == wanted:
			return i
	return -1


func first_empty() -> int:
	return _slots.find(null)


## 哪些东西能放进快捷栏。
static func fits(wanted: String) -> bool:
	return wanted.begins_with("weapon:") or wanted.begins_with("tool:") or wanted in _SUPPLIES or wanted.begins_with("kit:")


## 手上有几份。
static func count(state: GameState, wanted: String) -> int:
	var id := wanted.get_slice(":", 1)
	match wanted.get_slice(":", 0):
		"weapon":
			return 1 if int(id) < state.weapons.size() else 0
		"tool":
			return 1 if state.has_tool(id) else 0
		"supply":
			return state.supplies.get(id, 0)
		"kit":
			return state.build.packed().get(wanted.trim_prefix("kit:"), 0)
	return 0


## 玩家亲手放进第几格。它本来在别的格子里，两格就对调。
func put(state: GameState, index: int, wanted: String) -> void:
	if not fits(wanted) or index < 0 or index >= SIZE:
		return
	var before := find(state, wanted)
	if before >= 0:
		_slots[before] = _slots[index]
	_slots[index] = _thing(state, wanted)
	_noted[_slots[index]] = true
	_mine[_slots[index]] = true


## 玩家把这一格拿空。背包里别的东西也不许趁机补进来。
func clear(state: GameState, index: int) -> void:
	_mine.erase(_slots[index])
	_slots[index] = null
	for wanted in state.build.packed():
		_noted["kit:" + wanted] = true


## 手上换成了 state.equipped 这把，before 是刚才手上那把的编号。快捷栏里没有它就补进去：
## 先用第一排武器格里的空格，再顶掉那里自己排进来的武器（先顶刚才那把，它挪去第二排），再用第二排的空格。
## 玩家亲手放的格子一个都不动。实在没地方返回 false。
func take_up(state: GameState, before: String) -> bool:
	var held := "weapon:%d" % state.equipped
	if count(state, held) <= 0 or find(state, held) >= 0:
		return true
	var homes: Array = _HOMES["weapon"]
	var free := func(i: int) -> bool: return key(state, i) == ""
	var near := func(i: int) -> bool: return i < ROW
	var spare := homes.filter(func(i: int) -> bool: return _slots[i] is Weapon and not _mine.has(_slots[i]))
	spare.reverse()
	var last := find(state, before)
	if last in spare:
		spare.push_front(last)
	var empty := homes.filter(free) + range(ROW, SIZE).filter(free)
	var choices := empty.filter(near) + spare.filter(near) + empty + spare
	if choices.is_empty():
		return false
	_move_aside(state, choices[0])
	_slots[choices[0]] = _thing(state, held)
	_noted[_slots[choices[0]]] = true
	left_out = false
	return true


## 把第一排这一格腾出来：武器挪到第二排的空格，等着摆的回去重新排队。
func _move_aside(state: GameState, index: int) -> void:
	var thing: Variant = _slots[index]
	_slots[index] = null
	if thing is Weapon:
		for i in range(ROW, SIZE):
			if _slots[i] == null:
				_slots[i] = thing
				return
	elif thing != null:
		_noted[thing] = false


## 新做的工具尽量进第一排：先用自己的格子，再找空格，都满了才请自己排进来的摆设和武器让位。
## 玩家亲手放的和手上那把不动。
func _welcome_tool(state: GameState, wanted: String) -> void:
	if _noted.get(wanted, false):
		return
	var free := func(i: int) -> bool: return _slots[i] == null
	var borrowed := func(i: int) -> bool: return _slots[i] is String and _slots[i].begins_with("kit:") and not _mine.has(_slots[i])
	var spare := func(i: int) -> bool: return _slots[i] is Weapon and _slots[i] != state.weapon() and not _mine.has(_slots[i])
	var own: Array = _HOMES[wanted]
	var choices := own.filter(free) + own.filter(borrowed) + _TOOL_ROW.filter(free) + _TOOL_ROW.filter(borrowed) + _TOOL_ROW.filter(spare) + range(ROW, SIZE).filter(free)
	if choices.is_empty():
		return
	var index: int = choices[0]
	_move_aside(state, index)
	_slots[index] = wanted
	_noted[wanted] = true


## 跟着背包走：没了的从格子里拿掉，新来的找个空格。药和吃的用完了格子留着，变暗。
func refresh(state: GameState) -> void:
	for i in SIZE:
		var held: Variant = _slots[i]
		if held != null and not _is_supply(held) and count(state, key(state, i)) <= 0:
			_noted.erase(held)
			_mine.erase(held)
			_slots[i] = null
	for thing: Variant in _noted.keys():
		if thing is Weapon and not thing in state.weapons or thing is String and not _is_supply(thing) and count(state, thing) <= 0:
			_noted.erase(thing)
			_mine.erase(thing)
	# 手上那把先挑格子，读旧存档时它就在最左边。
	if state.equipped >= 0:
		_welcome(state, "weapon:%d" % state.equipped, "weapon")
	for id: String in Tech.TOOLS:
		if state.has_tool(id):
			_welcome_tool(state, "tool:" + id)
	for i in state.weapons.size():
		_welcome(state, "weapon:%d" % i, "weapon")
	for id in _SUPPLIES:
		if state.supplies[id.get_slice(":", 1)] > 0:
			_welcome(state, id, id if _HOMES.has(id) else "supply")
	# 做好等着摆的排队进来，前一件摆出去了后一件就补上。纯装饰的不占格子，要用自己拖。
	for wanted in state.build.packed():
		var info: Dictionary = Catalog.FACILITIES.get(wanted.trim_prefix("facility:"), {})
		if not info.has("decor") and not info.has("found"):
			_welcome(state, "kit:" + wanted, "kit")


func _welcome(state: GameState, wanted: String, home: String) -> void:
	var thing: Variant = _thing(state, wanted)
	if _noted.get(thing, false) or thing in _slots:
		return
	_noted[thing] = home != "kit"
	for index: int in _HOMES[home]:
		if _slots[index] == null:
			_slots[index] = thing
			_noted[thing] = true
			return
	left_out = left_out or home == "weapon"
	# 血清是救命的，挤掉一件等着摆的，那件回头再排队。
	if home == "supply":
		for index: int in _HOMES[home]:
			var other: Variant = _slots[index]
			if other is String and other.begins_with("kit:") and not _mine.has(other):
				_noted[other] = false
				_slots[index] = thing
				return


static func _is_supply(thing: Variant) -> bool:
	return thing is String and thing in _SUPPLIES


static func _thing(state: GameState, wanted: String) -> Variant:
	return state.weapons[int(wanted.get_slice(":", 1))] if wanted.begins_with("weapon:") else wanted


# ---- 存档 ----

func to_dict(state: GameState) -> Dictionary:
	var noted: Array[String] = []
	for thing: Variant in _noted:
		if not _noted[thing]:
			continue
		noted.append("weapon:%d" % state.weapons.find(thing) if thing is Weapon else str(thing))
	var slots := range(SIZE).map(func(i: int) -> String: return key(state, i))
	return {"slots": slots, "noted": noted, "mine": range(SIZE).filter(func(i: int) -> bool: return slots[i] != "" and _mine.has(_slots[i]))}


## 旧存档里没有这一项，refresh 会照刚得到东西那样自己排好。
func load_dict(state: GameState, saved: Variant) -> void:
	if not saved is Dictionary:
		return
	var slots: Variant = saved.get("slots")
	var noted: Variant = saved.get("noted")
	var mine: Variant = saved.get("mine")
	for id: Variant in noted if noted is Array else []:
		if _known(state, str(id)):
			_noted[_thing(state, str(id))] = true
	for i in mini(SIZE, slots.size()) if slots is Array else 0:
		if _known(state, str(slots[i])) and find(state, str(slots[i])) < 0:
			put(state, i, str(slots[i]))
			if not (mine is Array and mine.any(func(at: Variant) -> bool: return at is float and int(at) == i or at is int and at == i)):
				_mine.erase(_slots[i])


static func _known(state: GameState, wanted: String) -> bool:
	return fits(wanted) and (not wanted.begins_with("weapon:") or int(wanted.get_slice(":", 1)) >= 0 and count(state, wanted) > 0)
