extends "res://tests/test_late.gd"
## 最后一程：开着面包车切开隧道，进研究所守一夜，做出疫苗。


func _begin() -> void:
	await super()
	var state := main.state
	for id: String in ["fence", "furnace", "grinder", "lathe", "power", "van", "pack", "train"]:
		Tech.light(state, id)
	state.build.invested["body:van"] = Catalog.BODIES["van"]["cost"].merged(Catalog.BODIES["van"].get("comps", {}))
	state.change_body("van")
	state.build.levels["fence"] = 1
	state.gain_weapon(Weapon.of(["dumbbell", "pipe", "plank"]))
	state.equipped = state.weapons.size() - 1
	for flag: String in ["plan_van", "sample", "met_lin", "filter", "herb", "camp"]:
		state.flags[flag] = true
	state.step = Quests.index_of("tunnel")
	state.supplies["ammo"] = 90
	state.clock.day = 8
	state.nights = 7
	state.threat = 4
	state.fuel = 40.0
	main._use_state(state)
	await _until_ready()


func _goal() -> String:
	return "free"


func _finish() -> void:
	_check(main.state.flags.has("vaccine"), "机器人能通关")
	_check(_losses <= 3, "车被拆烂 %d 次" % _losses)
	_report()
