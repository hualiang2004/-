class_name BagPanel
extends Page
## 背包和属性两页。背包：左边是格子，中间是人和身上穿戴的三格，右边是选中那件的说明，格子的最后一个分类是车里的储物箱，
## 底下是快捷栏，和走路时在同一个位置，把格子里的东西拖下来就放进去，拖出去就拿掉。
## 属性：用晶体升的几项。直接改 GameState，改完发出 changed。

signal changed
## 吃药、吃东西、打血清，交给外面处理。
signal use_pressed(id: String)
## 打开背包和后备箱对倒的弹窗。
signal transfer_pressed
## 把背包里的一件拿出来摆，key 见 CarBuild.packed()。
signal place_pressed(key: String)
## 把家里摆着的一样设施收回背包。
signal pack_pressed(id: String)

enum Tab { BAG, STORAGE, HERO }

## 背包里的分类，背着的大件不在里面，一件一格画在底下。car 是车上的储物箱。
const _KINDS: Array[Array] = [["all", "全部", "bag"], ["kit", "摆设", "decorate"], ["weapon", "武器工具", "weapon"], ["armor", "防具", "vest"], ["part", "部件", "part"], ["supply", "用品", "medkit"], ["car", "车里", "car"]]
const _GRAY := Color("71797d")
const _BLUE := Color("5f8296")
const _SUPPLY_NOTES: Dictionary[String, String] = {
	"food": "吃掉恢复 30 点饱食和一点生命。",
	"medkit": "包扎伤口，恢复生命。",
	"serum": "清掉全部感染，变成丧尸也能变回来。",
	"ammo": "枪和车顶炮台都要用。开枪自动消耗，在“改造”的补给页能做。",
}
const _TOOL_NOTES: Dictionary[String, String] = {
	"axe": "砍树、劈原木，拆木头和布的家具。",
	"pick": "敲矿石、碎墙和砖垛，砸瓷的洁具。",
	"crowbar": "撬铁皮柜、家电、轮胎和机器。",
	"wrench": "拆报废汽车，卸下发动机和电瓶。",
}
const _ANTIBODY := "从大家伙身上抽出来的。\n最后一夜倒进合成机，每份能少守一波。"
const _MATERIAL_NOTES: Dictionary[String, String] = {
	"scrap": "拆汽车、货架、柜子，再交给分解机。造车壳、装甲和机器都要用。",
	"wood": "捡树枝、砍树、拆家具。工具越好，一棵树得的木头越多。",
	"stone": "捡石头、敲矿石。做石头工具和垒熔炉要用。",
	"plastic": "拆垃圾桶、马桶、玩具一类的东西。",
	"cloth": "拆沙发、床和衣柜。做软装和床要用。",
	"glass": "拆窗户、电视、玻璃柜。做灯和窗要用。",
	"electronics": "拆电视、电脑、机房。机器、炮台和灯都离不开它。",
	"steel": "熔炉把废铁和木头炼成钢。装甲、钢护栏和大车都靠它。",
	"parts": "拆发动机和机器，或者用零件车床做。换车和装炮台最费零件。",
}

var state: GameState
var card := InfoCard.new()

var _tab := Tab.BAG
var _kind := "all"
var _chosen := ""
## 说明卡正在给武器挑晶体，和挑中的那颗。
var _fitting := false
var _gem := ""
## 按了“放进快捷栏”，可是格子都满了，等玩家点一格换掉。
var _picking := ""
## 快捷栏已经为哪一件翻过排。
var _shown := ""
## 离车够近，或者人在车里，才能动储物箱。
var _near_car := true
var _grid := TileGrid.new()
var _quick := Hotbar.new()
var _quick_note := Control.new()
## 手指拎着的那样，跟着手指走。
var _ghost := Control.new()
var _ghost_item: UiItem
## 给底下的快捷栏留的空。
var _floors: Array[Control] = []
var _figure := HeroView.new()
var _slots := TouchArea.new()
var _vitals := Control.new()
var _chips: Dictionary[String, TouchButton] = {}
var _chip_row := HBoxContainer.new()
var _load := Control.new()
## 背着的东西，一件一格，空格子也画出来。
var _cargo := TouchArea.new()
## 点的是第几格。同一种背了好几件时，亮框只圈点的那件。
var _cargo_at := -1
var _blank := Plate.make(Color(UiTheme.INK, 0.2), Color(UiTheme.INK, 0.2)).with_line(Color(UiTheme.LINE, 0.13), 2.0)
var _transfer: TouchButton
var _empty: Label
var _calls: Array[Callable] = []
## 说明卡上要摆的按钮，格式见 InfoCard.set_actions。
var _offers: Array = []


func _ready() -> void:
	super()
	closed.connect(func() -> void: _chosen = "")
	var row := _columns()
	var left := _column(row, 672, 16, true)
	var stage := Control.new()
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.add_child(stage)
	stage.add_child(_figure)
	_figure.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# 往格子那边伸一点，拿着大锤子也不会被切掉。
	_figure.offset_left = -60
	_figure.offset_top = 40
	_figure.offset_right = -194
	stage.add_child(_slots)
	_slots.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_slots.touched.connect(_press_slot)
	_slots.draw.connect(_draw_slots)
	_vitals.custom_minimum_size.y = 104
	_vitals.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vitals.draw.connect(_draw_vitals)
	left.add_child(_vitals)

	var middle := _column(row, 871, 16)
	row.move_child(middle, 0)
	_chip_row.add_theme_constant_override("separation", 0)
	_chip_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	middle.add_child(_chip_row)
	for pair: Array in _KINDS:
		var chip := _button(_chip_row, pair[1], Vector2(871 / 7.0, 104), 27, TouchButton.Shape.KIND)
		chip.glyph = pair[2]
		chip.icon_size = 58
		chip.stacked = true
		chip.pressed.connect(_on_kind.bind(pair[0]))
		_chips[pair[0]] = chip
	_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	middle.add_child(_grid)
	_empty = _text(_grid, 34, UiTheme.DIM)
	_empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var under := VBoxContainer.new()
	under.mouse_filter = Control.MOUSE_FILTER_IGNORE
	under.add_theme_constant_override("separation", 8)
	middle.add_child(under)
	var foot := HBoxContainer.new()
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foot.add_theme_constant_override("separation", 0)
	under.add_child(foot)
	_load.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_load.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_load.draw.connect(_draw_load)
	foot.add_child(_load)
	_transfer = _button(foot, "存进车里", Vector2(220, 76), 34)
	_transfer.pressed.connect(transfer_pressed.emit)
	_cargo.draw.connect(_draw_cargo)
	_cargo.resized.connect(_cargo.queue_redraw)
	_cargo.touched.connect(_press_cargo)
	under.add_child(_cargo)

	_build_bar([left, middle])
	row.add_child(card)
	card.action_pressed.connect(_press_action)
	card.choice_pressed.connect(func(index: int) -> void:
		Sounds.play("tap", -12.0)
		_gem = _gems_for(state.weapons[int(_chosen.get_slice(":", 1))])[index]
		refresh())


func open(new_state: GameState, tab: Tab, near_car: bool) -> void:
	state = new_state
	_near_car = near_car
	visible = true
	_transfer.visible = near_car
	show_tab(tab)


## 背包分类里的“全部”“车里”，或者顶上的“属性”。人在属性页时，前两个都是回背包的那个分页。
func tab_button(index: int) -> TouchButton:
	if index == Tab.HERO:
		return nav_button("hero")
	if _tab == Tab.HERO:
		return nav_button("bag")
	return _chips["car" if index == Tab.STORAGE else "all"]


## 背包里按种类挑的那一排：all、kit、weapon、armor……
func kind_button(kind: String) -> TouchButton:
	return _chips[kind]


func action_button(index: int) -> TouchButton:
	return card.action(index)


func transfer_button() -> TouchButton:
	return _transfer


func grid() -> TileGrid:
	return _grid


# ---- 清单 ----

func show_tab(tab: Tab) -> void:
	_tab = tab
	_kind = "car" if tab == Tab.STORAGE else "all"
	_reset()


func _on_kind(kind: String) -> void:
	_tab = Tab.STORAGE if kind == "car" else Tab.BAG
	_kind = kind
	Sounds.play("tap", -12.0)
	_reset()


func _reset() -> void:
	_grid.first_page()
	_chosen = ""
	_fitting = false
	_picking = ""
	refresh()


func refresh() -> void:
	state.quick.refresh(state)
	show_nav("hero" if _tab == Tab.HERO else "bag")
	set_nav_mark("hero", state.lit.has("train") and state.hero.can_upgrade_any())
	set_nav_mark("tree", TechPanel.has_news(state))
	var tiles: Array[TileGrid.Tile] = []
	match _tab:
		Tab.BAG:
			tiles = _bag_tiles().filter(func(tile: TileGrid.Tile) -> bool: return _kind == "all" and not tile.key.begins_with("station:") or _kind == "kit" and tile.key.begins_with("station:") or tile.key.begins_with(_kind + ":") or _kind == "supply" and (tile.key.begins_with("gem:") or tile.key.begins_with("blood:")) or _kind == "weapon" and tile.key.begins_with("tool:"))
			_empty.text = ("包里空空的。\n出去砸点东西回来。" if state.bag.is_empty() else "只背着底下这些大件。") if _kind == "all" else ("还没有防具。\n在“成长”的人物页里做。" if _kind == "armor" else "没有等着摆的东西。\n在“成长”和“改造”里做。" if _kind == "kit" else "这一类还没有。")
			show_stock(stock_of(state))
		Tab.STORAGE:
			tiles = _storage_tiles()
			show_stock([])
		Tab.HERO:
			tiles = _hero_tiles()
			show_stock(_crystals())
	_empty.visible = tiles.is_empty()
	# 选中的用光了，就选第一件。
	if not tiles.any(func(tile: TileGrid.Tile) -> bool: return tile.key == _chosen) and not (_tab == Tab.BAG and _is_carried(_chosen)):
		_chosen = tiles[0].key if not tiles.is_empty() else (_cargo_keys()[0] if _tab == Tab.BAG and _kind == "all" and state.bag_used() > 0 else "")
	_chip_row.visible = _tab != Tab.HERO
	_load.get_parent().get_parent().visible = _tab != Tab.HERO
	_cargo.visible = _tab == Tab.BAG
	_cargo.custom_minimum_size.y = _cargo_area(_cargo_count() - 1).end.y
	_load.custom_minimum_size.y = 76 if _tab == Tab.BAG else 104
	for space in _floors + [_quick, _quick_note]:
		space.visible = _tab != Tab.HERO
	for kind in _chips:
		_chips[kind].active = kind == _kind
	_grid.titled = _tab != Tab.BAG
	_grid.cell = Vector2(136, 170) if _tab != Tab.BAG else Vector2(136, 136)
	_grid.show_tiles(tiles, _chosen)
	_figure.show_state(state)
	_slots.queue_redraw()
	_vitals.queue_redraw()
	_load.queue_redraw()
	_cargo.queue_redraw()
	_show_bar()
	_show_detail()


func _crystals() -> Array[Array]:
	var result: Array[Array] = []
	for tier in Hero.TIERS:
		result.append([Icons.icon("crystal:" + tier), state.hero.crystals[tier]])
	return result


## 等着摆的排在最前面，刚做好的一打开就看得见；“摆设”那一类里还列出家里已经摆着的。
func _bag_tiles() -> Array[TileGrid.Tile]:
	var tiles: Array[TileGrid.Tile] = []
	var packed := state.build.packed()
	for key in packed:
		var tile := _tile("kit:" + key, Kits.title(key), str(packed[key]) if packed[key] > 1 else "")
		tile.icon = Kits.icon(key)
		tile.tag = "可摆"
		tiles.append(tile)
	for id in state.build.homestead.placed:
		var tile := _tile("station:" + id, Homestead.title(id), "")
		tile.icon = Homestead.icon(id)
		tile.tag = "已摆"
		tiles.append(tile)
	for id in Tech.TOOLS:
		if state.has_tool(id):
			var tile := _tile("tool:" + id, Tech.tool_name(state, id), "")
			tile.icon = Tech.tool_icon(state, id)
			tile.held = state.tool == id
			tiles.append(tile)
	for i in state.weapons.size():
		var weapon := state.weapons[i]
		var tile := _tile("weapon:%d" % i, weapon.info()["name"], "")
		tile.held = i == state.equipped and state.tool == ""
		tile.tag = "炮台" if i == state.turret_weapon else ""
		tile.picture = Portraits.of(weapon)
		tile.color = weapon.color()
		tiles.append(tile)
	for id in Gear.ARMOR:
		if state.armor.has(id):
			var tile := _tile("armor:" + id, Gear.name_of(id), "+%d" % state.armor[id] if state.armor[id] > 0 else "")
			tile.held = id in state.worn.values()
			tiles.append(tile)
	for id in _SUPPLY_NOTES:
		if state.supplies[id] > 0:
			tiles.append(_tile("supply:" + id, Props.SUPPLIES[id], str(state.supplies[id])))
	for id: String in Bosses.samples(state):
		tiles.append(_tile("blood:" + id, Bosses.title("blood:" + id), ""))
	if state.antibody > 0:
		tiles.append(_tile("supply:antibody", Bosses.title("supply:antibody"), str(state.antibody)))
	for gem in state.gems:
		if state.gems[gem] > 0:
			tiles.append(_tile("gem:" + gem, Bosses.gem_name(gem), str(state.gems[gem])))
	for material in Catalog.MATERIALS:
		if state.chips.get(material, 0) > 0:
			tiles.append(_tile("material:" + material, Catalog.MATERIALS[material], str(state.chips[material])))
	for id in Components.ALL:
		if state.parts.get(id, 0) > 0:
			tiles.append(_tile("part:" + id, Components.ALL[id]["name"], "%d" % state.parts[id]))
	return tiles


func _storage_tiles() -> Array[TileGrid.Tile]:
	var tiles: Array[TileGrid.Tile] = []
	for material in Catalog.MATERIALS:
		var tile := _tile("material:" + material, Catalog.MATERIALS[material], str(state.build.materials[material]))
		tile.bright = state.build.materials[material] > 0
		tiles.append(tile)
	for prop in state.factory.trunk:
		tiles.append(_tile("junk:" + prop, Props.ALL[prop]["name"], "%d" % state.factory.trunk[prop]))
	return tiles


func _hero_tiles() -> Array[TileGrid.Tile]:
	var tiles: Array[TileGrid.Tile] = []
	for stat in Hero.STATS:
		var tile := _tile("stat:" + stat, Hero.STATS[stat]["name"], "%d 级" % state.hero.levels[stat])
		tile.bright = state.hero.upgrade_problem(stat) == ""
		tiles.append(tile)
	# 属性占两行，晶体从下一行开始。
	for tier in Hero.TIERS:
		var tile := _tile("crystal:" + tier, Hero.CRYSTALS[tier]["name"], str(state.hero.crystals[tier]))
		tile.bright = state.hero.crystals[tier] > 0
		tile.color = Hero.CRYSTALS[tier]["color"]
		tiles.append(tile)
	return tiles


func _tile(key: String, title: String, badge: String) -> TileGrid.Tile:
	var tile := TileGrid.Tile.new()
	tile.key = key
	tile.title = title
	tile.badge = badge
	tile.on_press = func() -> void:
		_chosen = key
		_fitting = false
		_picking = ""
		refresh()
	return tile


# ---- 说明和按钮 ----

func _show_detail() -> void:
	_calls.clear()
	card.clear()
	if _chosen == "":
		card.show_head("", "", "")
		return
	var id := _chosen.get_slice(":", 1)
	var picture := Icons.icon(_chosen)
	match _chosen.get_slice(":", 0):
		"weapon":
			if _fitting:
				_show_fitting(int(id))
			else:
				_show_weapon(int(id))
		"tool":
			card.show_head("工具", Tech.tool_name(state, id), _TOOL_NOTES[id], _BLUE, Icons.icon(Tech.tool_icon(state, id)))
			card.show_text("拿在手上，按住攻击键就能用。\n也能打丧尸，比武器差得多。")
			var held := state.tool == id
			_add_action("正拿在手上" if held else "拿在手上", TouchButton.Look.NORMAL if held else TouchButton.Look.PRIMARY, func() -> void:
				state.hold_tool(id)
				_done(), not held)
			_offer_quick()
		"gem":
			_show_gem(id)
		"armor":
			_calls = GearCard.fill(card, state, id, _done)
			return
		"blood":
			card.show_head("血样", Bosses.title(_chosen), "%s身上的，%s。" % [Bosses.ALL[id]["name"], Bosses.ALL[id]["blood"]["note"]], _BLUE, picture)
			card.show_text("五份凑齐，就能去研究所启动合成机。")
		"supply" when id == "antibody":
			card.show_head("用品", Bosses.title(_chosen), _ANTIBODY, _BLUE, picture)
			card.show_rows([["手上有", "%d 份" % state.antibody]])
		"supply":
			card.show_head("用品", "%s" % Props.SUPPLIES[id], _SUPPLY_NOTES[id], _BLUE, picture)
			card.show_rows([["手上有", "%d 份" % state.supplies[id] if id != "ammo" else "%d 发" % state.supplies[id]]])
			if id != "ammo":
				_add_action("用一份", TouchButton.Look.PRIMARY, func() -> void:
					use_pressed.emit(id)
					_done())
				_offer_quick()
		"junk":
			_show_junk(id)
		"part":
			card.show_head("部件", Components.ALL[id]["name"], Components.describe(id), _GRAY, picture)
			card.show_text("丢进合成炉能做武器，也能焊到车上。\n焊到车上：" + Components.describe_on_car(id))
			if _near_car:
				_add_action("敲成材料", TouchButton.Look.NORMAL, func() -> void:
					Sounds.play("break", -8.0)
					state.crush_part(id)
					_done())
		"material":
			card.show_head("材料", Catalog.MATERIALS[id], _MATERIAL_NOTES[id], _GRAY, picture)
			card.show_rows([["背着", str(state.chips[id])]] if _tab == Tab.BAG else [["现在有", "%d / %d" % [state.build.materials[id], state.build.storage()]]])
			card.show_text("走到车边或者家里会自动倒进料堆。" if _tab == Tab.BAG else "家具和仓库越好，每种能存得越多。")
			if _tab == Tab.BAG:
				_add_action("全部丢掉", TouchButton.Look.DANGER, func() -> void:
					state.drop_chips(id)
					_done())
		"kit":
			_show_kit(_chosen.trim_prefix("kit:"))
		"station":
			card.show_head("家里摆着", Homestead.title(id), Kits.note("home:" + id), _BLUE, Icons.icon(Homestead.icon(id)))
			_add_action("挪个地方", TouchButton.Look.PRIMARY, func() -> void: _place("home:" + id))
			_add_action("收回背包", TouchButton.Look.NORMAL, func() -> void:
				pack_pressed.emit(id)
				_done())
		"stat":
			_show_stat(id)
		"crystal":
			_show_crystal(id)
	card.set_actions(_offers)
	_offers.clear()


func _show_weapon(index: int) -> void:
	var weapon := state.weapons[index]
	var held := state.own_weapon()
	card.show_head(Weapon.QUALITIES[weapon.quality]["name"] + ("" if weapon.level == 0 else "  强化 +%d" % weapon.level), weapon.title(), str(weapon.info()["note"]), weapon.color(), Portraits.of(weapon, true))
	var rows: Array = [
		_compare("近战伤害", weapon.melee_damage(), held.melee_damage(), 0),
		_compare("每秒出手", 1.0 / weapon.swing_seconds(), 1.0 / held.swing_seconds(), 1),
		_compare("够到", weapon.reach(), held.reach(), 1, " 米")]
	if weapon.is_gun():
		rows = [_compare("每秒伤害", weapon.gun_dps(), held.gun_dps(), 0), _compare("射程", weapon.fire_range(), held.fire_range() if held.is_gun() else 0.0, 0, " 米"),
			_compare("近战伤害", weapon.melee_damage(), held.melee_damage(), 0)]
	card.show_rows(rows)
	card.show_text(weapon.perk_text(), Color("ffe3a0"))
	if index != state.equipped or state.tool != "":
		_add_action("拿在手上", TouchButton.Look.PRIMARY, func() -> void:
			if not state.take_up(index):
				# 格子都是自己排的，让玩家挑一格换。
				_picking = _chosen
			_done())
	else:
		# 占住第一个键的位置，免得连点两下“拿在手上”就把它拆了。
		_add_action("正拿在手上", TouchButton.Look.NORMAL, Callable(), false)
	_add_action("拆成部件", TouchButton.Look.DANGER, func() -> void:
		Sounds.play("break", -6.0)
		state.scrap_weapon(index)
		_done())
	if not _gems_for(weapon).is_empty():
		_add_action("镶晶体" if weapon.gem == "" else "换晶体", TouchButton.Look.NORMAL, func() -> void:
			_fitting = true
			_gem = ""
			refresh())
	_offer_quick()


# ---- 特殊晶体 ----

## 这把武器能挑的：手上有的，和已经镶着的那颗。
func _gems_for(weapon: Weapon) -> Array[String]:
	return Weapon.PERKS.keys().filter(func(gem: String) -> bool: return state.gems.get(gem, 0) > 0 or gem == weapon.gem)


## 给第几把武器挑晶体：上面几格挑一颗，看清效果再镶。
func _show_fitting(index: int) -> void:
	var weapon := state.weapons[index]
	var gems := _gems_for(weapon)
	if gems.is_empty():
		_fitting = false
		_show_weapon(index)
		return
	if not _gem in gems:
		_gem = weapon.gem if weapon.gem != "" else gems[0]
	card.show_head("镶晶体", weapon.title(), "", weapon.color(), Portraits.of(weapon, true))
	card.show_choices(gems.map(func(gem: String) -> Array:
		return [Icons.icon("gem:" + gem), Weapon.PERKS[gem]["name"] + ("·镶着" if gem == weapon.gem else ""), "" if gem == weapon.gem else str(state.gems[gem])]), gems.find(_gem))
	var problem := Bosses.fit_problem(state, index, _gem) if _gem != weapon.gem else ""
	card.show_text("%s：%s%s" % [Bosses.gem_name(_gem), Weapon.PERKS[_gem]["note"], "\n" + problem if problem != "" else ""], Color("ffe3a0"))
	if _gem == weapon.gem:
		_add_action("取下来", TouchButton.Look.NORMAL, func() -> void:
			Bosses.take_out(state, index)
			_done())
	else:
		_add_action("镶上去" if weapon.gem == "" else "换上这颗", TouchButton.Look.PRIMARY, func() -> void:
			_set_gem(index, _gem), problem == "")
	_add_action("返回", TouchButton.Look.NORMAL, func() -> void:
		_fitting = false
		refresh())


func _show_gem(gem: String) -> void:
	card.show_head("特殊晶体", Bosses.gem_name(gem), "镶进武器：" + str(Weapon.PERKS[gem]["note"]), Hero.CRYSTALS["gold"]["color"].darkened(0.2), Portraits.thing("gem:" + gem))
	card.show_rows([["手上有", "%d 颗" % state.gems[gem]]])
	var held := state.own_weapon()
	if held.is_empty():
		card.show_text("先拿一把武器在手上。")
		return
	var problem := Bosses.fit_problem(state, state.equipped, gem)
	card.show_text(problem if problem != "" else "手上是%s%s。" % [held.title(), "，已经镶着" + Bosses.gem_name(held.gem) if held.gem != "" else ""])
	_add_action("镶到手上这把", TouchButton.Look.PRIMARY, func() -> void:
		_chosen = "weapon:%d" % state.equipped
		_set_gem(state.equipped, gem), problem == "")


## 镶上去，回到那把武器的说明。换下来的那颗自己回背包。
func _set_gem(index: int, gem: String) -> void:
	if Bosses.fit(state, index, gem):
		Sounds.play("weld", -6.0)
	_fitting = false
	_done()


## 一行数值，和手上那把差多少写在最右边，差得很小就不写。
static func _compare(title: String, now: float, held: float, digits: int, unit := "") -> Array:
	var pattern := "%.*f"
	var gap := snappedf(now - held, pow(0.1, digits))
	return [title, pattern % [digits, now] + unit, "" if is_zero_approx(gap) else ("+" if gap > 0.0 else "-") + pattern % [digits, absf(gap)]]


## 等着摆的一件：拿去摆，或者拆成材料。
func _show_kit(key: String) -> void:
	var level := int(key.get_slice("/", 1)) if key.contains("/") else 1
	card.show_head("等着摆", Kits.title(key) + ("  %d 级" % level if level > 1 else ""), Kits.note(key), _BLUE, Icons.icon(Kits.icon(key)))
	card.show_text(Kits.where(key))
	_add_action("拿出来摆放", TouchButton.Look.PRIMARY, _place.bind(key))
	if state.build.recycle_problem(key) == "":
		_add_action("拆成材料", TouchButton.Look.DANGER, func() -> void:
			Sounds.play("break", -8.0)
			state.build.recycle(key)
			_done())
	_offer_quick()


func _place(key: String) -> void:
	closed.emit()
	place_pressed.emit(key)


## 壳里还剩多少材料，拆的时候已经掰走一半。
static func _in_shell(prop: String) -> Dictionary:
	var left: Dictionary = Props.ALL[prop]["cost"].duplicate()
	var gone := Props.chipped(prop)
	for material: String in gone:
		left[material] -= gone[material]
	return left


func _show_junk(prop: String) -> void:
	card.show_head("大件", Props.ALL[prop]["name"], "分解机能拆出：" + Catalog.describe(_in_shell(prop)), _GRAY, Icons.icon("junk:" + prop))
	if _tab == Tab.BAG:
		card.show_text("背着走到车边会自动倒进后备箱。" if not _near_car or state.bag.is_empty() else "后备箱满了，等分解机腾地方。")
		_add_action("丢掉一件", TouchButton.Look.DANGER, func() -> void:
			state.drop_junk(prop)
			_done())
		return
	card.show_text(("下一件就分解它。" if state.factory.urgent == prop else "在后备箱里排队等分解。") if _near_car else "离车太远，动不了后备箱。")
	if not _near_car:
		return
	if state.factory.urgent != prop:
		_add_action("先分解它", TouchButton.Look.PRIMARY, func() -> void:
			state.factory.put_first(prop)
			_done())
	_add_action("丢掉一件", TouchButton.Look.DANGER, func() -> void:
		state.factory.throw_away(prop)
		_done())


func _show_stat(stat: String) -> void:
	var hero := state.hero
	var level := hero.levels[stat]
	card.show_head("%d / %d 级" % [level, Hero.MAX_LEVEL], Hero.STATS[stat]["name"], "现在：" + (hero.describe(stat) if level > 0 else "还没升过"), _BLUE, Icons.icon("stat:" + stat))
	var price := hero.cost(stat)
	if price.is_empty():
		card.show_text("已经练到顶了。")
		return
	card.show_text("下一级：" + hero.describe(stat, level + 1), UiTheme.GOOD)
	card.show_needs("升级要用", [[Icons.icon("crystal:" + price[0]), Hero.CRYSTALS[price[0]]["name"], hero.crystals[price[0]], price[1]]])
	_add_action("升级", TouchButton.Look.PRIMARY, func() -> void:
		if hero.upgrade(stat):
			Sounds.play("win", -8.0)
			_done(), hero.upgrade_problem(stat) == "")


func _show_crystal(tier: String) -> void:
	var hero := state.hero
	card.show_head("晶体", Hero.CRYSTALS[tier]["name"], "打死丧尸有机会掉，用来升属性、强化武器。\n夜里、精英和大块头掉得更多更好。", Hero.CRYSTALS[tier]["color"], Icons.icon("crystal:" + tier))
	card.show_rows([["手上有", "%d 颗" % hero.crystals[tier]]])
	var problem := hero.merge_problem(tier)
	if tier != Hero.TIERS[-1]:
		var next: String = Hero.CRYSTALS[Hero.TIERS[Hero.TIERS.find(tier) + 1]]["name"]
		if problem == "":
			problem = "%d 颗能合成一颗%s。" % [Hero.MERGE, next]
		_add_action("合成" + next, TouchButton.Look.PRIMARY, func() -> void:
			if hero.merge(tier):
				Sounds.play("weld", -8.0)
				_done(), hero.merge_problem(tier) == "")
	card.show_text(problem)


func _add_action(text: String, look: TouchButton.Look, act: Callable, enabled := true) -> void:
	_offers.append([text, look, enabled])
	_calls.append(act)


func _press_action(index: int) -> void:
	if index < _calls.size():
		_calls[index].call()


func _done() -> void:
	refresh()
	changed.emit()


# ---- 快捷栏 ----

func _build_bar(columns: Array[VBoxContainer]) -> void:
	for column in columns:
		var space := Control.new()
		space.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_child(space)
		_floors.append(space)
	# 不跟着整页缩放，和走路时那排一样大、一样的位置。
	var sides := SafeArea.new()
	body.get_parent().get_parent().add_child(sides)
	sides.add_child(_quick)
	_quick.draggable = true
	_quick.tail.hide()
	_quick.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_quick.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_quick.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_quick.slot_pressed.connect(_press_bar)
	_quick.slot_carried.connect(func(index: int, at: Vector2) -> void: _carry(state.quick.key(state, index), at))
	_quick.slot_dropped.connect(func(index: int, at: Vector2, cancelled: bool) -> void:
		var target := _quick.slot_at(at)
		var key := state.quick.key(state, index)
		if not cancelled and key != "" and target != index:
			if target >= 0:
				state.quick.put(state, target, key)
			else:
				state.quick.clear(state, index)
			Sounds.play("tap", -8.0)
		_let_go())
	sides.add_child(_quick_note)
	_quick_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_quick_note.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_quick_note.draw.connect(_draw_bar_note)
	_grid.can_lift = QuickBar.fits
	_grid.item_carried.connect(_carry)
	_grid.item_dropped.connect(func(key: String, at: Vector2, cancelled: bool) -> void:
		var target := _quick.slot_at(at)
		if not cancelled and target >= 0:
			state.quick.put(state, target, key)
			Sounds.play("pickup", -8.0)
		_let_go())
	_ghost.top_level = true
	_ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ghost.size = Vector2.ONE * Hotbar.SLOT * 1.15
	_ghost.visible = false
	_ghost.draw.connect(func() -> void: ItemView.draw_cell(_ghost, Rect2(Vector2.ZERO, _ghost.size), _ghost_item, true, false))
	sides.add_child(_ghost)
	resized.connect(_fit_floor)
	_fit_floor.call_deferred()


## 整页可能缩小过，留空要按缩小以后的算。
func _fit_floor() -> void:
	for space in _floors:
		space.custom_minimum_size.y = maxf(0.0, (Hotbar.SLOT + 30.0) / _grid.get_global_transform().get_scale().y - 32.0)


## 快捷栏第几格，给测试用。
func bar_slot(index: int) -> TouchButton:
	return _quick.slot(index)


## 快捷栏翻到第几排，给测试用。
func show_bar_row(row: int) -> void:
	_quick.show_row(row)


## hover 是手指拎着东西悬在第几格上面。
func _show_bar(hover := -1) -> void:
	var chosen := hover if _ghost_item != null else state.quick.find(state, _picking if _picking != "" else _chosen)
	_quick.show_slots(quick_items(state), chosen)
	# 新选中的东西在另一排，就翻过去给人看。
	if _ghost_item == null and _shown != _chosen:
		_shown = _chosen
		if chosen >= 0:
			_quick.show_row(floori(float(chosen) / Hotbar.ROW))
	_quick_note.queue_redraw()


## 快捷栏里的东西怎么画，走路时也用它，空格是 null。
static func quick_items(of: GameState) -> Array[UiItem]:
	var items: Array[UiItem] = []
	for i in QuickBar.SIZE:
		var key := of.quick.key(of, i)
		items.append(item_of(of, key) if key != "" else null)
	return items


## 快捷栏里的一样东西：图标、角上的数量、底色，现在能不能用。
static func item_of(of: GameState, key: String) -> UiItem:
	var item := UiItem.make(key, "")
	var count := QuickBar.count(of, key)
	if key.begins_with("weapon:"):
		var weapon := of.weapons[int(key.get_slice(":", 1))]
		item.icon = Portraits.of(weapon)
		item.rarity = weapon.color()
		item.badge = str(of.supplies["ammo"]) if weapon.is_gun() else ""
		item.enabled = not of.is_zombie
		return item
	if key.begins_with("tool:"):
		item.title = Tech.tool_name(of, key.get_slice(":", 1))
		item.icon = Icons.icon(Tech.tool_icon(of, key.get_slice(":", 1)))
		item.enabled = not of.is_zombie
		return item
	item.icon = Icons.icon(Kits.icon(key.trim_prefix("kit:")) if key.begins_with("kit:") else key)
	item.badge = str(count) if count > 1 or key.begins_with("supply:") else ""
	item.enabled = count > 0
	return item


## 点了一格：等着换就换进去；空格子把选中的放进来；有东西就看它的说明。
func _press_bar(index: int) -> void:
	var key := state.quick.key(state, index)
	if _picking != "" or key == "" and QuickBar.fits(_chosen):
		state.quick.put(state, index, _picking if _picking != "" else _chosen)
		_picking = ""
		_done()
	elif key != "":
		_tab = Tab.BAG
		_kind = "all"
		_fitting = false
		_chosen = key
		refresh()


## 说明卡上的“放进快捷栏”。已经在里面就不用了。
func _offer_quick() -> void:
	if state.quick.find(state, _chosen) >= 0:
		return
	_add_action("点一格换掉" if _picking != "" else "放进快捷栏", TouchButton.Look.NORMAL, func() -> void:
		var index := state.quick.first_empty()
		if index < 0:
			_picking = _chosen
			refresh()
			return
		state.quick.put(state, index, _chosen)
		_shown = ""
		_done(), _picking == "")


func _carry(key: String, at: Vector2) -> void:
	if key == "":
		return
	if _ghost_item == null:
		_ghost_item = item_of(state, key)
		Sounds.play("tap", -12.0)
	_ghost.visible = true
	_ghost.global_position = at - _ghost.size * Vector2(0.5, 0.75)
	_ghost.queue_redraw()
	_show_bar(_quick.slot_at(at))
	_quick.hover(at)


func _let_go() -> void:
	_ghost_item = null
	_ghost.visible = false
	_quick.hover(null)
	_picking = ""
	_done()


func _draw_bar_note() -> void:
	var pick := _picking != ""
	UiTheme.draw_text(_quick_note, Vector2(40, -78), "快捷栏满了" if pick else "快捷栏", 34, UiTheme.ACCENT if pick else UiTheme.TEXT)
	UiTheme.draw_text(_quick_note, Vector2(40, -36), "点一格，把它换掉" if pick else "把东西拖下来，拖出去就拿掉", 26, UiTheme.TEXT if pick else UiTheme.DIM)


# ---- 左边和底下 ----

## 人右边的三格从上到下是头、身体、手上，点一下就去看那一类。
const _SLOT := Rect2(0, 92, 300, 146)
const _SLOT_GAP := 18.0


func _slot_area(index: int) -> Rect2:
	return Rect2(_slots.size.x - _SLOT.size.x, _SLOT.position.y + index * (_SLOT.size.y + _SLOT_GAP), _SLOT.size.x, _SLOT.size.y)


func _press_slot(at: Vector2) -> void:
	var where := _slots.get_global_transform().affine_inverse() * at
	for i in 3:
		if _slot_area(i).has_point(where):
			var worn: String = state.worn.get(Gear.SLOTS.keys()[i], "") if i < Gear.SLOTS.size() else ""
			_on_kind("weapon" if i == Gear.SLOTS.size() else "armor")
			var wanted := "weapon:%d" % state.equipped if i == Gear.SLOTS.size() else "armor:" + worn
			if worn != "" or i == Gear.SLOTS.size() and not state.own_weapon().is_empty():
				_chosen = wanted
				refresh()


func _draw_slots() -> void:
	if state == null:
		return
	var level := state.hero_level()
	UiTheme.draw_nut(_slots, Vector2(40, 38), 38.0, str(level))
	UiTheme.draw_text(_slots, Vector2(92, 52), "丧尸" if state.is_zombie else "人物 %d 级" % level, 38, UiTheme.TEXT)
	for i in Gear.SLOTS.size():
		var slot: String = Gear.SLOTS.keys()[i]
		var id: String = state.worn.get(slot, "")
		var item := UiItem.make(slot, "")
		item.glyph = "helmet" if slot == "head" else "vest"
		item.enabled = id != ""
		if id == "":
			_draw_slot(i, item, Gear.SLOTS[slot], "没戴东西" if slot == "head" else "没穿护甲", "")
			continue
		item.icon = Portraits.thing("armor:" + id)
		item.rarity = _GRAY
		item.badge = "+%d" % state.armor[id] if state.armor[id] > 0 else ""
		_draw_slot(i, item, Gear.SLOTS[slot], Gear.name_of(id), "丧尸穿不了" if state.is_zombie else "少掉血 %d%%" % roundi(Gear.value_of(state, id, "damage") * 100.0))
	var weapon := state.own_weapon()
	var hand := UiItem.make("hand", "")
	hand.icon = Portraits.of(weapon)
	hand.glyph = "hand"
	hand.rarity = weapon.color()
	_draw_slot(Gear.SLOTS.size(), hand, "手上", weapon.title(), "近战 %d" % roundi(state.melee_damage()))


func _draw_slot(index: int, item: UiItem, place: String, title: String, note: String) -> void:
	var area := _slot_area(index)
	ItemView.draw_cell(_slots, Rect2(area.position, Vector2.ONE * area.size.y), item, false, false)
	var at := area.position + Vector2(area.size.y + 16, 0)
	UiTheme.draw_text(_slots, at + Vector2(0, 28), place, 26, UiTheme.TAG)
	UiTheme.draw_text(_slots, at + Vector2(0, 68), title.left(5), 32, UiTheme.TEXT if item.enabled else UiTheme.DIM)
	if title.length() > 5:
		UiTheme.draw_text(_slots, at + Vector2(0, 104), title.substr(5, 5), 32, UiTheme.TEXT)
	UiTheme.draw_text(_slots, at + Vector2(0, 138), note, 26, UiTheme.DIM)


func _draw_vitals() -> void:
	if state == null:
		return
	_vitals.draw_rect(Rect2(Vector2.ZERO, _vitals.size), Color(UiTheme.INK, 0.48))
	_vitals.draw_rect(Rect2(0, 0, _vitals.size.x, 2), Color(UiTheme.LINE, 0.35))
	var wide := _vitals.size.x / 3.0
	var rows: Array[Array] = [
		["hp", "生命", str(ceili(state.health)), "/%d" % roundi(state.max_health()), UiTheme.TEXT],
		["hunger", "饱食", str(ceili(state.food)), "/100", UiTheme.level_color(state.food / 100.0)],
		["infection", "感染", str(ceili(state.infection)), "/100", UiTheme.SICK.lightened(0.3) if state.infection > 0.0 else UiTheme.TEXT]]
	for i in 3:
		var x := wide * i + 22.0
		UiGlyph.paint(_vitals, rows[i][0], Rect2(x, 28, 48, 48), UiTheme.TEXT)
		UiTheme.draw_text(_vitals, Vector2(x + 64, 38), rows[i][1], 27, UiTheme.DIM)
		UiTheme.draw_text(_vitals, Vector2(x + 64, 80), rows[i][2], 38, rows[i][4])
		UiTheme.draw_text(_vitals, Vector2(x + 68 + UiTheme.text_width(_vitals, rows[i][2], 38), 80), rows[i][3], 26, UiTheme.DIM)


func _draw_load() -> void:
	if state == null:
		return
	if _tab == Tab.BAG:
		var full := state.bag_used() >= state.bag_size()
		UiGlyph.paint(_load, "bag", Rect2(2, 18, 44, 44), UiTheme.TEXT)
		UiTheme.draw_text(_load, Vector2(60, 51), "背着的大件", 31, UiTheme.TEXT)
		var tally := "%d / %d" % [state.bag_used(), state.bag_size()]
		UiTheme.draw_text(_load, Vector2(236, 51), tally, 33, UiTheme.BAD_TEXT if full else UiTheme.TAG)
		UiTheme.draw_text(_load, Vector2(252 + UiTheme.text_width(_load, tally, 33), 50), "装满了" if full else "还能装 %d 件" % (state.bag_size() - state.bag_used()), 27, UiTheme.BAD_TEXT if full else UiTheme.DIM)
		return
	var have := state.factory.trunk_count()
	var room := state.build.trunk()
	_load.draw_rect(Rect2(Vector2.ZERO, _load.size), Color(UiTheme.INK, 0.48))
	_load.draw_rect(Rect2(0, 0, _load.size.x, 2), Color(UiTheme.LINE, 0.35))
	UiGlyph.paint(_load, "car", Rect2(22, 26, 52, 52), UiTheme.TEXT)
	UiTheme.draw_text(_load, Vector2(94, 48), "后备箱里的大件", 31, UiTheme.TEXT)
	UiTheme.draw_text(_load, Vector2(94, 48), "%d / %d" % [have, room], 33, UiTheme.BAD_TEXT if have >= room else UiTheme.TEXT, HORIZONTAL_ALIGNMENT_RIGHT, _load.size.x - 120)
	UiTheme.draw_bar(_load, Rect2(94, 66, _load.size.x - 120, 15), float(have) / maxf(1.0, room), UiTheme.DANGER if have >= room else UiTheme.ACCENT)


# ---- 背着的东西，一件一格 ----

const _CARGO_GAP := 8.0
const _CARGO_TALL := 98.0


## 每一格是什么：大件一件一格，散木头、散石头攒满一堆占一格。
func _cargo_keys() -> Array[String]:
	var keys: Array[String] = []
	for prop in state.bag:
		keys.append("junk:" + prop)
	for pile in state.cargo().slice(state.bag.size()):
		keys.append("material:" + ("wood" if pile == "log_pile" else "stone"))
	return keys


func _is_carried(key: String) -> bool:
	return key != "" and key in _cargo_keys()


func _cargo_count() -> int:
	return maxi(state.bag_size(), state.bag_used())


## 格子少就大一点，一行七格；多了一行十格。
func _cargo_area(index: int) -> Rect2:
	var count := _cargo_count()
	var columns := clampi(count, 1, 7) if count <= 14 else 10
	var wide := (maxf(_cargo.size.x, 871.0) + _CARGO_GAP) / columns - _CARGO_GAP
	var cell := Vector2(wide, minf(wide, _CARGO_TALL))
	return Rect2(Vector2(index % columns, index / columns) * (cell + Vector2.ONE * _CARGO_GAP), cell)


func _press_cargo(at: Vector2) -> void:
	var local := _cargo.get_global_transform().affine_inverse() * at
	var keys := _cargo_keys()
	for i in keys.size():
		if _cargo_area(i).has_point(local):
			Sounds.play("tap", -12.0)
			_cargo_at = i
			_chosen = keys[i]
			_fitting = false
			_picking = ""
			refresh()


## 背着的一样在屏幕上的位置，没背着是 Vector2.INF，测试用。
func cargo_point(key: String) -> Vector2:
	var index := _cargo_keys().find(key)
	return _cargo.get_global_transform() * _cargo_area(index).get_center() if index >= 0 else Vector2.INF


func _draw_cargo() -> void:
	if state == null:
		return
	var keys := _cargo_keys()
	var picked := _cargo_at if _cargo_at < keys.size() and _cargo_at >= 0 and keys[_cargo_at] == _chosen else keys.find(_chosen)
	for i in _cargo_count():
		var area := _cargo_area(i)
		if i < keys.size():
			var item := UiItem.make(keys[i], "")
			item.icon = Icons.icon(keys[i])
			item.rarity = UiTheme.DANGER if i >= state.bag_size() else _GRAY
			ItemView.draw_cell(_cargo, area, item, i == picked, false)
			continue
		_cargo.draw_style_box(_blank, area)
		# 下一格正攒着的散料，攒满才算占一格。
		var part := state.chip_load - floorf(state.chip_load + 0.01)
		if i == keys.size() and part > 0.02:
			var side := area.size.y - 18.0
			_cargo.draw_texture_rect(Icons.icon("material:" + ("wood" if state.chips.get("wood", 0) >= state.chips.get("stone", 0) else "stone")), Rect2(area.get_center() - Vector2(side, side + 6.0) * 0.5, Vector2.ONE * side), false, Color(1, 1, 1, 0.4))
			_cargo.draw_rect(Rect2(area.position.x, area.end.y - 6, area.size.x * part, 6), UiTheme.ACCENT)
