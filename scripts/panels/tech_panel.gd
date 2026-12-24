class_name TechPanel
extends Page
## 成长页：中间一根轴，从徒手到电力一层一层往上，每层的卡片是能解锁的东西；右边看它要什么料，按“投料”把手上的放进去。
## 左边能只看一类。放满就点亮。

signal invest_pressed(id: String)

const _ALL := "all"
const _GLYPHS: Dictionary[String, String] = {"car": "car", "tool": "build", "shop": "factory", "fight": "weapon", "life": "home"}

var card := InfoCard.new()

var _ladder := LadderView.new()
var _sides: Dictionary[String, TouchButton] = {}
var _line := _ALL
var _chosen := ""
var _state: GameState
var _probe := Control.new()


func _ready() -> void:
	super()
	var row := _columns(28)
	var left := _column(row, 210, 10)
	_text(left, 26, UiTheme.DIM, "只看")
	for id: String in [_ALL] + Tech.LINES.keys():
		var side := _button(left, "全部" if id == _ALL else Tech.LINES[id].replace("武器和防御", "防御"), Vector2(210, 98), 36, TouchButton.Shape.SIDE)
		side.glyph = "grow" if id == _ALL else _GLYPHS[id]
		side.icon_size = 50
		side.pressed.connect(_show_line.bind(id))
		_sides[id] = side
	_ladder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ladder.card_pressed.connect(func(id: String) -> void:
		Sounds.play("tap", -12.0)
		choose(id))
	row.add_child(_ladder)
	row.add_child(card)
	card.action_pressed.connect(func(_index: int) -> void: invest_pressed.emit(_chosen))
	_probe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_probe.top_level = true
	add_child(_probe)


## 打开时先选中最该点的那个。
func open(state: GameState, wanted := "") -> void:
	_state = state
	visible = true
	var next := Tech.reachable(state)
	if wanted != "":
		_chosen = wanted
	elif _chosen == "" or state.lit.has(_chosen):
		_chosen = next[0] if not next.is_empty() else "bench"
	_line = _ALL
	refresh()
	_ladder.reveal(_chosen)


func choose(id: String) -> void:
	_chosen = id
	refresh()


func chosen() -> String:
	return _chosen


## 滚到看得见这张卡，返回它正中间的一个点。
func tile(id: String) -> Control:
	if _line != _ALL and Tech.NODES[id]["line"] != _line:
		_show_line(_ALL)
	_probe.global_position = _ladder.reveal(id)
	return _probe


func action_button() -> TouchButton:
	return card.action(0)


# ---- 显示 ----

func _show_line(line: String) -> void:
	_line = line
	_ladder.scroll_home()
	if line != _ALL and Tech.NODES[_chosen]["line"] != line:
		_chosen = Tech.NODES.keys().filter(func(id: String) -> bool: return Tech.NODES[id]["line"] == line)[0]
	refresh()


func refresh() -> void:
	show_nav("tree")
	set_nav_mark("hero", _state.lit.has("train") and _state.hero.can_upgrade_any())
	show_stock(stock_of(_state, ["wood", "stone", "scrap", "steel", "parts"]))
	for id in _sides:
		_sides[id].active = id == _line
	var open_nodes := Tech.reachable(_state)
	var rungs: Array[LadderView.Rung] = []
	var newest := 0
	for era in Tech.ERAS.size():
		var rung := LadderView.Rung.new()
		rung.label = str(era + 1)
		var done := 0
		for id in Tech.NODES:
			if Tech.NODES[id]["era"] == era and (_line == _ALL or Tech.NODES[id]["line"] == _line):
				rung.cards.append(_card(id, open_nodes))
				done += int(_state.lit.has(id))
		rung.note = "%s\n%d / %d" % [Tech.ERAS[era], done, rung.cards.size()]
		rung.lit = era == 0 or done > 0
		if rung.lit:
			newest = era
		rungs.append(rung)
	rungs[newest].now = true
	_ladder.show_rungs(rungs, _chosen)
	_show_side()


func _card(id: String, open_nodes: Array[String]) -> LadderView.Card:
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
	elif info.get("auto", false):
		made.foot = "找齐部件"
	elif info.has("plan") and not _state.flags.has(info["plan"]):
		made.mark = LadderView.Mark.LOCKED
		made.foot = "还缺图纸"
	else:
		made.progress = _state.build.project_progress("tech:" + id, info)
		var ready := id in open_nodes and _left(id).is_empty()
		made.mark = LadderView.Mark.READY if ready else LadderView.Mark.OPEN
		made.foot = "可以点亮了" if ready else ("投了 %d%%" % roundi(made.progress * 100.0) if made.progress > 0.0 else "还差材料")
	return made


## 还差的料里，手上现在也凑不出来的部分。
func _left(id: String) -> Dictionary:
	var short := {}
	var left := _state.build.project_left("tech:" + id, Tech.NODES[id])
	for item: String in left:
		var have := _have(item)
		if have < left[item]:
			short[item] = left[item] - have
	return short


func _have(item: String) -> int:
	return (_state.build.materials if Catalog.MATERIALS.has(item) else _state.parts).get(item, 0)


func _show_side() -> void:
	var info := Tech.NODES[_chosen]
	var lit := _state.lit.has(_chosen)
	card.clear()
	card.show_head(Tech.LINES[info["line"]], info["name"], info["gives"], Color("2f9e6b") if lit else Color("5f7d8e"), Icons.icon(info["icon"]))
	if lit:
		card.show_text("已经点亮", UiTheme.GOOD)
		return
	var cost: Dictionary = info.get("cost", {}).duplicate()
	cost.merge(info.get("comps", {}))
	var left := _state.build.project_left("tech:" + _chosen, info)
	var needs: Array = []
	for item: String in cost:
		var material := Catalog.MATERIALS.has(item)
		var put: int = cost[item] - left.get(item, 0)
		needs.append([Icons.icon(("material:" if material else "part:") + item), Catalog.MATERIALS[item] if material else Components.ALL[item]["name"],
			mini(cost[item], put + _have(item)), cost[item]])
	card.show_needs("要用的东西" if not needs.is_empty() else "", needs)
	var can_put: bool = not left.is_empty() and Tech.is_open(_state.lit, _chosen) and not info.get("auto", false) \
		and not (info.has("plan") and not _state.flags.has(info["plan"]))
	if not can_put:
		card.show_text(Tech.problem(_state, _chosen), Color("ffe3a0"))
		return
	var enough := _left(_chosen).is_empty()
	var useful := left.keys().any(func(item: String) -> bool: return _have(item) > 0)
	card.set_actions([["点亮" if enough else ("先投手上的" if useful else "材料还不够"), TouchButton.Look.PRIMARY, enough or useful]])
	card.show_foot("可以分几次投，凑齐就点亮")
