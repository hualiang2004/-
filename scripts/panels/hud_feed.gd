class_name HudFeed
extends RefCounted
## 每帧把游戏里的情况喂给 Hud：该显示哪些按钮、目标在哪、准星对着什么。只读 Main，不改任何状态。
## 想改 HUD 上出现什么字、什么时候出现，改这里；样子在 scenes/ui。

## 丧尸离身子多近算贴上来了，米。
const _CLOSE := 2.5

var _main: Main
var _status_left := 0.0


func _init(main: Main) -> void:
	_main = main


## now 是马上刷新数字，不等那 0.15 秒。
func refresh(now := false) -> void:
	_main.hud.boss_feel.follow(_main.battle, _main.get_viewport().get_camera_3d())
	_main.hud.show_foes(_main.get_viewport().get_camera_3d(), _main.battle.foes if _main.battle.visible else ([] as Array[Zombie]))
	_status_left -= _main.get_process_delta_time()
	if _status_left <= 0.0 or now:
		# 数字不用每帧都算。
		_status_left = 0.15
		_main.hud.show_status(_main.state, _main.stats.summary() if Playtest.is_on() else "")
	_main.hud.set_camp("" if not _main.state.build.is_home() or not _main.state.build.has_camp() or not _main._can_camp() else ("收营地" if _main.car.camp.is_out() else "展开营地"))
	_main.hud.set_objective(Quests.step(_main.state)["text"], Quests.side_text(_main.state))
	_main.hud.set_marker(null, null, 0.0)
	var goal: Variant = _main._target_position()
	_main.hud.set_goal_distance(-1.0 if goal == null else _main._flat_distance(goal, _main._focus()))
	match _main.flow.state:
		GameFlow.State.IN_CAR:
			_main.hud.show_cabin(_main._use_text(), _main._ladder_text(1), _main._ladder_text(-1))
		GameFlow.State.CRUISING:
			_show_route()
			_main.hud.show_ride(false, ["park", "停车"], ["drive", "自己开"],
				{"up": _main._ladder_text(1), "down": _main._ladder_text(-1), "use": _main._use_text()})
		GameFlow.State.DRIVING:
			if _main.driver.is_auto():
				_show_route()
				_main.hud.show_ride(false, ["exit", "停下来"], ["manual", "自己开"], {})
			else:
				_show_goal()
				_main.hud.show_ride(true, ["exit", "停车下来"], ["park", "车内管理"] if _main.state.build.is_home() else ["", ""],
					{"auto": "自动巡航" if _main.state.pin != Vector3.INF else ""})
		GameFlow.State.EXPLORING when _main.placer.is_active():
			_main.hud.show_siting("kit:home:" + _main.placer.id)
		GameFlow.State.EXPLORING:
			_show_walk()
		GameFlow.State.GUNNING:
			_main.hud.show_walk("离开炮台", "", 0.0, false, _main.gunner.slot)
			_main.hud.show_skills([])
			_main.hud.set_way_back(0.0, -1.0)
			_main.hud.set_cross(_main.gunner.slot != "", _main.gunner.slot != "" and _main.gunner.aimed_at() != null)


## 自动巡航：走了几成，还剩多远。
func _show_route() -> void:
	var left := _main.driver.route_left()
	_main.hud.set_route(clampf(1.0 - left / _main._route_total, 0.0, 1.0), UiData.Poi.PLACE,
		WorldMap.title(WorldMap.index_at(_main.state.pin)) if _main.state.pin != Vector3.INF else "目的地", left, _main.driver.speed)


## 自己开车时，显示标记的地方或者任务目标有多远。
func _show_goal() -> void:
	var errand: Variant = _main.state.jobs.target()
	var target: Variant = _main.state.pin if _main.state.pin != Vector3.INF else errand if errand != null else _main._target_position()
	if target == null:
		_main.hud.set_route(-1.0, UiData.Poi.NONE, "", 0.0, _main.driver.speed)
		return
	var away := _main._flat_distance(target, _main.car.position)
	_main.hud.set_route(-1.0, UiData.Poi.PLACE, "标记" if _main.state.pin != Vector3.INF else "目标", away, _main.driver.speed)
	_main.hud.set_marker(_main.get_viewport().get_camera_3d(), target, away)


## 手上该换成哪一件，按快捷栏的编号写，不用换是空的。prop 是身边要拆的东西。
## 拿着工具时丧尸贴到身边，先换回武器；还没有武器就算了，工具比拳头强。
func _wanted(prop: String) -> String:
	var state := _main.state
	if state.tool != "" and not state.own_weapon().is_empty() and not _main.player.is_high():
		var foe := _main.battle.nearest(_main.player.position, _CLOSE, true)
		if foe != null and foe.hunting:
			return "weapon:%d" % state.equipped
	var tool := state.tool_for(prop) if prop != "" else ""
	return "tool:" + tool if tool != "" else ""


## 准星落在攻击键会打到或砸到的东西上；没有目标就不显示，免得挡着人。
func _show_walk() -> void:
	var camera := _main.get_viewport().get_camera_3d()
	var near := _main._target_spot()
	var foe := _main.battle.locked_target()
	var title := ""
	var ratio := 0.0
	var aim: Variant = null
	if near >= 0:
		var spot := _main.world.spot(near)
		title = _verb(spot.prop) + Props.ALL[spot.prop]["name"]
		ratio = _main.state.cut.get(near, 0.0)
		aim = spot.position + Vector3.UP * minf(1.0, Props.bounds(spot.prop).size.y * 0.6)
	if _main.wayside.prying >= 0:
		title = "撬箱子"
		ratio = _main.wayside.pried
	if foe != null:
		aim = foe.chest()
	var wanted := _wanted(_main.world.spot(near).prop if near >= 0 else "")
	_main.hud.show_walk(_main._context_text(), title, ratio, _main._near_car(), "", BagPanel.item_of(_main.state, wanted) if wanted != "" else null)
	_main.hud.show_skills(_skills())
	var seen: bool = aim != null and not camera.is_position_behind(aim)
	_main.hud.set_cross(seen, foe != null, camera.unproject_position(aim) if seen else null)
	var target: Variant = _main._target_position()
	var bearings := {}
	if _main._flat_distance(_main.player.position, Shop.at("bay")) > 30.0:
		bearings["home"] = _bearing(Shop.at("bay"))
	if target != null:
		bearings["goal"] = _bearing(target)
	var errand: Variant = _main.state.jobs.target()
	if errand != null:
		bearings["job"] = _bearing(errand)
	if _main.state.pin != Vector3.INF:
		bearings["pin"] = _bearing(_main.state.pin)
	if not _main.state.dropped.is_empty():
		bearings["bag"] = _bearing(Vector3(_main.state.dropped["at"][0], 0, _main.state.dropped["at"][1]))
	var has_car := _main.state.build.stage != CarBuild.Stage.PARTS
	_main.hud.set_way_back(_bearing(_main.car.position), _main.car.distance_to(_main.player.position) if has_car else -1.0, -rad_to_deg(_main.player.view_yaw()), bearings)
	_main.hud.set_marker(camera, target, 0.0 if target == null else _main._flat_distance(target, _main.player.position))


## 学会了的技能现在什么样。变成丧尸时一个都用不了，全收起来。
func _skills() -> Array[UiSkill]:
	var list: Array[UiSkill] = []
	var state := _main.state
	if state.is_zombie:
		return list
	for id: String in Skills.ALL:
		if not state.skills.knows(state, id):
			continue
		var info: Dictionary = Skills.ALL[id]
		var skill := UiSkill.make(id, info["name"])
		skill.left = state.skills.left(id)
		skill.wait = info["wait"]
		skill.usable = _main.skill_problem(id) == ""
		if info.has("seconds"):
			skill.running = state.skills.bracing
			skill.seconds = info["seconds"]
		if info.has("infection"):
			skill.note = "感染 +%d" % info["infection"]
		list.append(skill)
	return list


## 那里在镜头正前方的左边还是右边，单位是度，隔两度才变一次，免得一直重画。
func _bearing(at: Vector3) -> float:
	var way := (at - _main.player.position).rotated(Vector3.UP, -_main.player.view_yaw())
	return snappedf(rad_to_deg(atan2(way.x, -way.z)), 2.0)


static func _verb(prop: String) -> String:
	if prop in ["branches", "stones"]:
		return "捡"
	if prop in ["tree", "pine", "bush", "log_pile"]:
		return "砍"
	return "敲" if Props.VEINS.has(prop) or prop in ["ore", "bricks", "rubble"] else "拆"
