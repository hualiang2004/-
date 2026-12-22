class_name Surfaces
extends RefCounted
## 墙纸和地板的花纹。图案在运行时画成一小张可以无缝拼接的贴图，笔触由 surface.gdshader 叠上去；
## 按物体自身的坐标铺，墙上开了窗，花纹也不会断。花色见 Catalog 的 WALLPAPERS 和 FLOORINGS。

## 一张贴图铺多大，单位米。
const _TILE := 0.96
const _PIXELS := 96

static var _materials: Dictionary[Dictionary, ShaderMaterial] = {}
static var _images: Dictionary[Dictionary, ImageTexture] = {}


static func material(info: Dictionary) -> ShaderMaterial:
	if not _materials.has(info):
		var result := ShaderMaterial.new()
		result.shader = preload("res://scripts/shaders/surface.gdshader")
		result.set_shader_parameter("pattern", texture(info))
		result.set_shader_parameter("strokes", preload("res://assets/paint/paint.png"))
		result.set_shader_parameter("tile", _TILE)
		result.set_shader_parameter("wooden", 1.0 if info["pattern"] == "planks" else 0.0)
		_materials[info] = result
	return _materials[info]


static func texture(info: Dictionary) -> ImageTexture:
	if not _images.has(info):
		var image := Image.create_empty(_PIXELS, _PIXELS, false, Image.FORMAT_RGB8)
		for y in _PIXELS:
			for x in _PIXELS:
				image.set_pixel(x, y, _pixel(info["pattern"], info["color"], info["second"], x, y))
		image.generate_mipmaps()
		_images[info] = ImageTexture.create_from_image(image)
	return _images[info]


static func _pixel(pattern: String, color: Color, second: Color, x: int, y: int) -> Color:
	match pattern:
		"planks":
			# 四块板，接缝错开，每块深浅略有不同。
			var board := y / 24
			if y % 24 < 2 or (x + board * 37) % _PIXELS < 2:
				return second
			var streak := 0.03 * sin(x * 0.13 + board * 2.0) * sin(y * 1.7)
			return color.darkened([0.0, 0.07, 0.03, 0.10][board] + maxf(0.0, streak))
		"stripes":
			return second if x % 24 >= 16 else color
		"panels":
			return second if x % 48 < 2 or y % 48 < 2 else color
		"dots":
			var row := y / 24
			var from := Vector2((x + row % 2 * 12) % 24 - 11.5, y % 24 - 11.5)
			return second if from.length() < 4.2 else color
		"bricks":
			var layer := y / 12
			if y % 12 < 2 or (x + layer % 2 * 12) % 24 < 2:
				return second
			return color.darkened(0.12 * ((layer * 5 + (x + layer % 2 * 12) / 24 * 3) % 3) / 2.0)
		"checks":
			return second if (x / 24 + y / 24) % 2 == 1 else color
	return color.lerp(second, 0.35) if (x * 7 + y * 13) % 11 < 2 else color
