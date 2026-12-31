class_name Yard
extends RefCounted
## 占矿营地的矿坑：采石场东南一座挖空的石头堆，外面看是山，里头一层层往下。只算高低，摆设见 YardSights。
## 地面往下挖不了（底下是一整块大地），所以坑底就是平地，四周垒高：两层台阶、一圈坑沿，北边豁开一道口子，坡道翻进来一直到坑底。
## 台阶都卡在两米一格的格点上，每一级都陡得爬不上去，只有坡道和东边的三段斜梯能上下。

## 坑中间的世界坐标。x 是双数、z 是单数，才对得上 Relief 的格点。
const MIDDLE := Vector2(720.0, 111.0)
## 坑底，从中间算。
const FLOOR := Rect2(-18.0, -8.0, 32.0, 22.0)
## 两层台阶和坑沿各多高。
const LEDGES: Array[float] = [2.6, 5.2, 7.8]
## 离坑底多远换下一级，坑沿到哪儿开始往外落，落到哪儿是平地。
const _STEPS: Array[float] = [1.0, 7.0, 13.0]
const _RIM := 19.0
const _FOOT := 33.0
## 坡道：在坑的西边，从北面进来。x 从哪儿到哪儿，沿 z 每一处多高 [z, 高]。
const RAMP := Vector2(-19.0, -9.0)
const _DRIVE: Array[Vector2] = [Vector2(-46, 0), Vector2(-28, 3.9), Vector2(-22, 3.9), Vector2(2, 0)]
## 坡道在外头的脚，土路从马路通到这里。世界坐标。
const FOOT := Vector2(706.0, 64.0)
## 东边的斜梯，三段：[x 从、到，高的那头 z 和高度，低的那头 z 和高度]。
const STAIRS: Array[Array] = [[28.0, 30.0, 8.0, 7.8, 0.0, 5.2], [20.0, 22.0, 0.0, 5.2, 8.0, 2.6], [12.0, 14.0, 8.0, 2.6, 0.0, 0.0]]
## 吊臂站的那块石台，从北边第二层台阶伸出来。
const SPUR := Rect2(-1.0, -15.0, 6.0, 6.0)


## 这一点该多高。base 是没挖坑的时候的高度。
static func shape(at: Vector2, base: float) -> float:
	var p := at - MIDDLE
	if Ground.raw or p.x < FLOOR.position.x - _FOOT or p.x > FLOOR.end.x + _FOOT or p.y < _DRIVE[0].x or p.y > FLOOR.end.y + _FOOT:
		return base
	if p.x > RAMP.x and p.x < RAMP.y and p.y < _DRIVE[-1].x:
		var way := drive(p.y)
		return way if p.y > _DRIVE[1].x else maxf(way, base * smoothstep(_DRIVE[1].x, _DRIVE[0].x, p.y))
	for stair in STAIRS:
		if p.x > stair[0] - 0.5 and p.x < stair[1] + 0.5 and p.y >= minf(stair[2], stair[4]) and p.y <= maxf(stair[2], stair[4]):
			return remap(p.y, stair[2], stair[4], stair[3], stair[5])
	if SPUR.has_point(p):
		return LEDGES[1]
	var out := p.distance_to(p.clamp(FLOOR.position, FLOOR.end))
	if out < _STEPS[0]:
		return 0.0
	# 台阶的边不齐，像真挖出来的。斜梯那一带照直，梯子才接得上，上头那层还宽两米，绕得过梯子。
	var beside := p.x > FLOOR.end.x and p.y > -4.0 and p.y < 12.0
	var rough := 0.0 if beside else Hill.rough(at * 1.7) * 2.2
	if out < _STEPS[1] + clampf(rough, -0.9, 0.9):
		return LEDGES[0]
	if out < _STEPS[2] + (2.0 if beside else clampf(rough, -0.9, 0.9)):
		return LEDGES[1]
	return maxf(base, LEDGES[2] * minf(1.0, (_FOOT - out) / (_FOOT - _RIM)))


## 坡道沿 z 多高。
static func drive(z: float) -> float:
	for i in _DRIVE.size() - 1:
		if z <= _DRIVE[i + 1].x:
			return remap(maxf(z, _DRIVE[i].x), _DRIVE[i].x, _DRIVE[i + 1].x, _DRIVE[i].y, _DRIVE[i + 1].y)
	return 0.0


## 踩白了多少，1 是路中间：坑底、坡道和斜梯天天有人走，台阶上淡一点。
static func worn(at: Vector2) -> float:
	var p := at - MIDDLE
	if Ground.raw or not space(0.0).has_point(at):
		return 0.0
	if p.x > RAMP.x + 1.0 and p.x < RAMP.y - 1.0 and p.y < FLOOR.end.y:
		return 0.75
	var out := p.distance_to(p.clamp(FLOOR.position, FLOOR.end))
	return clampf(remap(out, 0.0, _RIM + 3.0, 0.72, 0.10), 0.0, 1.0) + Hill.rough(at * 2.3) * 0.25


static func dug(at: Vector2) -> bool:
	return not Ground.raw and Rect2(MIDDLE + FLOOR.position, FLOOR.size).grow(_RIM - 2.0).has_point(at) \
		or not Ground.raw and Rect2(MIDDLE + Vector2(RAMP.x - 4.0, _DRIVE[1].x - 4.0), Vector2(RAMP.y - RAMP.x + 8.0, 30.0)).has_point(at)


static func touches(index: int) -> bool:
	return not Ground.raw and WorldMap.area(index).intersects(space(0.0))


## 整座石头堆占的地方，世界坐标。
static func space(room: float) -> Rect2:
	return Rect2(MIDDLE + Vector2(FLOOR.position.x - _FOOT, _DRIVE[0].x), Vector2(FLOOR.size.x + _FOOT * 2.0, FLOOR.end.y + _FOOT - _DRIVE[0].x)).grow(room)


## 坑里头，连两层台阶。
static func pit() -> Rect2:
	return Rect2(MIDDLE + FLOOR.position, FLOOR.size).grow(14.0)
