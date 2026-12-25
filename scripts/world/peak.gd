class_name Peak
extends Hill
## 能一路走上去的山：一条之字形小路从山脚绕到山顶，山顶是平的。小路以外有的地方是缓坡，有的是一级级的石壁。

## 小路半边宽，路两边多远以内慢慢接回山坡。
const TRAIL := 2.1
const _VERGE := 5.0
## 山顶平地的半径。
const TOP := 9.0

## 小路上的点：世界坐标的 x、z，y 是高度。
var trail := PackedVector3Array()


## bends 是小路拐弯的地方：[朝哪个方向（弧度，0 朝东）, 爬到几成高]，从山脚到山顶。
func _init(at: Vector2, radius: float, height: float, bends: Array[Vector2]) -> void:
	super(at, Vector2.ONE * radius, 0.0, height)
	for i in bends.size() - 1:
		var steps := 10
		for j in steps + (1 if i == bends.size() - 2 else 0):
			var here := bends[i].lerp(bends[i + 1], float(j) / steps)
			var spot := middle + Vector2.from_angle(here.x) * _out_at(here.y)
			trail.append(Vector3(spot.x, height * here.y, spot.y))


## 山坡在离山顶多远的地方有这么高，几成高算起。
func _out_at(part: float) -> float:
	var low := TOP
	var high := half.x
	for i in 12:
		var way := (low + high) * 0.5
		if _slope(way) > part:
			low = way
		else:
			high = way
	return low


## 没有石壁和起伏时的山坡，1 是山顶。
func _slope(out: float) -> float:
	var way := clampf(inverse_lerp(half.x, TOP * 0.8, out), 0.0, 1.0)
	return lerpf(way, smoothstep(0.0, 1.0, way), 0.5)


## 离小路多远，路在那儿多高。拐弯处两段路挨得很近，按远近把高度匀开，不会突然有一道坎。
func beside(at: Vector2) -> Vector2:
	const NEAR := TRAIL + 2.6
	var best := Vector2(INF, 0.0)
	var weight := 0.0
	var height := 0.0
	for i in trail.size() - 1:
		var a := Vector2(trail[i].x, trail[i].z)
		var b := Vector2(trail[i + 1].x, trail[i + 1].z)
		var t := clampf((at - a).dot(b - a) / a.distance_squared_to(b), 0.0, 1.0)
		var away := at.distance_to(a.lerp(b, t))
		var up := lerpf(trail[i].y, trail[i + 1].y, t)
		if away < best.x:
			best = Vector2(away, up)
		if away < NEAR:
			weight += (NEAR - away) * (NEAR - away)
			height += up * (NEAR - away) * (NEAR - away)
	return Vector2(best.x, height / weight) if weight > 0.0 else best


## 是不是走出来的小路，1 是路中间，边上渐渐没了。
func worn(at: Vector2) -> float:
	var top := 1.0 - smoothstep(TOP - 3.0, TOP, at.distance_to(middle))
	return maxf(top, 1.0 - smoothstep(TRAIL * 0.6, TRAIL + 0.9, beside(at).x))


func lift(at: Vector2) -> float:
	var off := at - middle
	var out := off.length()
	if out >= half.x:
		return 0.0
	var part := _slope(out)
	# 有的方向是石壁：高度收成几级台阶。
	var rocky := smoothstep(0.0, 0.25, Hill.rough(middle + off.normalized() * 30.0 + Vector2(0, 70)))
	var level := part * 4.0
	var shelf := (floorf(level) + smoothstep(0.30, 0.70, level - floorf(level))) / 4.0
	var up := tall * lerpf(part, shelf, rocky * 0.85)
	# 山腰最颠簸，山顶和山脚平下来。
	up += Hill.rough(at * 1.6) * 2.2 * sin(PI * part)
	var path := beside(at)
	up = lerpf(path.y, up, smoothstep(TRAIL, _VERGE, path.x))
	return maxf(0.0, up)
