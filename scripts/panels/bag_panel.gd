class_name BagPanel
extends Page
## 背包、装备和属性三页，照《旷野之息》的排法：左边一次只看一类，大格子左右翻页，顶上一排图标是分类；
## 右边站着人，左上方是穿戴的三格，脚边半透明的一条是选中那件的说明。最底下是快捷栏，把格子里的东西拖下来就放进去，拖出去就拿掉。
## 装备：武器、防具和特殊图纸全在一起，先是手上有的，再是会做的，最后是等级还不到的。做、拿、穿、强化、装炮台、镶晶体都在这一页。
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

enum Tab { BAG, STORAGE, HERO, GEAR }

## 背包里的分类，按翻页的先后。bulk 是背着的大件，一件占一格，空格子也画；car 是车上的储物箱。
const _KINDS: Array[Array] = [["tool", "工具", "build"], ["supply", "用品", "medkit"], ["part", "部件材料", "part"], ["kit", "摆设", "decorate"], ["bulk", "大件", "bag"], ["car", "车里", "car"]]
## 哪种编号的东西归哪一类。
const _KIND_OF: Dictionary[String, String] = {"tool": "tool", "weapon": "gear", "armor": "gear", "gear": "gear", "supply": "supply", "blood": "supply", "gem": "supply",
	"part": "part", "material": "part", "kit": "kit", "station": "kit"}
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
	"herb": "沼泽里到处长。三份加一点玻璃，能做一个急救包。",
	"glow_cap": "沼泽的菌林里才有。装进玻璃罐就是一盏不用电的灯。",
	"parts": "拆发动机和机器，或者用零件车床做。换车和装炮台最费零件。",
}

var state: GameState

var _tab := Tab.BAG
var _kind := "tool"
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
var _grid := PageGrid.new()
var _quick := Hotbar.new()
## 手指拎着的那样，跟着手指走。
var _ghost := Control.new()
var _ghost_item: UiItem
var _figure := HeroView.new()
var _slots := TouchArea.new()
## 右边：说明的底板、人、说明的字，从后往前。
var _stage_card := CardStage.new()
var card := _stage_card.card
var _chips: Dictionary[String, TouchButton] = {}
var _chip_row: HBoxContainer
## 装备页顶上那两行字：能做几件，下一级学会什么。
var _news := Control.new()
var _transfer: TouchButton
var _empty: Label
var _calls: Array[Callable] = []
## 说明卡上要摆的按钮，格式见 InfoCard.set_actions。
var _offers: Array = []


func _ready() -> void:
	super()
	closed.connect(func() -> void: _chosen = "")
	var row := _columns(24)
	var middle := _column(row, PageGrid.WIDE + PageGrid.PEEK, 0)
	_chip_row = _kind_row(_KINDS, _chips, _on_kind)
	middle.add_child(_chip_row)
	# 和分类那一排一样高，换页时格子不跳。
	_news.custom_minimum_size = Vector2(PageGrid.WIDE, 108)
	_news.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_news.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_news.draw.connect(_draw_news)
	middle.add_child(_news)
	middle.add_child(_space(18))
	middle.add_child(_grid)
	_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_grid.turned.connect(_on_page)
	_grid.overflowed.connect(func(way: int) -> void:
		if _tab == Tab.BAG and way > 0:
			_on_kind("car")
		elif _tab == Tab.STORAGE and way < 0:
			_on_kind("bulk", true))
	_empty = _text(_grid, 34, UiTheme.DIM)
	_empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var right := _column(row, 0, 0, true)
	right.add_child(_stage_card)
	_stage_card.stand(_figure)
	_figure.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	_figure.offset_left = -700
	_figure.offset_right = 60
	_figure.offset_top = -20
	_figure.offset_bottom = 40
	_stage_card.stand(_slots)
	_slots.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_slots.touched.connect(_press_slot)
	_slots.draw.connect(_draw_slots)
	_transfer = _button(_stage_card, "存进车里", Vector2(230, 84), 34)
	_transfer.position = Vector2(0, _SLOT.y + 24.0)
	_transfer.pressed.connect(transfer_pressed.emit)

	_build_bar(middle)
	card.action_pressed.connect(_press_action)
	card.choice_pressed.connect(func(index: int) -> void:
		Sounds.play("tap", -12.0)
		_gem = _gems_for(state.weapons[int(_chosen.get_slice(":", 1))])[index]
		refresh())


func open(new_state: GameState, tab: Tab, near_car: bool) -> void:
	state = new_state
	_near_car = near_car
	visible = true
	show_tab(tab)


## 背包分类里的“工具”“车里”，或者顶上的“装备”“属性”。人在后两页时，前两个都是回背包的那个分页。
func tab_button(index: int) -> TouchButton:
	if index == Tab.HERO or index == Tab.GEAR:
		return nav_button("hero" if index == Tab.HERO else "gear")
	if _tab == Tab.HERO or _tab == Tab.GEAR:
		return nav_button("bag")
	return _chips["car" if index == Tab.STORAGE else "tool"]


## 背包里按种类挑的那一排：tool、supply、bulk……
func kind_button(kind: String) -> TouchButton:
	return _chips[kind]


func action_button(index: int) -> TouchButton:
	return card.action(index)


func transfer_button() -> TouchButton:
	return _transfer


func grid() -> PageGrid:
	return _grid


# ---- 清单 ----

func show_tab(tab: Tab) -> void:
	_tab = tab
	_kind = {Tab.STORAGE: "car", Tab.HERO: "hero", Tab.GEAR: "gear"}.get(tab, "tool")
	if tab == Tab.BAG:
		# 空手进来时，先翻到有东西的那一类。
		var groups := _bag_groups()
		var filled := groups.filter(func(group: Array) -> bool: return not group[1].is_empty())
		_kind = filled[0][0] if not filled.is_empty() else "tool"
	_reset()
	if tab == Tab.GEAR and not state.own_weapon().is_empty():
		# 先看手上那把，别的都拿它来比。
		_chosen = "weapon:%d" % state.equipped
		refresh()


func _on_kind(kind: String, last := false) -> void:
	_tab = Tab.STORAGE if kind == "car" else Tab.BAG
	_kind = kind
	_reset(last)


func _reset(last := false) -> void:
	_chosen = ""
	_fitting = false
	_picking = ""
	refresh()
	_grid.open_kind(_kind, last)


## 手指翻页翻到了另一类。
func _on_page(kind: String) -> void:
	if _tab == Tab.BAG and kind != _kind:
		_kind = kind
		_chosen = ""
		_fitting = false
		_picking = ""
		refresh()
	else:
		_name_chips()


func refresh() -> void:
	state.quick.refresh(state)
	show_nav({Tab.HERO: "hero", Tab.GEAR: "gear"}.get(_tab, "bag"))
	show_life(state)
	show_marks(state)
	var groups: Array = []
	match _tab:
		Tab.BAG:
			groups = _bag_groups()
			_empty.text = {"tool": "还没有工具。\n在“成长”的工坊页里做。", "kit": "没有等着摆的东西。\n在“成长”和“改造”里做。"}.get(_kind, "这一类还没有。")
			show_stock([])
		Tab.STORAGE:
			groups = [["car", _storage_tiles(), 0]]
			show_stock([])
		Tab.HERO:
			groups = [["hero", _hero_tiles(), 0]]
			show_stock([])
		Tab.GEAR:
			groups = [["gear", _gear_tiles(), 0]]
			var progress := state.hero_progress()
			show_rank("已经满级" if progress.y == 0 else "%d / %d 经验" % [progress.x, progress.y], 1.0 if progress.y == 0 else float(progress.x) / progress.y, UiTheme.XP)
	var tiles: Array = []
	var room := 0
	for group: Array in groups:
		if _tab != Tab.BAG or group[0] == _kind:
			tiles = group[1]
			room = group[2]
	_empty.visible = tiles.is_empty() and room == 0
	# 选中的用光了，就选这一类的第一件。
	if not groups.any(func(group: Array) -> bool: return group[1].any(func(tile: TileGrid.Tile) -> bool: return tile.key == _chosen)):
		_chosen = tiles[0].key if not tiles.is_empty() else ""
	_chip_row.visible = _tab in [Tab.BAG, Tab.STORAGE]
	_news.visible = _tab == Tab.GEAR
	_news.queue_redraw()
	_transfer.visible = _near_car and _kind in ["bulk", "car"]
	_quick.visible = _tab != Tab.HERO
	_grid.titled = _tab != Tab.BAG
	_grid.more_before = _tab == Tab.STORAGE
	_grid.more_after = _tab == Tab.BAG
	_grid.show_groups(groups, _chosen)
	_name_chips()
	_figure.show_state(state)
	_slots.queue_redraw()
	_show_bar()
	_show_detail()


## 亮着的那类上面写名字，后面跟着第几页，或者装了多少。
func _name_chips() -> void:
	for row: Array in _KINDS:
		var chip := _chips[row[0]]
		chip.active = row[0] == _kind
		chip.text = row[1]
		if row[0] == "bulk":
			chip.text += " %d/%d" % [state.bag_used(), state.bag_size()]
		elif row[0] == "car":
			chip.text += " %d/%d" % [state.factory.trunk_count(), state.build.trunk()]
		elif chip.active:
			chip.text += _grid.page_note()
	_chips["kit"].badge = "!" if not state.build.packed().is_empty() else ""


## 背包里的东西分好类，每一项是 [类, 格子, 装得下几个]。
func _bag_groups() -> Array:
	var tiles := _bag_tiles()
	var groups: Array = []
	for row: Array in _KINDS:
		if row[0] != "car" and row[0] != "bulk":
			groups.append([row[0], tiles.filter(func(tile: TileGrid.Tile) -> bool: return _KIND_OF[tile.key.get_slice(":", 0)] == row[0]), 0])
	var bulk: Array[TileGrid.Tile] = []
	for key in _bulk_keys():
		var tile := _tile(key, "", "")
		tile.icon = key.get_slice("#", 0)
		if bulk.size() >= state.bag_size():
			tile.color = UiTheme.DANGER
		bulk.append(tile)
	groups.append(["bulk", bulk, maxi(state.bag_size(), bulk.size())])
	return groups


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


## 武器和防具排在一起：手上有的，会做的，等级还不到的。后两种按学会的先后，武器防具混着排；最后是首领的图纸。
func _gear_tiles() -> Array[TileGrid.Tile]:
	var tiles: Array[TileGrid.Tile] = []
	for i in state.weapons.size():
		var weapon := state.weapons[i]
		var tile := _tile("weapon:%d" % i, weapon.info()["name"], "")
		tile.badge = str(roundi(weapon.gun_dps() if weapon.is_gun() else weapon.melee_damage()))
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
	var ready: Array[TileGrid.Tile] = []
	var short: Array[TileGrid.Tile] = []
	var later: Array[TileGrid.Tile] = []
	for level in range(1, Hero.LEVELS.size() + 1):
		for id in Gear.learns(level):
			_sort_recipe(id, ready, short, later)
	for id in Gear.PLANS:
		_sort_recipe(id, ready, short, later)
	return tiles + ready + short + later


## 一张配方放进哪一堆，已经有了的不放。
func _sort_recipe(id: String, ready: Array[TileGrid.Tile], short: Array[TileGrid.Tile], later: Array[TileGrid.Tile]) -> void:
	var info := Gear.card(state, id)
	if info["owned"]:
		return
	var tile := _tile(("armor:" if Gear.ARMOR.has(id) else "gear:") + id, info["name"], "")
	tile.picture = Portraits.thing("armor:" + id) if Gear.ARMOR.has(id) else Portraits.of(Gear.sample(id))
	tile.bright = info["known"]
	if not info["known"] and Gear.PLANS.has(id):
		# 没找到的图纸不说是什么。
		tile.title = "特殊图纸"
		tile.picture = null
		tile.glyph = "lock"
	elif not info["known"]:
		tile.tag = "%d 级" % info["level"]
	elif info["problem"] == "":
		tile.tag = "可做"
		tile.hot = true
	(later if not info["known"] else (ready if info["problem"] == "" else short)).append(tile)


## 有没有新的能做，菜单上亮小菱形。以前学会却一直没做的武器不算，不然会一直亮着。
static func gear_news(of: GameState) -> bool:
	var level := of.hero_level()
	return _recipes().any(func(id: String) -> bool:
		return (not Gear.WEAPONS.has(id) or Gear.level_of(id) == level) and _is_makeable(id, of))


static func _recipes() -> Array:
	return Gear.WEAPONS.keys() + Gear.ARMOR.keys() + Gear.PLANS.keys()


static func _is_makeable(id: String, of: GameState) -> bool:
	var owned := of.armor.has(id) or of.weapons.any(func(weapon: Weapon) -> bool: return weapon.plan == id if Gear.PLANS.has(id) else weapon.kind() == id)
	return not owned and Gear.problem(of, id) == ""


func _draw_news() -> void:
	if state == null:
		return
	var count := _recipes().filter(_is_makeable.bind(state)).size()
	UiTheme.draw_text(_news, Vector2(0, 44), "现在能做 %d 件" % count if count > 0 else "武器和防具", 38, UiTheme.ACCENT if count > 0 else UiTheme.TEXT)
	var level := state.hero_level()
	var next := ""
	for step in range(level + 1, Hero.LEVELS.size() + 1):
		var news := Skills.learns(step) + Array(Gear.learns(step).map(Gear.name_of), TYPE_STRING, "", null)
		if not news.is_empty():
			next = "人物 %d 级学会：%s" % [step, "、".join(news)]
			break
	UiTheme.draw_text(_news, Vector2(0, 88), next if next != "" else "全都学会了", 28, UiTheme.DIM)
	_news.draw_rect(Rect2(0, _news.size.y - 2.0, _news.size.x, 2.0), Color(UiTheme.LINE, 0.28))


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
	# 同一种大件背了好几件，后面的编号带 #。
	var id := _chosen.get_slice(":", 1).get_slice("#", 0)
	var picture := Icons.icon(_chosen.get_slice("#", 0))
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
		"armor", "gear":
			var before := state.weapons.size()
			_calls = GearCard.fill(card, state, id, func() -> void:
				var made := state.weapons.size() > before
				if made:
					_chosen = "weapon:%d" % before
				_done()
				if made or _chosen.begins_with("armor:"):
					_grid.reveal(_chosen))
			_stage_card.refit(true)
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
			card.show_text("做武器和防具、升级车辆时会用到。\n焊到车上：" + Components.describe_on_car(id))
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
	_stage_card.refit(_chosen != "")


func _show_weapon(index: int) -> void:
	var weapon := state.weapons[index]
	GearCard.show_weapon(card, weapon, state.own_weapon())
	var price := weapon.upgrade_cost()
	GearCard.show_price(card, state, price, weapon.level, weapon.upgrade_materials())
	if index != state.equipped or state.tool != "":
		_add_action("拿在手上", TouchButton.Look.PRIMARY, func() -> void:
			if not state.take_up(index):
				# 格子都是自己排的，让玩家挑一格换。
				_picking = _chosen
			_done())
	else:
		# 占住第一个键的位置，免得连点两下“拿在手上”就按到后面的键。
		_add_action("正拿在手上", TouchButton.Look.NORMAL, Callable(), false)
	if not price.is_empty():
		_add_action("强化", TouchButton.Look.NORMAL, func() -> void:
			var better := state.strengthen(index)
			Sounds.play("win" if better else "weld", -6.0)
			_done()
			if better:
				card.show_text("运气爆了，品质升到%s！" % Weapon.QUALITIES[weapon.quality]["name"], UiTheme.GOOD), state.strengthen_problem(index) == "")
	if weapon.is_gun() and _near_car and not state.build.slots_with("turret").is_empty():
		_add_action("从炮台取下" if index == state.turret_weapon else "装到炮台", TouchButton.Look.NORMAL, func() -> void:
			state.turret_weapon = -1 if index == state.turret_weapon else index
			Sounds.play("clank", -6.0)
			_done())
	if not _gems_for(weapon).is_empty():
		_add_action("镶晶体" if weapon.gem == "" else "换晶体", TouchButton.Look.NORMAL, func() -> void:
			_fitting = true
			_gem = ""
			refresh())
	_offer_quick()
	_add_action("拆成部件", TouchButton.Look.DANGER, func() -> void:
		Sounds.play("break", -6.0)
		state.scrap_weapon(index)
		_done())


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
		_go_gear("weapon:%d" % state.equipped)
		_set_gem(state.equipped, gem), problem == "")


## 翻到装备页，选中其中一件。
func _go_gear(key: String) -> void:
	if _tab != Tab.GEAR:
		show_tab(Tab.GEAR)
	_chosen = key
	_fitting = false
	refresh()
	_grid.reveal(key)


## 镶上去，回到那把武器的说明。换下来的那颗自己回背包。
func _set_gem(index: int, gem: String) -> void:
	if Bosses.fit(state, index, gem):
		Sounds.play("weld", -6.0)
	_fitting = false
	_done()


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

func _build_bar(column: VBoxContainer) -> void:
	# 和上面的格子左右对齐。
	_quick.span = PageGrid.WIDE
	_quick.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	column.add_child(_quick)
	_quick.draggable = true
	_quick.tail.hide()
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
	body.add_child(_ghost)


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
	elif key.begins_with("weapon:"):
		_go_gear(key)
	elif key != "":
		_tab = Tab.BAG
		_kind = _KIND_OF[key.get_slice(":", 0)]
		_fitting = false
		_chosen = key
		refresh()
		_grid.reveal(key)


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


# ---- 右边 ----

## 人左上方的三格从左到右是头、身体、手上，点一下就去装备页看那一件。
const _SLOT := Vector2(112, 112)
const _SLOT_GAP := 14.0


func _slot_area(index: int) -> Rect2:
	return Rect2(Vector2(index * (_SLOT.x + _SLOT_GAP), 0), _SLOT)


func _press_slot(at: Vector2) -> void:
	var where := _slots.get_global_transform().affine_inverse() * at
	for i in 3:
		if _slot_area(i).has_point(where):
			var worn: String = state.worn.get(Gear.SLOTS.keys()[i], "") if i < Gear.SLOTS.size() else ""
			var hand := i == Gear.SLOTS.size() and not state.own_weapon().is_empty()
			Sounds.play("tap", -12.0)
			if hand or worn != "":
				_go_gear("weapon:%d" % state.equipped if hand else "armor:" + worn)
			elif _tab != Tab.GEAR:
				show_tab(Tab.GEAR)


func _draw_slots() -> void:
	if state == null:
		return
	for i in Gear.SLOTS.size():
		var slot: String = Gear.SLOTS.keys()[i]
		var id: String = state.worn.get(slot, "")
		var item := UiItem.make(slot, "")
		item.glyph = "helmet" if slot == "head" else "vest"
		item.enabled = id != ""
		if id != "":
			item.icon = Portraits.thing("armor:" + id)
			item.rarity = _GRAY
			item.badge = "+%d" % state.armor[id] if state.armor[id] > 0 else ""
			item.held = true
		ItemView.draw_cell(_slots, _slot_area(i), item, false, false)
	var weapon := state.own_weapon()
	var hand := UiItem.make("hand", "")
	hand.icon = Portraits.of(weapon)
	hand.glyph = "hand"
	hand.enabled = not weapon.is_empty()
	hand.held = hand.enabled
	hand.rarity = weapon.color()
	ItemView.draw_cell(_slots, _slot_area(Gear.SLOTS.size()), hand, false, false)


# ---- 背着的大件 ----

## 每一格是什么：大件一件一格，散木头、散石头攒满一堆占一格。同样的从第二件起后面加 #。
func _bulk_keys() -> Array[String]:
	var keys: Array[String] = []
	for prop in state.bag:
		keys.append("junk:" + prop)
	for pile in state.cargo().slice(state.bag.size()):
		keys.append("material:" + ("wood#" if pile == "log_pile" else "stone#"))
	for i in keys.size():
		if keys.find(keys[i]) < i:
			keys[i] += "#%d" % i
	return keys


## 翻到背着的那一样，返回它在屏幕上的位置，没背着是 Vector2.INF，测试用。
func cargo_point(key: String) -> Vector2:
	return _grid.reveal(key)
