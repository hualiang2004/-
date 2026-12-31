class_name Posse
extends Stronghold
## 据点派的活里的掠夺者：去农场路上的路障（block）和来抢收费站的人（raid）。
## 打法全照营地，不一样的只有：接了活才在，没有笼子和战利品，不会变成据点；来抢的人多半去砸门。

## 都倒下或者跑光了。
signal beaten
## 门挨了一下。
signal door_hit(at: Vector3)

const _JOBS: Dictionary[String, String] = {"block": "patient", "raid": "raid"}

## 这会儿场上有他们。
var up := false:
	set(value):
		if up and not value:
			_send_off()
		up = value


func is_here() -> bool:
	return up


func is_home() -> bool:
	return false


func move_in() -> void:
	pass


func _show_folk(_far: float, _delta: float) -> void:
	pass


func tick(delta: float) -> void:
	if not up:
		return
	super(delta)
	# 路障的人老远看见车开过来就动手，从野地里绕远一点他们看不见。
	if id == "block" and not alarmed and not men.is_empty() and battle.driving and _here().distance_to(center()) < Jobs.BLOCK_SIGHT * battle.sight_share:
		_raise(center(), 999.0)


func _is_gone(number: int) -> bool:
	return super(number) or number in state.jobs.absent(_JOBS[id], Raiders.CREWS[id])


func _check_clear() -> void:
	if is_cleared() or men.any(func(man: Raider) -> bool: return is_instance_valid(man) and man.alive and man.role != Raider.Role.FLEE):
		return
	if id == "block":
		for i in Raiders.CREWS[id].size():
			if not _is_gone(i) and not men.any(func(man: Raider) -> bool: return man.number == i):
				return
		state.flags["block_clear"] = true
	alarmed = false
	beaten.emit()


# ---- 来抢的人 ----

func _fill() -> void:
	if id != "raid":
		super()


func _stand_down() -> void:
	if id != "raid":
		super()


## 来一拨，post 是 first 或者 second。
func send(post: String) -> void:
	var crew := Raiders.CREWS[id]
	for i in crew.size():
		if crew[i][1] != post or _is_gone(i):
			continue
		var man := _enlist(i)
		if crew[i].size() > 3:
			man.max_health *= Jobs.RAID_CHIEF
			man.health = man.max_health
			man.scale = Vector3.ONE * 1.1
	_raise(center(), 999.0)


## 人离得近的冲人，最多两个，别的都去砸门。
func _give_orders() -> void:
	super()
	if id != "raid":
		return
	var target := aim_at()
	for man in men:
		if man.is_blade() and man.role != Raider.Role.PATCH and not man.is_out():
			man.chore = man.role != Raider.Role.RUSH or man.position.distance_to(target) > Jobs.RAID_TEMPT


func door_at(man: Raider) -> Vector3:
	var spots := _points("door")
	return spots[man.number % spots.size()].origin


func door_struck(man: Raider, amount: float) -> void:
	state.jobs.door = maxf(0.0, state.jobs.door - amount)
	door_hit.emit(man.position - man.basis.z * 0.8 + Vector3.UP * 1.1)
