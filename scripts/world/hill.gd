class_name Hill
extends RefCounted
## 一座土坡或石头山。只算高度，不碰画面，别的线程也能用。
## 刚摆下时是陡的，占多大地方按这个算；东西都摆好以后 ease 一下，土坡变缓，石头山留出一条上山的坡道。
## 山脊一直是陡的，挡着路。更高、有盘山小路的见 Peak。

## ROUND 圆圆的土坡    MESA 一层层的平顶红岩    CRAG 尖的石头山    RIDGE 一长条石头山，half.x 是半条长，half.y 是半边宽
enum Kind { ROUND, MESA, CRAG, RIDGE }

var middle: Vector2
## 两个方向的半径。
var half: Vector2
var turn: float
var tall: float
var kind := Kind.ROUND
## 山上挖掉的一块，世界坐标，开路用。
var cut := Rect2()

## 坡道半边宽，两边多远以内接回石壁；山顶平地的半径。
const RAMP := 2.2
const _EDGE := 4.6
const _FLAT := 3.4
## 缓下来以后，最高是半径的几成。
const _EASY := 0.52

## 走得上去了没有。
var eased := false
## 坡道朝长轴的哪一头，从离中心多远的地方起步。
var _side := 1.0
var _foot := 0.0

static var _noise: FastNoiseLite


func _init(at: Vector2, radii: Vector2, angle: float, height: float, look := Kind.ROUND) -> void:
	if _noise == null:
		warm_up()
	middle = at
	half = radii
	turn = angle
	tall = height
	kind = look


## 在主线程里先准备好。
static func warm_up() -> void:
	_noise = FastNoiseLite.new()
	_noise.seed = 31
	_noise.frequency = 0.055
	_noise.fractal_octaves = 3


## 全图共用的起伏，-1 到 1。
static func rough(at: Vector2) -> float:
	return _noise.get_noise_2dv(at)


## 最多伸出去多远。
func reach() -> float:
	return half.x + half.y if kind == Kind.RIDGE else maxf(half.x, half.y)


## 让人走得上去。toward 是坡道尽量朝着的地方，占地不变。
func ease(toward: Vector2) -> void:
	if kind == Kind.RIDGE:
		return
	eased = false
	if kind == Kind.ROUND:
		tall = minf(tall, minf(half.x, half.y) * _EASY)
	else:
		_side = 1.0 if (toward - middle).rotated(-turn).x >= 0.0 else -1.0
		_foot = half.x
		while _foot > _FLAT + 3.0 and lift(middle + Vector2(_side * _foot, 0).rotated(turn)) <= 0.0:
			_foot -= 0.5
		tall = minf(tall, (_foot - _FLAT) * _EASY)
	eased = true


## 是不是踩出来的坡道，1 是路中间。
func worn(at: Vector2) -> float:
	if not eased or kind == Kind.ROUND or at.distance_to(middle) > _foot + 1.0:
		return 0.0
	var local := (at - middle).rotated(-turn)
	var way := 1.0 - smoothstep(RAMP * 0.4, RAMP + 0.8, absf(local.y)) if local.x * _side > 0.0 else 0.0
	return maxf(way, 1.0 - smoothstep(_FLAT * 0.6, _FLAT + 0.6, local.length()))


## 世界坐标的一点有多高，坡外面是 0。
func lift(at: Vector2) -> float:
	var off := at - middle
	if absf(off.x) > reach() or absf(off.y) > reach():
		return 0.0
	if cut.has_point(at):
		return 0.0
	var bump := _noise.get_noise_2dv(at)
	var local := off.rotated(-turn)
	var far := Vector2(maxf(0.0, absf(local.x) - half.x), local.y).length() / half.y if kind == Kind.RIDGE else (local / half).length()
	far *= 1.0 + maxf(0.0, bump * 0.55 + 0.12)
	if far >= 1.0:
		return 0.0
	if eased and kind == Kind.ROUND:
		# 山顶留一小块平的，四面都是缓坡。
		var way := minf(1.0, (1.0 - far) / 0.82)
		return tall * lerpf(way, smoothstep(0.0, 1.0, way), 0.6) * (1.0 + bump * 0.18)
	var up := _rock(at, 1.0 - far * far, bump)
	if not eased:
		return up
	var side := 1.0 - smoothstep(RAMP, _EDGE, absf(local.y)) if local.x * _side > 0.0 else 0.0
	var top := 1.0 - smoothstep(_FLAT, _FLAT + 2.6, local.length())
	return lerpf(up, tall * clampf(inverse_lerp(_foot, _FLAT, local.x * _side), 0.0, 1.0) if side > 0.0 else tall, maxf(side, top))


## 没缓下来的样子，fall 是从山脚到山顶的 0 到 1。
func _rock(at: Vector2, fall: float, bump: float) -> float:
	match kind:
		Kind.MESA:
			# 三级台阶，每级都是直壁。
			var step := smoothstep(0.0, 0.10, fall) * 0.40 + smoothstep(0.34, 0.44, fall) * 0.34 + smoothstep(0.66, 0.74, fall) * 0.26
			return tall * step * (1.0 + bump * 0.12)
		Kind.CRAG, Kind.RIDGE:
			var spike := absf(_noise.get_noise_2dv(at * 2.1 + Vector2(90, 0)))
			return tall * pow(fall, 0.65) * (1.0 - spike * 0.75)
	return tall * pow(fall, 0.8) * (1.0 + bump * 0.45)
