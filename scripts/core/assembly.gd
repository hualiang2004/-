class_name Assembly
extends RefCounted
## 把部件自由拼在一起：任意位置、任意角度，只要求贴着已有的东西。
## 武器和车壳用的是同一套拼法。纯计算，不碰画面。


class Piece:
	var id: String
	var parent: int ## 贴在第几件上，-1 表示贴在底座（车壳）上，或自己就是握把
	var pose: Transform3D ## 相对整件武器或车的位置
	# 贴在哪一点、朝哪边、转了多少度，装好以后还能原地调整。
	var point := Vector3.ZERO
	var normal := Vector3.UP
	var spin := 0.0
	var tilt := 0.0


## 射线打到的地方。
class Hit:
	var piece := -1
	var point := Vector3.ZERO
	var normal := Vector3.UP
	var distance := INF


## 拼到一起时略微陷进去，看起来是焊牢的。
const _SINK := 0.01

var pieces: Array[Piece] = []
var limit := 14
## 底座的外框，例如车身的几个方块；武器没有底座。
var base: Array[AABB] = []


func add(id: String, parent: int, pose: Transform3D) -> bool:
	if pieces.size() >= limit or not Components.ALL.has(id):
		return false
	var piece := Piece.new()
	piece.id = id
	piece.parent = parent
	piece.pose = pose
	piece.point = pose.origin
	piece.normal = pose.basis.z.normalized()
	pieces.append(piece)
	return true


## 按手指点中的位置贴上一件。hit 为空时是第一件，也就是握把。
func place(id: String, hit: Hit, spin: float, tilt: float) -> bool:
	if hit == null:
		return add(id, -1, Transform3D.IDENTITY)
	if not add(id, hit.piece, pose_on(id, hit, spin, tilt)):
		return false
	_remember(pieces[-1], hit, spin, tilt)
	return true


## 把装好的一件挪到别处，贴在它上面的跟着走。返回它的新编号。
func move(index: int, hit: Hit, spin: float, tilt: float) -> int:
	var piece := pieces[index]
	var next := pose_on(piece.id, hit, spin, tilt)
	var change := next * piece.pose.affine_inverse()
	for i: int in family(index):
		var other := pieces[i]
		other.pose = change * other.pose
		other.point = change * other.point
		other.normal = (change.basis * other.normal).normalized()
	piece.pose = next
	piece.parent = hit.piece
	_remember(piece, hit, spin, tilt)
	_sort()
	return pieces.find(piece)


## 原地转一转，不换位置。
func adjust(index: int, spin: float, tilt: float) -> void:
	var piece := pieces[index]
	var hit := Hit.new()
	hit.piece = piece.parent
	hit.point = piece.point
	hit.normal = piece.normal
	move(index, hit, spin, tilt)


## 这一件和贴在它上面的所有部件。
func family(index: int) -> Dictionary:
	var members := {index: true}
	for i in range(index + 1, pieces.size()):
		if members.has(pieces[i].parent):
			members[i] = true
	return members


static func _remember(piece: Piece, hit: Hit, spin: float, tilt: float) -> void:
	piece.point = hit.point
	piece.normal = hit.normal
	piece.spin = spin
	piece.tilt = tilt


## 保证每一件都排在它所贴的那一件后面。
func _sort() -> void:
	var parents := pieces.map(func(piece: Piece) -> Piece: return pieces[piece.parent] if piece.parent >= 0 else null)
	var sorted: Array[Piece] = []
	while sorted.size() < pieces.size():
		for i in pieces.size():
			if not pieces[i] in sorted and (parents[i] == null or parents[i] in sorted):
				sorted.append(pieces[i])
	for i in pieces.size():
		pieces[i].parent = sorted.find(parents[i]) if parents[i] != null else -1
	pieces = sorted


## 拆下一件，贴在它上面的也一起掉下来。返回掉下来的部件编号。
func remove(index: int) -> Array[String]:
	var falling := family(index)
	var dropped: Array[String] = []
	var kept: Array[Piece] = []
	var moved := {-1: -1}
	for i in pieces.size():
		if falling.has(i):
			dropped.append(pieces[i].id)
		else:
			moved[i] = kept.size()
			kept.append(pieces[i])
	for piece in kept:
		piece.parent = moved[piece.parent]
	pieces = kept
	return dropped


## 从 from 沿 direction 看过去，最先碰到的是哪一件的哪个面。没碰到返回 null。
## skip 里的部件当作不存在。
func raycast(from: Vector3, direction: Vector3, skip := {}) -> Hit:
	var best := Hit.new()
	for box in base:
		_hit_box(best, -1, Transform3D.IDENTITY, box, from, direction)
	for i in pieces.size():
		if not skip.has(i):
			_hit_box(best, i, pieces[i].pose, Components.bounds(pieces[i].id), from, direction)
	return best if best.distance < INF else null


## 同 raycast，但没点准时吸附到离视线最近的地方，手指不用对得很准。
func snap(from: Vector3, direction: Vector3, skip := {}) -> Hit:
	var hit := raycast(from, direction, skip)
	if hit != null:
		return hit
	var best := Vector3.ZERO
	var best_distance := INF
	for i in range(-base.size(), pieces.size()):
		if skip.has(i):
			continue
		var pose := pieces[i].pose if i >= 0 else Transform3D.IDENTITY
		var box := Components.bounds(pieces[i].id) if i >= 0 else base[-i - 1]
		var near := pose * box.get_center()
		# 视线上离盒子最近的点和盒子上离视线最近的点互相逼近几次。
		for step in 4:
			var along := from + direction * maxf(0.0, (near - from).dot(direction))
			near = pose * (pose.affine_inverse() * along).clamp(box.position, box.end)
		var distance := near.distance_to(from + direction * maxf(0.0, (near - from).dot(direction)))
		if distance < best_distance:
			best_distance = distance
			best = near.lerp(pose * box.get_center(), 0.04)
	return raycast(from, (best - from).normalized(), skip) if best_distance < INF else null


## 把部件贴到某个面上的姿势。spin 是绕表面转的角度，tilt 是放倒的角度（0 立着，90 平贴）。
static func pose_on(id: String, hit: Hit, spin: float, tilt: float) -> Transform3D:
	var up := hit.normal.normalized()
	# 以前方为基准，转 0° 时放倒后总是朝前，方便接枪管。
	var ahead := Vector3.BACK if absf(up.dot(Vector3.BACK)) < 0.9 else Vector3.UP
	var forward := (ahead - up * ahead.dot(up)).normalized()
	var standing := Basis(up.cross(forward) * -1.0, forward * -1.0, up).orthonormalized()
	if standing.determinant() < 0.0:
		standing.x = -standing.x
	var turn := Basis(up, deg_to_rad(spin)) * standing * Basis(Vector3.RIGHT, deg_to_rad(tilt))
	# 找到最靠里的角，让它刚好贴住表面。
	var lowest := INF
	var box := Components.bounds(id)
	for i in 8:
		lowest = minf(lowest, (turn * box.get_endpoint(i)).dot(up))
	var pose := Transform3D(turn, hit.point - up * (lowest + _SINK))
	# 斜着放时只有一条边着地，把那条边移到点中的位置，免得悬在边缘外面。
	var touching: Array[Vector3] = []
	for i in 8:
		var corner := turn * box.get_endpoint(i)
		if corner.dot(up) < lowest + 0.001:
			touching.append(corner)
	if touching.size() <= 2:
		var middle := (touching[0] + touching[-1]) * 0.5
		pose.origin -= middle - up * middle.dot(up)
	return pose


## 整体外框，没有部件时是空的。
func bounds() -> AABB:
	var total := AABB()
	for i in pieces.size():
		var box := pieces[i].pose * Components.bounds(pieces[i].id)
		total = box if i == 0 else total.merge(box)
	return total


func sum(key: String) -> float:
	var total := 0.0
	for piece in pieces:
		total += Components.ALL[piece.id].get(key, 0.0)
	return total


func to_array() -> Array:
	return pieces.map(func(piece: Piece) -> Dictionary:
		var turn := piece.pose.basis.get_rotation_quaternion()
		var at := piece.pose.origin
		return {"id": piece.id, "on": piece.parent,
			"at": [at.x, at.y, at.z], "turn": [turn.x, turn.y, turn.z, turn.w],
			"face": [piece.point.x, piece.point.y, piece.point.z, piece.normal.x, piece.normal.y, piece.normal.z],
			"spin": piece.spin, "tilt": piece.tilt})


## 认不出或写坏的部件跳过；贴在它上面的改为贴在底座上。
func from_array(data: Variant) -> void:
	pieces.clear()
	var moved := {-1: -1}
	var index := -1
	for item: Variant in data if data is Array else []:
		index += 1
		if not item is Dictionary or not Components.ALL.has(str(item.get("id"))):
			continue
		var at: Variant = item.get("at")
		var turn: Variant = item.get("turn")
		if not at is Array or not turn is Array or at.size() != 3 or turn.size() != 4:
			continue
		var rotation := Quaternion(float(turn[0]), float(turn[1]), float(turn[2]), float(turn[3]))
		if rotation.length_squared() < 0.5:
			continue
		var pose := Transform3D(Basis(rotation.normalized()),
			Vector3(float(at[0]), float(at[1]), float(at[2])))
		if add(str(item["id"]), moved.get(int(item.get("on", -1)), -1), pose):
			moved[index] = pieces.size() - 1
			var face: Variant = item.get("face")
			if face is Array and face.size() == 6:
				var piece := pieces[-1]
				piece.point = Vector3(float(face[0]), float(face[1]), float(face[2]))
				piece.normal = Vector3(float(face[3]), float(face[4]), float(face[5])).normalized()
				piece.spin = float(item.get("spin", 0))
				piece.tilt = float(item.get("tilt", 0))


static func _hit_box(
		best: Hit, index: int, pose: Transform3D, box: AABB, from: Vector3, direction: Vector3) -> void:
	var inverse := pose.affine_inverse()
	var local: Variant = box.intersects_ray(inverse * from, inverse.basis * direction)
	if local == null:
		return
	var point: Vector3 = pose * (local as Vector3)
	var distance := from.distance_to(point)
	if distance >= best.distance:
		return
	best.piece = index
	best.point = point
	best.distance = distance
	# 离哪个面最近，法线就朝哪边。
	var from_center: Vector3 = (local - box.get_center()) / (box.size * 0.5).max(Vector3.ONE * 0.001)
	var axis := from_center.abs().max_axis_index()
	var normal := Vector3.ZERO
	normal[axis] = signf(from_center[axis])
	best.normal = (pose.basis * normal).normalized()
