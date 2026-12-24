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

## 地图上还没给它们定位置的，先在这里打。
const _ARENA := {
	"captain": Vector3(2.0, 0, 186.0), "croaker": Vector3(133.0, 0, -588.0), "oiler": Vector3(133.0, 0, -588.0), "foreman": Vector3(133.0, 0, -588.0),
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
	_stop_game()


func _test_boss(id: String) -> void:
	# 站着硬拼。
	var dumb: Array = await _fight(id, false)
	print("%s 硬拼：%s，%.0f 秒，挨 %d 下，晕 %d 次，首领剩 %d" % ([where] + dumb))
	var smart: Array = await _fight(id, true)
	print("%s 会躲：%s，%.0f 秒，挨 %d 下，晕 %d 次，首领剩 %d" % ([where] + smart))
	_check(smart[0] == "赢", "会躲的打得赢")
	_check(smart[0] != "赢" or smart[1] > TIMES.x and smart[1] < TIMES.y, "一场 %d 秒" % smart[1])
	_check(smart[2] < dumb[2] or dumb[0] != "赢", "躲开比硬拼少挨打")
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
	var fixed: bool = Bosses.ALL[id]["at"] != Vector3.INF
	for other: String in Bosses.ALL:
		if other != id:
			state.felled[other] = true
	var home: Vector3 = Bosses.ALL[id]["at"] if fixed else _ARENA[id]
	# 车停在远处，不帮忙。
	var road := WorldMap.nearest_on_road(home, WorldMap.index_at(home))
	await _park_at(road + (road - home).normalized() * 0.0 + Vector3(45, 0, 0))
	state.build.mounted.clear()
	await _menu("exit")
	var side := (road - home).normalized() if road.distance_to(home) > 6.0 else Vector3.FORWARD
	main.player.teleport(main.world.grid.way_out(home + side * 22.0) + Vector3.UP * 0.05, 0.0, 0.0)
	if not fixed:
		main.battle._spawn(id, main.world.grid.way_out(home))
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
		if OS.has_environment("TRACE") and state.health < health - 0.5:
			print("%5.1f %s 挨了 %.0f，它离 %.1f 招%s，旁边 %s，地上 %d 摊" % [clock - start, smart, health - state.health, boss._flat(main.player.position), boss._windup,
				main.battle.foes.filter(func(foe: Zombie) -> bool: return foe != boss and foe.position.distance_to(main.player.position) < 4.0).map(func(foe: Zombie) -> String: return foe.kind),
				main.battle._pools.filter(func(pool: Array) -> bool: return pool[0].distance_to(main.player.position) < pool[1]).size()])
		health = state.health
		if state.health < 45.0 and state.supplies["medkit"] > 0:
			state.heal()
			health = state.health
		_dazes += int(boss.is_weak() and not was_weak)
		was_weak = boss.is_weak()
		_move(boss, smart)
		if OS.has_environment("TRACE") and fmod(clock, 0.5) < 0.034:
			print("%5.1f %s 我%s 离%.1f 血%d | 它%s 招%s %.2f 冲%.1f 歇%.1f 晕%.1f 血%d 追%s" % [clock - start, smart, Vector2(main.player.position.x, main.player.position.z).round(), boss._flat(main.player.position), state.health, Vector2(boss.position.x, boss.position.z).round(), boss._windup, boss._windup_left, boss._rush_left, boss._rest, boss.stunned, boss.health, boss.hunting])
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
			_push_stick(-way)
