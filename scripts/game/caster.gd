class_name Caster
extends RefCounted
## 把主角的三个技能放出来：查现在能不能放，按时辰出力，画面和声音交给模型和 Effects。规则和数值在 Skills。

var _main: Main
## 正在做的动作，和离出力还有几秒。急闪按下就动，不走这里。
var _doing := ""
var _wait := 0.0


func _init(main: Main) -> void:
	_main = main


## 现在放不了的原因，能放是空的。
func problem(id: String) -> String:
	var state := _main.state
	var player := _main.player
	var why := state.skills.problem(state, id)
	if why != "":
		return why
	if not _is_on_foot():
		return "下了车才能用"
	if _main.placer.is_active():
		return "先把手上的东西放下"
	if _doing != "" or player.is_dashing():
		return "等这一下做完"
	if id != "brace" and player.is_airborne():
		return "脚还没着地"
	if id == "stomp" and player.is_high():
		return "站在台子上，跺不到下面的"
	return ""


## 按了技能键。返回放出来没有。
func use(id: String) -> bool:
	var why := problem(id)
	if why != "":
		_main.hud.show_toast(why)
		return false
	var state := _main.state
	var player := _main.player
	var info := Skills.ALL[id]
	state.skills.start(id)
	player.get_up()
	_main._stop_salvage()
	Sounds.buzz(30)
	var way := Vector3.ZERO
	match id:
		"dash":
			way = player.heading()
			var reach: float = info["wade"] if player.wade < 1.0 else info["reach"]
			_main.battle.break_swing(info["move"])
			player.dash(way, reach, info["move"])
			if player.wade < 1.0:
				Sounds.play("splash", -6.0, 0.1)
			else:
				_main.effects.skid(player.position, way * reach)
			Sounds.play("dash", -6.0, 0.1)
		"stomp":
			_main.battle.break_swing(info["act"])
			player.stand_still(info["at"])
		"brace":
			Sounds.play("brace", -4.0, 0.05)
	if id != "dash":
		_doing = id
		_wait = info["at"]
	player.model.cast(id, way)
	return true


## 每帧走一次，时间停着的时候不走。
func tick(delta: float) -> void:
	var state := _main.state
	state.skills.tick(delta)
	if _doing != "":
		_wait -= delta
		if not _is_on_foot():
			_doing = ""
		elif _wait <= 0.0:
			var id := _doing
			_doing = ""
			if id == "stomp":
				_land_stomp()
			else:
				state.skills.brace(state)
				_main.effects.number(_main.player.position + Vector3.UP * 2.0, "感染 +%d" % int(Skills.ALL["brace"]["infection"]), Shapes.GOOD_GLOW)
	_main.player.pace = state.skills.pace()
	# 最后一秒绿光慢慢暗下去。
	_main.player.model.rage(clampf(state.skills.bracing, 0.0, 1.0))


## 倒下了：做到一半的不算，硬撑也散掉。
func stop() -> void:
	_doing = ""
	_main.state.skills.drop()


func _is_on_foot() -> bool:
	return _main.flow.state == GameFlow.State.EXPLORING and not _main.switching


func _land_stomp() -> void:
	var at := _main.player.position
	_main.battle.stomp(at)
	_main.player.shake(0.5)
	Sounds.play("stomp", -2.0, 0.1)
	_main.effects.shock(at, Skills.ALL["stomp"]["reach"])
