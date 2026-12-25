extends "res://tests/game_test.gd"
## 六个首领：机器人穿着建议等级的装备真打一场。会躲的能赢，站着硬拼的要吃亏；再查掉落、逃跑和存档。

const TIMES := Vector2(25.0, 240.0)

## 去打的时候该是什么样：武器、防具、体质和力量几级。
const _KIT := {
	"captain": ["spear", ["cloth_coat", "pot_helmet"], 1],
	"croaker": ["pistol", ["tire_vest", "pot_helmet"], 2],
	"alpha": ["hammer", ["tire_vest", "weld_mask"], 2],
	"oiler": ["shotgun", ["tin_plate", "weld_mask"], 3],
	"foreman": ["hammer", ["tin_plate", "riot_helmet"], 3],
}

var _dazes := 0
var _hurts := 0


func run() -> void:
	SaveFile.new(TEST_SAVE).erase()
	await _start_game()
	var only := OS.get_environment("BOSS")
	for id: String in Bosses.ALL:
		if not _KIT.has(id) or only != "" and id != only:
			continue
		where = Bosses.ALL[id]["name"] + "："
		await _test_boss(id)
	if only == "" or only == "rules":
		where = "破绽："
		await _test_openings()
		where = "打扰："
		await _test_no_blocking()
		where = "逃跑："
		await _test_run_away()
	_stop_game()


## 摆一个不会动的首领在跟前。
func _dummy(id: String) -> Boss:
	main.battle.clear()
	var boss := main.battle._spawn(id, main.player.position + Vector3(0, 0, 4.0)) as Boss
	boss.rotation.y = 0.0
	return boss


## 盾挡正面、气罐在背后、吐酸前打得断、电棍麻不倒、炮台打得轻。朝 -Z 站着，从前面打来的方向就是 +Z。
func _test_openings() -> void:
	await _settle()
	await _menu("exit")
	var front := Vector3(0, 0, 3.0)
	var captain := _dummy("captain")
	_check(captain.take(100.0, front, false, true) < 20.0 and captain.take(100.0, -front, false, true) == 100.0, "队长正面打不动，背后打得动")
	_check(captain.take(100.0, -front, false, false) < 50.0, "炮台帮得上忙，但代替不了人")
	captain.daze(5.0)
	_check(captain.stunned <= 0.0, "电棍麻不倒首领")
	captain._crash()
	_check(captain.is_weak() and captain.take(100.0, front, false, true) > 100.0, "撞晕以后正面也打得动，还更疼")
	var zero := _dummy("zero")
	_check(zero.take(100.0, -front, false, true) > zero.take(100.0, front, false, true), "零号背后的气罐最怕打")
	var croaker := _dummy("croaker")
	croaker._begin("spit", main.player.position, false)
	croaker.take(10.0, front, false, false)
	croaker.take(Bosses.CHOKE + 1.0, front, false, true)
	_check(croaker.is_weak() and croaker._windup == "", "喉囊鼓起来的时候打中，酸就吐不出来")
	main.battle.clear()


## 打首领的时候不弹感染的选择，打完再弹；它挡住镜头时变稀，让开了又变回来。
func _test_no_blocking() -> void:
	await _settle()
	await _menu("exit")
	var state := main.state
	state.supplies["serum"] = 1
	main.player.teleport(main.player.position, 0.0, -8.0)
	var boss := _dummy("zero")
	state.hurt(1.0, 100.0)
	await _hold_boss(boss, Vector3(0, 0, 2.5))
	_check(boss._solid < 0.5, "首领挡在镜头和人中间时变稀：%.2f" % boss._solid)
	await _hold_boss(boss, Vector3(0, 0, -5.0))
	_check(boss._solid == 1.0, "到了人前面就变回来")
	_check(state.must_choose() and not main.hud.is_dialog_open(), "首领盯着人的时候不弹感染的选择")
	main.battle.clear()
	await _seconds(0.2)
	_check(main.hud.is_dialog_open(), "打完了再弹")
	await _dialog()
	_check(state.infection == 0.0, "打了血清")


## 让首领盯着人，站在离人 way 的地方不动一会儿。
func _hold_boss(boss: Boss, way: Vector3) -> void:
	for i in 30:
		boss.hunting = true
		boss._drop_move()
		boss._rest = 5.0
		boss.position = main.player.position + way
		main.state.health = main.state.max_health()
		await _frame()


## 跑出地盘就不追了，走回去血回满；夜里也守在原地，不混进尸潮。
func _test_run_away() -> void:
	await _settle()
	var home := Bosses.place("alpha")
	await _park_at(WorldMap.nearest_on_road(home, WorldMap.index_at(home)) + Vector3(45, 0, 0))
	main.state.build.mounted.clear()
	await _menu("exit")
	main.player.teleport(main.world.grid.way_out(home + Vector3(0, 0, -20)) + Vector3.UP * 0.05, 0.0, 0.0)
	await _seconds(1.0)
	var boss := _boss("alpha")
	boss.health = 500.0
	boss.alert()
	main.state.clock.hour = 22.0
	var end := clock + 60.0
	while clock < end and is_instance_valid(boss) and (boss.hunting or boss.health < boss.max_health):
		main.state.health = main.state.max_health()
		# 站在它够不着的远处。
		main.player.teleport(home + Vector3(0, 0.05, -Bosses.LEASH - 6.0), 0.0, 0.0)
		await _frame()
	_check(is_instance_valid(boss) and not boss.raider and boss._flat(home) < 3.0 and boss.health == boss.max_health, "追不上就回去，血回满")
	main.battle.clear()


func _test_boss(id: String) -> void:
	# 站着硬拼。
	var dumb: Array = await _fight(id, false)
	print("%s 硬拼：%s，%.0f 秒，挨 %d 下，晕 %d 次，首领剩 %d" % ([where] + dumb))
	var smart: Array = await _fight(id, true)
	print("%s 会躲：%s，%.0f 秒，挨 %d 下，晕 %d 次，首领剩 %d" % ([where] + smart))
	_check(smart[0] == "赢", "会躲的打得赢")
	_check(smart[0] != "赢" or smart[1] > TIMES.x and smart[1] < TIMES.y, "一场 %d 秒" % smart[1])
	# 躲的人打得久，按每分钟挨几下比才公平。
	_check(smart[2] / smart[1] < dumb[2] / dumb[1], "躲开比硬拼少挨打")
	if smart[0] != "赢":
		return
	var state := main.state
	_check(state.felled.has(id) and state.met.has(id), "记着打赢过")
	_check(state.gems.get(Bosses.ALL[id]["leaves"]["gem"], 0) == 1, "给了特殊晶体")
	await _seconds(2.0)
	_check(not main.battle.foes.any(func(foe: Zombie) -> bool: return foe.kind == id), "打完不再来")


func _boss(id: String) -> Boss:
	for foe in main.battle.foes:
		if foe.kind == id:
			return foe as Boss
	return null


## 打一场，返回 [结果, 几秒, 挨了几下, 首领晕了几次, 首领剩几成血]。
func _fight(id: String, smart: bool) -> Array:
	await _settle()
	var state := main.state
	var kit: Array = _KIT[id]
	state.weapons.clear()
	state.gain_weapon(Gear.sample(kit[0]))
	state.supplies["ammo"] = 200
	state.supplies["medkit"] = 3
	for piece: String in kit[1]:
		state.armor[piece] = 0
		Gear.wear(state, piece)
	state.hero.levels["body"] = kit[2]
	state.hero.levels["power"] = kit[2]
	state.health = state.max_health()
	state.clock.hour = 8.0
	for other: String in Bosses.ALL:
		if other != id:
			state.felled[other] = true
	var home := Bosses.place(id)
	# 车停在远处，不帮忙。
	var road := WorldMap.nearest_on_road(home, WorldMap.index_at(home))
	await _park_at(road + (road - home).normalized() * 0.0 + Vector3(45, 0, 0))
	state.build.mounted.clear()
	await _menu("exit")
	var side := (road - home).normalized() if road.distance_to(home) > 6.0 else Vector3.FORWARD
	main.player.teleport(main.world.grid.way_out(home + side * 22.0) + Vector3.UP * 0.05, 0.0, 0.0)
	await _seconds(1.0)
	var boss := _boss(id)
	_check(boss != null, "在地盘上等着")
	for foe: Zombie in main.battle.foes.duplicate():
		if foe != boss:
			main.battle._remove(foe)
	if boss == null:
		return ["没有", 0.0, 0, 0, 0]
	_dazes = 0
	_hurts = 0
	var start := clock
	var health := state.health
	var was_weak := false
	var result := "太久"
	while clock - start < 300.0:
		state.infection = 0.0
		if not is_instance_valid(boss) or not boss.alive:
			result = "赢"
			break
		if main.hud.is_dialog_open() or main.switching or not main.player.is_outside():
			result = "输"
			break
		_hurts += int(state.health < health - 3.0)
		health = state.health
		if state.health < 45.0 and state.supplies["medkit"] > 0:
			state.heal()
			health = state.health
		_dazes += int(boss.is_weak() and not was_weak)
		was_weak = boss.is_weak()
		_move(boss, smart)
		await _frame()
	var left := roundi(boss.health) if is_instance_valid(boss) and result != "赢" else 0
	_push_stick(Vector3.ZERO)
	_hold_attack(false)
	var seconds := clock - start
	await _until_ready()
	await _close_dialogs()
	return [result, seconds, _hurts, _dazes, left]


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
	if smart and boss.kind == "croaker" and boss._windup == "spit" and boss._again == 2:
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
	_push_stick(way if gap > reach else Vector3.ZERO)


## 往后退；背后顶着东西就从旁边绕，免得贴着墙白挨打。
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
		"pounce", "charge":
			_push_stick(side if boss._windup_left < 0.27 else Vector3.ZERO)
		"spit", "throw":
			_push_stick(side)
		"howl", "rip", "shove":
			_hold_attack(gap < main.state.weapon().reach())
			_push_stick(way if gap > main.state.weapon().reach() - 0.3 else Vector3.ZERO)
		_:
			_push_stick(_way_back(-way))
