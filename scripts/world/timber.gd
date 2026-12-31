class_name Timber
extends RefCounted
## 木料堆营地的坡：焦林路口南边，路边一块空地，后面一面往下滚木头的坡，坡顶是平的，能从后面走上去。只算高低，摆设见 TimberSights。

## 空地中间的世界坐标。x 是双数、z 是单数，才对得上 Relief 的格点。
const MIDDLE := Vector2(246.0, -581.0)
## 空地，从中间算，北边挨着马路。
const FLOOR := Rect2(-20.0, -13.0, 40.0, 23.0)
const TOP := 6.0
## 坡沿 z 往南：从哪儿起、到哪儿到顶、顶到哪儿、哪儿落回平地。
const _RISE: Array[float] = [11.0, 26.0, 32.0, 53.0]
## 坡顶半边多宽，再往外多远落到平地。
const _HALF := 19.0
const _SIDE := 15.0
## 三道滚木在 x 的哪儿，滚出来的印子多宽。
const LANES: Array[float] = [-10.4, 0.0, 10.4]
const LANE := 5.2
## 从空地西边绕到坡后面、爬到坡顶的小路。
const _TRAIL: Array[Vector2] = [Vector2(-17, -9), Vector2(-21, 0), Vector2(-31, 12), Vector2(-34, 27), Vector2(-27, 41), Vector2(-17, 44), Vector2(-13, 37), Vector2(-13, 31)]


static func shape(at: Vector2, base: float) -> float:
	var p := at - MIDDLE
	if not touched(p):
		return base
	var flat := base * smoothstep(0.0, 7.0, p.distance_to(p.clamp(FLOOR.position, FLOOR.end)))
	var out := absf(p.x) + Hill.rough(at * 0.9) * 4.0 - _HALF
	var side := 1.0 - smoothstep(0.0, _SIDE, out)
	var up := 0.0
	if p.y > _RISE[0] and p.y < _RISE[3]:
		up = remap(p.y, _RISE[0], _RISE[1], 0.0, TOP) if p.y < _RISE[1] else TOP * (1.0 - smoothstep(_RISE[2], _RISE[3], p.y))
	return maxf(flat, minf(up, TOP) * side)


static func touched(p: Vector2) -> bool:
	return not Ground.raw and absf(p.x) < _HALF + _SIDE + 5.0 and p.y > FLOOR.position.y - 7.0 and p.y < _RISE[3]


static func touches(index: int) -> bool:
	return not Ground.raw and WorldMap.index_at(Vector3(MIDDLE.x, 0, MIDDLE.y)) == index


## 踩白了多少：空地中间、三道滚木压出来的槽、绕到后山的小路。
static func worn(at: Vector2) -> float:
	var p := at - MIDDLE
	if not touched(p):
		return 0.0
	var best := clampf(remap(Vector2(p.x * 0.62, p.y + 2.0).length(), 5.0, 12.0, 0.75, 0.0), 0.0, 1.0) if p.y < 12.0 else 0.0
	if p.y > 4.0 and p.y < _RISE[1] + 1.0:
		for lane in LANES:
			best = maxf(best, 0.62 * smoothstep(LANE * 0.5 + 0.9, LANE * 0.5 - 0.9, absf(p.x - lane)))
	for i in _TRAIL.size() - 1:
		best = maxf(best, 0.8 * smoothstep(2.4, 0.8, p.distance_to(Geometry2D.get_closest_point_to_segment(p, _TRAIL[i], _TRAIL[i + 1]))))
	return best
