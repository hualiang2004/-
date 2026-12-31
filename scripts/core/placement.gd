class_name Placement
extends RefCounted
## 车里摆着的一件东西。位置随便放、角度随便转，只有五种放法（见 Catalog 的 on）：
## floor 地上    wall 挂墙上    ceiling 吊在车顶    rug 铺地上，能踩    small 小摆件，地上、桌上都行
##
## 坐标以地板中线、第一排为原点：x 离中线多远，y 离地多高，z 往车尾多远，单位米。
## 正面朝自己的 +X；turn 是绕竖轴转的角度，0 朝右、90 朝车头、180 朝左、270 朝车尾。

## 挨在一起时允许叠进去这么一点，摆起来不较劲。
## 多出来的零头是故意的：摆的位置都是整毫米，刚好挤到 3 厘米的，搬一下桌子的小数误差不会让它们变成撞上。
const SLACK := 0.0301

var id: String
var at: Vector3
var turn: float
## 灯关着，或者音乐停着。
var off := false
## 在第几层，0 是底层。坐标从自己那一层的地板算起。
var storey := 0


func _init(facility: String, where: Vector3, degrees: float, on_storey := 0) -> void:
	id = facility
	# 和存档一样精确到毫米，摆得下的读档以后一定还摆得下。
	at = where.snappedf(0.001)
	turn = fposmod(degrees, 360.0)
	storey = on_storey


func on() -> String:
	return Catalog.FACILITIES[id].get("on", "floor")


func pose() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), at)


## 自身坐标里占的盒子。能放东西的家具只算到台面高。
func box() -> AABB:
	var result := Catalog.bounds(id)
	if Catalog.FACILITIES[id].has("top"):
		result.size.y = Catalog.FACILITIES[id]["top"] - result.position.y
	return result


## 转过以后横向和纵向各伸出多远，用来贴墙和卡在车厢里。
func extents() -> Rect2:
	var result := Rect2()
	for i in 4:
		var corner := _corner(i) - Vector2(at.x, at.z)
		result = Rect2(corner, Vector2.ZERO) if i == 0 else result.expand(corner)
	return result


## 俯视时这一点在不在它的范围里。
func covers(point: Vector2) -> bool:
	var local := pose().affine_inverse() * Vector3(point.x, 0, point.y)
	var own := box()
	return local.x > own.position.x and local.x < own.end.x and local.z > own.position.z and local.z < own.end.z


## 两件东西有没有撞在一起。
func overlaps(other: Placement, slack := SLACK) -> bool:
	if storey != other.storey or on() == "rug" or other.on() == "rug":
		return false
	var mine := box()
	var theirs := other.box()
	if at.y + mine.position.y > other.at.y + theirs.end.y - slack or other.at.y + theirs.position.y > at.y + mine.end.y - slack:
		return false
	# 俯视的两个斜矩形：沿着四条边的方向看，只要有一个方向分得开就没撞上。
	for source: Placement in [self, other]:
		for angle: float in [0.0, 90.0]:
			var axis := Vector2.RIGHT.rotated(-deg_to_rad(source.turn + angle))
			var a := _shadow(axis)
			var b := other._shadow(axis)
			if a.y - slack < b.x or b.y - slack < a.x:
				return false
	return true


func _shadow(axis: Vector2) -> Vector2:
	var low := INF
	var high := -INF
	for i in 4:
		var along := _corner(i).dot(axis)
		low = minf(low, along)
		high = maxf(high, along)
	return Vector2(low, high)


func _corner(index: int) -> Vector2:
	var own := box()
	var corner := pose() * Vector3(own.position.x if index in [0, 3] else own.end.x, 0, own.position.z if index < 2 else own.end.z)
	return Vector2(corner.x, corner.z)
