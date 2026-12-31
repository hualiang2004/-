class_name PartModels
extends RefCounted
## 车上设施和挂件的外形，写法见 Shapes，单位米。
## 以后换成正式模型时，只需要替换这个文件。

## 车里的东西。放地上的原点在占地中心的地板上，靠背朝 -X，正面朝 +X；挂墙和吊顶的见下面的说明。
const FACILITIES: Dictionary[String, Array] = {
	# 停车时摆在车外的两台机器，样子在 tools/art/yard.py。
	"sawmill": [[Vector3(0, 0.8244, 0), Vector3(0.89, 1.6487, 1.50), Color.WHITE, "home_sawmill"]],
	"drill": [[Vector3(-0.0142, 0.893, 0), Vector3(0.9743, 1.786, 0.8948), Color.WHITE, "home_drill"]],
	"bed": [
		[Vector3(0, 0.15, 0), Vector3(0.96, 0.30, 1.96), Shapes.DARK_WOOD],
		[Vector3(0, 0.37, 0), Vector3(0.90, 0.14, 1.88), Shapes.CREAM],
		[Vector3(0, 0.42, -0.30), Vector3(0.94, 0.10, 1.26), Shapes.CLOTH],
		[Vector3(0, 0.48, 0.70), Vector3(0.60, 0.10, 0.32), Shapes.CREAM],
		[Vector3(0, 0.40, 0.96), Vector3(0.96, 0.80, 0.05), Shapes.DARK_WOOD],
	],
	"sofa": [
		[Vector3(0.02, 0.20, 0), Vector3(0.44, 0.36, 0.96), Shapes.CLOTH],
		[Vector3(-0.17, 0.55, 0), Vector3(0.14, 0.50, 0.96), Shapes.CLOTH],
		[Vector3(0.05, 0.44, 0), Vector3(0.36, 0.10, 0.70), Shapes.CREAM],
		[Vector3(0.02, 0.45, 0.42), Vector3(0.44, 0.22, 0.12), Shapes.CLOTH],
		[Vector3(0.02, 0.45, -0.42), Vector3(0.44, 0.22, 0.12), Shapes.CLOTH],
	],
	"table": [
		[Vector3(0, 0.70, 0), Vector3(0.48, 0.05, 0.48), Shapes.WOOD],
		[Vector3(0, 0.34, 0), Vector3(0.10, 0.68, 0.10), Shapes.DARK_WOOD, Shapes.ROD],
	],
	"bookshelf": [
		[Vector3(-0.04, 0.75, 0), Vector3(0.36, 1.50, 0.48), Shapes.DARK_WOOD],
		[Vector3(0.15, 1.20, 0), Vector3(0.04, 0.26, 0.40), Shapes.CLOTH],
		[Vector3(0.15, 0.80, 0), Vector3(0.04, 0.26, 0.40), Shapes.WATER],
		[Vector3(0.15, 0.40, 0), Vector3(0.04, 0.26, 0.40), Shapes.CREAM],
	],
	"stove": [
		[Vector3(0, 0.38, 0), Vector3(0.42, 0.62, 0.42), Shapes.DARK_STEEL, Shapes.ROD],
		[Vector3(0.22, 0.36, 0), Vector3(0.03, 0.22, 0.26), Shapes.FIRE_GLOW],
		[Vector3(-0.10, 1.30, 0), Vector3(0.10, 1.24, 0.10), Shapes.STEEL, Shapes.ROD],
	],
	"lamp": [
		[Vector3(0, 0.02, 0), Vector3(0.28, 0.04, 0.28), Shapes.DARK_STEEL, Shapes.ROD],
		[Vector3(0, 0.70, 0), Vector3(0.04, 1.36, 0.04), Shapes.DARK_STEEL, Shapes.ROD],
		[Vector3(0, 1.45, 0), Vector3(0.28, 0.26, 0.28), Shapes.WARM_GLOW, Shapes.CONE],
	],
	"filter": [
		[Vector3(0, 0.45, 0), Vector3(0.40, 0.90, 0.46), Shapes.STEEL],
		[Vector3(0.20, 0.55, 0), Vector3(0.24, 0.06, 0.24), Shapes.GOOD_GLOW, Shapes.ROD, Vector3(0, 0, 90)],
		[Vector3(-0.06, 1.10, 0), Vector3(0.22, 0.40, 0.22), Shapes.DARK_STEEL, Shapes.ROD],
	],
	"glow_lamp": [
		[Vector3(0, 0.05, 0), Vector3(0.28, 0.10, 0.28), Shapes.DARK_WOOD, Shapes.ROD],
		[Vector3(0, 0.22, 0), Vector3(0.05, 0.26, 0.05), Shapes.CREAM, Shapes.ROD],
		[Vector3(0, 0.38, 0), Vector3(0.24, 0.16, 0.24), Shapes.SPORE_GLOW, Shapes.CONE],
		[Vector3(0, 0.54, 0), Vector3(0.26, 0.10, 0.26), Shapes.DARK_STEEL, Shapes.ROD],
	],
	"kitchen": [
		[Vector3(0, 0.42, 0), Vector3(0.46, 0.84, 0.96), Shapes.CREAM],
		[Vector3(0, 0.86, 0), Vector3(0.48, 0.04, 0.98), Shapes.DARK_WOOD],
		[Vector3(0, 0.89, 0.24), Vector3(0.30, 0.02, 0.30), Shapes.DARK_STEEL, Shapes.ROD],
		[Vector3(0, 0.97, 0.24), Vector3(0.22, 0.14, 0.22), Shapes.CLOTH, Shapes.ROD],
		[Vector3(0, 0.89, -0.24), Vector3(0.30, 0.02, 0.34), Shapes.STEEL],
		[Vector3(-0.17, 1.00, -0.24), Vector3(0.04, 0.24, 0.04), Shapes.STEEL],
	],
	"fridge": [
		[Vector3(0, 0.70, 0), Vector3(0.44, 1.40, 0.46), Shapes.CREAM],
		[Vector3(0.23, 0.95, 0), Vector3(0.02, 0.02, 0.44), Shapes.DARK_STEEL],
		[Vector3(0.24, 1.15, 0.16), Vector3(0.03, 0.26, 0.03), Shapes.STEEL],
	],
	"water": [
		[Vector3(0, 0.45, 0), Vector3(0.36, 0.90, 0.36), Shapes.STEEL, Shapes.ROD],
		[Vector3(0, 1.10, 0), Vector3(0.28, 0.40, 0.28), Shapes.WATER, Shapes.ROD],
		[Vector3(0.20, 0.72, 0), Vector3(0.06, 0.05, 0.05), Shapes.DARK_STEEL],
	],
	"planter": [
		[Vector3(0, 0.22, 0), Vector3(0.46, 0.44, 0.96), Shapes.WOOD],
		[Vector3(0, 0.45, 0), Vector3(0.40, 0.03, 0.90), Shapes.DARK_WOOD],
		[Vector3(0, 0.62, 0.30), Vector3(0.24, 0.34, 0.22), Shapes.LEAF, Shapes.BALL],
		[Vector3(0, 0.58, 0), Vector3(0.24, 0.24, 0.22), Shapes.LEAF, Shapes.BALL],
		[Vector3(0, 0.66, -0.30), Vector3(0.24, 0.40, 0.22), Shapes.LEAF, Shapes.BALL],
		[Vector3(-0.19, 1.25, 0), Vector3(0.06, 0.05, 0.90), Shapes.PINK_GLOW],
	],
	"grinder": [
		[Vector3(0, 0.30, 0), Vector3(0.46, 0.60, 0.46), Shapes.ORANGE],
		[Vector3(0, 0.62, 0), Vector3(0.40, 0.06, 0.40), Shapes.DARK_STEEL],
		# 进料斗的四面斜板。
		[Vector3(0.20, 0.76, 0), Vector3(0.03, 0.30, 0.46), Shapes.STEEL, Shapes.BOX, Vector3(0, 0, -16)],
		[Vector3(-0.20, 0.76, 0), Vector3(0.03, 0.30, 0.46), Shapes.STEEL, Shapes.BOX, Vector3(0, 0, 16)],
		[Vector3(0, 0.76, 0.20), Vector3(0.46, 0.30, 0.03), Shapes.STEEL, Shapes.BOX, Vector3(16, 0, 0)],
		[Vector3(0, 0.76, -0.20), Vector3(0.46, 0.30, 0.03), Shapes.STEEL, Shapes.BOX, Vector3(-16, 0, 0)],
		[Vector3(0.24, 0.20, 0), Vector3(0.03, 0.22, 0.30), Shapes.BLACK],
		[Vector3(0.24, 0.46, 0.12), Vector3(0.02, 0.07, 0.07), Shapes.GOOD_GLOW],
	],
	"furnace": [
		[Vector3(0, 0.34, 0), Vector3(0.46, 0.68, 0.48), Shapes.BRICK],
		[Vector3(0, 0.72, 0), Vector3(0.38, 0.14, 0.40), Shapes.ROCK],
		[Vector3(0.23, 0.26, 0), Vector3(0.04, 0.26, 0.24), Shapes.BLACK],
		[Vector3(0.245, 0.22, 0), Vector3(0.03, 0.16, 0.18), Shapes.FIRE_GLOW],
		[Vector3(-0.10, 1.02, 0), Vector3(0.16, 0.52, 0.16), Shapes.DARK_STEEL, Shapes.ROD],
		[Vector3(-0.10, 1.30, 0), Vector3(0.24, 0.08, 0.24), Shapes.STEEL, Shapes.ROD],
	],
	"lathe": [
		[Vector3(0, 0.34, 0), Vector3(0.44, 0.68, 0.46), Shapes.CAR_BODY],
		[Vector3(0, 0.70, 0), Vector3(0.46, 0.05, 0.48), Shapes.DARK_STEEL],
		[Vector3(-0.02, 0.84, -0.16), Vector3(0.26, 0.24, 0.12), Shapes.STEEL],
		[Vector3(-0.02, 0.82, 0.17), Vector3(0.18, 0.18, 0.08), Shapes.STEEL],
		[Vector3(0.23, 0.50, 0.12), Vector3(0.02, 0.07, 0.07), Shapes.GOOD_GLOW],
	],
	"circuit": [
		[Vector3(0, 0.36, 0), Vector3(0.42, 0.72, 0.46), Shapes.PANEL],
		[Vector3(0.02, 0.75, 0), Vector3(0.44, 0.05, 0.48), Shapes.LEAF],
		[Vector3(-0.14, 0.95, 0), Vector3(0.06, 0.36, 0.42), Shapes.DARK_STEEL],
		[Vector3(-0.10, 0.97, 0), Vector3(0.02, 0.26, 0.34), Shapes.BLUE_GLOW],
	],
	"press": [
		[Vector3(0, 0.28, 0), Vector3(0.44, 0.56, 0.46), Shapes.DARK_STEEL],
		[Vector3(-0.08, 0.80, 0.19), Vector3(0.10, 0.52, 0.06), Shapes.RED],
		[Vector3(-0.08, 0.80, -0.19), Vector3(0.10, 0.52, 0.06), Shapes.RED],
		[Vector3(-0.08, 1.08, 0), Vector3(0.24, 0.10, 0.46), Shapes.RED],
		[Vector3(0.10, 0.63, 0.10), Vector3(0.07, 0.14, 0.07), Shapes.YELLOW, Shapes.ROD],
		[Vector3(0.10, 0.63, -0.10), Vector3(0.07, 0.14, 0.07), Shapes.YELLOW, Shapes.ROD],
	],
	"refinery": [
		[Vector3(0, 0.40, 0), Vector3(0.42, 0.80, 0.42), Shapes.RUST, Shapes.ROD],
		[Vector3(0, 0.84, 0), Vector3(0.36, 0.20, 0.36), Shapes.STEEL, Shapes.BALL],
		[Vector3(0.20, 0.26, 0), Vector3(0.06, 0.18, 0.20), Shapes.FIRE_GLOW],
		[Vector3(-0.14, 1.02, 0.12), Vector3(0.07, 0.40, 0.07), Shapes.STEEL, Shapes.ROD],
	],
	"lab": [
		[Vector3(0, 0.36, 0), Vector3(0.44, 0.72, 0.46), Shapes.WHITE],
		[Vector3(0, 0.74, 0), Vector3(0.46, 0.04, 0.48), Shapes.STEEL],
		[Vector3(0.04, 0.86, 0.12), Vector3(0.10, 0.20, 0.10), Shapes.GOOD_GLOW, Shapes.ROD],
		[Vector3(0.04, 0.84, -0.04), Vector3(0.10, 0.16, 0.10), Shapes.PINK_GLOW, Shapes.ROD],
		[Vector3(-0.12, 0.92, -0.12), Vector3(0.08, 0.34, 0.08), Shapes.STEEL],
		[Vector3(0.23, 0.40, 0), Vector3(0.02, 0.20, 0.06), Shapes.RED],
		[Vector3(0.23, 0.40, 0), Vector3(0.02, 0.06, 0.20), Shapes.RED],
	],
	"drone": [
		[Vector3(0, 0.30, 0), Vector3(0.46, 0.60, 0.46), Shapes.DARK_STEEL],
		[Vector3(0, 0.62, 0), Vector3(0.48, 0.04, 0.48), Shapes.YELLOW],
	],
	"locker": [
		[Vector3(0, 0.80, 0), Vector3(0.44, 1.60, 0.46), Shapes.CAR_BODY],
		[Vector3(0.23, 0.80, 0), Vector3(0.02, 1.50, 0.02), Shapes.DARK_STEEL],
		[Vector3(0.24, 0.85, 0.08), Vector3(0.03, 0.14, 0.03), Shapes.STEEL],
	],
	"workbench": [
		[Vector3(0, 0.80, 0), Vector3(0.48, 0.08, 0.98), Shapes.WOOD],
		[Vector3(-0.05, 0.38, 0.38), Vector3(0.34, 0.76, 0.16), Shapes.DARK_STEEL],
		[Vector3(-0.05, 0.38, -0.38), Vector3(0.34, 0.76, 0.16), Shapes.DARK_STEEL],
		[Vector3(-0.21, 1.20, 0), Vector3(0.04, 0.60, 0.90), Shapes.DARK_WOOD],
		[Vector3(-0.17, 1.25, 0.20), Vector3(0.04, 0.34, 0.06), Shapes.STEEL],
		[Vector3(-0.17, 1.22, -0.10), Vector3(0.04, 0.28, 0.10), Shapes.RUST],
		[Vector3(0.05, 0.91, -0.25), Vector3(0.18, 0.14, 0.22), Shapes.STEEL],
	],
	"ammo": [
		[Vector3(0, 0.55, 0), Vector3(0.40, 1.10, 0.44), Shapes.DARK_STEEL],
		[Vector3(0.20, 0.85, 0), Vector3(0.04, 0.20, 0.34), Shapes.RUST],
		[Vector3(0.20, 0.50, 0), Vector3(0.04, 0.20, 0.34), Shapes.RUST],
	],

	"record": [
		[Vector3(0, 0.35, 0), Vector3(0.40, 0.70, 0.44), Shapes.DARK_WOOD],
		[Vector3(0, 0.72, 0), Vector3(0.32, 0.03, 0.32), Shapes.GLASS, Shapes.ROD],
		[Vector3(0, 0.74, 0), Vector3(0.09, 0.03, 0.09), Shapes.CLOTH, Shapes.ROD],
		[Vector3(-0.12, 0.96, 0.12), Vector3(0.18, 0.24, 0.18), Shapes.WARM_GLOW, Shapes.CONE],
	],


	"arcade": [
		[Vector3(-0.04, 0.75, 0), Vector3(0.38, 1.50, 0.46), Shapes.PANEL],
		[Vector3(0.16, 1.05, 0), Vector3(0.03, 0.32, 0.36), Shapes.BLUE_GLOW],
		[Vector3(0.18, 0.78, 0), Vector3(0.12, 0.06, 0.44), Shapes.CLOTH],
		[Vector3(0.16, 1.40, 0), Vector3(0.03, 0.14, 0.42), Shapes.PINK_GLOW],
	],
	"neon": [
		[Vector3(-0.16, 0.90, 0), Vector3(0.10, 1.80, 0.46), Shapes.DARK_STEEL],
		[Vector3(-0.10, 1.50, 0), Vector3(0.03, 0.06, 0.36), Shapes.PINK_GLOW],
		[Vector3(-0.10, 1.25, 0), Vector3(0.03, 0.40, 0.06), Shapes.PINK_GLOW],
		[Vector3(-0.10, 0.95, 0), Vector3(0.03, 0.06, 0.36), Shapes.BLUE_GLOW],
	],
	"bear": [
		[Vector3(0, 0.13, 0), Vector3(0.20, 0.26, 0.21), Shapes.WOOD, Shapes.BALL],
		[Vector3(0.01, 0.34, 0), Vector3(0.17, 0.17, 0.18), Shapes.WOOD, Shapes.BALL],
		[Vector3(0.10, 0.32, 0), Vector3(0.04, 0.06, 0.07), Shapes.CREAM],
		[Vector3(0, 0.43, 0.07), Vector3(0.05, 0.06, 0.05), Shapes.WOOD, Shapes.BALL],
		[Vector3(0, 0.43, -0.07), Vector3(0.05, 0.06, 0.05), Shapes.WOOD, Shapes.BALL],
		[Vector3(0.09, 0.08, 0.08), Vector3(0.13, 0.07, 0.07), Shapes.WOOD, Shapes.BALL],
		[Vector3(0.09, 0.08, -0.08), Vector3(0.13, 0.07, 0.07), Shapes.WOOD, Shapes.BALL],
	],
	"cactus": [
		[Vector3(0, 0.07, 0), Vector3(0.17, 0.14, 0.17), Shapes.RUST, Shapes.ROD],
		[Vector3(0, 0.30, 0), Vector3(0.10, 0.38, 0.10), Shapes.LEAF, Shapes.BALL],
		[Vector3(0, 0.27, 0.07), Vector3(0.05, 0.05, 0.10), Shapes.LEAF],
		[Vector3(0, 0.33, 0.11), Vector3(0.05, 0.12, 0.05), Shapes.LEAF],
		[Vector3(0, 0.49, 0), Vector3(0.06, 0.04, 0.06), Shapes.PINK_GLOW],
	],
	"globe": [
		[Vector3(0, 0.02, 0), Vector3(0.18, 0.04, 0.18), Shapes.DARK_WOOD, Shapes.ROD],
		[Vector3(0, 0.08, 0), Vector3(0.03, 0.10, 0.03), Shapes.STEEL],
		[Vector3(0, 0.24, 0), Vector3(0.24, 0.24, 0.24), Shapes.WATER, Shapes.BALL],
		[Vector3(0.10, 0.26, 0.03), Vector3(0.05, 0.12, 0.10), Shapes.LEAF, Shapes.BALL],
		[Vector3(-0.08, 0.22, -0.06), Vector3(0.07, 0.10, 0.10), Shapes.LEAF, Shapes.BALL],
	],
	"chair": [
		[Vector3(0, 0.43, 0), Vector3(0.40, 0.05, 0.40), Shapes.WOOD],
		[Vector3(-0.18, 0.72, 0), Vector3(0.04, 0.18, 0.36), Shapes.WOOD],
		[Vector3(-0.18, 0.46, 0.17), Vector3(0.04, 0.90, 0.04), Shapes.DARK_WOOD],
		[Vector3(-0.18, 0.46, -0.17), Vector3(0.04, 0.90, 0.04), Shapes.DARK_WOOD],
		[Vector3(0.17, 0.21, 0.17), Vector3(0.04, 0.42, 0.04), Shapes.DARK_WOOD],
		[Vector3(0.17, 0.21, -0.17), Vector3(0.04, 0.42, 0.04), Shapes.DARK_WOOD],
		[Vector3(0.01, 0.47, 0), Vector3(0.34, 0.04, 0.34), Shapes.CLOTH],
	],
	"armchair": [
		[Vector3(0.02, 0.20, 0), Vector3(0.52, 0.36, 0.60), Shapes.DENIM],
		[Vector3(-0.22, 0.55, 0), Vector3(0.14, 0.62, 0.60), Shapes.DENIM],
		[Vector3(0.05, 0.43, 0), Vector3(0.42, 0.12, 0.40), Shapes.CREAM],
		[Vector3(0.02, 0.44, 0.27), Vector3(0.50, 0.24, 0.12), Shapes.DENIM],
		[Vector3(0.02, 0.44, -0.27), Vector3(0.50, 0.24, 0.12), Shapes.DENIM],
	],
	"beanbag": [
		[Vector3(0, 0.18, 0), Vector3(0.64, 0.38, 0.64), Shapes.ORANGE, Shapes.BALL],
		[Vector3(-0.16, 0.36, 0), Vector3(0.34, 0.40, 0.50), Shapes.ORANGE, Shapes.BALL],
	],
	"desk": [
		[Vector3(0, 0.72, 0), Vector3(0.48, 0.05, 0.96), Shapes.WOOD],
		[Vector3(-0.02, 0.36, 0.38), Vector3(0.40, 0.68, 0.18), Shapes.DARK_WOOD],
		[Vector3(0, 0.35, -0.44), Vector3(0.40, 0.68, 0.05), Shapes.DARK_WOOD],
		[Vector3(0.19, 0.55, 0.38), Vector3(0.03, 0.04, 0.10), Shapes.STEEL],
		[Vector3(0.19, 0.30, 0.38), Vector3(0.03, 0.04, 0.10), Shapes.STEEL],
	],
	"coffee_table": [
		[Vector3(0, 0.355, 0), Vector3(0.44, 0.05, 0.70), Shapes.WOOD],
		[Vector3(0, 0.12, 0), Vector3(0.36, 0.03, 0.60), Shapes.DARK_WOOD],
		[Vector3(0.17, 0.17, 0.29), Vector3(0.04, 0.34, 0.04), Shapes.DARK_WOOD],
		[Vector3(-0.17, 0.17, 0.29), Vector3(0.04, 0.34, 0.04), Shapes.DARK_WOOD],
		[Vector3(0.17, 0.17, -0.29), Vector3(0.04, 0.34, 0.04), Shapes.DARK_WOOD],
		[Vector3(-0.17, 0.17, -0.29), Vector3(0.04, 0.34, 0.04), Shapes.DARK_WOOD],
	],
	"dresser": [
		[Vector3(0, 0.42, 0), Vector3(0.40, 0.72, 0.80), Shapes.WATER],
		[Vector3(0, 0.78, 0), Vector3(0.44, 0.04, 0.84), Shapes.CREAM],
		[Vector3(0.20, 0.64, 0), Vector3(0.02, 0.20, 0.72), Shapes.CREAM],
		[Vector3(0.20, 0.40, 0), Vector3(0.02, 0.20, 0.72), Shapes.CREAM],
		[Vector3(0.20, 0.17, 0), Vector3(0.02, 0.18, 0.72), Shapes.CREAM],
		[Vector3(0.22, 0.64, 0), Vector3(0.03, 0.03, 0.14), Shapes.DARK_WOOD],
		[Vector3(0.22, 0.40, 0), Vector3(0.03, 0.03, 0.14), Shapes.DARK_WOOD],
		[Vector3(0.22, 0.17, 0), Vector3(0.03, 0.03, 0.14), Shapes.DARK_WOOD],
	],
	"tv": [
		[Vector3(0, 0.20, 0), Vector3(0.38, 0.36, 0.80), Shapes.DARK_WOOD],
		[Vector3(-0.02, 0.62, 0), Vector3(0.30, 0.46, 0.62), Shapes.BLACK],
		[Vector3(0.14, 0.63, 0.05), Vector3(0.02, 0.36, 0.44), Shapes.BLUE_GLOW],
		[Vector3(0.14, 0.72, -0.25), Vector3(0.03, 0.05, 0.05), Shapes.STEEL],
		[Vector3(-0.04, 0.98, 0.10), Vector3(0.02, 0.32, 0.02), Shapes.STEEL, Shapes.BOX, Vector3(30, 0, 0)],
		[Vector3(-0.04, 0.98, -0.10), Vector3(0.02, 0.32, 0.02), Shapes.STEEL, Shapes.BOX, Vector3(-30, 0, 0)],
	],
	"toilet": [
		[Vector3(0.05, 0.18, 0), Vector3(0.26, 0.36, 0.24), Shapes.WHITE, Shapes.ROD],
		[Vector3(0.06, 0.38, 0), Vector3(0.42, 0.08, 0.36), Shapes.WHITE, Shapes.ROD],
		[Vector3(0.06, 0.425, 0), Vector3(0.28, 0.02, 0.22), Shapes.WATER, Shapes.ROD],
		[Vector3(-0.20, 0.58, 0), Vector3(0.14, 0.40, 0.40), Shapes.WHITE],
		[Vector3(-0.20, 0.79, 0), Vector3(0.17, 0.04, 0.43), Shapes.TILE],
	],
	"bathtub": [
		[Vector3(0, 0.12, 0), Vector3(0.60, 0.16, 1.30), Shapes.WHITE],
		[Vector3(0.29, 0.34, 0), Vector3(0.08, 0.44, 1.36), Shapes.WHITE],
		[Vector3(-0.29, 0.34, 0), Vector3(0.08, 0.44, 1.36), Shapes.WHITE],
		[Vector3(0, 0.34, 0.65), Vector3(0.60, 0.44, 0.08), Shapes.WHITE],
		[Vector3(0, 0.34, -0.65), Vector3(0.60, 0.44, 0.08), Shapes.WHITE],
		[Vector3(0, 0.40, 0), Vector3(0.52, 0.04, 1.24), Shapes.WATER],
		[Vector3(0.08, 0.45, 0.20), Vector3(0.22, 0.12, 0.28), Shapes.WHITE, Shapes.BALL],
		[Vector3(-0.10, 0.45, -0.12), Vector3(0.18, 0.10, 0.22), Shapes.WHITE, Shapes.BALL],
		[Vector3(0, 0.66, -0.66), Vector3(0.04, 0.24, 0.04), Shapes.STEEL],
	],
	"screen": [
		[Vector3(0, 0.80, -0.38), Vector3(0.04, 1.50, 0.38), Shapes.CREAM, Shapes.BOX, Vector3(0, 14, 0)],
		[Vector3(0, 0.80, 0), Vector3(0.04, 1.50, 0.38), Shapes.CREAM, Shapes.BOX, Vector3(0, -14, 0)],
		[Vector3(0, 0.80, 0.38), Vector3(0.04, 1.50, 0.38), Shapes.CREAM, Shapes.BOX, Vector3(0, 14, 0)],
		[Vector3(0, 1.57, 0), Vector3(0.10, 0.04, 1.12), Shapes.DARK_WOOD],
		[Vector3(0, 0.04, 0), Vector3(0.10, 0.08, 1.12), Shapes.DARK_WOOD],
		[Vector3(0.03, 1.05, 0), Vector3(0.03, 0.22, 0.22), Shapes.CLOTH, Shapes.BALL],
	],
	"aquarium": [
		[Vector3(0, 0.30, 0), Vector3(0.36, 0.60, 0.66), Shapes.DARK_WOOD],
		[Vector3(0, 0.62, 0), Vector3(0.38, 0.04, 0.70), Shapes.BLACK],
		[Vector3(0, 0.81, 0), Vector3(0.32, 0.34, 0.62), Shapes.BLUE_GLOW],
		[Vector3(0, 1.00, 0), Vector3(0.36, 0.05, 0.68), Shapes.BLACK],
		[Vector3(0.165, 0.84, 0.14), Vector3(0.02, 0.06, 0.11), Shapes.ORANGE, Shapes.BALL],
		[Vector3(0.165, 0.76, -0.12), Vector3(0.02, 0.05, 0.09), Shapes.RED, Shapes.BALL],
		[Vector3(0.165, 0.72, -0.24), Vector3(0.02, 0.16, 0.04), Shapes.LEAF, Shapes.CONE],
	],
	"big_plant": [
		[Vector3(0, 0.16, 0), Vector3(0.32, 0.32, 0.32), Shapes.CREAM, Shapes.ROD],
		[Vector3(0, 0.60, 0), Vector3(0.05, 0.70, 0.05), Shapes.DARK_WOOD, Shapes.ROD],
		[Vector3(0, 1.10, 0), Vector3(0.42, 0.50, 0.42), Shapes.LEAF, Shapes.BALL],
		[Vector3(0.10, 0.86, 0.10), Vector3(0.28, 0.24, 0.28), Shapes.DARK_LEAF, Shapes.BALL],
		[Vector3(-0.06, 1.34, -0.08), Vector3(0.28, 0.26, 0.28), Shapes.DARK_LEAF, Shapes.BALL],
	],
	"lin_cushion": [
		[Vector3(0, 0.06, 0), Vector3(0.42, 0.12, 0.42), Shapes.CLOTH],
	],
	"cat_bed": [
		[Vector3(0, 0.07, 0), Vector3(0.52, 0.14, 0.52), Shapes.WOOD, Shapes.ROD],
		[Vector3(0, 0.13, 0), Vector3(0.42, 0.06, 0.42), Shapes.CREAM, Shapes.ROD],
		[Vector3(0, 0.22, 0), Vector3(0.24, 0.16, 0.34), Shapes.ORANGE, Shapes.BALL],
		[Vector3(0.09, 0.27, 0.13), Vector3(0.16, 0.15, 0.16), Shapes.ORANGE, Shapes.BALL],
		[Vector3(0.10, 0.36, 0.17), Vector3(0.04, 0.07, 0.04), Shapes.ORANGE, Shapes.CONE],
		[Vector3(0.10, 0.36, 0.09), Vector3(0.04, 0.07, 0.04), Shapes.ORANGE, Shapes.CONE],
		[Vector3(0.16, 0.25, 0.13), Vector3(0.04, 0.05, 0.07), Shapes.CREAM, Shapes.BALL],
		[Vector3(0.14, 0.18, -0.10), Vector3(0.05, 0.05, 0.22), Shapes.ORANGE, Shapes.BALL],
	],
	# 挂墙上的：原点贴着墙，往 +X 伸出来。
	"poster": [
		[Vector3(0.008, 0, 0), Vector3(0.012, 0.62, 0.44), Shapes.CREAM, Shapes.SLAB],
		[Vector3(0.016, 0.06, 0), Vector3(0.008, 0.40, 0.36), Shapes.CLOTH, Shapes.SLAB],
		[Vector3(0.022, 0.10, 0), Vector3(0.008, 0.20, 0.20), Shapes.YELLOW, Shapes.BALL],
		[Vector3(0.022, -0.06, 0), Vector3(0.008, 0.12, 0.34), Shapes.BLACK, Shapes.SLAB],
		[Vector3(0.018, -0.23, 0), Vector3(0.008, 0.06, 0.32), Shapes.BLACK, Shapes.SLAB],
	],
	# 下面三件是据点送的，先拿方块顶着，等美术的。
	"boy_drawing": [
		[Vector3(0.008, 0, 0), Vector3(0.012, 0.30, 0.42), Shapes.CREAM, Shapes.SLAB],
		[Vector3(0.016, -0.04, 0), Vector3(0.008, 0.10, 0.22), Shapes.RED, Shapes.SLAB],
		[Vector3(0.016, 0.08, 0.12), Vector3(0.008, 0.07, 0.07), Shapes.YELLOW, Shapes.BALL],
	],
	"lin_cushion": [
		[Vector3(0, 0.06, 0), Vector3(0.42, 0.12, 0.42), Shapes.CLOTH, Shapes.SOFT],
	],
	"boss_keys": [
		[Vector3(0.01, 0.13, 0), Vector3(0.02, 0.08, 0.08), Shapes.STEEL, Shapes.ROD],
		[Vector3(0.012, -0.03, -0.04), Vector3(0.012, 0.24, 0.05), Shapes.YELLOW, Shapes.SLAB],
		[Vector3(0.014, -0.05, 0.04), Vector3(0.012, 0.22, 0.05), Shapes.STEEL, Shapes.SLAB],
	],
	"painting": [
		[Vector3(0.02, 0, 0), Vector3(0.04, 0.44, 0.62), Shapes.DARK_WOOD],
		[Vector3(0.042, 0, 0), Vector3(0.01, 0.36, 0.54), Shapes.WATER, Shapes.SLAB],
		[Vector3(0.048, -0.10, 0), Vector3(0.01, 0.16, 0.54), Shapes.LEAF, Shapes.SLAB],
		[Vector3(0.052, -0.02, -0.10), Vector3(0.01, 0.20, 0.26), Shapes.ROCK, Shapes.CONE],
		[Vector3(0.052, 0.10, 0.16), Vector3(0.01, 0.09, 0.09), Shapes.YELLOW, Shapes.BALL],
	],
	"photos": [
		[Vector3(0.015, 0.14, -0.14), Vector3(0.03, 0.20, 0.16), Shapes.DARK_WOOD],
		[Vector3(0.032, 0.14, -0.14), Vector3(0.01, 0.15, 0.11), Shapes.SAND, Shapes.SLAB],
		[Vector3(0.015, 0.12, 0.10), Vector3(0.03, 0.16, 0.22), Shapes.WHITE],
		[Vector3(0.032, 0.12, 0.10), Vector3(0.01, 0.11, 0.17), Shapes.WATER, Shapes.SLAB],
		[Vector3(0.015, -0.12, -0.10), Vector3(0.03, 0.18, 0.24), Shapes.WHITE],
		[Vector3(0.032, -0.12, -0.10), Vector3(0.01, 0.13, 0.19), Shapes.SKIN, Shapes.SLAB],
		[Vector3(0.015, -0.11, 0.15), Vector3(0.03, 0.22, 0.17), Shapes.DARK_WOOD],
		[Vector3(0.032, -0.11, 0.15), Vector3(0.01, 0.17, 0.12), Shapes.CREAM, Shapes.SLAB],
	],
	# 据点的人送的三件，样子在 tools/art/homeware.py。
	"boy_drawing": [
		[Vector3(0.012, 0, 0), Vector3(0.024, 0.30, 0.42), Shapes.CREAM, Shapes.SLAB],
		[Vector3(0.026, -0.03, 0.02), Vector3(0.006, 0.08, 0.20), Shapes.ORANGE, Shapes.SLAB],
	],
	"boss_keys": [
		[Vector3(0.01, 0.135, 0), Vector3(0.02, 0.06, 0.15), Shapes.DARK_WOOD],
		[Vector3(0.04, 0.00, 0), Vector3(0.04, 0.24, 0.18), Shapes.STEEL, Shapes.SLAB],
	],
	"clock": [
		[Vector3(0.02, 0, 0), Vector3(0.34, 0.04, 0.34), Shapes.DARK_WOOD, Shapes.ROD, Vector3(0, 0, 90)],
		[Vector3(0.035, 0, 0), Vector3(0.28, 0.03, 0.28), Shapes.CREAM, Shapes.ROD, Vector3(0, 0, 90)],
		[Vector3(0.055, 0.045, 0), Vector3(0.01, 0.10, 0.02), Shapes.BLACK],
		[Vector3(0.055, 0.0, 0.03), Vector3(0.01, 0.02, 0.08), Shapes.BLACK],
	],
	"mirror": [
		[Vector3(0.015, 0, 0), Vector3(0.03, 0.80, 0.42), Shapes.WOOD],
		[Vector3(0.032, 0, 0), Vector3(0.01, 0.72, 0.34), Color(0.70, 0.77, 0.80), Shapes.SLAB],
		[Vector3(0.038, 0.08, 0.02), Vector3(0.01, 0.40, 0.04), Shapes.WHITE, Shapes.SLAB, Vector3(24, 0, 0)],
	],
	"shelf": [
		[Vector3(0.12, 0.015, 0), Vector3(0.24, 0.03, 0.80), Shapes.WOOD],
		[Vector3(0.07, -0.06, 0.30), Vector3(0.12, 0.12, 0.03), Shapes.DARK_STEEL],
		[Vector3(0.07, -0.06, -0.30), Vector3(0.12, 0.12, 0.03), Shapes.DARK_STEEL],
	],
	"wall_lamp": [
		[Vector3(0.02, 0, 0), Vector3(0.04, 0.16, 0.10), Shapes.DARK_STEEL],
		[Vector3(0.08, 0.02, 0), Vector3(0.12, 0.03, 0.03), Shapes.DARK_STEEL],
		[Vector3(0.14, 0.08, 0), Vector3(0.17, 0.16, 0.17), Shapes.WARM_GLOW, Shapes.CONE],
	],
	"guitar": [
		[Vector3(0.05, -0.22, 0), Vector3(0.09, 0.34, 0.34), Shapes.WOOD, Shapes.BALL],
		[Vector3(0.05, -0.02, 0), Vector3(0.09, 0.26, 0.25), Shapes.WOOD, Shapes.BALL],
		[Vector3(0.10, -0.12, 0), Vector3(0.02, 0.10, 0.10), Shapes.BLACK, Shapes.BALL],
		[Vector3(0.08, 0.22, 0), Vector3(0.03, 0.44, 0.05), Shapes.DARK_WOOD],
		[Vector3(0.08, 0.46, 0), Vector3(0.03, 0.10, 0.08), Shapes.BLACK],
	],
	"dartboard": [
		[Vector3(0.02, 0, 0), Vector3(0.44, 0.04, 0.44), Shapes.BLACK, Shapes.ROD, Vector3(0, 0, 90)],
		[Vector3(0.03, 0, 0), Vector3(0.36, 0.04, 0.36), Shapes.CREAM, Shapes.ROD, Vector3(0, 0, 90)],
		[Vector3(0.036, 0, 0), Vector3(0.24, 0.04, 0.24), Shapes.LEAF, Shapes.ROD, Vector3(0, 0, 90)],
		[Vector3(0.042, 0, 0), Vector3(0.10, 0.04, 0.10), Shapes.RED, Shapes.ROD, Vector3(0, 0, 90)],
		[Vector3(0.10, 0.05, 0.04), Vector3(0.10, 0.015, 0.015), Shapes.YELLOW],
	],
	"curtain": [
		[Vector3(0.05, 0.36, 0), Vector3(0.03, 0.03, 1.00), Shapes.DARK_WOOD],
		[Vector3(0.05, 0, -0.36), Vector3(0.05, 0.72, 0.09), Shapes.CLOTH],
		[Vector3(0.06, 0, -0.27), Vector3(0.05, 0.72, 0.09), Shapes.CLOTH],
		[Vector3(0.05, 0, 0.27), Vector3(0.05, 0.72, 0.09), Shapes.CLOTH],
		[Vector3(0.06, 0, 0.36), Vector3(0.05, 0.72, 0.09), Shapes.CLOTH],
		[Vector3(0.055, -0.02, -0.315), Vector3(0.07, 0.04, 0.20), Shapes.YELLOW],
		[Vector3(0.055, -0.02, 0.315), Vector3(0.07, 0.04, 0.20), Shapes.YELLOW],
	],
	"bunting": [
		[Vector3(0.015, 0.10, 0), Vector3(0.01, 0.01, 1.20), Shapes.CREAM],
		[Vector3(0.02, 0.02, -0.48), Vector3(0.14, 0.15, 0.012), Shapes.RED, Shapes.CONE, Vector3(180, 90, 0)],
		[Vector3(0.02, 0.02, -0.24), Vector3(0.14, 0.15, 0.012), Shapes.YELLOW, Shapes.CONE, Vector3(180, 90, 0)],
		[Vector3(0.02, 0.02, 0), Vector3(0.14, 0.15, 0.012), Shapes.BLUE, Shapes.CONE, Vector3(180, 90, 0)],
		[Vector3(0.02, 0.02, 0.24), Vector3(0.14, 0.15, 0.012), Shapes.LEAF, Shapes.CONE, Vector3(180, 90, 0)],
		[Vector3(0.02, 0.02, 0.48), Vector3(0.14, 0.15, 0.012), Shapes.ORANGE, Shapes.CONE, Vector3(180, 90, 0)],
	],
	"star_lights": [
		[Vector3(0.012, 0.03, 0), Vector3(0.01, 0.01, 1.20), Shapes.DARK_STEEL],
		[Vector3(0.03, -0.02, -0.52), Vector3.ONE * 0.06, Shapes.WARM_GLOW, Shapes.BALL],
		[Vector3(0.03, -0.08, -0.31), Vector3.ONE * 0.06, Shapes.PINK_GLOW, Shapes.BALL],
		[Vector3(0.03, -0.02, -0.10), Vector3.ONE * 0.06, Shapes.WARM_GLOW, Shapes.BALL],
		[Vector3(0.03, -0.08, 0.10), Vector3.ONE * 0.06, Shapes.BLUE_GLOW, Shapes.BALL],
		[Vector3(0.03, -0.02, 0.31), Vector3.ONE * 0.06, Shapes.WARM_GLOW, Shapes.BALL],
		[Vector3(0.03, -0.08, 0.52), Vector3.ONE * 0.06, Shapes.PINK_GLOW, Shapes.BALL],
	],
	# 吊在车顶的：原点贴着车顶，往下垂。
	"pendant": [
		[Vector3(0, -0.02, 0), Vector3(0.12, 0.04, 0.12), Shapes.DARK_STEEL, Shapes.ROD],
		[Vector3(0, -0.12, 0), Vector3(0.015, 0.20, 0.015), Shapes.BLACK],
		[Vector3(0, -0.26, 0), Vector3(0.36, 0.14, 0.36), Shapes.RED, Shapes.CONE],
		[Vector3(0, -0.335, 0), Vector3(0.14, 0.08, 0.14), Shapes.WARM_GLOW, Shapes.BALL],
	],
	"lantern": [
		[Vector3(0, -0.06, 0), Vector3(0.015, 0.12, 0.015), Shapes.BLACK],
		[Vector3(0, -0.12, 0), Vector3(0.12, 0.03, 0.12), Shapes.DARK_WOOD, Shapes.ROD],
		[Vector3(0, -0.25, 0), Vector3(0.30, 0.26, 0.30), Shapes.FIRE_GLOW, Shapes.BALL],
		[Vector3(0, -0.38, 0), Vector3(0.12, 0.03, 0.12), Shapes.DARK_WOOD, Shapes.ROD],
		[Vector3(0, -0.45, 0), Vector3(0.02, 0.12, 0.02), Shapes.YELLOW],
	],
	"hanging_plant": [
		[Vector3(0.06, -0.10, 0), Vector3(0.01, 0.20, 0.01), Shapes.CREAM, Shapes.BOX, Vector3(0, 0, 18)],
		[Vector3(-0.06, -0.10, 0), Vector3(0.01, 0.20, 0.01), Shapes.CREAM, Shapes.BOX, Vector3(0, 0, -18)],
		[Vector3(0, -0.24, 0), Vector3(0.22, 0.12, 0.22), Shapes.CREAM, Shapes.ROD],
		[Vector3(0, -0.18, 0), Vector3(0.30, 0.14, 0.30), Shapes.LEAF, Shapes.BALL],
		[Vector3(0.12, -0.34, 0.03), Vector3(0.05, 0.30, 0.05), Shapes.LEAF, Shapes.BALL],
		[Vector3(-0.10, -0.38, 0.08), Vector3(0.05, 0.36, 0.05), Shapes.DARK_LEAF, Shapes.BALL],
		[Vector3(0.0, -0.32, -0.13), Vector3(0.05, 0.26, 0.05), Shapes.LEAF, Shapes.BALL],
	],
	"chime": [
		[Vector3(0, -0.06, 0), Vector3(0.01, 0.12, 0.01), Shapes.CREAM],
		[Vector3(0, -0.12, 0), Vector3(0.18, 0.02, 0.18), Shapes.WOOD, Shapes.ROD],
		[Vector3(0.06, -0.26, 0), Vector3(0.02, 0.24, 0.02), Shapes.STEEL, Shapes.ROD],
		[Vector3(-0.06, -0.24, 0), Vector3(0.02, 0.20, 0.02), Shapes.STEEL, Shapes.ROD],
		[Vector3(0, -0.28, 0.06), Vector3(0.02, 0.28, 0.02), Shapes.STEEL, Shapes.ROD],
		[Vector3(0, -0.23, -0.06), Vector3(0.02, 0.18, 0.02), Shapes.STEEL, Shapes.ROD],
	],
	# 铺地上的。
	"round_rug": [
		[Vector3(0, 0.006, 0), Vector3(1.00, 0.012, 1.00), Shapes.CLOTH, Shapes.ROD],
		[Vector3(0, 0.010, 0), Vector3(0.78, 0.012, 0.78), Shapes.CREAM, Shapes.ROD],
		[Vector3(0, 0.014, 0), Vector3(0.44, 0.012, 0.44), Shapes.DENIM, Shapes.ROD],
	],
	"long_rug": [
		[Vector3(0, 0.006, 0), Vector3(0.66, 0.012, 1.80), Shapes.DENIM, Shapes.SLAB],
		[Vector3(0, 0.010, 0), Vector3(0.54, 0.012, 1.68), Shapes.CREAM, Shapes.SLAB],
		[Vector3(0, 0.014, 0), Vector3(0.44, 0.012, 1.58), Shapes.CLOTH, Shapes.SLAB],
		[Vector3(0, 0.018, 0.45), Vector3(0.22, 0.012, 0.22), Shapes.CREAM, Shapes.SLAB, Vector3(0, 45, 0)],
		[Vector3(0, 0.018, 0), Vector3(0.22, 0.012, 0.22), Shapes.CREAM, Shapes.SLAB, Vector3(0, 45, 0)],
		[Vector3(0, 0.018, -0.45), Vector3(0.22, 0.012, 0.22), Shapes.CREAM, Shapes.SLAB, Vector3(0, 45, 0)],
	],
	"bear_rug": [
		[Vector3(0, 0.010, 0), Vector3(0.62, 0.020, 0.90), Shapes.DARK_WOOD, Shapes.BALL],
		[Vector3(0.26, 0.010, 0.34), Vector3(0.34, 0.020, 0.16), Shapes.DARK_WOOD, Shapes.BALL, Vector3(0, -35, 0)],
		[Vector3(-0.26, 0.010, 0.34), Vector3(0.34, 0.020, 0.16), Shapes.DARK_WOOD, Shapes.BALL, Vector3(0, 35, 0)],
		[Vector3(0.26, 0.010, -0.32), Vector3(0.34, 0.020, 0.16), Shapes.DARK_WOOD, Shapes.BALL, Vector3(0, 35, 0)],
		[Vector3(-0.26, 0.010, -0.32), Vector3(0.34, 0.020, 0.16), Shapes.DARK_WOOD, Shapes.BALL, Vector3(0, -35, 0)],
		[Vector3(0, 0.05, 0.50), Vector3(0.22, 0.12, 0.24), Shapes.DARK_WOOD, Shapes.BALL],
		[Vector3(0.08, 0.10, 0.44), Vector3(0.06, 0.06, 0.04), Shapes.WOOD, Shapes.BALL],
		[Vector3(-0.08, 0.10, 0.44), Vector3(0.06, 0.06, 0.04), Shapes.WOOD, Shapes.BALL],
	],
	# 小摆件。
	"potted": [
		[Vector3(0, 0.06, 0), Vector3(0.14, 0.12, 0.14), Shapes.ORANGE, Shapes.ROD],
		[Vector3(0, 0.18, 0), Vector3(0.18, 0.18, 0.18), Shapes.LEAF, Shapes.BALL],
		[Vector3(0.04, 0.24, 0.03), Vector3(0.05, 0.05, 0.05), Shapes.PINK_GLOW, Shapes.BALL],
	],
	"candle": [
		[Vector3(0, 0.01, 0), Vector3(0.13, 0.02, 0.13), Shapes.STEEL, Shapes.ROD],
		[Vector3(0, 0.08, 0), Vector3(0.06, 0.13, 0.06), Shapes.CREAM, Shapes.ROD],
		[Vector3(0, 0.18, 0), Vector3(0.035, 0.07, 0.035), Shapes.FIRE_GLOW, Shapes.CONE],
	],
	"books": [
		[Vector3(0, 0.02, 0), Vector3(0.18, 0.04, 0.24), Shapes.CLOTH],
		[Vector3(0.01, 0.06, 0.01), Vector3(0.17, 0.04, 0.22), Shapes.DENIM, Shapes.BOX, Vector3(0, 12, 0)],
		[Vector3(0, 0.10, 0), Vector3(0.16, 0.04, 0.21), Shapes.YELLOW, Shapes.BOX, Vector3(0, -8, 0)],
		[Vector3(0, 0.135, 0), Vector3(0.15, 0.03, 0.20), Shapes.LEAF, Shapes.BOX, Vector3(0, 20, 0)],
	],
	"radio": [
		[Vector3(0, 0.10, 0), Vector3(0.12, 0.20, 0.32), Shapes.RED],
		[Vector3(0.062, 0.09, 0.07), Vector3(0.14, 0.02, 0.14), Shapes.BLACK, Shapes.ROD, Vector3(0, 0, 90)],
		[Vector3(0.062, 0.12, -0.08), Vector3(0.01, 0.05, 0.10), Shapes.WARM_GLOW],
		[Vector3(-0.02, 0.28, -0.13), Vector3(0.01, 0.22, 0.01), Shapes.STEEL],
	],
	"tea": [
		[Vector3(0, 0.01, 0), Vector3(0.22, 0.02, 0.32), Shapes.DARK_WOOD],
		[Vector3(0, 0.08, 0.06), Vector3(0.13, 0.12, 0.13), Shapes.WATER, Shapes.BALL],
		[Vector3(0, 0.15, 0.06), Vector3(0.04, 0.03, 0.04), Shapes.WATER, Shapes.BALL],
		[Vector3(0, 0.09, 0.145), Vector3(0.03, 0.03, 0.08), Shapes.WATER, Shapes.BOX, Vector3(-30, 0, 0)],
		[Vector3(0.05, 0.045, -0.09), Vector3(0.06, 0.05, 0.06), Shapes.WHITE, Shapes.ROD],
		[Vector3(-0.05, 0.045, -0.09), Vector3(0.06, 0.05, 0.06), Shapes.WHITE, Shapes.ROD],
	],
	"desk_lamp": [
		[Vector3(-0.04, 0.015, 0), Vector3(0.14, 0.03, 0.14), Shapes.LEAF, Shapes.ROD],
		[Vector3(-0.06, 0.15, 0), Vector3(0.02, 0.26, 0.02), Shapes.STEEL, Shapes.BOX, Vector3(0, 0, 10)],
		[Vector3(0, 0.29, 0), Vector3(0.18, 0.02, 0.02), Shapes.STEEL, Shapes.BOX, Vector3(0, 0, -12)],
		[Vector3(0.08, 0.27, 0), Vector3(0.14, 0.10, 0.14), Shapes.LEAF, Shapes.CONE],
		[Vector3(0.08, 0.215, 0), Vector3(0.08, 0.04, 0.08), Shapes.WARM_GLOW, Shapes.BALL],
	],
	"vase": [
		[Vector3(0, 0.09, 0), Vector3(0.12, 0.18, 0.12), Shapes.BLUE, Shapes.BALL],
		[Vector3(0, 0.18, 0), Vector3(0.06, 0.06, 0.06), Shapes.BLUE, Shapes.ROD],
		[Vector3(0, 0.27, 0), Vector3(0.01, 0.16, 0.01), Shapes.LEAF],
		[Vector3(0.03, 0.26, 0.03), Vector3(0.01, 0.14, 0.01), Shapes.LEAF, Shapes.BOX, Vector3(15, 0, -15)],
		[Vector3(0, 0.37, 0), Vector3(0.08, 0.06, 0.08), Shapes.YELLOW, Shapes.BALL],
		[Vector3(0.05, 0.34, 0.05), Vector3(0.07, 0.05, 0.07), Shapes.PINK_GLOW, Shapes.BALL],
		[Vector3(-0.04, 0.32, -0.03), Vector3(0.06, 0.05, 0.06), Shapes.WHITE, Shapes.BALL],
	],
}

## 机器上会动的部分：外形、位置，axis 是转动的轴，bob 是上下起落的幅度，两样可以都有。
const MOVING: Dictionary[String, Dictionary] = {
	"grinder": {"at": Vector3(0, 0.68, 0), "axis": Vector3.BACK, "parts": [
		[Vector3.ZERO, Vector3(0.16, 0.36, 0.16), Shapes.DARK_STEEL, Shapes.ROD, Vector3(90, 0, 0)],
		[Vector3.ZERO, Vector3(0.26, 0.05, 0.34), Shapes.STEEL],
		[Vector3.ZERO, Vector3(0.05, 0.26, 0.34), Shapes.STEEL]]},
	"furnace": {"at": Vector3(0.08, 0.82, 0), "bob": 0.03, "parts": [
		[Vector3.ZERO, Vector3(0.18, 0.14, 0.20), Shapes.FIRE_GLOW, Shapes.BALL]]},
	"lathe": {"at": Vector3(-0.02, 0.84, 0.02), "axis": Vector3.BACK, "parts": [
		[Vector3.ZERO, Vector3(0.10, 0.26, 0.10), Shapes.WARM_GLOW, Shapes.ROD, Vector3(90, 0, 0)],
		[Vector3(0, 0, -0.08), Vector3(0.20, 0.06, 0.04), Shapes.DARK_STEEL]]},
	"circuit": {"at": Vector3(0.06, 0.80, 0), "axis": Vector3.UP, "parts": [
		[Vector3.ZERO, Vector3(0.20, 0.04, 0.20), Shapes.BLACK],
		[Vector3(0.05, 0.04, 0.05), Vector3(0.05, 0.05, 0.05), Shapes.YELLOW]]},
	"press": {"at": Vector3(-0.06, 0.92, 0), "bob": 0.12, "parts": [
		[Vector3.ZERO, Vector3(0.20, 0.16, 0.28), Shapes.STEEL]]},
	"refinery": {"at": Vector3(0.02, 1.02, -0.06), "bob": 0.05, "parts": [
		[Vector3.ZERO, Vector3(0.12, 0.12, 0.12), Shapes.WARM_GLOW, Shapes.BALL]]},
	"lab": {"at": Vector3(-0.02, 0.98, -0.12), "axis": Vector3.UP, "parts": [
		[Vector3.ZERO, Vector3(0.22, 0.03, 0.05), Shapes.STEEL],
		[Vector3(0.10, -0.04, 0), Vector3(0.05, 0.10, 0.05), Shapes.BLUE_GLOW]]},
	"drone": {"at": Vector3(0, 0.80, 0), "bob": 0.05, "parts": DRONE},
	"sawmill": {"at": Vector3(0, 0.72, 0.10), "axis": Vector3.RIGHT, "parts": [
		[Vector3.ZERO, Vector3(0.06, 0.5955, 0.5999), Color.WHITE, "yard_mill_blade"]]},
	"drill": {"at": Vector3(0, 1.02, 0), "bob": 0.10, "axis": Vector3.UP, "parts": [
		[Vector3(0.0025, -0.371, 0), Vector3(0.209, 1.158, 0.2113), Color.WHITE, "yard_drill_bit"]]},
}

## 拾荒无人机，停在机座上和飞在外面用同一个样子。
const DRONE: Array = [
	[Vector3.ZERO, Vector3(0.22, 0.10, 0.22), Shapes.ORANGE],
	[Vector3(0.10, 0, 0), Vector3(0.04, 0.05, 0.10), Shapes.BLUE_GLOW],
	[Vector3(0.17, 0.06, 0.17), Vector3(0.18, 0.02, 0.18), Shapes.STEEL, Shapes.ROD],
	[Vector3(-0.17, 0.06, 0.17), Vector3(0.18, 0.02, 0.18), Shapes.STEEL, Shapes.ROD],
	[Vector3(0.17, 0.06, -0.17), Vector3(0.18, 0.02, 0.18), Shapes.STEEL, Shapes.ROD],
	[Vector3(-0.17, 0.06, -0.17), Vector3(0.18, 0.02, 0.18), Shapes.STEEL, Shapes.ROD],
]

## 车外挂件。原点在安装面中心；能装侧面的 +X 朝外，车头和备胎的 +Z 朝外。
const MOUNTS: Dictionary[String, Array] = {
	"roof_box": [
		[Vector3(0, 0.20, 0), Vector3(1.30, 0.40, 0.90), Shapes.DARK_STEEL],
		[Vector3(0, 0.42, 0), Vector3(1.34, 0.05, 0.94), Shapes.RUST],
	],
	"solar": [
		[Vector3(0, 0.12, 0), Vector3(1.50, 0.05, 0.98), Shapes.PANEL],
		[Vector3(0, 0.15, 0), Vector3(1.50, 0.02, 0.04), Shapes.STEEL],
		[Vector3(0, 0.15, 0), Vector3(0.04, 0.02, 0.98), Shapes.STEEL],
		[Vector3(0, 0.05, 0), Vector3(0.80, 0.10, 0.40), Shapes.DARK_STEEL],
	],
	"purifier": [
		[Vector3(0.0055, 0.55125, 0), Vector3(0.911, 1.1025, 0.8081), Color.WHITE, "mount_purifier"],
	],
	"wind": [
		[Vector3(0, 0.55, 0), Vector3(0.08, 1.10, 0.08), Shapes.STEEL],
		[Vector3(0, 1.10, 0), Vector3(0.14, 0.14, 0.30), Shapes.DARK_STEEL],
		[Vector3(0, 1.10, -0.18), Vector3(1.10, 0.12, 0.03), Shapes.CREAM],
		[Vector3(0, 1.10, -0.18), Vector3(0.12, 1.10, 0.03), Shapes.CREAM],
	],
	"antenna": [
		[Vector3(0, 0.08, 0), Vector3(0.40, 0.16, 0.40), Shapes.DARK_STEEL, Shapes.ROD],
		[Vector3(0, 0.85, 0), Vector3(0.04, 1.50, 0.04), Shapes.STEEL],
		[Vector3(0, 1.20, 0), Vector3(0.70, 0.03, 0.03), Shapes.STEEL],
		[Vector3(0, 1.45, 0), Vector3(0.45, 0.03, 0.03), Shapes.STEEL],
		[Vector3(0, 1.62, 0), Vector3(0.07, 0.07, 0.07), Shapes.FIRE_GLOW, Shapes.BALL],
	],
	"lights": [
		[Vector3(0, 0.45, 0.06), Vector3(1.50, 0.08, 0.08), Shapes.DARK_STEEL],
		[Vector3(-0.50, 0.45, 0.14), Vector3(0.26, 0.10, 0.26), Shapes.WARM_GLOW, Shapes.ROD, Vector3(90, 0, 0)],
		[Vector3(0, 0.45, 0.14), Vector3(0.26, 0.10, 0.26), Shapes.WARM_GLOW, Shapes.ROD, Vector3(90, 0, 0)],
		[Vector3(0.50, 0.45, 0.14), Vector3(0.26, 0.10, 0.26), Shapes.WARM_GLOW, Shapes.ROD, Vector3(90, 0, 0)],
	],
	"ram": [
		[Vector3(0, -0.10, 0.10), Vector3(2.10, 0.24, 0.16), Shapes.DARK_STEEL],
		[Vector3(-0.75, -0.10, 0.36), Vector3(0.12, 0.44, 0.12), Shapes.STEEL, Shapes.CONE, Vector3(90, 0, 0)],
		[Vector3(-0.25, -0.10, 0.42), Vector3(0.12, 0.56, 0.12), Shapes.STEEL, Shapes.CONE, Vector3(90, 0, 0)],
		[Vector3(0.25, -0.10, 0.42), Vector3(0.12, 0.56, 0.12), Shapes.STEEL, Shapes.CONE, Vector3(90, 0, 0)],
		[Vector3(0.75, -0.10, 0.36), Vector3(0.12, 0.44, 0.12), Shapes.STEEL, Shapes.CONE, Vector3(90, 0, 0)],
	],
	"awning": [
		[Vector3(0.85, 1.05, 0), Vector3(1.70, 0.05, 2.00), Shapes.CLOTH],
		[Vector3(0.85, 1.08, 0), Vector3(1.70, 0.03, 0.40), Shapes.CREAM],
		[Vector3(1.62, 0.00, 0.92), Vector3(0.06, 2.10, 0.06), Shapes.STEEL],
		[Vector3(1.62, 0.00, -0.92), Vector3(0.06, 2.10, 0.06), Shapes.STEEL],
	],
	"barrel": [
		[Vector3(0.24, 0.10, 0), Vector3(0.44, 0.80, 0.50), Shapes.WATER, Shapes.ROD],
		[Vector3(0.24, 0.52, 0), Vector3(0.48, 0.05, 0.54), Shapes.DARK_STEEL, Shapes.ROD],
		[Vector3(0.24, -0.34, 0), Vector3(0.48, 0.05, 0.54), Shapes.DARK_STEEL, Shapes.ROD],
	],
	"spare": [
		[Vector3(0, 0.10, 0.12), Vector3(0.78, 0.22, 0.78), Shapes.BLACK, Shapes.ROD, Vector3(90, 0, 0)],
		[Vector3(0, 0.10, 0.18), Vector3(0.36, 0.14, 0.36), Shapes.STEEL, Shapes.ROD, Vector3(90, 0, 0)],
	],
}

## 炮台的底座，不跟着转。
const GUN_BASE: Array[Array] = [
	[Vector3(0, 0.07, 0), Vector3(1.00, 0.14, 1.00), Shapes.DARK_STEEL, Shapes.ROD],
	[Vector3(0, 0.18, 0), Vector3(0.78, 0.10, 0.78), Shapes.STEEL, Shapes.ROD],
	[Vector3(0, 0.30, 0), Vector3(0.34, 0.20, 0.34), Shapes.STEEL, Shapes.ROD],
]
## 炮头，枪口朝 -Z。muzzle 是火光冒出来的地方。
const GUNS: Dictionary[String, Dictionary] = {
	"turret": {"muzzle": Vector3(0, 0.66, -1.28), "head": [
		[Vector3(0, 0.62, 0.04), Vector3(0.46, 0.42, 0.70), Shapes.DARK_STEEL, Shapes.ROUND],
		[Vector3(0, 0.62, 0.42), Vector3(0.30, 0.10, 0.10), Shapes.STEEL],
		[Vector3(-0.13, 0.60, 0.50), Vector3(0.05, 0.22, 0.05), Shapes.BLACK, Shapes.ROD],
		[Vector3(0.13, 0.60, 0.50), Vector3(0.05, 0.22, 0.05), Shapes.BLACK, Shapes.ROD],
		[Vector3(-0.26, 0.62, 0.02), Vector3(0.04, 0.16, 0.34), Shapes.YELLOW],
		[Vector3(0, 0.88, 0.06), Vector3(0.40, 0.08, 0.50), Shapes.DARK_STEEL],
		[Vector3(-0.09, 0.66, -0.72), Vector3(0.11, 0.96, 0.11), Shapes.DARK_STEEL, Shapes.ROD, Vector3(90, 0, 0)],
		[Vector3(0.09, 0.66, -0.72), Vector3(0.11, 0.96, 0.11), Shapes.DARK_STEEL, Shapes.ROD, Vector3(90, 0, 0)],
		[Vector3(0, 0.66, -0.52), Vector3(0.34, 0.20, 0.30), Shapes.STEEL],
		[Vector3(0, 0.66, -1.16), Vector3(0.32, 0.16, 0.10), Shapes.STEEL],
		[Vector3(0.37, 0.58, 0.04), Vector3(0.26, 0.34, 0.44), Shapes.LEAF],
		[Vector3(0.37, 0.76, -0.02), Vector3(0.12, 0.10, 0.30), Shapes.YELLOW]]},
	"scatter": {"muzzle": Vector3(0, 0.68, -1.00), "head": [
		[Vector3(0, 0.62, 0.08), Vector3(0.58, 0.46, 0.62), Shapes.RUST, Shapes.ROUND],
		[Vector3(0, 0.90, 0.10), Vector3(0.44, 0.10, 0.44), Shapes.DARK_WOOD],
		[Vector3(-0.17, 0.68, -0.52), Vector3(0.28, 0.82, 0.28), Shapes.DARK_STEEL, Shapes.ROD, Vector3(90, 0, 0)],
		[Vector3(0.17, 0.68, -0.52), Vector3(0.28, 0.82, 0.28), Shapes.DARK_STEEL, Shapes.ROD, Vector3(90, 0, 0)],
		[Vector3(-0.17, 0.68, -0.92), Vector3(0.34, 0.12, 0.34), Shapes.STEEL, Shapes.ROD, Vector3(90, 0, 0)],
		[Vector3(0.17, 0.68, -0.92), Vector3(0.34, 0.12, 0.34), Shapes.STEEL, Shapes.ROD, Vector3(90, 0, 0)],
		[Vector3(0, 0.52, 0.48), Vector3(0.40, 0.30, 0.24), Shapes.RED]]},
	"flamer": {"muzzle": Vector3(0, 0.70, -1.06), "head": [
		[Vector3(0, 0.60, 0.02), Vector3(0.44, 0.40, 0.50), Shapes.DARK_STEEL, Shapes.ROUND],
		[Vector3(-0.26, 0.74, 0.34), Vector3(0.32, 0.74, 0.32), Shapes.RED, Shapes.ROD],
		[Vector3(0.26, 0.74, 0.34), Vector3(0.32, 0.74, 0.32), Shapes.RED, Shapes.ROD],
		[Vector3(-0.26, 1.14, 0.34), Vector3(0.12, 0.10, 0.12), Shapes.YELLOW, Shapes.ROD],
		[Vector3(0.26, 1.14, 0.34), Vector3(0.12, 0.10, 0.12), Shapes.YELLOW, Shapes.ROD],
		[Vector3(0, 0.70, -0.52), Vector3(0.16, 0.76, 0.16), Shapes.STEEL, Shapes.ROD, Vector3(90, 0, 0)],
		[Vector3(0, 0.70, -0.94), Vector3(0.30, 0.22, 0.30), Shapes.BLACK, Shapes.ROD, Vector3(90, 0, 0)],
		[Vector3(0, 0.70, -1.05), Vector3(0.18, 0.05, 0.18), Shapes.FIRE_GLOW, Shapes.ROD, Vector3(90, 0, 0)]]},
	"mortar": {"muzzle": Vector3(0, 1.32, -0.68), "head": [
		[Vector3(0, 0.52, 0.06), Vector3(0.70, 0.30, 0.80), Shapes.LEAF, Shapes.ROUND],
		[Vector3(-0.32, 0.76, 0), Vector3(0.12, 0.46, 0.46), Shapes.DARK_STEEL],
		[Vector3(0.32, 0.76, 0), Vector3(0.12, 0.46, 0.46), Shapes.DARK_STEEL],
		[Vector3(0, 0.98, -0.30), Vector3(0.42, 1.02, 0.42), Shapes.DARK_STEEL, Shapes.ROD, Vector3(-48, 0, 0)],
		[Vector3(0, 1.28, -0.63), Vector3(0.52, 0.16, 0.52), Shapes.YELLOW, Shapes.ROD, Vector3(-48, 0, 0)],
		[Vector3(-0.22, 0.76, 0.40), Vector3(0.16, 0.34, 0.16), Shapes.ORANGE, Shapes.ROD],
		[Vector3(0.02, 0.76, 0.40), Vector3(0.16, 0.34, 0.16), Shapes.ORANGE, Shapes.ROD]]},
	"tesla": {"muzzle": Vector3(0, 1.62, 0), "head": [
		[Vector3(0, 0.56, 0), Vector3(0.56, 0.36, 0.56), Shapes.PANEL],
		[Vector3(0, 1.02, 0), Vector3(0.20, 0.70, 0.20), Shapes.RUST, Shapes.ROD],
		[Vector3(0, 0.84, 0), Vector3(0.50, 0.08, 0.50), Shapes.STEEL, Shapes.ROD],
		[Vector3(0, 1.04, 0), Vector3(0.42, 0.08, 0.42), Shapes.STEEL, Shapes.ROD],
		[Vector3(0, 1.24, 0), Vector3(0.34, 0.08, 0.34), Shapes.STEEL, Shapes.ROD],
		[Vector3(0, 1.56, 0), Vector3(0.42, 0.42, 0.42), Shapes.BLUE_GLOW, Shapes.BALL],
		[Vector3(0, 0.56, -0.29), Vector3(0.34, 0.12, 0.03), Shapes.BLUE_GLOW]]},
}
## 炮台每升一级，炮头上多出来的东西，远远就看得出几级。
const GUN_EXTRAS: Array[Array] = [
	[],
	[[Vector3(-0.44, 0.66, -0.24), Vector3(0.36, 0.62, 0.07), Shapes.STEEL, Shapes.BOX, Vector3(0, 22, 0)],
		[Vector3(0.44, 0.66, -0.24), Vector3(0.36, 0.62, 0.07), Shapes.STEEL, Shapes.BOX, Vector3(0, -22, 0)]],
	[[Vector3(-0.58, 0.60, 0.16), Vector3(0.10, 0.50, 0.62), Shapes.DARK_STEEL],
		[Vector3(0.58, 0.60, 0.16), Vector3(0.10, 0.50, 0.62), Shapes.DARK_STEEL],
		[Vector3(-0.64, 0.60, 0.16), Vector3(0.03, 0.14, 0.62), Shapes.YELLOW],
		[Vector3(0.64, 0.60, 0.16), Vector3(0.03, 0.14, 0.62), Shapes.YELLOW]],
	[[Vector3(-0.52, 1.02, -0.22), Vector3(0.10, 0.30, 0.10), Shapes.STEEL, Shapes.CONE],
		[Vector3(0.52, 1.02, -0.22), Vector3(0.10, 0.30, 0.10), Shapes.STEEL, Shapes.CONE],
		[Vector3(0, 0.50, 0.62), Vector3(0.86, 0.34, 0.12), Shapes.RED]],
	[[Vector3(-0.66, 0.60, 0.16), Vector3(0.03, 0.05, 0.60), Shapes.BLUE_GLOW],
		[Vector3(0.66, 0.60, 0.16), Vector3(0.03, 0.05, 0.60), Shapes.BLUE_GLOW],
		[Vector3(-0.44, 0.98, -0.26), Vector3(0.30, 0.04, 0.05), Shapes.BLUE_GLOW, Shapes.BOX, Vector3(0, 22, 0)],
		[Vector3(0.44, 0.98, -0.26), Vector3(0.30, 0.04, 0.05), Shapes.BLUE_GLOW, Shapes.BOX, Vector3(0, -22, 0)]],
]


## 炮头在某一级的全部零件。
static func gun_head(id: String, level := 1) -> Array:
	var parts: Array = GUNS[id]["head"].duplicate()
	for extra in GUN_EXTRAS.slice(0, level):
		parts.append_array(extra)
	return parts


## 一件车外挂件的全部零件，画图标和蓝光预览用。
static func mount_parts(id: String, level := 1) -> Array:
	return GUN_BASE + gun_head(id, level) if GUNS.has(id) else MOUNTS[id]


static var _bounds: Dictionary[String, AABB] = {}


## 车里的东西自身坐标里的外框。
static func bounds(id: String) -> AABB:
	if not _bounds.has(id):
		var box := AABB()
		var first := true
		for part: Array in FACILITIES[id]:
			var turn := Basis.from_euler(part[4] * (PI / 180.0)) if part.size() > 4 else Basis.IDENTITY
			var piece := Transform3D(turn, part[0]) * AABB(-part[1] * 0.5, part[1])
			box = piece if first else box.merge(piece)
			first = false
		_bounds[id] = box
	return _bounds[id]


static var _unlit: Dictionary[String, Array] = {}


## 灯关掉以后的样子：发光的部分换成灰暗的同色。
static func unlit(id: String) -> Array:
	if not _unlit.has(id):
		_unlit[id] = FACILITIES[id].map(func(part: Array) -> Array:
			var dark := part.duplicate()
			if Shapes.is_glowing(part[2]):
				dark[2] = part[2].darkened(0.62)
			return dark)
	return _unlit[id]


## 发光部分的中心和颜色，用来放一盏真的灯。
static func glow_of(id: String) -> Array:
	var center := Vector3.ZERO
	var count := 0
	var color := Shapes.WARM_GLOW
	for part: Array in FACILITIES[id]:
		if Shapes.is_glowing(part[2]):
			center += part[0]
			count += 1
			color = part[2]
	return [center / maxf(1, count), color.lerp(Color.WHITE, 0.35)]
