class_name Stronghold
extends Node3D
## 掠夺者占着的营地：谁在站岗、谁喊人、谁冲谁绕、过路费、油桶、清掉以后住进来的人。
## 一个人怎么打见 Raider，数值见 Raiders，站位和掩体见 RaiderCamps 和 MireSights。
## 每座营地一个，id 见 Raiders.CAMPS。

signal said(text: String)
## 车开到收费的地方了。
signal fee_due
signal cleared(loot: String)

const _COME := 75.0
const _LEAVE := 100.0
const _BOLT_SPEED := 26.0
const _BOLT_SECONDS := 1.4
const _ASK := 15.0


class Bolt:
	var model: Node3D
	var way := Vector3.ZERO
	var left := _BOLT_SECONDS
	var by: Raider


var id := "toll"
var info: Dictionary
var state: GameState:
	set(value):
		state = value
		_forget()
var car: Car
var world: World
var battle: Battle
var effects: Effects

## 走路的人这会儿走多快，慢慢走的不容易被看见。
var pace := 0.0
## 有人喊出声了。
var alarmed := false
var paid := false

var men: Array[Raider] = []
var _center := Vector3.ZERO
## 打破了的毒气桶剩下的壳。
var _shells: Array[Node3D] = []
var _bolts: Array[Bolt] = []
## 点着了的油桶：[编号, 还剩几秒]。
var _fuses: Array[Array] = []
var _asked := false
var _order_left := 0.0
var _volley_left := 0.0
var _far_for := 0.0
var _folk: Array[ActorModel] = []
var _folk_stage := ""
var _lamp: Node3D
var _was := Vector3.INF
## 车这会儿往哪边开、多快，弩手按它提前瞄。
var _car_was := Vector3.INF
var _car_pace := Vector3.ZERO
## 外头晃荡的丧尸：第几处 -> 哪一只。
var _strays: Dictionary[int, Zombie] = {}


func _init(camp := "toll") -> void:
	id = camp
	info = Raiders.CAMPS[camp]
	_center = _points("boss")[0].origin


static func closest(holds: Array[Stronghold], at: Vector3) -> Stronghold:
	var best := holds[0]
	var nearest := INF
	for each in holds:
		# 正打着的那一伙算得近一些：来抢收费站的人和收费站在同一个地方。
		var far := each.center().distance_to(at) - (60.0 if each.alarmed else 0.0)
		if each.is_here() and far < nearest:
			nearest = far
			best = each
	return best


## 场上有没有这一伙。营地一直在，接了活才来的见 Posse。
func is_here() -> bool:
	return true


## 站位。寨子的写在 MireSights 里，写的是台面的高度，除了瞭望台都换成从地面算。
func _points(kind: String) -> Array[Transform3D]:
	if RaiderCamps.ALL.has(id):
		var spots := RaiderCamps.points(id, kind)
		for i in spots.size() if id != "toll" else 0:
			# 矿坑和坡是地面自己高起来的，高低都问地面。
			spots[i].origin.y = 0.0
		return spots
	if id != "stilts":
		return JobSites.points(id, kind)
	var result := MireSights.stilts("herd" if kind == "wander" else kind)
	for i in result.size():
		if result[i].origin.y < 2.0:
			result[i].origin.y = 0.0
	return result


func _forget() -> void:
	men.clear()
	_strays.clear()
	_car_was = Vector3.INF
	alarmed = false
	paid = false
	_asked = false
	_fuses.clear()
	for bolt in _bolts:
		bolt.model.queue_free()
	_bolts.clear()
	_drop_folk()


# ---- 地方 ----

func center() -> Vector3:
	return _center


func _here() -> Vector3:
	return battle.focus()


func is_cleared() -> bool:
	return state.flags.has(id + "_clear")


## 住上人了。
func is_home() -> bool:
	return state.flags.has(id + "_home")


## 车停在据点旁边，夜里没有零散的摸过来。
func shelters(at: Vector3) -> bool:
	return is_home() and at.distance_to(center()) < info["shelter"]


## 正打着，人坐在车里时外面也不停。
func is_fighting() -> bool:
	return alarmed and _here().distance_to(center()) < info["give_up"] + 12.0


## 人在外面走着，才有得看见。
func can_be_seen() -> bool:
	return battle.player.is_outside() and not battle.driving and not state.is_zombie


## 喊起来以后，人和车都打。
func can_be_hit() -> bool:
	return alarmed and not state.is_zombie and _here().distance_to(center()) < info["give_up"] + 12.0


func is_at_car() -> bool:
	return not battle.player.is_outside() or battle.driving


## 车正从跟前冲过去。
func is_car_passing() -> bool:
	return battle.driving and _car_pace.length() > 3.0


## 从这儿射得到车，中间没有墙。
func sees_car(from: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(from, _ahead(from, car.position) + Vector3.UP * 1.2, 1, car.rids())
	return car.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## 箭飞到时车开到哪儿了。
func _ahead(from: Vector3, target: Vector3) -> Vector3:
	return target + _car_pace * from.distance_to(target) / _BOLT_SPEED


func aim_at() -> Vector3:
	return car.position if is_at_car() else battle.player.position


func is_stopping_car() -> bool:
	return id == "toll" and battle.driving and not alarmed and not paid and car.position.distance_to(_fee_at()) < 34.0


func _fee_at() -> Vector3:
	return _points("fee")[0].origin


# ---- 每帧 ----

func tick(delta: float) -> void:
	if _car_was != Vector3.INF and delta > 0.0:
		_car_pace = _car_pace.lerp(((car.position - _car_was) / delta).limit_length(30.0), minf(1.0, delta * 8.0))
	_car_was = car.position
	_watch_strays()
	_run_bolts(delta)
	_run_fuses(delta)
	var far := _here().distance_to(center())
	_show_folk(far, delta)
	for i in range(men.size() - 1, -1, -1):
		# 换存档、昏倒时人已经收走了，这里还记着。
		if not is_instance_valid(men[i]) or not men[i].alive or not men[i] in battle.foes:
			men.remove_at(i)
	if is_cleared():
		if not is_home() and far > Raiders.MOVE_IN:
			move_in()
		return
	if far > _LEAVE:
		_send_off()
		return
	if men.is_empty():
		# 人昏过去、换了地方醒来，他们也散了。
		alarmed = false
	if far < _COME and world.is_loaded(WorldMap.index_at(center())):
		_fill()
		_fill_strays()
	if men.is_empty():
		return
	_watch_player(delta)
	_ask_fee()
	_volley_left -= delta
	_order_left -= delta
	if _order_left <= 0.0:
		_order_left = 0.5
		if alarmed:
			_give_orders()
	if alarmed:
		_far_for = _far_for + delta if far > info["give_up"] else 0.0
		if _far_for > Raiders.GIVE_UP_SECONDS:
			_stand_down()


func _send_off() -> void:
	for spot in _strays:
		if is_instance_valid(_strays[spot]) and _strays[spot] in battle.foes:
			battle.drop_out(_strays[spot])
	_strays.clear()
	for shell in _shells:
		shell.queue_free()
	_shells.clear()
	for man in men:
		battle.drop_out(man)
	men.clear()
	alarmed = false
	_asked = false
	paid = false


## 缺的人补到自己的岗上，倒下过的不再回来。
func _fill() -> void:
	var crew := Raiders.CREWS[id]
	for i in crew.size():
		if not _is_gone(i) and not men.any(func(man: Raider) -> bool: return man.number == i):
			_enlist(i)


## 第几个倒下过、跑掉了，或者这回没来。
func _is_gone(number: int) -> bool:
	return state.flags.has("%s_down%d" % [id, number])


func _enlist(number: int) -> Raider:
	var row: Array = Raiders.CREWS[id][number]
	var man := Raider.new(battle, row[0], self, number)
	man.post = _points(row[1])[row[2]]
	man.high = man.post.origin.y - world.height(man.post.origin) > 2.0
	man.sleeper = row[1] == "asleep"
	battle.enlist(man, man.post.origin)
	var way := man.post.basis.z
	man.rotation.y = atan2(-way.x, -way.z)
	men.append(man)
	return man


## 外头那几只白天晚上都在。人就在跟前时不凭空冒出来。
func _fill_strays() -> void:
	var spots := _points("wander")
	for i: int in Raiders.STRAYS[id]:
		if _strays.has(i) or state.flags.has("%s_stray%d" % [id, i]) or spots[i].origin.distance_to(_here()) < 22.0:
			continue
		_strays[i] = battle.post("walker", spots[i].origin)


## 打掉的记下来，不再补；自己走丢、被收走的下次还在。
func _watch_strays() -> void:
	for i: int in _strays.keys():
		var foe: Variant = _strays[i]
		if not is_instance_valid(foe) or not foe in battle.foes:
			if is_instance_valid(foe) and not (foe as Zombie).alive:
				state.flags["%s_stray%d" % [id, i]] = true
			_strays.erase(i)
		elif not (foe as Zombie).alive:
			state.flags["%s_stray%d" % [id, i]] = true
			_strays.erase(i)


## 机器响着，别的声音都盖过去了。
func is_loud() -> bool:
	return false


## 站岗的看得到平常的几成远。
func eyesight() -> float:
	return 1.0


## 人走多快、跑步声有没有人听见。
func _watch_player(delta: float) -> void:
	var at := battle.player.position
	if _was != Vector3.INF and delta > 0.0:
		pace = lerpf(pace, minf(8.0, Vector2(at.x - _was.x, at.z - _was.z).length() / delta), minf(1.0, delta * 6.0))
	_was = at
	if not can_be_seen() or pace < 3.4 or is_loud():
		return
	for man in men:
		# 营地大，一头打起来另一头可能还没听见，跑到跟前照样惊动。
		if man.awake:
			continue
		var away := man.position.distance_to(at)
		if away < (Raiders.EARS_ASLEEP if man.asleep else Raiders.EARS_CLOSE):
			shout(man)
			return
		if away < Raiders.EARS:
			man.hear(at)


## 跟前有没有机关能动，按钮上写什么，见 Quarry。
func handy(_at: Vector3) -> String:
	return ""


func use(_at: Vector3) -> void:
	pass


## 人站在 kind 的头一处跟前，高低也差不多。
func _is_by(at: Vector3, kind: String, reach: float, index := 0) -> bool:
	var spot := _points(kind)[index].origin
	return Vector2(at.x - spot.x, at.z - spot.z).length() < reach and absf(at.y - world.height(spot)) < 1.4


## 玩家动手拆营地里的东西了，见 LogYard。
func touched(_spot: ZonePlan.Spot) -> void:
	pass


## 没打起来的时候，丧尸走到多近才过去打。
func prey_near() -> float:
	return 7.0


## 人都藏着，等人走进来。
func is_lurking() -> bool:
	return false


# ---- 喊人 ----

## 有人看见了，喊一嗓子，附近的都知道了。
func shout(man: Raider) -> void:
	if not is_instance_valid(man) or not man.alive or man.is_out():
		return
	Sounds.play_at("bang3", man.chest(), 4.0, 0.05)
	_raise(man.position, Raiders.SHOUT_LOUD if is_loud() else Raiders.SHOUT)
	man.wake_up()


func wake(man: Raider) -> void:
	shout(man)


## 打起来以后再喊一嗓子，附近还站着的听见就来。
func call_near(man: Raider) -> void:
	if men.any(func(other: Raider) -> bool: return not other.awake and not other.asleep and not other.is_out() and other.position.distance_to(man.position) < (Raiders.SHOUT_LOUD if is_loud() else Raiders.SHOUT)):
		shout(man)


## 头目的哨子，全营地都来。
func rally() -> void:
	_raise(center(), 999.0)


func _raise(at: Vector3, reach: float) -> void:
	if not alarmed:
		alarmed = true
		_far_for = 0.0
		_open_gate()
	for man in men:
		# 睡着的听不见喊，哨子、枪响和油桶才吵得醒。
		if man.position.distance_to(at) < reach and (not man.asleep or reach > 900.0):
			man.wake_up()
	_order_left = 0.0


## 枪响了，屋里睡觉的全爬起来。
func rouse() -> void:
	for man in men:
		if man.asleep:
			man.wake_up()


func has_sleepers() -> bool:
	return men.any(func(man: Raider) -> bool: return not man.awake and not man.is_out())


func _stand_down() -> void:
	alarmed = false
	_far_for = 0.0
	for man in men:
		man.calm_down()


## 他们自己要冲出来，大门就从里面撞开了。
func _open_gate() -> void:
	for gate in _spots("camp_gate"):
		var spot := world.spot(gate)
		world.remove_spot(gate)
		effects.burst(spot.position + Vector3.UP, Shapes.RUST, 8, 0.16)
		Sounds.play_at("bang2", spot.position, 0.0)


func _spots(prop: String) -> Array[int]:
	var result: Array[int] = []
	for spot in world.standing_spots():
		if spot.prop == prop and spot.position.distance_to(center()) < info["wide"]:
			result.append(spot.id)
	return result


# ---- 派活 ----

## 拿刀的里头离得最近的两个冲，别的绕侧面或者躲着等。
func _give_orders() -> void:
	var blades: Array[Raider] = men.filter(func(man: Raider) -> bool: return man.is_blade() and man.awake and not man.is_out() and man.role != Raider.Role.PATCH)
	var target := aim_at()
	blades.sort_custom(func(a: Raider, b: Raider) -> bool: return _eager(a, target) < _eager(b, target))
	var most: int = Raiders.RUSH_NARROW if not is_at_car() and Mire.is_walk(Vector2(target.x, target.z)) else info["rushers"]
	for i in blades.size():
		var man := blades[i]
		if i < most:
			man.role = Raider.Role.RUSH
			man.spot = Vector3.INF
		elif man.role != Raider.Role.FLANK or man.spot == Vector3.INF or not _is_beside(man.spot, target):
			man.role = Raider.Role.FLANK
			if not _find_flank(man, target):
				man.role = Raider.Role.COVER
				find_cover(man)


## 正冲着的优先接着冲，不要两个人来回换。
static func _eager(man: Raider, target: Vector3) -> float:
	return man.position.distance_to(target) - (4.0 if man.role == Raider.Role.RUSH else 0.0)


## 在人的侧面或者背后，不太近也不太远。
func _is_beside(at: Vector3, target: Vector3) -> bool:
	var far := at.distance_to(target)
	return far > 3.0 and far < 15.0


func _find_flank(man: Raider, target: Vector3) -> bool:
	var facing := (-car.basis.z if is_at_car() else battle.player.facing()) * Vector3(1, 0, 1)
	var best := INF
	for kind: String in ["flank", "cover"]:
		for spot in _points(kind):
			if not _is_beside(spot.origin, target) or _is_taken(spot.origin, man):
				continue
			# 越在背后越好，绕得太远的不要。
			var cost := (spot.origin - target).normalized().dot(facing.normalized()) * 8.0 + spot.origin.distance_to(man.position) * 0.5
			if cost < best:
				best = cost
				man.spot = spot.origin
				man.spot_face = spot.basis.z
	return best < INF


## 找一处挡得住人的掩体：不挨着人、没人占着、离得不远。找不到返回 false。
func find_cover(man: Raider) -> bool:
	var target := aim_at()
	var best := INF
	var chosen := Transform3D.IDENTITY
	for spot in _points("cover"):
		var far := spot.origin.distance_to(target)
		if far < Raiders.TOO_CLOSE + 1.0 or far > 24.0 or _is_taken(spot.origin, man) or spot.origin.distance_to(man.spot) < 0.5:
			continue
		var way := ((target - spot.origin) * Vector3(1, 0, 1)).normalized()
		# 掩体要朝着人。
		var cost := spot.origin.distance_to(man.position) - way.dot(spot.basis.z) * 9.0 + absf(far - 12.0) * 0.4
		if cost < best:
			best = cost
			chosen = spot
	if best == INF:
		return false
	man.spot = chosen.origin
	man.spot_face = chosen.basis.z
	return true


func _is_taken(at: Vector3, by: Raider) -> bool:
	return men.any(func(man: Raider) -> bool: return man != by and man.spot != Vector3.INF and man.spot.distance_to(at) < 1.0)


## 台上的什么时候下来：别人都倒了，或者人已经到了脚下。
func alone_up(man: Raider) -> bool:
	return man.high


func tower_foot(man: Raider) -> Vector3:
	return world.grid.way_out(man.post.origin * Vector3(1, 0, 1) + Vector3(-2.6, 0, 0))


## 往哪边跑出去。
func way_off(from: Vector3) -> Vector3:
	var best := Vector3.ZERO
	var most := -INF
	for spot in _points("wander"):
		var gain := spot.origin.distance_to(_here()) - spot.origin.distance_to(from) * 0.5
		if gain > most:
			most = gain
			best = spot.origin
	return world.grid.way_out(best)


# ---- 倒下、投降、跑掉 ----

func fell(man: Raider) -> void:
	state.flags["%s_down%d" % [id, man.number]] = true
	men.erase(man)
	if man.is_chief():
		for other in men:
			if other.health < other.max_health * Raiders.YIELD_AT and not other.is_out():
				other.give_up()
	_check_clear()


## 跑掉了，或者被放走了。
func gone(man: Raider) -> void:
	state.flags["%s_down%d" % [id, man.number]] = true
	men.erase(man)
	battle.drop_out(man)
	_check_clear()


## 跟前举着手的那个，没有返回空。
func yielding(at: Vector3) -> Raider:
	for man in men:
		if is_instance_valid(man) and man.alive and man.role == Raider.Role.YIELD and man.position.distance_to(at) < 2.4:
			return man
	return null


## 放他走，长的经验和打倒一样。
func let_go(man: Raider) -> void:
	battle.reward(man)
	man.run_off()
	said.emit("“……谢了。”他头也不回地跑了")


func _check_clear() -> void:
	if is_cleared() or men.any(func(man: Raider) -> bool: return is_instance_valid(man) and man.alive and man.role != Raider.Role.FLEE):
		return
	for i in Raiders.CREWS[id].size():
		if not state.flags.has("%s_down%d" % [id, i]) and not men.any(func(man: Raider) -> bool: return man.number == i):
			return
	alarmed = false
	cleared.emit(Raiders.clear(state, id))


# ---- 过路费 ----

func _ask_fee() -> void:
	if id != "toll":
		return
	var away := car.position.distance_to(_fee_at())
	if away > 60.0:
		_asked = false
		paid = false
	if battle.driving and not alarmed and not paid and not _asked and away < _ASK and _on_road(car.position):
		_asked = true
		fee_due.emit()


func _on_road(at: Vector3) -> bool:
	return absf(at.x - _fee_at().x) < 9.0


func refuse() -> void:
	_raise(center(), 999.0)


# ---- 弩箭 ----

## 轮到这个弩手瞄了没有。弩手多的营地一个一个来，不然一齐射躲都没处躲，隔几秒写在 CAMPS 的 volley。
func take_aim() -> bool:
	if _volley_left > 0.0:
		return false
	_volley_left = info.get("volley", 0.0)
	return true


func loose(man: Raider, from: Vector3, target: Vector3) -> void:
	var bolt := Bolt.new()
	bolt.by = man
	if is_at_car():
		# 瞄车开到的地方，不瞄它现在的地方。
		target = _ahead(from, target)
	bolt.way = (target - from).normalized() * _BOLT_SPEED
	bolt.model = Shapes.model([[Vector3.ZERO, Vector3(0.045, 0.7, 0.045), Shapes.WOOD, Shapes.ROD, Vector3(90, 0, 0)],
		[Vector3(0, 0, -0.36), Vector3(0.08, 0.08, 0.12), Shapes.WARM_GLOW]])
	add_child(bolt.model)
	bolt.model.position = from
	bolt.model.look_at(from + bolt.way)
	_bolts.append(bolt)
	Sounds.play_at("nail", from, 0.0, 0.05)


func _run_bolts(delta: float) -> void:
	for bolt: Bolt in _bolts.duplicate():
		bolt.left -= delta
		var from := bolt.model.position
		var to := from + bolt.way * delta
		if bolt.left <= 0.0 or _bolt_hits(bolt, from, to):
			_bolts.erase(bolt)
			bolt.model.queue_free()
		else:
			bolt.model.position = to


func _bolt_hits(bolt: Bolt, from: Vector3, to: Vector3) -> bool:
	var amount: float = Raiders.KINDS["raider_bow"]["damage"] * info["damage"]
	var player := battle.player
	if not is_at_car():
		var middle := player.position + Vector3.UP * 0.9
		var near := Geometry3D.get_closest_point_to_segment(middle, from, to)
		if Vector2(near.x - middle.x, near.z - middle.z).length() < 0.42 and absf(near.y - middle.y) < 1.0:
			if is_instance_valid(bolt.by):
				battle.player_bitten(bolt.by, amount, 0.0)
			return true
	elif car.distance_to(to) < 0.1:
		if is_instance_valid(bolt.by):
			battle.car_struck.emit(to, amount / 6.0)
			battle.hurt_car(amount * float(Raiders.KINDS["raider_bow"]["car"]) * (Raiders.PASS_HARD if is_car_passing() else 1.0), "raider_bow")
		return true
	for foe in battle.foes:
		if foe.alive and not foe is Raider and Geometry3D.get_closest_point_to_segment(foe.chest(), from, to).distance_to(foe.chest()) < 0.6:
			brawl(foe, amount * Raiders.KINDS["raider_bow"]["foe"], bolt.way.normalized())
			return true
	if shot_through(from, to):
		return true
	return not battle.can_see(from, to)


## 掠夺者打丧尸，不算玩家的。
func brawl(foe: Zombie, amount: float, push: Vector3) -> void:
	battle.brawling = true
	battle.damage(foe, amount, push.normalized() * 2.0)
	battle.brawling = false


# ---- 油桶 ----

## 砍了一下，嘶嘶响一会儿就炸，来得及退开。
func light(drum: int) -> void:
	if world.spot(drum).prop == "gas_drum":
		vent(drum)
		return
	if _fuses.any(func(fuse: Array) -> bool: return fuse[0] == drum):
		return
	_fuses.append([drum, Raiders.DRUM_FUSE])
	Sounds.play_at("flame", world.spot(drum).position, 2.0)


## 子弹擦过油桶，当场就炸。返回打没打着。
func shot_through(from: Vector3, to: Vector3) -> bool:
	if from.distance_to(center()) > 60.0:
		return false
	for drum in _spots("blast_drum") + _spots("gas_drum"):
		var middle := world.spot(drum).position + Vector3.UP * 0.6
		if Geometry3D.get_closest_point_to_segment(middle, from, to).distance_to(middle) < 0.55:
			if world.spot(drum).prop == "gas_drum":
				vent(drum)
			else:
				blow(drum)
			return true
	return false


func _run_fuses(delta: float) -> void:
	for fuse: Array in _fuses.duplicate():
		fuse[1] -= delta
		if randf() < delta * 14.0 and world.has_spot(fuse[0]):
			effects.ember(world.spot(fuse[0]).position + Vector3.UP * 0.9)
		if fuse[1] <= 0.0:
			_fuses.erase(fuse)
			blow(fuse[0])


func blow(drum: int) -> void:
	if not world.has_spot(drum):
		return
	var at := world.spot(drum).position
	world.remove_spot(drum)
	battle.blow_up(at, Raiders.DRUM_REACH, Raiders.DRUM_DAMAGE, info.get("drum", Raiders.DRUM_DAMAGE))
	battle.noise(at, 40.0)
	for other in _spots("blast_drum"):
		if world.spot(other).position.distance_to(at) < Raiders.DRUM_REACH:
			_fuses.append([other, 0.25])
	for other in _spots("gas_drum"):
		if world.spot(other).position.distance_to(at) < Raiders.DRUM_REACH:
			vent(other)


# ---- 毒气桶 ----

## 打破了，往外冒毒雾。浓度算在 Mire.poison 里，谁都躲不开，戴着面罩才没事。
func vent(drum: int) -> void:
	if not world.has_spot(drum):
		return
	var at := world.spot(drum).position
	world.remove_spot(drum)
	Sounds.play_at("bang2", at, 0.0)
	Sounds.play_at("flame", at, 2.0)
	effects.burst(at + Vector3.UP * 0.6, Color(0.55, 0.60, 0.16), 10, 0.14)
	var cloud := GasCloud.new(Raiders.GAS_REACH, Raiders.GAS_SECONDS)
	cloud.position = Vector3(at.x, world.height(at), at.z)
	add_child(cloud)
	var shell := Shapes.add_mesh(self, Sculpts.mesh("yard_gas_drum_b"))
	shell.position = cloud.position
	_shells.append(shell)
	battle.noise(at, 14.0)




# ---- 住上人以后 ----

## 清掉以前笼子里关着两个；开了笼子他们先站在门外，等人走远了三个人一起住进来。
func _show_folk(far: float, delta: float) -> void:
	if far > _LEAVE or not world.is_loaded(WorldMap.index_at(center())):
		_drop_folk()
		return
	var stage := "home" if is_home() else "free" if state.flags.has(id + "_cage") else "caged"
	var offer := state.jobs.offer(state, id)
	# 等着人来接活的站到门口招手；少年走丢了就不在；打起来都躲进去了。
	var boy_out := "boy" in [offer, state.jobs.now]
	var hiding := state.jobs.now == "raid" and state.jobs.step in ["wait", "fight"]
	if is_home() and state.jobs.camp() in ["", id]:
		stage += "%s%s%s" % [offer, boy_out, hiding]
	if stage != _folk_stage:
		_drop_folk()
		_folk_stage = stage
		if is_home():
			var looks: Array[String] = ["folk_woman", "folk_boy", "folk_old"]
			var spots := _points("resident")
			_put_lamp(offer != "")
			for i in spots.size():
				if hiding or boy_out and id == "toll" and looks[i] == "folk_boy":
					continue
				var spot := JobSites.WAVERS[id] if i == 0 and offer != "" else spots[i]
				var way := spot.basis.z
				_put_folk(looks[i], spot.origin, atan2(-way.x, -way.z))
			if offer != "":
				_folk[0].pose = ActorModel.Pose.WAVE
		else:
			var cage := _points("cage")[0]
			for side: float in [-1.0, 1.0] if id == "toll" else [1.0]:
				var at := Vector3(side * 0.75, 0, 2.4) if stage == "free" else Vector3(side * 0.7, 0.16, 0.3)
				_put_folk("folk_old" if side < 0.0 else "folk_woman", cage * at, cage.basis.get_euler().y + PI)
	for one in _folk:
		one.animate(delta, 0.0)


func _put_folk(look: String, at: Vector3, yaw: float) -> void:
	var one := ActorModel.new(look)
	add_child(one)
	one.position = at
	one.position.y += world.height(at)
	one.rotation.y = yaw
	_folk.append(one)


## 门口的灯：有活时亮着黄的。
func _put_lamp(lit: bool) -> void:
	if state.jobs.next(id) == "" and state.jobs.camp() != id:
		return
	_lamp = JobLamp.new(lit)
	add_child(_lamp)
	_lamp.rotation.y = JobSites.WAVERS[id].basis.get_euler().y
	_lamp.position = JobSites.WAVERS[id].origin + Vector3(-0.4, 0, -1.1)
	_lamp.position.y = world.height(_lamp.position)


func _drop_folk() -> void:
	if _lamp != null:
		_lamp.queue_free()
		_lamp = null
	for one in _folk:
		one.queue_free()
	_folk.clear()
	_folk_stage = ""


func move_in() -> void:
	if is_cleared() and not is_home():
		state.flags[id + "_home"] = true
		world.refresh_landmarks()


## 跟前能不能和据点的人说话。
func near_folk(at: Vector3) -> bool:
	return is_home() and _folk.any(func(one: ActorModel) -> bool: return one.position.distance_to(at) < 2.2)


## 笼子开没开，人在不在跟前。
func near_cage(at: Vector3) -> bool:
	return is_cleared() and not is_home() and not state.flags.has(id + "_cage") and Vector2(at.x - _points("cage")[0].origin.x, at.z - _points("cage")[0].origin.z).length() < 3.2
