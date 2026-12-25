class_name Ground
extends RefCounted
## 全图地面的底图：哪儿是土路、哪儿长草、哪儿露沙，还有平地上缓缓的起伏。一米一个像素，存在 assets/world/ground.png，
## 由 tools/bake_ground.gd 照着每一格的平面图提前画好，开局直接读。地面材质、草丛和坡面都从这一份来，所以对得上。
## 改了平面图、马路或水岸要重画一遍，不然房子可能被土埋住，test_world 会查。

const PICTURE := "res://assets/world/ground.png"
## 起伏最高几米，图里透明度 255 就是这么高。
const TALL := 8.0

## 画图的时候开着：平面图按全平的地来摆，也不摆路标物。
static var raw := false
static var patch: FastNoiseLite

static var _image: Image
static var _bytes := PackedByteArray()
static var _corner := Vector2.ZERO
static var _wide := 0
static var _deep := 0


## 在主线程里先准备好，别的线程只读。
static func warm_up() -> void:
	if patch == null:
		var noise := FastNoiseLite.new()
		noise.seed = 19
		noise.frequency = 0.021
		noise.fractal_octaves = 3
		noise.fractal_gain = 0.45
		patch = noise
	if _image == null and not raw:
		_image = load(PICTURE)
		_corner = WorldMap.bounds().position
		_wide = _image.get_width()
		_deep = _image.get_height()
		_bytes = _image.get_data()


## 给地面材质用的图，盖住整张地图。
static func picture() -> Image:
	warm_up()
	return _image


## 这一点地上是什么，0 到 1：r 土路，g 草有多密，b 裸土。
static func cover(at: Vector2) -> Color:
	if _bytes.is_empty():
		warm_up()
	var spot := Vector2i((at - _corner).floor()).clamp(Vector2i.ZERO, Vector2i(_wide - 1, _deep - 1))
	var key := (spot.y * _wide + spot.x) * 4
	return Color8(_bytes[key], _bytes[key + 1], _bytes[key + 2])


## 平地上的起伏，路边、屋子周围和水边是 0。土坡另外算，叠在它上面。
static func swell(at: Vector2) -> float:
	if raw:
		return 0.0
	if _bytes.is_empty():
		warm_up()
	var local := at - _corner - Vector2.ONE * 0.5
	var x := clampi(floori(local.x), 0, _wide - 2)
	var y := clampi(floori(local.y), 0, _deep - 2)
	var u := clampf(local.x - x, 0.0, 1.0)
	var v := clampf(local.y - y, 0.0, 1.0)
	var key := (y * _wide + x) * 4 + 3
	var below := key + _wide * 4
	return lerpf(lerpf(_bytes[key], _bytes[key + 4], u), lerpf(_bytes[below], _bytes[below + 4], u), v) * TALL / 255.0


## 草和裸土怎么分：lush 越大草越多，off 是离土路的边多远，路上是负的。画底图和摆干草荒原都用这一条。
static func paint(at: Vector2, lush: float, off: float) -> Color:
	var path := smoothstep(0.5, -0.6, off + patch.get_noise_2dv(at * 9.0) * 1.1)
	lush += patch.get_noise_2dv(at) * 1.7
	return Color(path, smoothstep(0.24, 0.86, lush) * smoothstep(0.2, 4.5, off), smoothstep(0.34, -0.10, lush) * (1.0 - path))


## 路和草的边都弯一弯，不会一道直线。
static func bend(at: Vector2) -> Vector2:
	return Vector2(patch.get_noise_2dv(at * 0.8 + Vector2(900, 0)), patch.get_noise_2dv(at * 0.8 - Vector2(0, 900))) * 3.0


## 树爱长在哪儿，-1 到 1：高的地方成丛，低的地方空着。
static func grove(at: Vector2) -> float:
	if patch == null:
		warm_up()
	return patch.get_noise_2dv(at * 1.5 + Vector2(-2300, 1700)) * 1.8
