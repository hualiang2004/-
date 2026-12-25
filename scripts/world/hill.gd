class_name Hill
extends RefCounted
## 一座土坡或石头山，太陡走不上去；能走上去的见 Peak。只算高度，不碰画面，别的线程也能用。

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
	var fall := 1.0 - far * far
	match kind:
		Kind.MESA:
			# 三级台阶，每级都是直壁。
			var step := smoothstep(0.0, 0.10, fall) * 0.40 + smoothstep(0.34, 0.44, fall) * 0.34 + smoothstep(0.66, 0.74, fall) * 0.26
			return tall * step * (1.0 + bump * 0.12)
		Kind.CRAG, Kind.RIDGE:
			var spike := absf(_noise.get_noise_2dv(at * 2.1 + Vector2(90, 0)))
			return tall * pow(fall, 0.65) * (1.0 - spike * 0.75)
	return tall * pow(fall, 0.8) * (1.0 + bump * 0.45)
