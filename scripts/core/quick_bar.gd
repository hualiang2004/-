class_name QuickBar
extends RefCounted
## 屏幕底部那排快捷格。每格记着一样东西：武器记的是那把武器本身，别的记编号，例如 supply:medkit、kit:home:bench（kit: 后面的写法见 CarBuild.packed()）。
## 新得到的东西自己进空格；玩家拿掉过的不会再自己跑回来。

const SIZE := 8

## 新东西先往哪几格放。武器只占左边四格，右边留给药、吃的和能摆的东西，免得捡几把武器就塞满了。
const _HOMES: Dictionary[String, Array] = {
	"weapon": [0, 1, 2, 3], "supply:medkit": [4], "supply:food": [5], "supply": [7, 6, 3], "kit": [6, 7]}
const _SUPPLIES: Array[String] = ["supply:medkit", "supply:food", "supply:serum"]

var _slots: Array = []
## 已经给它找过格子的东西，不管后来有没有被拿掉。
var _noted: Dictionary = {}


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
	return wanted.begins_with("weapon:") or wanted in _SUPPLIES or wanted.begins_with("kit:")


## 手上有几份。
static func count(state: GameState, wanted: String) -> int:
	var id := wanted.get_slice(":", 1)
	match wanted.get_slice(":", 0):
		"weapon":
			return 1 if int(id) < state.weapons.size() else 0
		"supply":
			return state.supplies.get(id, 0)
		"kit":
			return state.build.packed().get(wanted.trim_prefix("kit:"), 0)
	return 0


## 放进第几格。它本来在别的格子里，两格就对调。
func put(state: GameState, index: int, wanted: String) -> void:
	if not fits(wanted) or index < 0 or index >= SIZE:
		return
	var before := find(state, wanted)
	if before >= 0:
		_slots[before] = _slots[index]
	_slots[index] = _thing(state, wanted)
	_noted[_slots[index]] = true


## 玩家把这一格拿空。背包里别的东西也不许趁机补进来。
func clear(state: GameState, index: int) -> void:
	_slots[index] = null
	for wanted in state.build.packed():
		_noted["kit:" + wanted] = true


## 跟着背包走：没了的从格子里拿掉，新来的找个空格。药和吃的用完了格子留着，变暗。
func refresh(state: GameState) -> void:
	for i in SIZE:
		var held: Variant = _slots[i]
		if held != null and not _is_supply(held) and count(state, key(state, i)) <= 0:
			_noted.erase(held)
			_slots[i] = null
	for thing: Variant in _noted.keys():
		if thing is Weapon and not thing in state.weapons or thing is String and not _is_supply(thing) and count(state, thing) <= 0:
			_noted.erase(thing)
	# 手上那把先挑格子，读旧存档时它就在最左边。
	if state.equipped >= 0:
		_welcome(state, "weapon:%d" % state.equipped, "weapon")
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
	if _noted.get(thing, false):
		return
	_noted[thing] = home != "kit"
	for index: int in _HOMES[home]:
		if _slots[index] == null:
			_slots[index] = thing
			_noted[thing] = true
			return
	# 血清是救命的，挤掉一件等着摆的，那件回头再排队。
	if home == "supply":
		for index: int in _HOMES[home]:
			var other: Variant = _slots[index]
			if other is String and other.begins_with("kit:"):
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
	return {"slots": range(SIZE).map(func(i: int) -> String: return key(state, i)), "noted": noted}


## 旧存档里没有这一项，refresh 会照刚得到东西那样自己排好。
func load_dict(state: GameState, saved: Variant) -> void:
	if not saved is Dictionary:
		return
	var slots: Variant = saved.get("slots")
	var noted: Variant = saved.get("noted")
	for id: Variant in noted if noted is Array else []:
		if _known(state, str(id)):
			_noted[_thing(state, str(id))] = true
	for i in mini(SIZE, slots.size()) if slots is Array else 0:
		if _known(state, str(slots[i])) and find(state, str(slots[i])) < 0:
			put(state, i, str(slots[i]))


static func _known(state: GameState, wanted: String) -> bool:
	return fits(wanted) and (not wanted.begins_with("weapon:") or int(wanted.get_slice(":", 1)) >= 0 and count(state, wanted) > 0)
