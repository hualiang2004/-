class_name Poly
extends RefCounted
## 低多边形画风的样板。游戏里没有接，只有 tools/render_poly.gd 会用，所以现在的画面不变。
## 做法是把全场共用的几个材质换成 shaders/poly 里的，模型、碰撞、存档都不动。花凉认可以后再接进游戏。

## 三套光影。sun 是太阳或月亮的颜色，angle 是 [高度角, 方位角]，shade 是影子里的颜色（环境光），
## sky 是天空从上到下三段颜色，fog 是 [颜色, 从几米开始, 到几米全白, 高度雾浓度]，hills 是远山 [最近一层, 最远一层]。
const PRESETS: Dictionary[String, Dictionary] = {
	"dusk": {
		"sun": "ffb066", "sun_power": 2.1, "angle": [-13.0, 214.0],
		"shade": "8088c4", "shade_power": 1.0,
		"sky": ["3d4f9a", "d9788a", "ffc67e"], "cloud": "ffd9a0", "disc": "fff0c4", "disc_size": 0.055, "cover": 0.38, "stars": 0.0,
		"fog": ["f0a876", 28.0, 215.0, 0.0], "hills": ["7d4468", "e39a72"],
		"dust": "d98a4e", "wet": 0.0, "beam": 0.0, "lamp": 0.0,
		"exposure": 1.0, "contrast": 1.0, "saturation": 1.0, "glow": 0.55, "corner": 0.30,
		"weather": {"tint": "ffd59a", "alpha": 0.55, "wind": Vector3(5.5, -0.35, 1.6), "grain": Vector2(0.014, 0.10), "share": 0.30}},
	"acid": {
		"sun": "cfd98a", "sun_power": 0.70, "angle": [-48.0, 150.0],
		"shade": "86a5a0", "shade_power": 1.25,
		"sky": ["2f3d3a", "66774f", "a8b46a"], "cloud": "4b5a45", "disc": "d6e08c", "disc_size": 0.0, "cover": 0.95, "stars": 0.0,
		"fog": ["8f9c66", 10.0, 165.0, 0.0], "hills": ["4b5b42", "8d9a60"],
		"dust": "8a7a4e", "wet": 1.0, "beam": 0.17, "lamp": 5.0,
		"exposure": 1.0, "contrast": 1.0, "saturation": 0.90, "glow": 0.65, "corner": 0.42,
		"weather": {"tint": "d9ec8e", "alpha": 0.42, "wind": Vector3(2.6, -16.0, 1.0), "grain": Vector2(0.011, 0.62), "share": 1.0}},
	"horde": {
		"sun": "7f9fe6", "sun_power": 1.0, "angle": [-34.0, 128.0],
		"shade": "4a68ac", "shade_power": 1.25,
		"sky": ["070c22", "1b2450", "7a2b34"], "cloud": "2c2a4c", "disc": "b9cdf5", "disc_size": 0.03, "cover": 0.55, "stars": 1.0,
		"fog": ["43213a", 12.0, 150.0, 0.0], "hills": ["150f26", "4a2036"],
		"dust": "8a5a4a", "wet": 0.0, "beam": 0.26, "lamp": 9.0,
		"exposure": 1.0, "contrast": 1.0, "saturation": 0.95, "glow": 0.85, "corner": 0.52,
		"weather": {"tint": "ff8a4a", "alpha": 0.85, "wind": Vector3(1.6, 0.9, 0.5), "grain": Vector2(0.016, 0.05), "share": 0.12}},
}

## 每种地貌用色板的第几行：0 枯黄荒漠，1 锈蚀工业城，2 极寒雪原，3 枯草坡。
const _ROWS: Dictionary[String, int] = {"X": 0, "C": 1, "Q": 1, "M": 1, "S": 2, "D": 2, "F": 3, "N": 3, "B": 3, "L": 3, "R": 3}
## 草的颜色，也按上面四行：[草根, 草尖, 枯的]。
const _GRASS: Array = [["9a5a35", "d9a85a", "edc77c"], ["5d5a45", "9c9a62", "c4b27a"], ["8c9aa6", "c9d2d6", "dcdccb"], ["6d7040", "b0a552", "dcbf6a"]]


## 场景摆好以后调用一次：换材质，加车灯、雨沙和暗角。
static func dress(main: Main) -> void:
	var noise := preload("res://assets/paint/noise.png")
	(Shapes.material("solid") as ShaderMaterial).shader = preload("res://scripts/shaders/poly/solid.gdshader")
	var ground := Landscape.ground_paint()
	ground.shader = preload("res://scripts/shaders/poly/ground.gdshader")
	ground.set_shader_parameter("palette", preload("res://assets/paint/palette.png"))
	ground.set_shader_parameter("noise", noise)
	ground.set_shader_parameter("rows", _row_map())
	Backdrop.paint().shader = preload("res://scripts/shaders/poly/backdrop.gdshader")
	for paint: ShaderMaterial in [Shapes.material("leaf"), Landscape._far_material, Landscape.border_material()]:
		paint.shader = preload("res://scripts/shaders/poly/leaf.gdshader")
	for land in Lands.ALL:
		var tones: Array = _GRASS[_ROWS[land]]
		var paint := Landscape._grass_material(land)
		for i in 3:
			paint.set_shader_parameter(["root", "tip", "dry"][i], Color(tones[i]))
	main.sky._sky.shader = preload("res://scripts/shaders/poly/sky.gdshader")
	main.sky._sky.set_shader_parameter("noise", noise)
	if not main.has_node("PolyWeather"):
		var weather := PolyWeather.new()
		weather.name = "PolyWeather"
		main.add_child(weather)
		var beams := PolyBeams.new()
		beams.name = "PolyBeams"
		main.car.add_child(beams)
		beams.position = Vector3(0, 0.95, _front(main.car) + 0.16)


## 换成哪一套光影。换上以后钟点不再改天色，直到 release。
static func show_preset(main: Main, title: String) -> void:
	var look := PRESETS[title]
	var sky := main.sky
	sky.held = true
	var sun := sky.sun
	sun.light_color = Color(look["sun"])
	sun.light_energy = look["sun_power"]
	sun.rotation_degrees = Vector3(look["angle"][0], look["angle"][1], 0)
	# 影子只画近处一张图，不分级。
	sun.directional_shadow_max_distance = 40.0
	sun.shadow_opacity = 0.85
	sky._lamp.visible = false
	var air := sky.environment
	air.ambient_light_color = Color(look["shade"])
	sky._ambient = look["shade_power"]
	air.fog_light_color = Color(look["fog"][0])
	air.fog_depth_begin = look["fog"][1]
	air.fog_depth_end = look["fog"][2]
	air.fog_depth_curve = 1.0
	air.fog_density = 1.0
	air.tonemap_mode = Environment.TONE_MAPPER_ACES
	air.tonemap_exposure = look["exposure"]
	# 手机渲染器的亮度上限是 2，白点不能再高。
	air.tonemap_white = 2.0
	air.adjustment_contrast = look["contrast"]
	air.adjustment_saturation = look["saturation"]
	air.glow_hdr_threshold = 0.9
	air.glow_intensity = look["glow"]
	air.glow_bloom = 0.0
	var paint := sky._sky
	for i in 3:
		paint.set_shader_parameter(["top", "middle", "horizon"][i], Color(look["sky"][i]))
	for key: String in ["cloud", "disc"]:
		paint.set_shader_parameter(key, Color(look[key]))
	for key: String in ["disc_size", "cover", "stars"]:
		paint.set_shader_parameter(key, look[key])
	var far := Backdrop.paint()
	far.set_shader_parameter("near_tone", Color(look["hills"][0]))
	far.set_shader_parameter("far_tone", Color(look["hills"][1]))
	for each: ShaderMaterial in [far, Backdrop.smoke_paint()]:
		each.set_shader_parameter("haze", Color(look["fog"][0]))
	paint.set_shader_parameter("haze", Color(look["fog"][0]))
	for each: ShaderMaterial in [far, Backdrop.smoke_paint()]:
		each.set_shader_parameter("light", Color(look["sun"]))
	# 烟柱按云的颜色走，不抢眼。
	Backdrop.smoke_paint().set_shader_parameter("light", Color(look["cloud"]))
	Backdrop.smoke_paint().set_shader_parameter("light_power", 0.8)
	far.set_shader_parameter("sunward", sun.basis.z)
	var horizon := Color(look["sky"][1]).lerp(Color(look["sky"][2]), 0.5)
	for each: ShaderMaterial in [Shapes.material("solid"), Landscape.ground_paint()]:
		each.set_shader_parameter("wet", look["wet"])
		each.set_shader_parameter("sky_tint", horizon)
	(Shapes.material("solid") as ShaderMaterial).set_shader_parameter("dust", Color(look["dust"]))
	(main.get_node("PolyWeather") as PolyWeather).show_look(look)
	(main.car.get_node("PolyBeams") as PolyBeams).show_look(look)


static func release(main: Main) -> void:
	main.sky.held = false


## 车头最前面在哪，车自己的坐标。
static func _front(car: Node3D) -> float:
	var front := 0.0
	for part: MeshInstance3D in car.find_children("*", "MeshInstance3D", true, false):
		var box := car.global_transform.affine_inverse() * part.global_transform * part.get_aabb()
		if absf(box.get_center().x) < 0.5 and box.size.x > 1.0:
			front = minf(front, box.position.z)
	return front


static func _row_map() -> ImageTexture:
	var picture := Image.create(WorldMap.COLUMNS, WorldMap.ROWS, false, Image.FORMAT_R8)
	for i in WorldMap.count():
		picture.set_pixelv(WorldMap.cell(i), Color8(_ROWS[WorldMap.land(i)], 0, 0))
	return ImageTexture.create_from_image(picture)
