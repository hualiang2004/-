class_name BagPanel
extends Control
## 背包界面，三页：身上背的、车上储物箱里的、人物属性和晶体。
## 点一件看说明，右边的按钮能用掉、丢掉、放进箱子、升级。直接改 GameState，改完发出 changed。

signal changed
signal closed
## 吃药、吃东西、打血清，交给外面处理。
signal use_pressed(id: String)
## 打开背包和后备箱对倒的弹窗。
signal transfer_pressed

enum Tab { BAG, STORAGE, HERO }

const TITLES: Array[String] = ["背包", "储物箱", "人物"]

const _BACK := Color(0.055, 0.075, 0.094, 0.88)
const _CARD := Color(1, 1, 1, 0.08)
const _DETAIL := 900.0
const _GAP := 24.0
const _GRID := TileGrid.WIDTH + 20.0
const _DIM := Color(0.75, 0.82, 0.88)
const _SUPPLY_NOTES: Dictionary[String, String] = {
	"food": "吃掉恢复 30 点饱食和一点生命。",
	"medkit": "包扎伤口，恢复生命。",
	"serum": "清掉全部感染，变成丧尸也能变回来。",
	"ammo": "枪和车顶炮台都要用。开枪自动消耗，在“改造”的补给页能做。",
}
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

var _ui := TouchUi.new()
var _tab := Tab.BAG
var _chosen := ""
## 离车够近，或者人在车里，才能动储物箱。
var _near_car := true
var _grid: TileGrid
var _tabs: Array[Label] = []
var _count: Label
var _empty: Label
var _icon: TextureRect
var _name: Label
var _note: Label
var _detail: Label
var _actions: Array[Label] = []
var _calls: Array[Callable] = []
var _hero: Label
var _close: Label
var _transfer: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	TouchUi.add_panel(self, Control.PRESET_FULL_RECT, Rect2(-300, 0, 600, 0), _BACK, 0).mouse_filter = Control.MOUSE_FILTER_IGNORE
	var body := Control.new()
	add_child(body)
	var width := _GRID + _GAP + _DETAIL
	TouchUi.anchor(body, Control.PRESET_CENTER_TOP, Rect2(-width * 0.5, 0, width, 1080))
	var corner := Control.PRESET_TOP_LEFT
	for i in TITLES.size():
		var tab := _ui.add_button(body, corner, Rect2(20 + i * 200, 30, 188, 92), _on_tab.bind(i), 40)
		tab.text = TITLES[i]
		_tabs.append(tab)
	_count = TouchUi.add_text(body, corner, Rect2(24, 136, _GRID, 40), 28)
	_count.modulate = _DIM
	_grid = TileGrid.new(_ui, body, 190)
	_empty = TouchUi.add_text(body, corner, Rect2(24, 240, _GRID - 40, 200), 34)

	var card := TouchUi.add_panel(body, corner, Rect2(_GRID + _GAP, 146, _DETAIL, 800), _CARD, 20)
	_icon = TouchUi.add_icon(card, Rect2(34, 34, 230, 230))
	_name = TouchUi.add_text(card, corner, Rect2(290, 40, _DETAIL - 320, 70), 50)
	_note = TouchUi.add_text(card, corner, Rect2(290, 118, _DETAIL - 320, 170), 30)
	_note.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_note.modulate = _DIM
	_detail = TouchUi.add_text(card, corner, Rect2(40, 296, _DETAIL - 80, 170), 32)
	_detail.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	for i in 3:
		_actions.append(_ui.add_button(card, corner, Rect2(40 + i * 278, 484, 262, 108), _press_action.bind(i), 36))
	_hero = TouchUi.add_text(card, corner, Rect2(40, 622, _DETAIL - 80, 160), 29)
	_hero.modulate = _DIM
	_close = _ui.add_button(body, corner, Rect2(width - 220, 30, 220, 92), closed.emit, 40)
	_close.text = "关闭"
	_transfer = _ui.add_button(body, corner, Rect2(width - 500, 30, 264, 92), transfer_pressed.emit, 36)
	_transfer.text = "和后备箱对倒"


func press_at(at: Vector2) -> bool:
	if not visible:
		return false
	_ui.press_at(at)
	return true


func open(new_state: GameState, tab: Tab, near_car: bool) -> void:
	state = new_state
	_near_car = near_car
	visible = true
	_transfer.get_parent().visible = near_car
	_on_tab(tab)


func close() -> void:
	visible = false


func tab_button(index: int) -> Label:
	return _tabs[index]


func action_button(index: int) -> Label:
	return _actions[index]


func close_button() -> Label:
	return _close


func transfer_button() -> Label:
	return _transfer


func grid() -> TileGrid:
	return _grid


# ---- 清单 ----

func _on_tab(index: int) -> void:
	_tab = index as Tab
	_grid.first_page()
	_chosen = ""
	refresh()


func refresh() -> void:
	var tiles: Array[TileGrid.Tile] = []
	match _tab:
		Tab.BAG:
			tiles = _bag_tiles()
			_count.text = "垃圾 %d / %d    部件 %d 件    武器 %d / %d" % [
				state.bag.size(), state.bag_size(), state.part_count(), state.weapons.size(), GameState.MAX_WEAPONS]
			_empty.text = "包里空空的。\n出去砸点东西回来。"
		Tab.STORAGE:
			tiles = _storage_tiles()
			_count.text = "后备箱垃圾 %d / %d    每种材料最多存 %d" % [state.factory.trunk_count(), state.build.trunk(), state.build.storage()]
		Tab.HERO:
			tiles = _hero_tiles()
			_count.text = "人物 %d 级    打丧尸掉晶体，越强的掉得越好" % state.hero_level()
	_empty.visible = tiles.is_empty()
	# 选中的用光了，就选第一件。
	if not tiles.any(func(tile: TileGrid.Tile) -> bool: return tile.key == _chosen):
		_chosen = tiles[0].key if not tiles.is_empty() else ""
	for i in _tabs.size():
		TouchUi.highlight(_tabs[i], i == _tab)
	_grid.show_tiles(tiles, _chosen)
	_show_detail()
	_show_hero()


func _bag_tiles() -> Array[TileGrid.Tile]:
	var tiles: Array[TileGrid.Tile] = []
	for i in state.weapons.size():
		var weapon := state.weapons[i]
		var tile := _tile("weapon:%d" % i, weapon.info()["name"], "手上" if i == state.equipped else ("炮台" if i == state.turret_weapon else ""))
		tile.icon = "part:" + weapon.main_part()
		tile.color = weapon.color()
		tiles.append(tile)
	for id in _SUPPLY_NOTES:
		if state.supplies[id] > 0:
			tiles.append(_tile("supply:" + id, Props.SUPPLIES[id], str(state.supplies[id])))
	var counts: Dictionary[String, int] = {}
	for prop in state.bag:
		counts[prop] = counts.get(prop, 0) + 1
	for prop in counts:
		tiles.append(_tile("junk:" + prop, Props.ALL[prop]["name"], "×%d" % counts[prop]))
	for id in Components.ALL:
		if state.parts.get(id, 0) > 0:
			tiles.append(_tile("part:" + id, Components.ALL[id]["name"], "×%d" % state.parts[id]))
	return tiles


func _storage_tiles() -> Array[TileGrid.Tile]:
	var tiles: Array[TileGrid.Tile] = []
	for material in Catalog.MATERIALS:
		var tile := _tile("material:" + material, Catalog.MATERIALS[material], str(state.build.materials[material]))
		tile.bright = state.build.materials[material] > 0
		tiles.append(tile)
	for prop in state.factory.trunk:
		tiles.append(_tile("junk:" + prop, Props.ALL[prop]["name"], "×%d" % state.factory.trunk[prop]))
	for id in state.build.found:
		if state.build.found[id] > 0:
			tiles.append(_tile("facility:" + id, Catalog.FACILITIES[id]["name"], "×%d" % state.build.found[id]))
	return tiles


func _hero_tiles() -> Array[TileGrid.Tile]:
	var tiles: Array[TileGrid.Tile] = []
	for stat in Hero.STATS:
		var tile := _tile("stat:" + stat, Hero.STATS[stat]["name"], "%d 级" % state.hero.levels[stat])
		tile.bright = state.hero.upgrade_problem(stat) == ""
		tiles.append(tile)
	# 学会了的防具和武器，点开就能做、能穿。
	for book: Dictionary in [Gear.ARMOR, Gear.WEAPONS]:
		for id: String in book:
			if not Gear.is_known(state, id):
				continue
			var card := Gear.card(state, id)
			var tile := _tile("gear:" + id, card["name"], "穿着" if id in state.worn.values() else ("有" if card["owned"] else ""))
			tile.icon = card["icon"]
			tile.bright = card["problem"] == "" or card["owned"]
			tiles.append(tile)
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
		refresh()
	return tile


# ---- 说明和按钮 ----

func _show_detail() -> void:
	_calls.clear()
	for label in _actions:
		TouchUi.set_button(label, "")
	_name.modulate = Color.WHITE
	_icon.texture = Icons.icon(_chosen) if _chosen != "" else null
	_name.text = ""
	_note.text = ""
	_detail.text = ""
	if _chosen == "":
		return
	var id := _chosen.get_slice(":", 1)
	match _chosen.get_slice(":", 0):
		"weapon":
			_show_weapon(int(id))
		"supply":
			_name.text = "%s  %d" % [Props.SUPPLIES[id], state.supplies[id]]
			_note.text = _SUPPLY_NOTES[id]
			if id != "ammo":
				_add_action("用一份", TouchButton.Look.PRIMARY, func() -> void:
					use_pressed.emit(id)
					_done())
		"junk":
			_show_junk(id)
		"part":
			_name.text = Components.ALL[id]["name"]
			_note.text = Components.describe(id)
			_detail.text = "丢进合成炉能做武器，也能焊到车上。\n焊到车上：" + Components.describe_on_car(id)
			if _near_car:
				_add_action("敲成材料", TouchButton.Look.NORMAL, func() -> void:
					Sounds.play("break", -8.0)
					state.crush_part(id)
					_done())
		"material":
			_name.text = "%s  %d / %d" % [Catalog.MATERIALS[id], state.build.materials[id], state.build.storage()]
			_note.text = _MATERIAL_NOTES[id]
			_detail.text = "家具和仓库越好，每种能存得越多。"
		"facility":
			_name.text = Catalog.FACILITIES[id]["name"]
			_note.text = Catalog.FACILITIES[id]["note"]
			_detail.text = "捡来的摆设，在车里点“装修”就能摆出来。"
		"stat":
			_show_stat(id)
		"crystal":
			_show_crystal(id)
		"gear":
			_show_gear(id)


func _show_gear(id: String) -> void:
	var card := Gear.card(state, id)
	_icon.texture = Icons.icon(card["icon"])
	_name.text = card["name"]
	_note.text = card["note"]
	var texts: Array[String] = []
	for stat: Array in card["stats"]:
		texts.append("%s %s%s" % [stat[0], stat[1], "" if stat[2] == 0 else "（%+d）" % roundi(stat[2]) if absf(stat[2]) >= 1.0 else ""])
	_detail.text = "%s\n要%s" % ["  ".join(texts), Catalog.describe(card["cost"])]
	if state.armor.has(id):
		var slot: String = card["group"]
		if state.worn.get(slot, "") == id:
			_add_action("脱下", TouchButton.Look.NORMAL, func() -> void:
				Gear.take_off(state, slot)
				_done())
		else:
			_add_action("穿上", TouchButton.Look.PRIMARY, func() -> void:
				Gear.wear(state, id)
				_done())
		var price := Gear.strengthen_cost(state, id)
		_detail.text = "%s\n%s" % ["  ".join(texts), "强化 %d 级，下一级要%s %d 颗" % [state.armor[id], Hero.CRYSTALS[price[0]]["name"], price[1]] if not price.is_empty() else "已经强化到顶"]
		_add_action("强化", TouchButton.Look.NORMAL, func() -> void:
			if Gear.strengthen(state, id):
				Sounds.play("win", -8.0)
				_done(), Gear.strengthen_problem(state, id) == "")
		return
	if card["problem"] != "":
		_note.text += "\n" + card["problem"]
	_add_action("做一件", TouchButton.Look.PRIMARY, func() -> void:
		if Gear.make(state, id):
			Sounds.play("weld", -6.0)
			_done(), card["problem"] == "")


func _show_weapon(index: int) -> void:
	var weapon := state.weapons[index]
	_icon.texture = Icons.icon("part:" + weapon.main_part())
	_name.text = weapon.full_title()
	_name.modulate = weapon.color()
	_note.text = weapon.perk_text() if not weapon.perks.is_empty() else str(weapon.info()["note"])
	_detail.text = weapon.summary()
	if index != state.equipped:
		_add_action("拿在手上", TouchButton.Look.PRIMARY, func() -> void:
			state.equipped = index
			_done())
	_add_action("拆成部件", TouchButton.Look.DANGER, func() -> void:
		Sounds.play("break", -6.0)
		state.scrap_weapon(index)
		_done())


func _show_junk(prop: String) -> void:
	_name.text = Props.ALL[prop]["name"]
	_note.text = "分解机能拆出：" + Catalog.describe(Props.ALL[prop]["cost"])
	if _tab == Tab.BAG:
		_detail.text = "背着走到车边会自动倒进后备箱。" if not _near_car or state.bag.is_empty() else "后备箱满了，等分解机腾地方。"
		_add_action("丢掉一件", TouchButton.Look.DANGER, func() -> void:
			state.drop_junk(prop)
			_done())
		return
	_detail.text = ("下一件就分解它。" if state.factory.urgent == prop else "在后备箱里排队等分解。") if _near_car else "离车太远，动不了后备箱。"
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
	_name.text = "%s  %d / %d 级" % [Hero.STATS[stat]["name"], level, Hero.MAX_LEVEL]
	_note.text = "现在：" + (hero.describe(stat) if level > 0 else "还没升过")
	var price := hero.cost(stat)
	if price.is_empty():
		_detail.text = "已经练到顶了。"
		return
	_note.text += "\n下一级：" + hero.describe(stat, level + 1)
	var problem := hero.upgrade_problem(stat)
	_detail.text = "升级要%s %d 颗，手上有 %d 颗。" % [Hero.CRYSTALS[price[0]]["name"], price[1], hero.crystals[price[0]]]
	_add_action("升级", TouchButton.Look.PRIMARY, func() -> void:
		if hero.upgrade(stat):
			Sounds.play("win", -8.0)
			_done(), problem == "")


func _show_crystal(tier: String) -> void:
	var hero := state.hero
	_name.text = "%s  %d" % [Hero.CRYSTALS[tier]["name"], hero.crystals[tier]]
	_name.modulate = Hero.CRYSTALS[tier]["color"]
	_note.text = "打死丧尸有机会掉。夜里、精英和大块头掉得更多更好。\n用来升人物属性，也能强化武器。"
	_detail.text = hero.merge_problem(tier)
	if tier != Hero.TIERS[-1]:
		var next: String = Hero.CRYSTALS[Hero.TIERS[Hero.TIERS.find(tier) + 1]]["name"]
		if _detail.text == "":
			_detail.text = "%d 颗能合成一颗%s。" % [Hero.MERGE, next]
		_add_action("合成" + next, TouchButton.Look.NORMAL, func() -> void:
			if hero.merge(tier):
				Sounds.play("weld", -8.0)
				_done(), hero.merge_problem(tier) == "")


func _show_hero() -> void:
	var weapon := state.weapon()
	_hero.text = "生命 %d / %d    饱食 %d    感染 %d\n手上：%s，近战 %d%s\n%s" % [
		ceili(state.health), roundi(state.max_health()), ceili(state.food), ceili(state.infection),
		weapon.full_title(), roundi(state.melee_damage()),
		"，枪每秒 %d" % roundi(weapon.gun_dps() * state.gun_power()) if weapon.is_gun() else "",
		"  ".join(Hero.TIERS.map(func(tier: String) -> String: return "%s %d" % [Hero.CRYSTALS[tier]["name"], state.hero.crystals[tier]]))]


func _add_action(text: String, look: TouchButton.Look, act: Callable, enabled := true) -> void:
	var label := _actions[_calls.size()]
	TouchUi.set_button(label, text)
	TouchUi.set_look(label, look, enabled)
	_calls.append(act)


func _press_action(index: int) -> void:
	if index < _calls.size():
		_calls[index].call()


func _done() -> void:
	refresh()
	changed.emit()
