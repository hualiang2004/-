class_name FactoryPanel
extends Page
## 工坊，排法和背包一样：左上三类是机器、订单、后备箱，大格子点一下看说明，最底下和快捷栏同一处是仓库里的材料；
## 右边转着选中的那样，脚边是说明和按钮。顶栏右边是工坊等级。
## 除了后备箱里先拆谁、丢掉谁，别的只发信号。打开时每帧刷新，能看着东西一件件做出来。

signal build_pressed(id: String)
signal upgrade_pressed(id: String)
signal pause_pressed(id: String)
signal deliver_pressed(index: int)
signal skip_pressed(index: int)

const _KINDS: Array[Array] = [["machine", "机器", "factory"], ["order", "订单", "box"], ["trunk", "后备箱", "car"]]
const _WIDE := 880.0
## 仓库那一排的字和格子各多高。
const _LABEL := 46.0
const _GAP := 8.0
const _HINT := Color("ffe3a0")

var _state: GameState
var _grid := PageGrid.new()
var _view := BenchView.new()
var _stage_card := CardStage.new(_WIDE)
var _card := _stage_card.card
var _chips: Dictionary[String, TouchButton] = {}
var _store := Control.new()
var _empty: Label
var _chosen := ""
## 上次画的是什么，没变就不重排。
var _shown := []
var _calls: Array[Callable] = []


func _ready() -> void:
	super()
	var row := _columns(24)
	var left := _column(row, PageGrid.WIDE + PageGrid.PEEK, 0)
	left.add_child(_kind_row(_KINDS, _chips, _open_kind, "工坊升级：" + Factory.unlocks(1)))
	left.add_child(_space(18))
	left.add_child(_grid)
	_grid.titled = true
	_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_grid.turned.connect(_open_kind)
	_empty = _text(_grid, 34, UiTheme.DIM, "后备箱空着。\n去外面搬点大件回来，分解机才有活干。")
	_empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var count := _stored().size()
	_store.custom_minimum_size = Vector2(PageGrid.WIDE, _LABEL + (PageGrid.WIDE + _GAP) / count - _GAP)
	_store.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_store.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_store.draw.connect(_draw_store)
	left.add_child(_store)
	var right := _column(row, 0, 0, true)
	right.add_child(_stage_card)
	_stage_card.stand(_view)
	_view.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_stage_card.risen.connect(func(at: float) -> void: _view.offset_bottom = maxf(120.0, at - 6.0))
	_card.action_pressed.connect(func(index: int) -> void:
		if index < _calls.size():
			_calls[index].call())
	set_nav([["factory", "工坊"]], "factory")


func open(state: GameState) -> void:
	visible = true
	_state = state
	_shown = []
	_view.reset()
	if _chosen == "":
		_chosen = "facility:" + Factory.MACHINES.keys()[0]
	refresh(state)
	_grid.reveal(_chosen)


# ---- 显示 ----

func refresh(state: GameState) -> void:
	_state = state
	var factory := state.factory
	var now := [_chosen, factory.levels.duplicate(), factory.paused.duplicate(), factory.jobs.keys(), factory.trunk.duplicate(), factory.urgent,
		factory.experience, factory.orders.map(func(order: Dictionary) -> Variant: return ceili(order["wait"]) if order.has("wait") else order),
		state.build.materials.duplicate(), state.supplies.duplicate(), state.build.found.duplicate(), floori(state.fuel), ceili(state.health), ceili(state.food),
		Catalog.MATERIALS.keys().map(factory.per_minute)]
	if now != _shown:
		_shown = now
		_rebuild()
	for item in _grid.items:
		var id := item.id.trim_prefix("facility:")
		item.fill = factory.progress(id) if factory.jobs.has(id) else -1.0
	_grid.queue_redraw()


func _rebuild() -> void:
	var factory := _state.factory
	show_life(_state)
	var left := factory.experience_left()
	show_rank("%d 级  %s" % [factory.level(), "已经满级" if left == 0 else "再 %d 经验升级" % left], factory.level_progress(), UiTheme.XP)
	var groups: Array = [["machine", _machine_tiles(), 0], ["order", _order_tiles(), 0], ["trunk", _trunk_tiles(), 0]]
	# 选中的那种拆光了，换成这一类的第一件。
	for group: Array in groups:
		if group[0] == _kind_of(_chosen) and not group[1].any(func(tile: TileGrid.Tile) -> bool: return tile.key == _chosen):
			_chosen = group[1][0].key if not group[1].is_empty() else "junk:"
	_grid.show_groups(groups, _chosen)
	var kind := _kind_of(_chosen)
	for id in _chips:
		_chips[id].active = id == kind
	_chips["trunk"].text = "后备箱 %d/%d" % [factory.trunk_count(), _state.build.trunk()]
	_chips["order"].badge = "!" if range(Factory.ORDER_SLOTS).any(func(i: int) -> bool: return factory.order_problem(i, _state) == "") else ""
	_empty.visible = kind == "trunk" and factory.trunk.is_empty()
	_store.queue_redraw()
	_show_detail()


static func _kind_of(key: String) -> String:
	return {"facility": "machine", "order": "order", "junk": "trunk"}[key.get_slice(":", 0)]


## 点了左上的分类，或者手指翻到了另一类。
func _open_kind(kind: String) -> void:
	if kind != _kind_of(_chosen):
		_choose({"machine": "facility:" + str(Factory.MACHINES.keys()[0]), "order": "order:0", "trunk": "junk:"}[kind])
	_grid.open_kind(kind)


func _choose(key: String) -> void:
	_chosen = key
	refresh(_state)


func _tile(key: String, title: String, badge: String) -> TileGrid.Tile:
	var tile := TileGrid.Tile.new()
	tile.key = key
	tile.title = title
	tile.badge = badge
	tile.on_press = _choose.bind(key)
	return tile


func _machine_tiles() -> Array[TileGrid.Tile]:
	var tiles: Array[TileGrid.Tile] = []
	for id in Factory.MACHINES:
		var built := _state.factory.owns(id)
		var tile := _tile("facility:" + id, Factory.info(id)["name"], "%d 级" % _state.factory.levels[id] if built else "")
		tile.bright = built
		if Factory.is_rig(id):
			tile.icon = "track:" + id
		if built:
			tile.tag = "停着" if _state.factory.paused.has(id) else ("可升" if _state.factory.upgrade_problem(id) == "" else "")
		else:
			tile.tag = "可摆" if _state.factory.kit(id) != "" else ("可造" if _state.factory.craft_problem(id) == "" else "")
		tiles.append(tile)
	return tiles


func _order_tiles() -> Array[TileGrid.Tile]:
	var tiles: Array[TileGrid.Tile] = []
	for i in Factory.ORDER_SLOTS:
		var order := _state.factory.orders[i]
		var tile := _tile("order:%d" % i, "等下一张", "")
		tile.bright = not order.has("wait")
		if order.has("wait"):
			tile.glyph = "box"
			tile.badge = "%d 秒" % ceili(order["wait"])
		else:
			var id: String = order["wants"].keys()[0]
			tile.icon = _icon_of(id)
			tile.title = "要" + Factory.title(id)
			tile.badge = "%d/%d" % [mini(_state.factory.stock(id, _state), order["wants"][id]), order["wants"][id]]
			tile.tag = "能交" if _state.factory.order_problem(i, _state) == "" else ""
		tiles.append(tile)
	return tiles


func _trunk_tiles() -> Array[TileGrid.Tile]:
	var tiles: Array[TileGrid.Tile] = []
	for prop in _state.factory.trunk:
		var tile := _tile("junk:" + prop, Props.ALL[prop]["name"], str(_state.factory.trunk[prop]))
		tile.tag = "先拆" if _state.factory.urgent == prop else ""
		tiles.append(tile)
	return tiles


static func _icon_of(id: String) -> String:
	return ("material:" if Catalog.MATERIALS.has(id) else ("part:" if Components.ALL.has(id) else "supply:")) + id


# ---- 右边的说明 ----

func _show_detail() -> void:
	_card.clear()
	_calls.clear()
	var id := _chosen.get_slice(":", 1)
	var picture := _chosen
	var offers: Array = []
	match _kind_of(_chosen):
		"machine":
			offers = _show_machine(id)
			if Factory.is_rig(id):
				picture = "track:" + id
		"order":
			picture = ""
			var order := _state.factory.orders[int(id)]
			if not order.has("wait"):
				picture = _icon_of(order["wants"].keys()[0])
			offers = _show_order(int(id), order)
		"trunk":
			if id == "":
				picture = ""
			else:
				offers = _show_junk(id)
	_card.set_actions(offers)
	if _kind_of(_chosen) == "order":
		_view.show_picture(Icons.icon(picture) if picture != "" else null)
	else:
		_view.show_model(picture, func() -> Node3D: return Shapes.add_mesh(null, Shapes.merge(Icons.parts_of(picture), false)))
	_stage_card.refit(picture != "" or not _chosen.begins_with("junk:"))


func _show_machine(id: String) -> Array:
	var factory := _state.factory
	var title: String = Factory.info(id)["name"]
	if not factory.owns(id):
		var found := factory.kit(id) != ""
		var problem := "" if found else factory.craft_problem(id)
		_card.show_head("在背包里" if found else "还没造", title, recipe_text(id))
		if found:
			_card.show_text("造好了，还没摆出来。", _HINT)
		else:
			_card.show_needs("造一台要用", needs_of(_state, Factory.info(id)))
			# 缺料在格子里已经标红，不用再说一遍。
			if not problem.begins_with("还缺"):
				_card.show_text(problem, _HINT)
		_calls.append(build_pressed.emit.bind(id))
		return [["拿去摆" if found else "造一台", TouchButton.Look.PRIMARY, problem == ""]]
	var level := factory.levels[id]
	var top := level >= Factory.MAX_LEVEL
	var paused := factory.paused.has(id)
	_card.show_head("%d 级" % level, title, recipe_text(id))
	var rows: Array = [["干活快慢", "%.1f 倍" % factory.speed(id), "" if top else "+%.1f" % (factory.speed(id) * (Factory.SPEED_STEP - 1.0))]]
	if id == "grinder":
		rows.append(["比手拆多得", "%d%%" % roundi((Factory.YIELD_BASE + Factory.YIELD_STEP * (level - 1) - 1.0) * 100.0), "" if top else "+%d" % roundi(Factory.YIELD_STEP * 100.0)])
	else:
		rows.append(["采一件" if Factory.is_rig(id) else "做一份", "%.1f 秒" % (Factory.MACHINES[id]["seconds"] / factory.speed(id))])
	_card.show_rows(rows)
	var stalled := factory.stall(id, _state) if paused or not factory.jobs.has(id) else ""
	if stalled != "":
		_card.show_text(stalled, _HINT)
	elif id == "grinder" and factory.jobs.has(id):
		_card.show_text("正在分解" + str(Props.ALL[factory.jobs[id]["item"]]["name"]), UiTheme.GOOD)
	else:
		_card.show_text("正在干活", UiTheme.GOOD)
	var problem := factory.upgrade_problem(id)
	if top:
		_card.show_foot("已经满级")
	else:
		_card.show_needs("升到 %d 级要用" % (level + 1), needs_of(_state, {"cost": factory.upgrade_cost(id)}))
		if not problem.begins_with("还缺"):
			_card.show_foot(problem)
	_calls.assign([upgrade_pressed.emit.bind(id), pause_pressed.emit.bind(id)])
	return [["升级", TouchButton.Look.PRIMARY, problem == ""], ["开机" if paused else "停机", TouchButton.Look.NORMAL, true]]


func _show_order(index: int, order: Dictionary) -> Array:
	if order.has("wait"):
		_card.show_head("订单", "等下一张", "%d 秒后有人来问。" % ceili(order["wait"]))
		return []
	var customer := _state.factory.customer(order)
	_card.show_head("订单", customer[0], "“%s”" % customer[1])
	var rows: Array = []
	for id: String in order["gives"]:
		rows.append(["给" + Factory.title(id), str(order["gives"][id])])
	rows.append(["工坊经验", "+%d" % order["experience"]])
	_card.show_rows(rows)
	_card.show_needs("要的东西", order["wants"].keys().map(func(id: String) -> Array:
		return [Icons.icon(_icon_of(id)), Factory.title(id), _state.factory.stock(id, _state), order["wants"][id]]))
	_calls.assign([deliver_pressed.emit.bind(index), skip_pressed.emit.bind(index)])
	return [["交货", TouchButton.Look.PRIMARY, _state.factory.order_problem(index, _state) == ""], ["换一张", TouchButton.Look.NORMAL, true]]


func _show_junk(prop: String) -> Array:
	var factory := _state.factory
	var first := factory.urgent == prop
	_card.show_head("排队等分解", Props.ALL[prop]["name"], "能拆出" + Catalog.describe(Props.ALL[prop]["cost"]))
	_card.show_text("下一件就拆它。" if first else "哪样材料缺，就先拆含它多的。")
	_calls.assign([
		func() -> void:
			factory.put_first(prop)
			refresh(_state),
		func() -> void:
			factory.throw_away(prop)
			refresh(_state)])
	return [["先拆它", TouchButton.Look.PRIMARY, not first], ["丢掉一件", TouchButton.Look.DANGER, true]]


static func recipe_text(id: String) -> String:
	var info := Factory.MACHINES[id]
	if not info.has("takes"):
		return Factory.info(id)["note"]
	return "%s 做成 %s" % [Factory.describe(info["takes"]), Factory.describe(info["gives"])]


# ---- 格子和按钮，测试也用 ----

func machine_tile(id: String) -> Control:
	return _grid.button("facility:" + id)


func order_tile(index: int) -> Control:
	return _grid.button("order:%d" % index)


## 0 是升级、造一台、交货，1 是停机、换一张。
func action_button(index: int) -> TouchButton:
	return _card.action(index)


# ---- 画 ----

## 仓库里排得下的材料，只在一个地方长的不排。
static func _stored() -> Array:
	return Catalog.MATERIALS.keys().filter(func(id: String) -> bool: return not id in Catalog.LOCAL)


## 仓库里的材料，一样一格，满了那格的边是橙的，左上角是一分钟做出多少。
func _draw_store() -> void:
	if _state == null:
		return
	var room := _state.build.storage()
	UiTheme.draw_text(_store, Vector2(0, _LABEL - 14.0), "仓库", 30, UiTheme.TEXT)
	UiTheme.draw_text(_store, Vector2(0, _LABEL - 14.0), "每样最多存 %d" % room, 27, UiTheme.DIM, HORIZONTAL_ALIGNMENT_RIGHT, PageGrid.WIDE)
	var ids := _stored()
	var side := (PageGrid.WIDE + _GAP) / ids.size() - _GAP
	for i in ids.size():
		var amount := _state.build.materials[ids[i]]
		var item := UiItem.make(ids[i], "", "", str(amount))
		item.icon = Icons.icon("material:" + ids[i])
		item.enabled = amount > 0
		if amount >= room:
			item.rarity = UiTheme.WARN
		var area := Rect2(i * (side + _GAP), _LABEL, side, side)
		ItemView.draw_cell(_store, area, item, false, false)
		var rate := _state.factory.per_minute(ids[i])
		if rate > 0:
			UiTheme.draw_text(_store, area.position + Vector2(6, 26), "+%d/分" % rate, 24, UiTheme.GOOD)
