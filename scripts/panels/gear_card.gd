class_name GearCard
extends RefCounted
## 装备页里一件武器或防具的说明卡：没做过的能做，做过的防具能穿、能强化。直接改 GameState。

const _GRAY := Color("71797d")


## 特殊图纸和普通武器用同一张卡：没找到的只给看剪影，不说从哪里来。
static func _head(card: InfoCard, state: GameState, id: String, info: Dictionary) -> void:
	if not Gear.PLANS.has(id):
		var armor: bool = info["group"] != "weapon"
		var tag := "防具 · " + Gear.SLOTS[info["group"]] if armor else "武器"
		card.show_head("%s · %d 级学会" % [tag, info["level"]], info["name"], info["note"], _GRAY, Portraits.thing("armor:" + id) if armor else Portraits.of(Gear.sample(id), true))
		return
	var made := Gear.sample(id)
	if state.plans.has(id):
		card.show_head("特殊图纸", info["name"], info["note"], made.color(), Portraits.of(made, true))
	else:
		card.show_head("特殊图纸", "还没找到", "", _GRAY, Portraits.of(made, true), true)


## 填好说明卡，返回每个按钮按下去做什么。done 在改动以后叫一次。
static func fill(card: InfoCard, state: GameState, id: String, done: Callable) -> Array[Callable]:
	var info := Gear.card(state, id)
	var armor: bool = info["group"] != "weapon"
	var special := Gear.PLANS.has(id)
	card.clear()
	_head(card, state, id, info)
	if special and not info["known"]:
		return []
	card.show_rows(info["stats"].map(func(row: Array) -> Array: return [row[0], row[1], _signed(row[2])]))
	if armor and info["owned"]:
		return _show_owned(card, state, id, done)
	if not info["known"]:
		card.show_needs("要用的东西", _needs(state, info["cost"]))
		card.show_text("还差 %d 经验学会" % (Hero.LEVELS[info["level"] - 1] - state.hero_xp()), Color("ffe3a0"))
		return []
	card.show_needs("要用的东西", _needs(state, info["cost"]))
	# 缺料在格子里已经标红，不用再说一遍。
	if not info["problem"].begins_with("还缺"):
		card.show_text(info["problem"], Color("ffe3a0"))
	elif special:
		card.show_text(Gear.sample(id).perk_text(), Color("ffe3a0"))
	card.set_actions([["做一件", TouchButton.Look.PRIMARY, info["problem"] == ""]])
	return [func() -> void:
		if Gear.make(state, id):
			Sounds.play("weld", -4.0)
			done.call()]


## 一把武器的名字和数值，和手上那把比着看。more 是接着排的几行。装备页和合成页共用。
static func show_weapon(card: InfoCard, weapon: Weapon, held: Weapon, more: Array = []) -> void:
	card.show_head(Weapon.QUALITIES[weapon.quality]["name"] + ("" if weapon.level == 0 else "  强化 +%d" % weapon.level), weapon.title(), str(weapon.info()["note"]), weapon.color(), Portraits.of(weapon, true))
	var rows: Array = [
		_compare("近战伤害", weapon.melee_damage(), held.melee_damage(), 0),
		_compare("每秒出手", 1.0 / weapon.swing_seconds(), 1.0 / held.swing_seconds(), 1),
		_compare("够到", weapon.reach(), held.reach(), 1, " 米")]
	if weapon.is_gun():
		rows = [_compare("每秒伤害", weapon.gun_dps(), held.gun_dps(), 0), _compare("射程", weapon.fire_range(), held.fire_range() if held.is_gun() else 0.0, 0, " 米"),
			_compare("近战伤害", weapon.melee_damage(), held.melee_damage(), 0)]
	card.show_rows(rows + more)
	card.show_text(weapon.perk_text(), Color("ffe3a0"))


## 一行数值，和手上那把差多少写在最右边，差得很小就不写。
static func _compare(title: String, now: float, held: float, digits: int, unit := "") -> Array:
	var pattern := "%.*f"
	var gap := snappedf(now - held, pow(0.1, digits))
	return [title, pattern % [digits, now] + unit, "" if is_zero_approx(gap) else ("+" if gap > 0.0 else "-") + pattern % [digits, absf(gap)]]


static func _show_owned(card: InfoCard, state: GameState, id: String, done: Callable) -> Array[Callable]:
	var slot: String = Gear.ARMOR[id]["slot"]
	var worn: bool = state.worn.get(slot, "") == id
	var price := Gear.strengthen_cost(state, id)
	show_price(card, state, price, state.armor[id])
	var actions: Array = [["脱下来" if worn else "穿上", TouchButton.Look.NORMAL if worn else TouchButton.Look.PRIMARY, true]]
	if not price.is_empty():
		actions.append(["强化", TouchButton.Look.NORMAL, Gear.strengthen_problem(state, id) == ""])
	card.set_actions(actions)
	if not price.is_empty():
		card.show_foot("强化一次，多挡 %d%% 的伤害和感染" % roundi(Gear.STRENGTH * 100.0))
	return [
		func() -> void:
			if worn:
				Gear.take_off(state, slot)
			else:
				Gear.wear(state, id)
			Sounds.play("tap", -8.0)
			done.call(),
		func() -> void:
			if Gear.strengthen(state, id):
				Sounds.play("win", -8.0)
				done.call()]


## 强化一次要什么晶体，武器和防具一个样子。price 是空的就是到顶了，level 是现在强化了几次。
static func show_price(card: InfoCard, state: GameState, price: Array, level: int, materials := {}) -> void:
	if price.is_empty():
		card.show_foot("已经强化到顶")
	else:
		card.show_needs("强化到 +%d 要用" % (level + 1), [[Icons.icon("crystal:" + price[0]), Hero.CRYSTALS[price[0]]["name"], state.hero.crystals[price[0]], price[1]]] + _needs(state, materials))


static func _needs(state: GameState, cost: Dictionary) -> Array:
	return cost.keys().map(func(item: String) -> Array: return Page.need_of(state, item, 0, cost[item]))


static func _signed(gap: float) -> String:
	if is_zero_approx(gap):
		return ""
	return ("+" if gap > 0.0 else "") + str(snappedf(gap, 0.1)).trim_suffix(".0")
