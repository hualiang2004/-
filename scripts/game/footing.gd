class_name Footing
extends RefCounted
## 车轮怎么踩在地上：按四个轮子底下的高低，算出车该抬多高、歪多少。只算姿势，不碰画面。
## 走过的路、存档里的位置都只记平的（x、z 和朝向），要摆到地上时再来这里算一遍。

## 轮子在离中心几成远的地方。
const _WHEELS := 0.32


## 去掉高低和倾斜，只留位置和朝向。
static func flat(pose: Transform3D) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, pose.basis.get_euler().y), Vector3(pose.origin.x, 0, pose.origin.z))


## 踩到地上的样子。box 是车身外框，height 问世界坐标的一点地面有多高。
static func settle(pose: Transform3D, box: AABB, height: Callable) -> Transform3D:
	var level := flat(pose)
	var middle := box.get_center().z
	var ahead := Vector3(0, 0, box.size.z * _WHEELS)
	var side := Vector3(box.size.x * _WHEELS, 0, 0)
	var feet: Array[Vector3] = []
	for at: Vector3 in [-ahead - side, -ahead + side, ahead - side, ahead + side]:
		var foot := level * (at + Vector3(0, 0, middle))
		foot.y = height.call(foot)
		feet.append(foot)
	if feet.all(func(foot: Vector3) -> bool: return foot.y == 0.0):
		return level
	var back := (feet[2] + feet[3] - feet[0] - feet[1]).normalized()
	var right := (feet[1] + feet[3] - feet[0] - feet[2]).normalized()
	var up := back.cross(right).normalized()
	var basis := Basis(up.cross(back), up, back).orthonormalized()
	var center := (feet[0] + feet[1] + feet[2] + feet[3]) * 0.25
	# 骑在坎上时，肚子底下那块地可能更高，抬到不蹭着。
	center.y = maxf(center.y, height.call(center))
	# 轮子的中点不一定是车的原点；位置还是原来的，只取高低。
	var rise := (center - level.origin).dot(up) / up.y
	return Transform3D(basis, level.origin + Vector3.UP * rise)


## 歪了多少度，平地是 0。
static func tilt(pose: Transform3D) -> float:
	return rad_to_deg(pose.basis.y.angle_to(Vector3.UP))
