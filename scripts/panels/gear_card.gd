class_name GearCard
extends RefCounted
## 一件武器或防具的说明卡，成长页和背包共用：没做过的能做，做过的防具能穿、能强化。直接改 GameState。

const _GRAY := Color("5f7d8e")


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
	card.set_actions([["再做一件" if info["owned"] else "做一件", TouchButton.Look.PRIMARY, info["problem"] == ""]])
	card.show_foot("" if armor or special else "想要更好的品质，去合成炉碰运气")
	return [func() -> void:
		if Gear.make(state, id):
			Sounds.play("weld", -4.0)
			done.call()]


static func _show_owned(card: InfoCard, state: GameState, id: String, done: Callable) -> Array[Callable]:
	var slot: String = Gear.ARMOR[id]["slot"]
	var worn: bool = state.worn.get(slot, "") == id
	var price := Gear.strengthen_cost(state, id)
	if price.is_empty():
		card.show_text("已经强化到顶")
	else:
		card.show_needs("强化到 +%d 要用" % (state.armor[id] + 1), [[Icons.icon("crystal:" + price[0]), Hero.CRYSTALS[price[0]]["name"], state.hero.crystals[price[0]], price[1]]])
	var actions: Array = [["脱下来" if worn else "穿上", TouchButton.Look.NORMAL if worn else TouchButton.Look.PRIMARY, true]]
	if not price.is_empty():
		actions.append(["强化", TouchButton.Look.NORMAL, Gear.strengthen_problem(state, id) == ""])
	card.set_actions(actions)
	card.show_foot("强化一次，多挡 %d%% 的伤害和感染" % roundi(Gear.STRENGTH * 100.0) if not price.is_empty() else "")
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


static func _needs(state: GameState, cost: Dictionary) -> Array:
	return cost.keys().map(func(item: String) -> Array: return Page.need_of(state, item, 0, cost[item]))


static func _signed(gap: float) -> String:
	if is_zero_approx(gap):
		return ""
	return ("+" if gap > 0.0 else "") + str(snappedf(gap, 0.1)).trim_suffix(".0")
