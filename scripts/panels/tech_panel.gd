class_name TechPanel
extends Page
## 成长页，左上一排图标切三页：
## 人物，一根轴从 1 级到 12 级，每级的卡片是学会做的武器和防具；车辆，7 级车和后面的车厢；工坊，工具和机器，从徒手到电力。
## 右边是选中那样的说明。工坊和车辆按“投料”放材料进去，由外面处理；人物那页直接改 GameState，改完发出 changed。

signal invest_pressed(id: String)
signal changed

enum View { HERO, CAR, SHOP }

const _ALL := "all"
const _VIEWS: Array[Array] = [["人物", "hero"], ["车辆", "car"], ["工坊", "factory"]]
## 每页“只看”下面的分类：[编号, 名字]。
const _HERO_KINDS: Array[Array] = [[_ALL, "全部"], ["melee", "近战"], ["gun", "枪"], ["armor", "防具"], ["plan", "图纸"]]
## 人物那页的编号前面加这个，工坊里也有一根叫 spear 的矛。
const GEAR := "gear:"
const _AMBER := Color("ffe3a0")

var card := InfoCard.new()

var _view := View.SHOP
var _sides: Array[TouchButton] = []
## 车辆那页，挂着的车厢排在车的左边。
var _left: VBoxContainer
var _wagon_title: Label
var _filters: Array[TouchButton] = []
var _wagons: Array[TouchButton] = []
var _ladder := LadderView.new()
var _garage := GarageView.new()
var _filter: Dictionary[View, String] = {View.HERO: _ALL, View.SHOP: _ALL}
var _chosen: Dictionary[View, String] = {View.HERO: "", View.CAR: "", View.SHOP: ""}
var _calls: Array[Callable] = []
var _state: GameState
var _probe := Control.new()


func _ready() -> void:
	super()
	var row := _columns(40)
	var side_by := _column(row, 0, 18, true)
	# 和背包一样：左上一排图标切大类，右半排是小分类，只有字。
	var tabs := HBoxContainer.new()
	tabs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tabs.add_theme_constant_override("separation", 0)
	side_by.add_child(tabs)
	for view: int in View.values():
		var side := _button(tabs, _VIEWS[view][0], Vector2(142, 108), 30, TouchButton.Shape.KIND)
		side.glyph = _VIEWS[view][1]
		side.icon_size = 62
		side.stacked = true
		side.pressed.connect(_show_view.bind(view))
		_sides.append(side)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tabs.add_child(gap)
	for i in Tech.LINES.size() + 1:
		var chip := _button(tabs, "", Vector2(122, 84), 34, TouchButton.Shape.CHIP)
		chip.size_flags_vertical = Control.SIZE_SHRINK_END
		chip.pressed.connect(func() -> void: _set_filter(_kinds()[i][0]))
		_filters.append(chip)
	_left = VBoxContainer.new()
	_left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_left.add_theme_constant_override("separation", 12)
	_wagon_title = _text(_left, 32)
	for i in 3:
		var wagon := _button(_left, "", Vector2(220, 150), 27, TouchButton.Shape.SLOT)
		wagon.stacked = true
		wagon.icon_size = 66
		wagon.pressed.connect(func() -> void: _press(wagon.get_meta("id")))
		_wagons.append(wagon)
	# 两种中间叠在一起，切过去时大小已经排好。
	var middle := Control.new()
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	middle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side_by.add_child(middle)
	for picture: Control in [_ladder, _garage]:
		middle.add_child(picture)
		picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	middle.add_child(_left)
	_ladder.card_pressed.connect(_press)
	_garage.stage_pressed.connect(_press)
	row.add_child(card)
	card.action_pressed.connect(_on_action)
	_probe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_probe.top_level = true
	add_child(_probe)


## 打开时停在上次那一页，选中最该点的那个。
func open(state: GameState, wanted := "") -> void:
	_state = state
	visible = true
	for view: View in _filter:
		_filter[view] = _ALL
	if wanted != "":
		_view = _view_of(wanted)
		_chosen[_view] = _full(wanted)
	else:
		_pick(_view)
	refresh()
	_ladder.reveal(_chosen[_view])


func choose(id: String) -> void:
	_view = _view_of(id)
	_chosen[_view] = _full(id)
	refresh()


func chosen() -> String:
	return _chosen[_view]


## 切到它在的那一页，滚到看得见这张卡，返回它正中间的一个点。Garage.CAR 是下一级车，Garage.WAGON 是下一节车厢。
func tile(id: String) -> Control:
	var view := _view_of(id)
	if view != _view:
		_show_view(view)
	id = _full(id)
	if view == View.CAR:
		for wagon in _wagons:
			if wagon.visible and wagon.get_meta("id") == id:
				# 刚切过来还没排版，先排好再给出去。
				_left.notification(Container.NOTIFICATION_SORT_CHILDREN)
				return wagon
		_probe.global_position = _garage.spot(id)
		return _probe
	if not _fits(id, _filter[view]):
		_set_filter(_ALL)
	_probe.global_position = _ladder.reveal(id)
	return _probe


func action_button() -> TouchButton:
	return card.action(0)


## 切人物、车辆、工坊的按钮。
func view_button(view: View) -> TouchButton:
	return _sides[view]


## 有没有手上的东西一投就能成的，菜单上亮小菱形。武器随时能多做一把，不算。
static func has_news(state: GameState) -> bool:
	return _shop_news(state) or _car_news(state) or _hero_news(state)


# ---- 切换和选中 ----

static func _view_of(id: String) -> View:
	if id.begins_with(GEAR):
		return View.HERO
	return View.CAR if id == Garage.CAR or id.begins_with(Garage.CAR + ":") or id.begins_with(Garage.WAGON) else View.SHOP


func _full(id: String) -> String:
	return "%s:%d" % [Garage.CAR, mini(_state.build.car_level + 1, Catalog.CAR_LEVELS.size())] if id == Garage.CAR else id


func _show_view(view: View) -> void:
	Sounds.play("tap", -12.0)
	_view = view
	_pick(view)
	refresh()
	_ladder.reveal(_chosen[view])


## 没选过，或者上次选的已经办完了，就挑一个该办的。
func _pick(view: View) -> void:
	var last := _chosen[view]
	match view:
		View.SHOP:
			if last == "" or _state.lit.has(last):
				var next := Tech.reachable(_state)
				_chosen[view] = next[0] if not next.is_empty() else "bench"
		View.CAR:
			_chosen[view] = _full(Garage.CAR)
		View.HERO:
			if last == "":
				_chosen[view] = GEAR + Gear.learns(_state.hero_level())[0]


func _press(id: String) -> void:
	Sounds.play("tap", -12.0)
	choose(id)


## 右半排的小分类，车辆那页没有。
func _kinds() -> Array[Array]:
	if _view == View.HERO:
		return _HERO_KINDS
	var result: Array[Array] = []
	if _view == View.SHOP:
		result.append([_ALL, "全部"])
		for line in Tech.LINES:
			result.append([line, Tech.LINES[line]])
	return result


func _set_filter(kind: String) -> void:
	_filter[_view] = kind
	_ladder.scroll_home()
	if not _fits(_chosen[_view], kind):
		_chosen[_view] = _all_ids().filter(_fits.bind(kind))[0]
	refresh()


func _all_ids() -> Array:
	if _view == View.SHOP:
		return Tech.NODES.keys()
	return (Gear.WEAPONS.keys() + Gear.ARMOR.keys() + Gear.PLANS.keys()).map(func(id: String) -> String: return GEAR + id)


static func _fits(id: String, kind: String) -> bool:
	if kind == _ALL:
		return true
	if not id.begins_with(GEAR):
		return Tech.NODES[id]["line"] == kind
	id = id.trim_prefix(GEAR)
	if Gear.ARMOR.has(id):
		return kind == "armor"
	if Gear.PLANS.has(id):
		return kind == "plan"
	return kind == ("gun" if Gear.sample(id).is_gun() else "melee")


# ---- 显示 ----

func refresh() -> void:
	show_nav("tree")
	show_life(_state)
	set_nav_mark("hero", _state.lit.has("train") and _state.hero.can_upgrade_any())
	var news: Array[bool] = [_hero_news(_state), _car_news(_state), _shop_news(_state)]
	for i in _sides.size():
		_sides[i].active = i == _view
		_sides[i].badge = "!" if news[i] else ""
	var kinds := _kinds()
	for i in _filters.size():
		_filters[i].visible = i < kinds.size()
		if _filters[i].visible:
			_filters[i].text = kinds[i][1]
			_filters[i].active = kinds[i][0] == _filter[_view]
	_left.visible = _view == View.CAR
	_ladder.visible = _view != View.CAR
	_garage.visible = _view == View.CAR
	for wagon in _wagons:
		wagon.visible = false
	card.clear()
	_calls.clear()
	match _view:
		View.HERO:
			_show_hero()
		View.CAR:
			_show_garage()
		View.SHOP:
			_show_shop()


func _on_action(index: int) -> void:
	match _view:
		View.HERO:
			if index < _calls.size():
				_calls[index].call()
		View.CAR:
			invest_pressed.emit(Garage.WAGON if _chosen[_view] == Garage.WAGON else Garage.CAR)
		View.SHOP:
			invest_pressed.emit(_chosen[_view])


## 手上的够不够把剩下的一次投满。
static func _has_all(state: GameState, left: Dictionary) -> bool:
	return left.keys().all(func(item: String) -> bool: return stock_count(state, item) >= left[item])


## 投料的说明：要什么、投了多少，和那个按钮。
func _show_invest(cost: Dictionary, left: Dictionary, title: String, finish: String) -> void:
	card.show_needs(title, cost.keys().map(func(item: String) -> Array: return need_of(_state, item, cost[item] - left.get(item, 0), cost[item])))
	var useful := left.keys().any(func(item: String) -> bool: return stock_count(_state, item) > 0)
	var enough := _has_all(_state, left)
	card.set_actions([[finish if enough else ("先投手上的" if useful else "材料还不够"), TouchButton.Look.PRIMARY, enough or useful]])


# ---- 人物 ----

static func _hero_news(state: GameState) -> bool:
	return Gear.ARMOR.keys().any(func(id: String) -> bool: return Gear.problem(state, id) == "") \
			or Gear.PLANS.keys().any(func(id: String) -> bool: return Gear.problem(state, id) == "" and not Gear.card(state, id)["owned"])


func _show_hero() -> void:
	var level := _state.hero_level()
	var progress := _state.hero_progress()
	show_rank("已经满级" if progress.y == 0 else "%d / %d 经验" % [progress.x, progress.y], 1.0 if progress.y == 0 else float(progress.x) / progress.y, UiTheme.XP)
	var rungs: Array[LadderView.Rung] = []
	for step in range(1, Hero.LEVELS.size() + 1):
		var rung := LadderView.Rung.new()
		rung.label = str(step)
		rung.lit = step <= level
		rung.now = step == level
		rung.note = "现在" if rung.now else ("已学会" if rung.lit else "还差\n%d 经验" % (Hero.LEVELS[step - 1] - _state.hero_xp()))
		for id in Gear.learns(step):
			if _fits(GEAR + id, _filter[View.HERO]):
				rung.cards.append(_gear_card(id))
		if not rung.cards.is_empty():
			rungs.append(rung)
	if _filter[View.HERO] in [_ALL, "plan"]:
		rungs.append(_plan_rung())
	_ladder.show_rungs(rungs, _chosen[View.HERO])
	_calls = GearCard.fill(card, _state, _chosen[View.HERO].trim_prefix(GEAR), func() -> void:
		refresh()
		changed.emit())


## 轴的最底下一格是特殊图纸，不看等级。
func _plan_rung() -> LadderView.Rung:
	var rung := LadderView.Rung.new()
	rung.label = str(_state.plans.size())
	rung.lit = not _state.plans.is_empty()
	rung.note = "特殊\n图纸"
	for id in Gear.PLANS:
		rung.cards.append(_gear_card(id))
	return rung


func _gear_card(id: String) -> LadderView.Card:
	var info := Gear.card(_state, id)
	var made := LadderView.Card.new()
	made.id = GEAR + id
	made.kind = "武器" if info["group"] == "weapon" else "防具"
	made.title = info["name"]
	made.icon = Portraits.of(Gear.sample(id)) if info["group"] == "weapon" else Portraits.thing("armor:" + id)
	if Gear.PLANS.has(id):
		made.kind = "特殊图纸"
		if info["known"]:
			made.icon = Icons.icon("plan:" + id)
	if Gear.PLANS.has(id) and not info["known"]:
		made.mark = LadderView.Mark.LOCKED
		made.title = "还没找到"
		made.foot = "没有图纸"
		made.shaded = true
	elif not info["known"]:
		made.mark = LadderView.Mark.LOCKED
		made.foot = "%d 级学会" % info["level"]
	elif info["owned"]:
		made.mark = LadderView.Mark.DONE
		made.foot = "穿在身上" if id in _state.worn.values() else "已经做了"
	elif info["problem"] == "":
		made.mark = LadderView.Mark.READY
		made.foot = "可以做了"
	else:
		made.foot = "还差材料" if info["problem"].begins_with("还缺") else "现在做不了"
	return made


# ---- 车辆 ----

static func _car_news(state: GameState) -> bool:
	var build := state.build
	if build.car_level == 0:
		return false
	var next := build.next_car()
	if not next.is_empty() and next.get("flags", []).all(func(flag: String) -> bool: return build.flags.has(flag)) \
			and _has_all(state, build.project_left(build.car_project(), next)):
		return true
	var wagon: Dictionary = Garage.wagon_card(state)["next"]
	return not wagon.is_empty() and not wagon["cost"].is_empty() and build.car_level >= wagon["level"] and _has_all(state, wagon["left"])


func _show_garage() -> void:
	var build := _state.build
	var level := build.car_level
	var progress := 1.0 if build.next_car().is_empty() else build.project_progress(build.car_project(), build.next_car())
	show_rank("还没有车" if level == 0 else "车辆 %d 级 · %s" % [level, Catalog.CAR_LEVELS[level - 1]["name"]], progress, UiTheme.ACCENT)
	_show_wagons()
	var chosen_id := _chosen[View.CAR]
	var shown := int(chosen_id.get_slice(":", 1)) if chosen_id.begins_with(Garage.CAR) else maxi(1, level)
	var stages: Array[GarageView.Stage] = []
	for step in range(1, Catalog.CAR_LEVELS.size() + 1):
		var stage := GarageView.Stage.new()
		stage.id = "%s:%d" % [Garage.CAR, step]
		stage.level = step
		stage.title = Catalog.CAR_LEVELS[step - 1]["name"]
		stage.icon = Icons.icon(stage.id)
		stage.lit = step <= level
		stage.now = step == level
		stages.append(stage)
	_garage.picture = Portraits.car(build, shown)
	_garage.strip_title = "%d 级\n能造" % shown if shown <= level else "升到 %d 级\n能造" % shown
	_garage.gives.assign(Garage.gives(shown).map(func(item: Array) -> Array: return [Icons.icon(item[1]), item[0]]))
	if _garage.gives.is_empty():
		_garage.strip_title = Catalog.CAR_LEVELS[shown - 1]["note"]
	_garage.show_stages(stages, chosen_id)
	if chosen_id.begins_with(Garage.WAGON):
		_show_wagon(chosen_id)
	else:
		_show_car(shown)


func _show_car(level: int) -> void:
	var build := _state.build
	var info := Garage.card(_state, level)
	card.show_head("%d 级" % level, info["name"], info["note"], Color("2f9e6b") if info["done"] else Color("d08b10"))
	var now := Garage.card(_state, maxi(1, build.car_level))
	var rows: Array = []
	for row: Array in [["空间", "space", "%s"], ["耐久", "durability", "%d"], ["挨打少受", "soak", "%d%%"], ["炮位", "slots", "%d 个"], ["炮台能升到", "gun_level", "%d 级"]]:
		var value: String = row[2] % info[row[1]]
		var old: String = row[2] % now[row[1]]
		if row[1] == "space" and build.car_level <= 1:
			old = "没有车厢"
		rows.append([row[0], old, ["→ " + value, UiTheme.GOOD]] if level > build.car_level and old != value else [row[0], value])
	card.show_rows(rows)
	if info["done"]:
		card.show_text("现在开的就是它。" if level == build.car_level else "已经升过了。", UiTheme.GOOD)
		return
	if level > build.car_level + 1 or build.car_level == 0:
		card.show_needs("要用的东西", info["cost"].keys().map(func(item: String) -> Array: return need_of(_state, item, 0, info["cost"][item])))
		card.show_text(info["problem"], _AMBER)
		return
	if info["plan"] != "":
		card.show_text("还缺" + info["plan"], _AMBER)
	var put := roundi(build.project_progress(build.car_project(), build.next_car()) * 100.0)
	_show_invest(info["cost"], info["left"], "材料投了 %d%%" % put if put > 0 else "要用的东西", "升级" if info["plan"] == "" else "投料")
	if info["left"].is_empty():
		card.set_actions([])
	card.show_foot("可以分几次投，凑齐就升级")


## 左边的车厢：挂着的每节一格，后面跟着下一节。
func _show_wagons() -> void:
	var info := Garage.wagon_card(_state)
	var next: Dictionary = info["next"]
	_wagon_title.text = "车厢 %d / %d" % [info["wagons"].size(), info["limit"]] if info["limit"] > 0 else "车厢"
	var used := 0
	for i: int in info["wagons"].size():
		_fill_wagon(used, "%s:%d" % [Garage.WAGON, i], info["wagons"][i]["icon"], info["wagons"][i]["name"], "挂着" if info["hitched"] else "卸在路边")
		used += 1
	if not next.is_empty():
		_fill_wagon(used, Garage.WAGON, next["icon"], next["name"], "%d 级能挂" % next["level"] if _state.build.car_level < next["level"] else ("还没找到" if next["cost"].is_empty() else "能挂了"))


func _fill_wagon(index: int, id: String, icon: String, title: String, note: String) -> void:
	var box := _wagons[index]
	box.visible = true
	box.set_meta("id", id)
	box.icon = Icons.icon(icon)
	box.text = title + "\n" + note
	box.active = _chosen[View.CAR] == id
	box.tint = UiTheme.TEXT if id != Garage.WAGON or _state.build.car_level >= Garage.wagon_card(_state)["next"]["level"] else UiTheme.DIM


func _show_wagon(id: String) -> void:
	var info := Garage.wagon_card(_state)
	if id != Garage.WAGON or info["next"].is_empty():
		var wagons: Array = info["wagons"]
		var mine: Dictionary = wagons[clampi(int(id.get_slice(":", 1)), 0, wagons.size() - 1)]
		card.show_head("车厢", mine["name"], mine["note"], Color("2f9e6b"), Portraits.thing(mine["icon"]))
		card.show_text("挂在车后面。" if info["hitched"] else "卸在路边，开车靠过去能再挂上。")
		return
	var next: Dictionary = info["next"]
	card.show_head("车辆 %d 级能挂" % next["level"], next["name"], next["note"], Color("d08b10"), Portraits.thing(next["icon"]))
	if _state.build.car_level >= next["level"] and not next["cost"].is_empty():
		_show_invest(next["cost"], next["left"], "要用的东西", "挂上")
		card.show_foot("可以分几次投，凑齐就挂上")
		return
	card.show_needs("要用的东西" if not next["cost"].is_empty() else "", next["cost"].keys().map(func(item: String) -> Array: return need_of(_state, item, 0, next["cost"][item])))
	card.show_text(next["problem"], _AMBER)


# ---- 工坊 ----

static func _shop_news(state: GameState) -> bool:
	return Tech.ready_count(state) > 0


func _show_shop() -> void:
	show_stock([])
	var rungs: Array[LadderView.Rung] = []
	var newest := 0
	for era in Tech.ERAS.size():
		var rung := LadderView.Rung.new()
		rung.label = str(era + 1)
		var done := 0
		for id in Tech.NODES:
			if Tech.NODES[id]["era"] == era and _fits(id, _filter[View.SHOP]):
				rung.cards.append(_node_card(id))
				done += int(_state.lit.has(id))
		rung.note = "%s\n%d / %d" % [Tech.ERAS[era], done, rung.cards.size()]
		rung.lit = era == 0 or done > 0
		if rung.lit:
			newest = era
		rungs.append(rung)
	rungs[newest].now = true
	_ladder.show_rungs(rungs, _chosen[View.SHOP])
	_show_node()


func _node_card(id: String) -> LadderView.Card:
	var info := Tech.NODES[id]
	var made := LadderView.Card.new()
	made.id = id
	made.kind = Tech.LINES[info["line"]]
	made.title = info["name"]
	made.icon = Icons.icon(info["icon"])
	if _state.lit.has(id):
		made.mark = LadderView.Mark.DONE
		made.foot = "已经点亮"
	elif not Tech.is_open(_state.lit, id):
		made.mark = LadderView.Mark.LOCKED
		var first: Array = info["needs"].filter(func(other: String) -> bool: return not _state.lit.has(other))
		made.foot = "先要" + Tech.title(first[0])
	else:
		made.progress = _state.build.project_progress("tech:" + id, info)
		var ready := _has_all(_state, _state.build.project_left("tech:" + id, info))
		made.mark = LadderView.Mark.READY if ready else LadderView.Mark.OPEN
		made.foot = "可以点亮了" if ready else ("投了 %d%%" % roundi(made.progress * 100.0) if made.progress > 0.0 else "还差材料")
	return made


func _show_node() -> void:
	var id := _chosen[View.SHOP]
	var info := Tech.NODES[id]
	var lit := _state.lit.has(id)
	card.show_head(Tech.LINES[info["line"]], info["name"], info["gives"], Color("2f9e6b") if lit else Color("71797d"), Icons.icon(info["icon"]))
	if lit:
		var item := Homestead.of_node(id)
		if item == "":
			card.show_text("已经点亮", UiTheme.GOOD)
			return
		var packed := not _state.build.homestead.placed.has(item)
		card.show_text("做好了，在背包里，还没摆出来" if packed else "摆出来了，随时能换个地方", _AMBER if packed else UiTheme.GOOD)
		card.set_actions([["摆放" if packed else "挪个地方", TouchButton.Look.PRIMARY if packed else TouchButton.Look.NORMAL, true]])
		return
	var cost: Dictionary = info.get("cost", {}).merged(info.get("comps", {}))
	_show_invest(cost, _state.build.project_left("tech:" + id, info), "要用的东西", "点亮")
	if not Tech.is_open(_state.lit, id):
		card.set_actions([])
		card.show_text(Tech.problem(_state, id), _AMBER)
		return
	card.show_foot("可以分几次投，凑齐就点亮")
