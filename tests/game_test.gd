extends "res://tests/test_case.gd"
## 用模拟手指操作真正的游戏场景。运行时加 --fixed-fps 30，跑得比实际时间快很多。

const STICK := Vector2(320, 760)

var main: Main
## 游戏里过去了多少秒。
var clock := 0.0


func _start_game(show_title := false) -> void:
	if main != null:
		main.free()
	main = load("res://scenes/main.tscn").instantiate()
	main.save_path = TEST_SAVE
	main.show_title = show_title
	tree.root.add_child(main)
	await _until_ready()


func _stop_game() -> void:
	main.free()
	main = null


## 一局跑到这么多秒还没完，多半是卡住了。
const _HANG := 9600.0


func _frame() -> void:
	await tree.process_frame
	clock += tree.root.get_process_delta_time()
	if clock > _HANG and clock < _HANG + 1.0:
		# 机器人卡在哪个循环里，跑太久时说一声。
		print_stack()


func _seconds(duration: float) -> void:
	var end := clock + duration
	while clock < end:
		await _frame()


## 等黑屏切换结束。
func _until_ready() -> void:
	await _frame()
	await _frame()
	var end := clock + 8.0
	while main.switching and clock < end:
		await _frame()
	_check(not main.switching, "画面切换能结束")
	# 再等一帧，手指才重新归游戏管。
	await _frame()


## 跳到中期：树全点亮，住着铁皮小屋，车停在镇上，料堆是空的。
func _settle() -> void:
	var state := GameState.new()
	for id in Tech.CAR_PARTS:
		state.build.fitted[id] = true
	for id in Tech.NODES:
		state.build.lit[id] = true
	state.build.stage = CarBuild.Stage.HOME
	state.build.on_tech()
	for id: String in state.build.found.keys():
		var spot := state.build.suggest(id)
		state.build.place(id, spot.at, spot.turn, spot.storey)
	state.build.mounted["gun1"] = "turret"
	state.build.gun_levels["gun1"] = 1
	state.gain_weapon(Weapon.of(["sign_pole", "knife"]))
	state.car_health = state.build.durability()
	state.step = Quests.index_of("sample")
	state.foot = Vector3.INF
	state.car_pose = Transform3D(Basis.IDENTITY, WorldMap.origin(WorldMap.zone_index(0)))
	main._use_state(state)
	await _until_ready()


## 把车挪到一处停好，人坐在里面。
func _park_at(at: Vector3, yaw := 0.0) -> void:
	main.car.transform = Transform3D(Basis(Vector3.UP, yaw), at)
	main.state.car_pose = main.car.transform
	main.flow.state = GameFlow.State.IN_CAR
	main._park()
	main._sit_inside()
	main._arrive_here()
	main.battle.clear()
	await _seconds(0.2)


# ---- 手指 ----

func _press(finger: int, at: Vector2) -> void:
	var event := InputEventScreenTouch.new()
	event.index = finger
	event.position = at
	event.pressed = true
	main.controls._input(event)


func _lift(finger: int) -> void:
	var event := InputEventScreenTouch.new()
	event.index = finger
	main.controls._input(event)


func _drag(finger: int, at: Vector2, relative: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = finger
	event.position = at
	event.relative = relative
	main.controls._input(event)


## 点一下按钮；看不见时算失败。
func _tap(target: Control, finger := 5) -> void:
	if target == null or not target.is_visible_in_tree():
		_check(false, "按钮看得见：%s" % ("没有这个按钮" if target == null else str(target.get("text"))))
		return
	var box: Control = target.get_parent() if target is Label else target
	await _tap_at(box.get_global_rect().get_center(), finger)


func _tap_at(at: Vector2, finger := 5) -> void:
	_press(finger, at)
	await _frame()
	_lift(finger)
	await _until_ready()


func _menu(id: String) -> void:
	# 按钮要等状态变完才出来，机器慢的时候不止一帧。
	await _frame()
	var end := clock + 2.0
	while main.hud.button(id) == null and clock < end:
		await _frame()
	if main.hud.button(id) == null:
		_check(false, "找不到按钮 %s：%s，弹窗 %s，快捷栏第 %d 格，露出第 %d 排" % [id, GameFlow.State.keys()[main.flow.state], main.hud.is_dialog_open(),
			main.state.quick.find(main.state, "supply:" + id), main.hud.ui.explore.bar.row])
		return
	await _tap(main.hud.button(id))


func _dialog(index := 0) -> void:
	await _tap(main.hud.dialog_button(index))


func _close_dialogs() -> void:
	for i in 4:
		if not main.hud.is_dialog_open():
			return
		await _dialog()


## 推着摇杆朝世界里的一个方向走；零向量松手。
func _push_stick(direction: Vector3) -> void:
	if direction.length_squared() < 0.0001:
		_lift(0)
		return
	main.player._yaw = rad_to_deg(atan2(-direction.x, -direction.z))
	if not main.controls.is_stick_active():
		_press(0, STICK)
	_drag(0, STICK + Vector2(0, -TouchControls.STICK_RADIUS), Vector2.ZERO)


## 拆 prop 之前换上该拿的工具，没做出来就不换。
func _take_tool(prop: String) -> void:
	var wanted := main.state.tool_for(prop)
	if wanted != "":
		main._on_action("tool:" + wanted)


## 那样东西在另一排的话，点箭头翻过去。
## 快捷栏隔 0.15 秒才更新一次，刚换了武器或者刚病重时它会自己翻到那一排，先等它翻完再看。
func _reveal(key: String) -> void:
	var bar := main.hud.ui.explore.bar
	for i in 3:
		await _seconds(0.2)
		if bar.slot(main.state.quick.find(main.state, key)) != null:
			return
		await _tap(bar.flip_button())


## 放下工具，换回配着的武器。
func _take_weapon() -> void:
	if main.state.tool != "" and main.state.equipped >= 0:
		main._use_slot("weapon:%d" % main.state.equipped)


func _hold_attack(on: bool) -> void:
	if on and not main.hud.is_attacking():
		_press(1, main.hud.button("attack").get_global_rect().get_center())
	elif not on:
		_lift(1)


## 踩住或者松开油门 gas、刹车 brake。
func _hold_pedal(id: String, on: bool) -> void:
	var finger := 6 if id == "gas" else 7
	if on and not main.hud.is_held(id):
		_press(finger, main.hud.button(id).get_global_rect().get_center())
	elif not on:
		_lift(finger)


# ---- 改造和拼装 ----


## 在改造界面里翻到那一页，点一下那一格。
func _pick(key: String) -> void:
	var panel := main.hud.build_panel
	await _tap(panel.tab_button(BuildMode.tab_of(key)))
	var at := panel.item_at(key)
	_check(at != Vector2.INF, "改造界面里有 " + key)
	if at != Vector2.INF:
		await _tap_at(at)


## 在改造界面里选一项并执行，返回有没有成功按下。造出来的是要自己摆的，就摆在推荐的位置。
func _build_item(key: String) -> bool:
	var panel := main.hud.build_panel
	await _pick(key)
	if panel._offer == null or not panel._offer.can_act:
		return false
	if panel._offer.action != "摆放":
		await _tap(panel.button("action"))
	var kind := key.get_slice(":", 0)
	if kind in ["mount", "track", "facility"] and panel._offer != null and panel._offer.action == "摆放":
		return await _lay_down()
	return true


## 做一件设施，再从背包里拿出来，放在自动推荐的位置。
func _build_facility(id: String) -> bool:
	return await _build_item("facility:" + id)


## 点“摆放”，不挪位置就放下。放不下就取消，东西还在背包里。
func _lay_down() -> bool:
	var panel := main.hud.build_panel
	if not panel._offer.can_act:
		return false
	await _tap(panel.button("action"))
	var mode := main.build_mode
	var good := mode._site_problem() == "" if mode._siting != "" else mode._held_problem() == ""
	await _tap(panel.button("confirm" if good else "cancel"))
	return good and mode._siting == "" and not mode._placing


## 家里做好的设施：在成长页点“摆放”，转着看一圈，哪儿是绿框就放哪儿。
func _put_out(id: String) -> bool:
	var panel := main.hud.tech_panel
	await _menu("tree")
	await _tap(panel.tile(Homestead.ITEMS[id]["node"]))
	await _tap(panel.action_button())
	if panel.visible:
		await _tap(panel.close_button())
	if not main.placer.is_active():
		return false
	var first := main.player._yaw
	for i in 24:
		main.player._yaw = first + 15.0 * i
		main.player._pitch = -20.0 if i % 2 == 0 else -40.0
		await _frame()
		if not main.placer.is_active():
			return false
		if main.placer.why_not() == "":
			break
	await _tap(main.hud.build_panel.button("confirm" if main.placer.why_not() == "" else "cancel"))
	return main.state.build.homestead.placed.has(id)


## 这样设施摆在哪儿，还没摆就是推荐的地方。
func _station_at(id: String) -> Vector3:
	var placed := main.state.build.homestead.placed
	return placed[id].origin if placed.has(id) else Shop.at(id)


## 合成武器时点一件丢进炉子。
func _put(id: String) -> void:
	await _tap(main.hud.forge_panel.grid.button("part:" + id))


## 点一下合成，等结果出来，返回新的那把。
func _forge() -> Weapon:
	await _tap(main.hud.forge_panel.button("forge"))
	var end := clock + 3.0
	while main.forge.is_rolling() and clock < end:
		await _frame()
	return main.forge.weapon()


## 在焊接界面里拿起一件焊到推荐的位置。
func _attach(id: String) -> void:
	var panel := main.hud.workshop_panel
	await _tap(panel.grid.button("part:" + id))
	await _tap(panel.button("attach"))


## 按住 from 一路拖到 to 再松手。
func _swipe(from: Vector2, to: Vector2, finger := 3) -> void:
	_press(finger, from)
	await _frame()
	for i in 6:
		_drag(finger, from.lerp(to, (i + 1) / 6.0), (to - from) / 6.0)
		await _frame()
	_lift(finger)
	await _until_ready()


func _middle(label: Label) -> Vector2:
	return label.get_parent().get_global_rect().get_center()


# ---- 打首领 ----

## 上一帧站在哪里，连着几帧没挪动。
var _stood := Vector3.INF
var _wedged := 0


## 打首领这一帧怎么动。smart 是看见起手就躲，不然站着硬拼。
func _move(boss: Boss, smart: bool) -> void:
	var me := main.player.position
	var way := (boss.position - me) * Vector3(1, 0, 1)
	var gap := way.length() - boss.radius
	var gun := main.state.weapon().is_gun()
	way = way.normalized()
	if not boss.hunting or not main.battle.can_see(me + Vector3.UP, boss.chest()):
		# 还没照面，或者隔着东西，绕过去。
		var path := main.world.grid.path(me, boss.position)
		var next := path[mini(2, path.size() - 1)] if not path.is_empty() else Vector2(boss.position.x, boss.position.z)
		_hold_attack(false)
		_push_stick(Vector3(next.x - me.x, 0, next.y - me.z))
		return
	if smart and boss.kind == "croaker" and boss._windup == "spit" and boss._fresh:
		# 喉囊鼓起来的时候赶紧打。
		_hold_attack(true)
		_push_stick(Vector3.ZERO)
		return
	if smart and boss._windup != "" and boss.stunned <= 0.0 or smart and boss._rush_left > 0.0:
		_dodge(boss, way, gap)
		return
	if smart and boss.kind == "captain" and boss.stunned <= 0.0 and gap < 4.0:
		# 正面打不动，绕到盾后面去。
		var back := boss.position + boss.basis.z.normalized() * (boss.radius + 1.2)
		_hold_attack((-boss.basis.z).dot(way) > -0.2 and gap < 1.8)
		_push_stick((way.cross(Vector3.UP) * signf(way.cross(Vector3.UP).dot(back - me)) + way * 0.3) if back.distance_to(me) > 0.7 else Vector3.ZERO)
		return
	var reach := 9.0 if gun and boss.stunned <= 0.0 else main.state.weapon().reach() - 0.3
	_hold_attack(gap < reach + 0.4)
	if smart and boss.kind == "alpha" and boss.hunting and boss.stunned <= 0.0 and gap > 2.0:
		# 背后留一棵树，等它扑过来。
		var tree := _tree_near(me)
		var stand := tree + (boss.position - tree).normalized() * 1.7
		_push_stick((stand - me) * Vector3(1, 0, 1) if stand.distance_to(me) > 0.5 else Vector3.ZERO)
		return
	# 被地上的东西卡住脚，先退半步换个方向再过去。
	_wedged = _wedged + 1 if gap > reach and me.distance_to(_stood) < 0.02 else maxi(0, _wedged - 1)
	_stood = me
	if _wedged > 20:
		_wedged = 40 if _wedged == 21 else _wedged - 2
		_push_stick(-way.rotated(Vector3.UP, 0.6))
		return
	_push_stick(_way_back(way) if gap > reach else Vector3.ZERO)


## 往 back 这边走；那边顶着东西就从旁边绕，免得贴着墙、树干走不动。
func _way_back(back: Vector3) -> Vector3:
	var me := main.player.position
	for turn: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.4, -1.4]:
		var way := back.rotated(Vector3.UP, turn)
		if main.world.grid.is_free(me + way * 0.8) and main.world.grid.is_free(me + way * 1.6):
			return way
	return back


func _tree_near(at: Vector3) -> Vector3:
	var best := at
	var nearest := INF
	for spot in main.world.standing_spots():
		if spot.prop in ["tree", "pine", "birch"] and spot.position.distance_to(at) < nearest:
			nearest = spot.position.distance_to(at)
			best = spot.position
	return best


func _dodge(boss: Boss, way: Vector3, gap: float) -> void:
	_hold_attack(false)
	var side := way.cross(Vector3.UP)
	match boss._windup if boss._windup != "" else boss._rush_move:
		"hop":
			_push_stick(side)
		"pounce", "charge", "dash":
			_push_stick(side if boss._windup_left < 0.27 else Vector3.ZERO)
		"spit", "throw":
			_push_stick(side)
		"howl", "rip", "shove":
			_hold_attack(gap < main.state.weapon().reach())
			_push_stick(way if gap > main.state.weapon().reach() - 0.3 else Vector3.ZERO)
		_:
			# 退到够不着就行，跑太远了赶不回来打破绽。
			_push_stick(_way_back(-way) if gap < 4.4 else Vector3.ZERO)
