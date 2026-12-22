class_name Assembly
extends RefCounted
## 把部件自由拼在一起：任意位置、任意角度，只要求贴着已有的东西。
## 武器和车壳用的是同一套拼法。纯计算，不碰画面。


class Piece:
	var id: String
	var parent: int ## 贴在第几件上，-1 表示贴在底座（车壳）上，或自己就是握把
	var pose: Transform3D ## 相对整件武器或车的位置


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
	pieces.append(piece)
	return true


## 拆下一件，贴在它上面的也一起掉下来。返回掉下来的部件编号。
func remove(index: int) -> Array[String]:
	var falling := {index: true}
	for i in range(index + 1, pieces.size()):
		if falling.has(pieces[i].parent):
			falling[i] = true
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
func raycast(from: Vector3, direction: Vector3) -> Hit:
	var best := Hit.new()
	for box in base:
		_hit_box(best, -1, Transform3D.IDENTITY, box, from, direction)
	for i in pieces.size():
		_hit_box(best, i, pieces[i].pose, Components.bounds(pieces[i].id), from, direction)
	return best if best.distance < INF else null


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
			"at": [at.x, at.y, at.z], "turn": [turn.x, turn.y, turn.z, turn.w]})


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
