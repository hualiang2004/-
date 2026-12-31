class_name Moods
extends RefCounted
## 各个时刻的光影：太阳、影子、天空、雾、远山、后处理和飘在空中的东西。SkyLight 每隔一会儿来取一份混好的。
##
## sun 太阳或月亮的颜色    shade 影子里的颜色，也就是环境光    sky 天空从上到下三段    haze 雾和天边的颜色    near、far 雾从几米开始、到几米全白
## hills 远山最近一层、最远一层    disc 画出来的太阳，disc_size 是它的角半径，弧度    cover 云有多少    dust 落在东西上的沙
## glow 辉光    corner 暗角    beam 假光锥有多亮    lamp 车灯照亮路面有多亮    round 车四周有多亮    air 空中飘着几成    edge 人物轮廓上的天光有多亮

const _LOOKS: Dictionary[String, Dictionary] = {
	"night": {"sun": "86a4e4", "sun_power": 0.80, "shade": "4d6cae", "shade_power": 1.08,
		"sky": ["0a1230", "1c2f5c", "3d5580"], "cloud": "2b3b66", "disc": "c4d6f8", "disc_size": 0.028, "cover": 0.40, "stars": 1.0,
		"haze": "2f456e", "near": 14.0, "far": 165.0, "hills": ["131f3d", "2a3f68"],
		"saturation": 0.95, "glow": 0.75, "corner": 0.40, "beam": 0.22, "lamp": 7.0, "round": 2.4, "edge": 2.6, "air": 0.05},
	"dawn": {"sun": "ffc08a", "sun_power": 1.75, "shade": "8c92cc", "shade_power": 1.0,
		"sky": ["4a6cb0", "e0a0a4", "ffdca4"], "cloud": "ffe0c0", "disc": "fff2d0", "disc_size": 0.045, "cover": 0.42, "stars": 0.0,
		"haze": "f0bc9c", "near": 22.0, "far": 205.0, "hills": ["75658c", "e6ab94"],
		"saturation": 1.0, "glow": 0.50, "corner": 0.24, "beam": 0.0, "lamp": 0.0, "round": 0.0, "edge": 1.2, "air": 0.10},
	"dusk": {"sun": "ffb066", "sun_power": 2.1, "shade": "8088a4", "shade_power": 1.0,
		"sky": ["566a96", "d89a7c", "ffcc8a"], "cloud": "ffd9a0", "disc": "fff0c4", "disc_size": 0.055, "cover": 0.38, "stars": 0.0,
		"haze": "f0a876", "near": 28.0, "far": 215.0, "hills": ["5e4c58", "cc9276"],
		"saturation": 1.0, "glow": 0.55, "corner": 0.30, "beam": 0.0, "lamp": 0.0, "round": 0.0, "edge": 1.2, "air": 0.30},
	"acid": {"sun": "cfd98a", "sun_power": 0.70, "shade": "86a5a0", "shade_power": 1.25,
		"sky": ["2f3d3a", "66774f", "a8b46a"], "cloud": "4b5a45", "disc": "d6e08c", "disc_size": 0.0, "cover": 0.95, "stars": 0.0,
		"haze": "8f9c66", "near": 10.0, "far": 165.0, "hills": ["4b5b42", "8d9a60"],
		"saturation": 0.90, "glow": 0.65, "corner": 0.42, "beam": 0.17, "lamp": 5.0, "round": 0.0, "edge": 1.2, "air": 1.0},
	"horde": {"sun": "7f9fe6", "sun_power": 1.0, "shade": "4a68ac", "shade_power": 1.25,
		"sky": ["070c22", "1b2450", "7a2b34"], "cloud": "2c2a4c", "disc": "b9cdf5", "disc_size": 0.03, "cover": 0.55, "stars": 1.0,
		"haze": "43213a", "near": 12.0, "far": 150.0, "hills": ["150f26", "4a2036"],
		"saturation": 0.95, "glow": 0.85, "corner": 0.52, "beam": 0.26, "lamp": 9.0, "round": 2.4, "edge": 2.2, "air": 0.12},
}
## 晴天各地不一样，次序和地面的色板一样（Lands 的 row）。每项 [天空三段, 雾, 远山两层, 影子, 积在东西上的沙或雪]，雾比别处浓的后面再写 near 和 far。
const _DAYS: Array[Array] = [
	[["5a9ac8", "a2c8d4", "ecdcc0"], "dccab0", ["8c6a5c", "c8a890"], "949ab0", "b8845c"], # 荒漠
	[["5c98c8", "a4c4d4", "e0ddd0"], "c8ccc4", ["5c7070", "a4b4b0"], "8e98ac", "a08c70"], # 城区、采石场
	[["6ea0cc", "b0cce0", "e8ecec"], "d4dfe6", ["6a8498", "b4c6d2"], "98a8bc", "e6eef4"], # 雪原
	[["4e94cc", "9cc8e0", "e2e8dc"], "c4d6d4", ["44706c", "98b8b4"], "8898ac", "a48c64"], # 草坡
	[["5494c4", "9cc2d2", "dce2d4"], "b4c8c0", ["38605c", "8caea8"], "8494a8", "8a7c54"], # 松林
	[["5698c8", "a4c6d4", "ece2c8"], "d0d0b8", ["60705c", "b0b498"], "9098a8", "b0904c"], # 桦树林
	[["7a8694", "a8acac", "d4ccbc"], "b4aca0", ["57544f", "989088"], "8a8c98", "7c706a"], # 焦林
	[["4e96cc", "9ccadc", "e0e8de"], "c0d6d6", ["42726e", "94b8b4"], "8698ac", "a49468"], # 湖边、江滩
	[["7ba4c8", "aac4d2", "d8dcd6"], "aec4ca", ["42727c", "93b4bc"], "8c98ae", "a07c5c"], # 干草荒原
	[["7c9a94", "a6b490", "c6c892"], "a9b184", ["47553f", "8b976c"], "84927c", "6f6a40", 24.0, 215.0], # 毒雾沼泽
]
const _DAY := {"sun": "fff0d2", "sun_power": 2.0, "shade_power": 0.88, "cloud": "f6f4ee", "disc": "fffbe8", "disc_size": 0.032, "cover": 0.36, "stars": 0.0,
	"near": 42.0, "far": 310.0, "saturation": 1.04, "glow": 0.40, "corner": 0.06, "beam": 0.0, "lamp": 0.0, "round": 0.0, "edge": 0.3, "air": 0.08}

## 一天里的次序：[几点, 哪一套, 太阳高度角, 方位角]，中间的时刻两头混合。
const _HOURS: Array[Array] = [
	[0.0, "night", -52.0, 142.0], [5.0, "night", -40.0, 120.0], [6.3, "dawn", -17.0, 60.0], [8.5, "day", -40.0, 128.0],
	[16.3, "day", -42.0, 150.0], [18.0, "dusk", -14.0, 206.0], [18.6, "dusk", -11.0, 209.0], [19.6, "night", -30.0, 190.0], [24.0, "night", -52.0, 142.0]]

static var _ready: Dictionary[String, Dictionary] = {}


## 几点钟在 色板第 row 行那种地方是什么样子。rain、horde 是酸雨和尸潮各盖上去几成。
static func at(hour: float, row: int, rain := 0.0, horde := 0.0) -> Dictionary:
	var next := 1
	while _HOURS[next][0] < hour:
		next += 1
	var a := _HOURS[next - 1]
	var b := _HOURS[next]
	var t := smoothstep(0.0, 1.0, (hour - a[0]) / (b[0] - a[0]))
	var look := blend(_look(a[1], row), _look(b[1], row), t)
	look["angle"] = Vector2(lerpf(a[2], b[2], t), lerpf(a[3], b[3], t))
	look["dust"] = Color(_DAYS[row][4])
	if rain > 0.0:
		# 夜里下雨还是夜里，只带上一点酸雨的绿。
		look = blend(look, _look("acid", row), rain * (1.0 - 0.86 * float(look["stars"])))
		look["air"] = lerpf(look["air"], 1.0, rain)
		look["cover"] = lerpf(look["cover"], 1.0, rain)
	if horde > 0.0:
		look = blend(look, _look("horde", row), horde)
	return look


## 两份混在一起，b 里没有的照 a 的。
static func blend(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	var result := a.duplicate()
	for key: String in b:
		if a[key] is Array:
			result[key] = range(a[key].size()).map(func(i: int) -> Color: return (a[key][i] as Color).lerp(b[key][i], t))
		else:
			result[key] = lerp(a[key], b[key], t)
	return result


## 这一天这个钟点的酸雨有多大。隔几天的下午来一场，每三天有一天从傍晚下到半夜，头两天没有。只是好看，淋了不掉血。
static func rain(day: int, hour: float) -> float:
	if day < 3:
		return 0.0
	if day % 3 == 2:
		return smoothstep(17.6, 18.4, hour) * (1.0 - smoothstep(22.8, 23.6, hour))
	if hash(day * 31) % 4 != 0:
		return 0.0
	return smoothstep(12.5, 13.3, hour) * (1.0 - smoothstep(15.6, 16.4, hour))


## 把上面写的颜色换成能混的。
static func _look(title: String, row: int) -> Dictionary:
	var key := title + str(row) if title == "day" else title
	if not _ready.has(key):
		var source := _LOOKS.get(title, {}) as Dictionary
		if title == "day":
			var place := _DAYS[row]
			source = _DAY.merged({"sky": place[0], "haze": place[1], "hills": place[2], "shade": place[3]}, true)
			if place.size() > 5:
				source.merge({"near": place[5], "far": place[6]}, true)
		var look := {}
		for each: String in source:
			var value: Variant = source[each]
			look[each] = Color(value) if value is String else (value.map(func(tone: String) -> Color: return Color(tone)) if value is Array else value)
		_ready[key] = look
	return _ready[key]
