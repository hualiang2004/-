class_name Wayside
extends Node3D
## 路上碰到的三件事在场上怎么演：翻倒的货车、车顶上被围的两个人、傍晚过马路的尸群。
## 什么时候来、给什么都在 Roadside，地方在 RoadSites。从不弹提示，只有烟、敲打声和脚步声。

signal said(text: String)
## 东西到手：从哪儿飞出来、材料、补给。
signal gained(at: Vector3, materials: Dictionary, supplies: Dictionary)

const _REACH := 1.5
const _RUN := 3.6
## 货车各处挡人的方块，货车自己的坐标：车厢两侧、车厢前头、车头。
const _TRUCK_WALLS: Array[AABB] = [
	AABB(Vector3(-1.35, 0, -1.85), Vector3(4.1, 2.2, 0.82)), AABB(Vector3(-1.35, 0, 1.10), Vector3(4.1, 2.2, 0.12)),
	AABB(Vector3(-1.45, 0, -1.05), Vector3(0.12, 2.2, 2.2)), AABB(Vector3(-3.75, 0, -1.25), Vector3(2.3, 2.1, 2.5))]
## 箱子从车厢口往里：在哪儿、转多少度、是不是军绿的。
const _CRATES: Array[Array] = [
	[Vector3(2.25, 0.1, -0.68), -90.0, false], [Vector3(1.30, 0.1, -0.68), -90.0, false], [Vector3(0.35, 0.1, -0.68), -90.0, false],
	[Vector3(-0.60, 0.1, -0.68), -90.0, true], [Vector3(-0.95, 0.1, 0.45), 0.0, true]]
## 小车挡路的方块；车顶上站人的两处，下来以后站的两处。
const _CAR_BOX := AABB(Vector3(-0.95, 0, -2.2), Vector3(1.9, 1.4, 4.4))
const _ROOF: Array[Vector3] = [Vector3(0.05, 1.42, -0.35), Vector3(-0.10, 1.42, 0.50)]
const _FOOT: Array[Vector3] = [Vector3(1.9, 0, 0.4), Vector3(2.2, 0, -0.9)]
const _LOOKS: Array[String] = ["folk_woman", "folk_old"]
## 尸群从离马路多远的地方排到多远，走到对面多远算过去了。
const _ACROSS := 74.0
## 到了路口还没排好队，又走不过去的，最多磨几秒。
const _LAG := 6.0
const _DROPS: Array[Vector2] = [Vector2(-1.5, 0.6), Vector2(0.4, -1.2), Vector2(2.0, 0.9), Vector2(3.4, -0.4)]

var state: GameState:
	set(value):
		state = value
		_clear_stage()
		_drop_guests()
var car: Car
var world: World
var battle: Battle
var effects: Effects
var sky: SkyLight
var player: Player
var driver: Driver
## 任务要去的地方，main 给的。
var goal := Callable()

## 正在撬第几个箱子，-1 是没在撬；撬到几成。
var prying := -1
var pried := 0.0

var _look_left := 0.0
var _here := Transform3D.IDENTITY
var _shown := false
var _body: StaticBody3D
var _boxes: Array[AABB] = []
var _crates: Array[MeshInstance3D] = []
var _smoke: CPUParticles3D
var _folk: Array[ActorModel] = []
var _foes: Dictionary[int, Zombie] = {}
var _beat := 0.0
var _climb := 0.0
## 两个人往据点走了几秒。
var _walk := 0.0
var _fell := 0.0
var _pry_health := 0.0
# 尸群。
var _herd: Array[Zombie] = []
## 钟已经停了几秒。
var _held := 0.0
var _lanes: Array[Vector2] = []
var _lag := PackedFloat32Array()
var _off := PackedFloat32Array()
var _from := Vector3.ZERO
## 尸群往哪边走、沿着马路朝车那边是哪边。
var _way := Vector3.ZERO
var _along := Vector3.ZERO
var _shift := 0.0
var _moving := false
var _lit := 0.0
var _still := 0.0
var _dark := 0.0
var _heart := 0.0
var _feet := 0.0
var _caught := false
var _gems: Array[MeshInstance3D] = []
var _guests: Array[ActorModel] = []
var _guest_home := ""


func setup(main_car: Car, main_world: World, main_battle: Battle, main_effects: Effects, main_sky: SkyLight, main_player: Player, main_driver: Driver) -> void:
	car = main_car
	world = main_world
	battle = main_battle
	effects = main_effects
	sky = main_sky
	player = main_player
	driver = main_driver


func tick(delta: float) -> void:
	var road := state.roadside
	road.tick(delta)
	if battle.driving:
		road.drove(car.position, state.clock.day)
	_look_left -= delta
	if _look_left <= 0.0:
		_look_left = 0.5
		if not _shown:
			_look_ahead()
		_show_guests()
	for one in _guests:
		one.animate(delta, 0.0)
	_pick_gems()
	var far := battle.focus().distance_to(_place()) if road.now != "" else INF
	if far > Roadside.GONE:
		if _shown or not road.fallen:
			_leave()
		_shade(delta, false)
		return
	if not _shown:
		if not world.is_loaded(WorldMap.index_at(_place())):
			return
		# 早就围着的、读档回来的随时能摆；刚轮到的要在远处。
		_set_stage()
	if far < Roadside.MET:
		road.meet(state)
	match road.now:
		"truck":
			_run_truck(delta)
		"siege":
			_run_siege(delta, far)
		"herd":
			_run_herd(delta)


## 正在发生的事在哪儿。
func _place() -> Vector3:
	return RoadSites.crossing(state.roadside.site) if state.roadside.now == "herd" else RoadSites.pose(state.roadside.site).origin


## 开着车，看前面有没有能放的路段。
func _look_ahead() -> void:
	if not battle.driving:
		return
	var road := state.roadside
	var id := road.due(state)
	if id == "":
		return
	var goals: Array[Vector3] = []
	var target: Variant = goal.call() if goal.is_valid() else null
	if target != null:
		goals.append(target)
	var ahead := -car.global_basis.z
	for index in RoadSites.count():
		var at: Variant = RoadSites.crossing(index) if id == "herd" else RoadSites.road(index)
		if at == null:
			continue
		var gap: Vector3 = (at - car.position) * Vector3(1, 0, 1)
		if gap.length() < Roadside.AHEAD.x or gap.length() > Roadside.AHEAD.y or gap.normalized().dot(ahead) < 0.7:
			continue
		if world.is_loaded(WorldMap.index_at(at)) and road.is_clear(state, index, goals):
			road.start(id, index)
			return


func _set_stage() -> void:
	_shown = true
	_here = RoadSites.pose(state.roadside.site)
	_here.origin.y = world.height(_here.origin)
	match state.roadside.now:
		"truck":
			_put_truck()
		"siege":
			_put_siege()
		"herd":
			_put_herd()


## 收走。车顶上的人没救下来的，记着他们没了，下次路过还在那儿。
func _leave() -> void:
	var road := state.roadside
	if road.now == "siege" and road.heard >= 0.0 and not road.over:
		road.fallen = true
		road.done.clear()
	_clear_stage()
	# 出过事的小车留着，来下一件的时候才没。
	if not road.fallen:
		road.clear()


func _clear_stage() -> void:
	prying = -1
	if world != null:
		for box in _boxes:
			world.grid.block_box(_here, box, -1)
	_boxes.clear()
	for child in get_children():
		if not child in _guests and not child in _gems:
			child.queue_free()
	_body = null
	_smoke = null
	_crates.clear()
	_folk.clear()
	for foe: Variant in _foes.values() + _herd:
		if is_instance_valid(foe) and foe in battle.foes and not (foe as Zombie).hunting:
			battle.drop_out(foe)
	_foes.clear()
	_herd.clear()
	_moving = false
	if battle != null:
		battle.hush = false
	_climb = 0.0
	_walk = 0.0
	_fell = 0.0
	_shown = false


func _add_model(title: String, pose: Transform3D) -> MeshInstance3D:
	var one := MeshInstance3D.new()
	one.mesh = Sculpts.mesh(title)
	add_child(one)
	one.transform = _here * pose
	return one


func _block(boxes: Array[AABB]) -> void:
	_body = StaticBody3D.new()
	add_child(_body)
	_body.transform = _here
	for box in boxes:
		Shapes.add_blocker(_body, box.get_center(), box.size)
		world.grid.block_box(_here, box, 1)
		_boxes.append(box)


# ---- 翻倒的货车 ----

func _put_truck() -> void:
	_add_model("yard_truck", Transform3D.IDENTITY)
	_block(_TRUCK_WALLS)
	for i in _CRATES.size():
		var spot := _CRATES[i]
		var opened := i in state.roadside.done
		var title := "yard_crate" + ("_army" if spot[2] else "")
		_crates.append(_add_model(title + ("_b" if opened else ""), Transform3D(Basis(Vector3.UP, deg_to_rad(spot[1])), spot[0])))
		Shapes.add_blocker(_body, spot[0] + Vector3.UP * 0.28, Vector3(0.80, 0.56, 0.55) if spot[1] != 0.0 else Vector3(0.55, 0.56, 0.80))
	_smoke = Dread._plume(Color(0.93, 0.93, 0.92, 0.55), 46, 7.0, 2.2)
	_smoke.initial_velocity_min = 1.6
	_smoke.initial_velocity_max = 2.4
	_smoke.preprocess = 7.0
	add_child(_smoke)
	_smoke.position = _here * Vector3(-3.6, 1.2, 0.2)
	_smoke.emitting = true


## 人跟前没撬开的那个箱子，没有是 -1。
func near_crate(at: Vector3) -> int:
	if state.roadside.now != "truck" or not _shown:
		return -1
	var best := -1
	var reach := _REACH
	for i in _CRATES.size():
		var away := Vector2(at.x, at.z).distance_to(Vector2((_here * _CRATES[i][0] as Vector3).x, (_here * _CRATES[i][0] as Vector3).z))
		if not i in state.roadside.done and away < reach:
			best = i
			reach = away
	return best


func pry(index: int) -> void:
	if prying == index:
		return
	prying = index
	pried = 0.0
	_beat = 0.0
	_pry_health = state.health


func _run_truck(delta: float) -> void:
	if prying < 0:
		return
	# 走开、挨打就停手，下次从头撬。
	if player.is_moving() or battle.driving or state.health < _pry_health - 0.5 or near_crate(player.position) != prying:
		prying = -1
		return
	pried += delta / Roadside.PRY_SECONDS
	_beat -= delta
	if _beat <= 0.0:
		_beat = 0.8
		Sounds.play_at("break", _crates[prying].position, -8.0, 0.15)
		player.model.swing(0.6)
	if pried >= 1.0:
		_open_crate(prying)


func _open_crate(index: int) -> void:
	prying = -1
	var got := state.roadside.open(state, index)
	var crate := _crates[index]
	crate.mesh = Sculpts.mesh("yard_crate" + ("_army_b" if _CRATES[index][2] else "_b"))
	var at := crate.position + Vector3.UP * 0.6
	Sounds.play_at("clank", at, 6.0, 0.05)
	effects.ring(at, 3.0, Shapes.WHITE)
	gained.emit(at, got[0], got[1])
	battle.noise(at, 26.0)
	battle.call_in(index + 1, Roadside.CALL_FROM, Roadside.CALL_RUNNERS, Roadside.CRATES[index].get("fat", 0))


# ---- 被围的人 ----

func _put_siege() -> void:
	var road := state.roadside
	_add_model("sedan", Transform3D(Basis(Vector3.UP, 1.35), Vector3.ZERO))
	_here.basis = _here.basis * Basis(Vector3.UP, 1.35)
	_block([_CAR_BOX])
	if road.over or road.fallen:
		return
	for i in 2:
		var one := ActorModel.new(_LOOKS[i])
		add_child(one)
		one.position = _here * _ROOF[i]
		one.rotation.y = _here.basis.get_euler().y + (0.6 if i == 0 else PI - 0.5)
		_folk.append(one)


func _run_siege(delta: float, far: float) -> void:
	var road := state.roadside
	_post_foes(far)
	if road.over:
		_send_off(delta)
		return
	if road.fallen:
		return
	if _fell > 0.0:
		_fell -= delta
		if _fell <= 0.0:
			_turn_folk()
		return
	if far < Roadside.HEARD and road.heard < 0.0:
		road.heard = 0.0
	if road.heard >= 0.0:
		road.heard += delta
		if road.heard > Roadside.HOLD_OUT:
			# 撑不住了，从车顶上倒下去。
			for one in _folk:
				one.fall_down()
			Sounds.play_at("hurt", _here.origin + Vector3.UP * 1.5, 6.0)
			_fell = 2.4
			return
	for one in _folk:
		one.animate(delta, 0.0)
	_beat -= delta
	if _beat <= 0.0:
		_beat = randf_range(0.7, 1.6)
		_folk[randi() % 2].swing(0.6)
		Sounds.play_at("car_hit" if randf() < 0.5 else "clank", _here * Vector3(0, 1.5, 0), 9.0, 0.12)
	if road.done.size() >= Roadside.SIEGE_FOES:
		_come_down(delta)


## 围着的几只，打掉的记下来，不再补。人没了以后多两只。
func _post_foes(far: float) -> void:
	var road := state.roadside
	for i: int in _foes.keys():
		var foe: Variant = _foes[i]
		if is_instance_valid(foe) and (foe as Zombie).alive and foe in battle.foes:
			continue
		if is_instance_valid(foe) and not (foe as Zombie).alive and not i in road.done:
			road.done.append(i)
		_foes.erase(i)
	if road.over or far > 88.0 or far < 30.0 and not _foes.is_empty():
		return
	var count := Roadside.SIEGE_FOES + (Roadside.FALLEN if road.fallen else 0)
	for i in count:
		if i in road.done or _foes.has(i):
			continue
		var side := Vector3(cos(TAU * i / count), 0, sin(TAU * i / count) * 1.7) * 2.1
		_foes[i] = battle.post("walker", world.grid.way_out(_here * side))
		_foes[i].lure = _here.origin


func _turn_folk() -> void:
	for one in _folk:
		one.queue_free()
	_folk.clear()
	state.roadside.fallen = true
	for i in Roadside.FALLEN:
		var id := Roadside.SIEGE_FOES + i
		_foes[id] = battle.post("walker", world.grid.way_out(_here * _FOOT[i]))
		_foes[id].lure = _here.origin


func _come_down(delta: float) -> void:
	_climb += delta
	for i in 2:
		var foot := _here * _FOOT[i]
		foot.y = world.height(foot)
		_folk[i].position = (_here * _ROOF[i]).lerp(foot, clampf(_climb - i * 0.5, 0.0, 1.0))
	if _climb < 1.8:
		return
	_climb = 0.0
	var home := "toll" if state.flags.has("toll_home") else "lin"
	var gift := state.roadside.rescue(state, home)
	gained.emit(_folk[0].position + Vector3.UP, {}, gift)
	said.emit("“我们在上头敲了一早上，还以为没人会停。拿着，我们只有这个。\n%s有人是吧？我们自己走过去，你忙你的。”" % ("南边收费站" if home == "toll" else "绿谷农场"))


## 顺着马路走，走远了、看不见了才没。
func _send_off(delta: float) -> void:
	if _folk.is_empty():
		return
	_walk += delta
	if _walk < 2.5:
		for one in _folk:
			one.animate(delta, 0.0)
		return
	var home := JobSites.gate("toll") if state.roadside.guests == "toll" else WorldMap.LANDMARKS["lin"]
	var along := WorldMap.route(RoadSites.road(state.roadside.site), home)
	var gone := true
	for i in _folk.size():
		var one := _folk[i]
		var left := _RUN * maxf(0.0, _walk - 2.5 - i * 0.5)
		var at := _here * _FOOT[i]
		for point in along:
			var next := point + Vector3(4.2 + i * 0.8, 0, 4.2)
			var step := (next - at) * Vector3(1, 0, 1)
			if step.length() > left:
				at += step.normalized() * left
				break
			at = next
			left -= step.length()
		at.y = world.height(at)
		var way := at - one.position
		if way.length_squared() > 0.0001:
			one.rotation.y = lerp_angle(one.rotation.y, atan2(-way.x, -way.z), minf(1.0, delta * 8.0))
		one.position = at
		one.animate(delta, _RUN)
		gone = gone and at.distance_to(battle.focus()) > 85.0
	if gone:
		for one in _folk:
			one.queue_free()
		_folk.clear()


## 救下来的两个人，住进据点以后在那儿看得见。
func _show_guests() -> void:
	var home := state.roadside.guests
	var at := JobSites.gate("toll") if home == "toll" else WorldMap.LANDMARKS["lin"]
	if home != "" and _folk.is_empty() and battle.focus().distance_to(at) < 60.0 and world.is_loaded(WorldMap.index_at(at)):
		if _guest_home == home:
			return
		_drop_guests()
		_guest_home = home
		for i in 2:
			var one := ActorModel.new(_LOOKS[i])
			add_child(one)
			var spot := world.grid.way_out(at + ([Vector3(3.0, 0, 5.0), Vector3(4.2, 0, 4.4)][i] if home == "toll" else [Vector3(3.4, 0, 3.0), Vector3(4.4, 0, 2.2)][i]))
			one.position = Vector3(spot.x, world.height(spot), spot.z)
			one.rotation.y = 2.2 if i == 0 else -1.0
			_guests.append(one)
	elif _guest_home != "":
		_drop_guests()


func _drop_guests() -> void:
	for one in _guests:
		one.queue_free()
	_guests.clear()
	_guest_home = ""


# ---- 过路的尸群 ----

func _put_herd() -> void:
	_from = RoadSites.crossing(state.roadside.site)
	var gap := (car.position - _from) * Vector3(1, 0, 1)
	_along = Vector3(signf(gap.x), 0, 0) if absf(gap.x) > absf(gap.z) else Vector3(0, 0, signf(gap.z))
	_way = Vector3(-_along.z, 0, _along.x) * (1.0 if randf() < 0.5 else -1.0)
	_shift = 0.0
	_lit = 0.0
	_held = 0.0
	_caught = false
	_moving = false
	battle.startled = false
	_lanes.clear()
	_lag.clear()
	_lag.resize(Roadside.HERD.size())
	_off.resize(Roadside.HERD.size())
	var count := Roadside.HERD.size()
	for i in count:
		# 三只一排，一排排往后排开，前后左右都错开一点。
		var back := lerpf(Roadside.HERD_COLUMN.x, Roadside.HERD_COLUMN.y, float(i / 3) / (count / 3 - 1)) + randf_range(-2.0, 2.0)
		_lanes.append(Vector2(-(i % 3) * 2.6 - randf_range(0.0, 1.6), back))
		var at := world.grid.way_out(_from + _along * _lanes[i].x - _way * back)
		var foe := battle.post(Roadside.HERD[i], at)
		foe.rotation.y = atan2(-_way.x, -_way.z)
		foe.heading = foe.position
		_herd.append(foe)


## 大群从跟前过，还没被发现：钟先停住。
func holds_clock() -> bool:
	var road := state.roadside
	return road.now == "herd" and road.met and not road.over and not _caught and _held < Roadside.HERD_HOLD


func _run_herd(delta: float) -> void:
	var road := state.roadside
	var parked := not battle.driving or absf(driver.speed) < 0.4
	_still = _still + delta if parked else 0.0
	_shade(delta, not road.over and road.met and _still > Roadside.LIGHTS_OUT)
	battle.hush = _dark > 0.5 and not _caught
	if holds_clock():
		_held += delta
	var left: Array[Zombie] = []
	for foe: Variant in _herd:
		if is_instance_valid(foe) and (foe as Zombie).alive and foe in battle.foes:
			left.append(foe)
	if not _moving:
		_moving = car.position.distance_to(_from) < 120.0
	var nearest := INF
	var crossed := true
	for i in _herd.size():
		var foe: Variant = _herd[i]
		if not is_instance_valid(foe) or not foe in left:
			continue
		var each: Zombie = foe
		if not each.is_marching():
			continue
		var side := (each.position - _from).dot(_way)
		nearest = minf(nearest, car.distance_to(each.position) if battle.focus().is_equal_approx(car.position) else each.position.distance_to(player.position))
		if side < 12.0:
			crossed = false
		if not _moving:
			continue
		if side > _ACROSS - 4.0 and each.position.distance_to(battle.focus()) > 62.0:
			battle.drop_out(each)
			continue
		# 停着的车离得远，就往车跟前靠一点再过，刚好从车前面走过去。
		var lane := _along * (_lanes[i].x + _shift)
		var off := absf((each.position - _from - lane).dot(_along))
		# 该站的地方有东西挡着，磨了几秒没再靠近的也跟着过，不然最后剩它一只在那儿磨。
		_lag[i] += delta
		if side < -3.0 or off < _off[i] - 0.3:
			_off[i] = off
			_lag[i] = 0.0
		each.heading = _from + lane + _way * (0.0 if side < -3.0 or side < 3.0 and off > 4.0 and _lag[i] < _LAG else _ACROSS)
	if not _caught:
		_notice(delta, parked)
	if parked and road.met and not _caught:
		var gap := (car.position - _from).dot(_along) - car.outline_box().size.z * 0.5 - Roadside.HERD_GAP
		_shift = clampf(gap, 0.0, 60.0)
	_herd_sounds(delta, nearest)
	if road.over:
		return
	if crossed and _moving or left.is_empty():
		road.over = true
		if not _caught and road.met and _still > 5.0:
			_leave_gems()


## 亮着灯开近了，或者下车走近了、弄出动静了，就惊动一半。
func _notice(delta: float, parked: bool) -> void:
	var on_foot := player.is_outside() and not battle.driving
	var seen := battle.startled
	var bright := false
	for foe in _herd:
		if not is_instance_valid(foe) or not foe in battle.foes:
			continue
		if not foe.is_marching():
			seen = true
		elif on_foot and foe.position.distance_to(player.position) < Roadside.HERD_SMELLS:
			seen = true
		elif not parked and car.distance_to(foe.position) < Roadside.HERD_SEES:
			bright = true
	_lit += delta if bright else 0.0
	if not seen and _lit < Roadside.HERD_SECONDS:
		return
	_caught = true
	battle.startled = false
	Sounds.play_at("howl1", _herd[0].position if is_instance_valid(_herd[0]) else _from, 4.0)
	var near := _herd.filter(func(foe: Variant) -> bool: return is_instance_valid(foe) and foe in battle.foes)
	var here := battle.focus()
	near.sort_custom(func(a: Zombie, b: Zombie) -> bool: return a.position.distance_squared_to(here) < b.position.distance_squared_to(here))
	for i in ceili(_herd.size() * Roadside.HERD_CHASE):
		if i < near.size():
			(near[i] as Zombie).alert()


## 脚步、低吼，还有自己的心跳：越近跳得越快。
func _herd_sounds(delta: float, nearest: float) -> void:
	if nearest > 60.0:
		return
	_feet -= delta
	if _feet <= 0.0:
		_feet = randf_range(0.25, 0.6)
		var foe: Variant = _herd.pick_random()
		if is_instance_valid(foe) and (foe as Zombie).position.distance_to(battle.focus()) < 45.0:
			Sounds.play_at("feet%d" % randi_range(1, 3), (foe as Zombie).position, -3.0, 0.15)
			if randf() < 0.12:
				Sounds.play_at("groan1" if randf() < 0.4 else "growl%d" % randi_range(1, 4), (foe as Zombie).position + Vector3.UP * 1.4, -3.0, 0.15)
	if _dark < 0.5 or _caught:
		return
	_heart -= delta
	if _heart <= 0.0:
		_heart = lerpf(0.72, 1.25, clampf(nearest / 40.0, 0.0, 1.0))
		Sounds.play("heart", lerpf(-2.0, -14.0, clampf(nearest / 40.0, 0.0, 1.0)), 0.02)


## 停稳了灯就灭，开起来再亮。
func _shade(delta: float, dark: bool) -> void:
	var before := _dark
	_dark = move_toward(_dark, 1.0 if dark else 0.0, delta * 1.6)
	if before != _dark or _dark > 0.0:
		sky.dim_lamp(1.0 - _dark)
		car.dim_lights(1.0 - _dark * 0.9)


func is_dark() -> bool:
	return _dark > 0.9


func _leave_gems() -> void:
	var tiers: Array[String] = []
	var amounts := state.roadside.share(Roadside.HERD_LEFT)
	for tier: String in amounts:
		for i: int in amounts[tier]:
			tiers.append(tier)
	for i in tiers.size():
		var gem := MeshInstance3D.new()
		gem.mesh = Effects.crystal_mesh(tiers[i])
		add_child(gem)
		var at := _from + _along * (_shift - 3.0 + _DROPS[i].x) + _way * _DROPS[i].y
		gem.position = Vector3(at.x, world.height(at) + 0.16, at.z)
		gem.set_meta("tier", tiers[i])
		_gems.append(gem)


func _pick_gems() -> void:
	for gem: MeshInstance3D in _gems.duplicate():
		var away := gem.position.distance_to(battle.focus())
		if away > Roadside.GONE:
			_gems.erase(gem)
			gem.queue_free()
		elif player.is_outside() and not battle.driving and away < 1.6:
			state.gain_crystal(gem.get_meta("tier"))
			battle.crystal_found.emit(gem.get_meta("tier"))
			Sounds.play("pickup")
			_gems.erase(gem)
			gem.queue_free()


## 地上还剩几颗晶体。
func gems() -> Array[Vector3]:
	var result: Array[Vector3] = []
	for gem in _gems:
		result.append(gem.position)
	return result
