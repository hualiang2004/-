extends "res://tests/test_story.gd"
## 中间一程：从住进小屋、有了第一座机枪塔开始，跑农场和工地，一直玩到换上面包车。
## 最后一程在 test_end.gd。


func _begin() -> void:
	await _start_game()
	await _settle()
	var state := main.state
	# 只留前半程真的会有的东西。
	for id: String in state.lit.keys():
		if Tech.NODES[id]["era"] >= 2 and not id in ["hut", "turret"]:
			state.lit.erase(id)
	for id: String in ["fence", "furnace"]:
		state.lit.erase(id)
	state.build.materials.merge({"wood": 30, "scrap": 20, "stone": 10, "parts": 6}, true)
	state.supplies.merge({"ammo": 40, "food": 3, "medkit": 1}, true)
	state.clock.day = 5
	state.nights = 4
	state.threat = 1
	state.fuel = 25.0


func _goal() -> String:
	return "tunnel"


func _finish() -> void:
	_check(main.state.build.body == "van", "机器人能换上面包车")
	_check(_losses <= 3, "车被拆烂 %d 次" % _losses)
	_report()
