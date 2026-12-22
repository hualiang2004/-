class_name PartModels
extends RefCounted
## 灰盒外形：每样东西由几个方块拼成，每块写作 [中心, 大小, 颜色]，单位米。
## 以后换成正式模型时，只需要替换这个文件。

## 车内设施。原点在占地中心的地板上，靠背朝 -X，正面朝 +X。
const FACILITIES: Dictionary[String, Array] = {
	"bed": [
		[Vector3(0, 0.15, 0), Vector3(0.96, 0.30, 1.96), Greybox.DARK_WOOD],
		[Vector3(0, 0.37, 0), Vector3(0.90, 0.14, 1.88), Greybox.CREAM],
		[Vector3(0, 0.42, -0.30), Vector3(0.94, 0.10, 1.26), Greybox.CLOTH],
		[Vector3(0, 0.48, 0.70), Vector3(0.60, 0.10, 0.32), Greybox.CREAM],
		[Vector3(0, 0.40, 0.96), Vector3(0.96, 0.80, 0.05), Greybox.DARK_WOOD],
	],
	"sofa": [
		[Vector3(0.02, 0.20, 0), Vector3(0.44, 0.36, 0.96), Greybox.CLOTH],
		[Vector3(-0.17, 0.55, 0), Vector3(0.14, 0.50, 0.96), Greybox.CLOTH],
		[Vector3(0.05, 0.44, 0), Vector3(0.36, 0.10, 0.70), Greybox.CREAM],
		[Vector3(0.02, 0.45, 0.42), Vector3(0.44, 0.22, 0.12), Greybox.CLOTH],
		[Vector3(0.02, 0.45, -0.42), Vector3(0.44, 0.22, 0.12), Greybox.CLOTH],
	],
	"table": [
		[Vector3(0, 0.70, 0), Vector3(0.48, 0.05, 0.48), Greybox.WOOD],
		[Vector3(0, 0.34, 0), Vector3(0.10, 0.68, 0.10), Greybox.DARK_WOOD],
		[Vector3(0.08, 0.78, 0.08), Vector3(0.09, 0.11, 0.09), Greybox.CREAM],
	],
	"bookshelf": [
		[Vector3(-0.04, 0.75, 0), Vector3(0.36, 1.50, 0.48), Greybox.DARK_WOOD],
		[Vector3(0.15, 1.20, 0), Vector3(0.04, 0.26, 0.40), Greybox.CLOTH],
		[Vector3(0.15, 0.80, 0), Vector3(0.04, 0.26, 0.40), Greybox.WATER],
		[Vector3(0.15, 0.40, 0), Vector3(0.04, 0.26, 0.40), Greybox.CREAM],
	],
	"stove": [
		[Vector3(0, 0.38, 0), Vector3(0.42, 0.62, 0.42), Greybox.DARK_STEEL],
		[Vector3(0.22, 0.36, 0), Vector3(0.03, 0.22, 0.26), Greybox.FIRE_GLOW],
		[Vector3(-0.10, 1.30, 0), Vector3(0.10, 1.24, 0.10), Greybox.STEEL],
	],
	"lamp": [
		[Vector3(0, 0.02, 0), Vector3(0.28, 0.04, 0.28), Greybox.DARK_STEEL],
		[Vector3(0, 0.70, 0), Vector3(0.04, 1.36, 0.04), Greybox.DARK_STEEL],
		[Vector3(0, 1.45, 0), Vector3(0.28, 0.26, 0.28), Greybox.WARM_GLOW],
	],
	"kitchen": [
		[Vector3(0, 0.42, 0), Vector3(0.46, 0.84, 0.96), Greybox.CREAM],
		[Vector3(0, 0.86, 0), Vector3(0.48, 0.04, 0.98), Greybox.DARK_WOOD],
		[Vector3(0, 0.89, 0.24), Vector3(0.30, 0.02, 0.30), Greybox.DARK_STEEL],
		[Vector3(0, 0.97, 0.24), Vector3(0.22, 0.14, 0.22), Greybox.CLOTH],
		[Vector3(0, 0.89, -0.24), Vector3(0.30, 0.02, 0.34), Greybox.STEEL],
		[Vector3(-0.17, 1.00, -0.24), Vector3(0.04, 0.24, 0.04), Greybox.STEEL],
	],
	"fridge": [
		[Vector3(0, 0.70, 0), Vector3(0.44, 1.40, 0.46), Greybox.CREAM],
		[Vector3(0.23, 0.95, 0), Vector3(0.02, 0.02, 0.44), Greybox.DARK_STEEL],
		[Vector3(0.24, 1.15, 0.16), Vector3(0.03, 0.26, 0.03), Greybox.STEEL],
	],
	"water": [
		[Vector3(0, 0.45, 0), Vector3(0.36, 0.90, 0.36), Greybox.STEEL],
		[Vector3(0, 1.10, 0), Vector3(0.28, 0.40, 0.28), Greybox.WATER],
		[Vector3(0.20, 0.72, 0), Vector3(0.06, 0.05, 0.05), Greybox.DARK_STEEL],
	],
	"planter": [
		[Vector3(0, 0.22, 0), Vector3(0.46, 0.44, 0.96), Greybox.WOOD],
		[Vector3(0, 0.45, 0), Vector3(0.40, 0.03, 0.90), Greybox.DARK_WOOD],
		[Vector3(0, 0.62, 0.30), Vector3(0.24, 0.34, 0.22), Greybox.LEAF],
		[Vector3(0, 0.58, 0), Vector3(0.24, 0.24, 0.22), Greybox.LEAF],
		[Vector3(0, 0.66, -0.30), Vector3(0.24, 0.40, 0.22), Greybox.LEAF],
		[Vector3(-0.19, 1.25, 0), Vector3(0.06, 0.05, 0.90), Greybox.PINK_GLOW],
	],
	"locker": [
		[Vector3(0, 0.80, 0), Vector3(0.44, 1.60, 0.46), Greybox.CAR_BODY],
		[Vector3(0.23, 0.80, 0), Vector3(0.02, 1.50, 0.02), Greybox.DARK_STEEL],
		[Vector3(0.24, 0.85, 0.08), Vector3(0.03, 0.14, 0.03), Greybox.STEEL],
	],
	"workbench": [
		[Vector3(0, 0.80, 0), Vector3(0.48, 0.08, 0.98), Greybox.WOOD],
		[Vector3(-0.05, 0.38, 0.38), Vector3(0.34, 0.76, 0.16), Greybox.DARK_STEEL],
		[Vector3(-0.05, 0.38, -0.38), Vector3(0.34, 0.76, 0.16), Greybox.DARK_STEEL],
		[Vector3(-0.21, 1.20, 0), Vector3(0.04, 0.60, 0.90), Greybox.DARK_WOOD],
		[Vector3(-0.17, 1.25, 0.20), Vector3(0.04, 0.34, 0.06), Greybox.STEEL],
		[Vector3(-0.17, 1.22, -0.10), Vector3(0.04, 0.28, 0.10), Greybox.RUST],
		[Vector3(0.05, 0.91, -0.25), Vector3(0.18, 0.14, 0.22), Greybox.STEEL],
	],
	"ammo": [
		[Vector3(0, 0.55, 0), Vector3(0.40, 1.10, 0.44), Greybox.DARK_STEEL],
		[Vector3(0.20, 0.85, 0), Vector3(0.04, 0.20, 0.34), Greybox.RUST],
		[Vector3(0.20, 0.50, 0), Vector3(0.04, 0.20, 0.34), Greybox.RUST],
	],
	"bear": [
		[Vector3(0, 0.20, 0), Vector3(0.30, 0.40, 0.32), Greybox.WOOD],
		[Vector3(0.02, 0.52, 0), Vector3(0.26, 0.26, 0.28), Greybox.WOOD],
		[Vector3(0.16, 0.48, 0), Vector3(0.05, 0.09, 0.11), Greybox.CREAM],
		[Vector3(0, 0.67, 0.11), Vector3(0.08, 0.09, 0.08), Greybox.WOOD],
		[Vector3(0, 0.67, -0.11), Vector3(0.08, 0.09, 0.08), Greybox.WOOD],
	],
	"record": [
		[Vector3(0, 0.35, 0), Vector3(0.40, 0.70, 0.44), Greybox.DARK_WOOD],
		[Vector3(0, 0.72, 0), Vector3(0.32, 0.03, 0.32), Greybox.GLASS],
		[Vector3(0, 0.74, 0), Vector3(0.09, 0.03, 0.09), Greybox.CLOTH],
		[Vector3(-0.12, 0.96, 0.12), Vector3(0.18, 0.24, 0.18), Greybox.WARM_GLOW],
	],
	"cactus": [
		[Vector3(0, 0.14, 0), Vector3(0.28, 0.28, 0.28), Greybox.RUST],
		[Vector3(0, 0.56, 0), Vector3(0.14, 0.60, 0.14), Greybox.LEAF],
		[Vector3(0, 0.56, 0.14), Vector3(0.10, 0.09, 0.16), Greybox.LEAF],
		[Vector3(0, 0.66, 0.19), Vector3(0.09, 0.20, 0.09), Greybox.LEAF],
		[Vector3(0, 0.90, 0), Vector3(0.10, 0.07, 0.10), Greybox.PINK_GLOW],
	],
	"globe": [
		[Vector3(0, 0.30, 0), Vector3(0.36, 0.60, 0.36), Greybox.DARK_WOOD],
		[Vector3(0, 0.64, 0), Vector3(0.16, 0.06, 0.16), Greybox.STEEL],
		[Vector3(0, 0.82, 0), Vector3(0.28, 0.28, 0.28), Greybox.WATER],
		[Vector3(0.13, 0.84, 0.04), Vector3(0.04, 0.14, 0.12), Greybox.LEAF],
	],
	"arcade": [
		[Vector3(-0.04, 0.75, 0), Vector3(0.38, 1.50, 0.46), Greybox.PANEL],
		[Vector3(0.16, 1.05, 0), Vector3(0.03, 0.32, 0.36), Greybox.BLUE_GLOW],
		[Vector3(0.18, 0.78, 0), Vector3(0.12, 0.06, 0.44), Greybox.CLOTH],
		[Vector3(0.16, 1.40, 0), Vector3(0.03, 0.14, 0.42), Greybox.PINK_GLOW],
	],
	"neon": [
		[Vector3(-0.16, 0.90, 0), Vector3(0.10, 1.80, 0.46), Greybox.DARK_STEEL],
		[Vector3(-0.10, 1.50, 0), Vector3(0.03, 0.06, 0.36), Greybox.PINK_GLOW],
		[Vector3(-0.10, 1.25, 0), Vector3(0.03, 0.40, 0.06), Greybox.PINK_GLOW],
		[Vector3(-0.10, 0.95, 0), Vector3(0.03, 0.06, 0.36), Greybox.BLUE_GLOW],
	],
}

## 车外挂件。原点在安装面中心；能装侧面的 +X 朝外，车头和备胎的 +Z 朝外。
const MOUNTS: Dictionary[String, Array] = {
	"roof_box": [
		[Vector3(0, 0.20, 0), Vector3(1.30, 0.40, 0.90), Greybox.DARK_STEEL],
		[Vector3(0, 0.42, 0), Vector3(1.34, 0.05, 0.94), Greybox.RUST],
	],
	"solar": [
		[Vector3(0, 0.12, 0), Vector3(1.50, 0.05, 0.98), Greybox.PANEL],
		[Vector3(0, 0.15, 0), Vector3(1.50, 0.02, 0.04), Greybox.STEEL],
		[Vector3(0, 0.15, 0), Vector3(0.04, 0.02, 0.98), Greybox.STEEL],
		[Vector3(0, 0.05, 0), Vector3(0.80, 0.10, 0.40), Greybox.DARK_STEEL],
	],
	"wind": [
		[Vector3(0, 0.55, 0), Vector3(0.08, 1.10, 0.08), Greybox.STEEL],
		[Vector3(0, 1.10, 0), Vector3(0.14, 0.14, 0.30), Greybox.DARK_STEEL],
		[Vector3(0, 1.10, -0.18), Vector3(1.10, 0.12, 0.03), Greybox.CREAM],
		[Vector3(0, 1.10, -0.18), Vector3(0.12, 1.10, 0.03), Greybox.CREAM],
	],
	"antenna": [
		[Vector3(0, 0.08, 0), Vector3(0.40, 0.16, 0.40), Greybox.DARK_STEEL],
		[Vector3(0, 0.85, 0), Vector3(0.04, 1.50, 0.04), Greybox.STEEL],
		[Vector3(0, 1.20, 0), Vector3(0.70, 0.03, 0.03), Greybox.STEEL],
		[Vector3(0, 1.45, 0), Vector3(0.45, 0.03, 0.03), Greybox.STEEL],
		[Vector3(0, 1.62, 0), Vector3(0.07, 0.07, 0.07), Greybox.FIRE_GLOW],
	],
	"turret": [
		[Vector3(0, 0.10, 0), Vector3(0.80, 0.20, 0.80), Greybox.DARK_STEEL],
		[Vector3(0, 0.38, 0), Vector3(0.44, 0.40, 0.50), Greybox.STEEL],
		[Vector3(0, 0.42, -0.65), Vector3(0.10, 0.10, 0.90), Greybox.DARK_STEEL],
		[Vector3(0.30, 0.34, 0), Vector3(0.18, 0.26, 0.34), Greybox.RUST],
	],
	"lights": [
		[Vector3(0, 0.45, 0.06), Vector3(1.50, 0.08, 0.08), Greybox.DARK_STEEL],
		[Vector3(-0.50, 0.45, 0.14), Vector3(0.26, 0.26, 0.10), Greybox.WARM_GLOW],
		[Vector3(0, 0.45, 0.14), Vector3(0.26, 0.26, 0.10), Greybox.WARM_GLOW],
		[Vector3(0.50, 0.45, 0.14), Vector3(0.26, 0.26, 0.10), Greybox.WARM_GLOW],
	],
	"ram": [
		[Vector3(0, -0.10, 0.10), Vector3(2.10, 0.24, 0.16), Greybox.DARK_STEEL],
		[Vector3(-0.75, -0.10, 0.36), Vector3(0.12, 0.12, 0.44), Greybox.STEEL],
		[Vector3(-0.25, -0.10, 0.42), Vector3(0.12, 0.12, 0.56), Greybox.STEEL],
		[Vector3(0.25, -0.10, 0.42), Vector3(0.12, 0.12, 0.56), Greybox.STEEL],
		[Vector3(0.75, -0.10, 0.36), Vector3(0.12, 0.12, 0.44), Greybox.STEEL],
	],
	"awning": [
		[Vector3(0.85, 1.05, 0), Vector3(1.70, 0.05, 2.00), Greybox.CLOTH],
		[Vector3(0.85, 1.08, 0), Vector3(1.70, 0.03, 0.40), Greybox.CREAM],
		[Vector3(1.62, 0.00, 0.92), Vector3(0.06, 2.10, 0.06), Greybox.STEEL],
		[Vector3(1.62, 0.00, -0.92), Vector3(0.06, 2.10, 0.06), Greybox.STEEL],
	],
	"barrel": [
		[Vector3(0.24, 0.10, 0), Vector3(0.44, 0.80, 0.50), Greybox.WATER],
		[Vector3(0.24, 0.52, 0), Vector3(0.48, 0.05, 0.54), Greybox.DARK_STEEL],
		[Vector3(0.24, -0.34, 0), Vector3(0.48, 0.05, 0.54), Greybox.DARK_STEEL],
	],
	"spare": [
		[Vector3(0, 0.10, 0.12), Vector3(0.80, 0.50, 0.20), Greybox.GLASS],
		[Vector3(0, 0.10, 0.12), Vector3(0.50, 0.80, 0.20), Greybox.GLASS],
		[Vector3(0, 0.10, 0.20), Vector3(0.30, 0.30, 0.10), Greybox.STEEL],
	],
}

## 搜刮点。第一组是本体；第二组是亮橙色标记，搜过以后变暗。
const CONTAINERS: Dictionary[String, Array] = {
	"crate": [
		[[Vector3(0, 0.40, 0), Vector3(1.00, 0.80, 1.00), Greybox.WOOD]],
		[[Vector3(0, 0.40, 0), Vector3(1.04, 0.18, 1.04)], [Vector3(0, 0.82, 0), Vector3(0.70, 0.06, 0.70)]],
	],
	"wreck": [
		[[Vector3(0, 0.55, 0), Vector3(1.80, 0.60, 4.00), Greybox.RUST],
			[Vector3(0, 1.10, 0.20), Vector3(1.50, 0.55, 1.90), Greybox.DARK_STEEL],
			[Vector3(0.70, 0.15, 1.30), Vector3(0.24, 0.30, 0.60), Greybox.GLASS]],
		[[Vector3(0, 0.88, -1.40), Vector3(1.50, 0.08, 1.00)], [Vector3(0, 0.88, 1.60), Vector3(1.50, 0.08, 0.60)]],
	],
	"appliance": [
		[[Vector3(-0.35, 0.85, 0), Vector3(0.66, 1.70, 0.76), Greybox.CREAM],
			[Vector3(0.38, 0.42, 0), Vector3(0.62, 0.84, 0.76), Greybox.STEEL]],
		[[Vector3(-0.35, 1.10, 0), Vector3(0.70, 0.14, 0.82)], [Vector3(0.38, 0.88, 0), Vector3(0.50, 0.10, 0.50)]],
	],
	"wardrobe": [
		[[Vector3(0, 1.00, 0), Vector3(1.60, 2.00, 0.70), Greybox.DARK_WOOD]],
		[[Vector3(0, 1.00, 0), Vector3(0.14, 1.70, 0.76)], [Vector3(0, 2.02, 0), Vector3(1.20, 0.08, 0.50)]],
	],
	"toolbox": [
		[[Vector3(0, 0.55, 0), Vector3(1.20, 1.10, 0.60), Greybox.CLOTH]],
		[[Vector3(0, 0.75, 0), Vector3(1.24, 0.10, 0.66)], [Vector3(0, 0.40, 0), Vector3(1.24, 0.10, 0.66)],
			[Vector3(0, 1.12, 0), Vector3(0.80, 0.08, 0.40)]],
	],
	"camp": [
		[[Vector3(0, 0.30, 0), Vector3(2.40, 0.60, 2.40), Greybox.CREAM],
			[Vector3(0, 0.80, 0), Vector3(1.60, 0.50, 2.40), Greybox.CREAM]],
		[[Vector3(0, 1.10, 0), Vector3(0.60, 0.20, 2.44)], [Vector3(0, 0.35, 0), Vector3(0.80, 0.60, 2.46)]],
	],
}


static var _meshes: Dictionary[Array, ArrayMesh] = {}


## 把几个方块合成一个网格，每种东西只合一次，手机上少画很多次。
static func build(parts: Array) -> MeshInstance3D:
	if not _meshes.has(parts):
		_meshes[parts] = Greybox.merge(parts)
	return Greybox.add_mesh(null, _meshes[parts])
