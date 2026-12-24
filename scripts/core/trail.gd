class_name Trail
extends RefCounted
## 车走过的路。挂在后面的车厢沿着它走，倒车时车和车厢都顺着它退回去，所以不会甩尾也不会打折。
## 不碰画面：只记姿势、算姿势。旧的在前，新的在后；车现在在哪儿由调用的人给。
## 做法是自己写的。看过 godot-demo-projects 的 truck_town（MIT），那是用物理铰链真拖，手机上难开，没有用。

## 隔多远记一次、最多记多长、存档时隔多远留一个。
const STEP := 0.25
const KEEP := 60.0
const SAVE_STEP := 1.0
## 路不够长时往后直着补多少。
const _SPARE := 30.0

var poses: Array[Transform3D] = []
## 最旧的几个是直着往后猜的，车没真的走过。
var _guessed := 0


## 忘掉以前的路，当作一直是直着开过来的。
func reset(pose: Transform3D) -> void:
	poses.clear()
	for i in range(ceili(_SPARE / STEP), 0, -1):
		poses.append(pose.translated_local(Vector3.BACK * STEP * i))
	_guessed = poses.size()


## 车被挪到了别处，这条路接不上了。
func is_lost(pose: Transform3D) -> bool:
	return poses.is_empty() or poses[-1].origin.distance_to(pose.origin) > 1.5 or poses[-1].basis.z.dot(pose.basis.z) < 0.5


## 往前开了一点。
func extend(pose: Transform3D) -> void:
	if is_lost(pose):
		reset(pose)
	if poses[-1].origin.distance_to(pose.origin) < STEP:
		return
	poses.append(pose)
	if poses.size() > KEEP / STEP * 1.5:
		var extra := poses.size() - ceili(KEEP / STEP)
		poses = poses.slice(extra)
		_guessed = maxi(0, _guessed - extra)


## 后面没挂东西，自己打着方向倒车：已经跑到车前面去的那一截不要了。
func trim(pose: Transform3D) -> void:
	var inverse := pose.affine_inverse()
	while poses.size() > 1 and (inverse * poses[-1].origin).z < STEP:
		poses.pop_back()
	if is_lost(pose):
		reset(pose)


## 从 pose 顺着原路退回去 distance 米，返回退到哪儿。
func retrace(pose: Transform3D, distance: float) -> Transform3D:
	if is_lost(pose):
		reset(pose)
	while distance > 0.0:
		if poses.size() < 2:
			_lengthen()
		var gap := pose.origin.distance_to(poses[-1].origin)
		if gap > distance:
			return pose.interpolate_with(poses[-1], distance / gap).orthonormalized()
		distance -= gap
		pose = poses.pop_back()
		_guessed = mini(_guessed, poses.size())
	return pose


## 最旧的一头再直着补一截。
func _lengthen() -> void:
	var oldest := poses[0]
	var more: Array[Transform3D] = []
	for i in range(ceili(_SPARE / STEP), 0, -1):
		more.append(oldest.translated_local(Vector3.BACK * STEP * i))
	_guessed += more.size()
	poses = more + poses


## 每节车厢停在哪儿。pose 是车，hook 是车钩在车中心后面多远；
## 每节给 x 钩子到车轴多远、y 车轴到下一个钩子多远。车厢的原点在车轴下面的地上，车头朝 -Z。
func place(pose: Transform3D, hook: float, sizes: Array[Vector2]) -> Array[Transform3D]:
	var result: Array[Transform3D] = []
	if is_lost(pose):
		reset(pose)
	var coupling := pose * Vector3(0, 0, hook)
	var wanted := hook
	var passed := 0.0
	var index := poses.size()
	var from := pose.origin
	for size in sizes:
		var axle := from
		while true:
			index -= 1
			if index < 0:
				var before := poses.size()
				_lengthen()
				index += poses.size() - before
			var to := poses[index].origin
			var step := from.distance_to(to)
			# 先走过车钩那里，再找离车钩正好一个拖杆远的地方。
			if passed + step >= wanted and to.distance_to(coupling) >= size.x:
				var near := from.distance_to(coupling)
				var far := to.distance_to(coupling)
				axle = from.lerp(to, clampf((size.x - near) / maxf(0.001, far - near), 0.0, 1.0))
				passed += from.distance_to(axle)
				from = axle
				# 这一段还没走完，下一节接着用。
				index += 1
				break
			passed += step
			from = to
		var way := (coupling - axle) * Vector3(1, 0, 1)
		var turn := atan2(-way.x, -way.z) if way.length() > 0.1 else pose.basis.get_euler().y
		# 拐得急的时候路上那一点差一点点，朝向对就行，钩子一定要连着。
		var facing := Basis(Vector3.UP, turn)
		var placed := Transform3D(facing, coupling - facing * Vector3(0, 0, -size.x))
		result.append(placed)
		coupling = placed * Vector3(0, 0, size.y)
		wanted = passed + size.y
	return result


## 最后面那节是不是停在猜出来的那一段上：倒车倒到没走过的地方，要看看会不会撞墙。
func is_guess(axle: Vector3) -> bool:
	return _guessed > 0 and poses[_guessed - 1].origin.distance_to(axle) < 1.0 \
		or range(0, _guessed, 4).any(func(i: int) -> bool: return poses[i].origin.distance_to(axle) < 1.0)


# ---- 存档 ----

func to_array() -> Array:
	var result: Array = []
	for i in range(poses.size() - 1, _guessed - 1, -roundi(SAVE_STEP / STEP)):
		var pose := poses[i]
		result.push_front([snappedf(pose.origin.x, 0.01), snappedf(pose.origin.z, 0.01), snappedf(pose.basis.get_euler().y, 0.001)])
	return result


func from_array(data: Variant, car: Transform3D) -> void:
	poses.clear()
	_guessed = 0
	for item: Variant in data if data is Array else []:
		if item is Array and item.size() == 3:
			poses.append(Transform3D(Basis(Vector3.UP, float(item[2])), Vector3(float(item[0]), 0, float(item[1]))))
	if is_lost(car):
		reset(car)
