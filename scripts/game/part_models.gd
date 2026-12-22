class_name PartModels
extends RefCounted
## 车上设施和挂件的外形，写法见 Shapes，单位米。
## 以后换成正式模型时，只需要替换这个文件。

## 车内设施。原点在占地中心的地板上，靠背朝 -X，正面朝 +X。
const FACILITIES: Dictionary[String, Array] = {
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
		[Vector3(0.08, 0.78, 0.08), Vector3(0.09, 0.11, 0.09), Shapes.CREAM, Shapes.ROD],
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
	"bear": [
		[Vector3(0, 0.20, 0), Vector3(0.30, 0.40, 0.32), Shapes.WOOD, Shapes.BALL],
		[Vector3(0.02, 0.52, 0), Vector3(0.26, 0.26, 0.28), Shapes.WOOD, Shapes.BALL],
		[Vector3(0.16, 0.48, 0), Vector3(0.05, 0.09, 0.11), Shapes.CREAM],
		[Vector3(0, 0.67, 0.11), Vector3(0.08, 0.09, 0.08), Shapes.WOOD, Shapes.BALL],
		[Vector3(0, 0.67, -0.11), Vector3(0.08, 0.09, 0.08), Shapes.WOOD, Shapes.BALL],
	],
	"record": [
		[Vector3(0, 0.35, 0), Vector3(0.40, 0.70, 0.44), Shapes.DARK_WOOD],
		[Vector3(0, 0.72, 0), Vector3(0.32, 0.03, 0.32), Shapes.GLASS, Shapes.ROD],
		[Vector3(0, 0.74, 0), Vector3(0.09, 0.03, 0.09), Shapes.CLOTH, Shapes.ROD],
		[Vector3(-0.12, 0.96, 0.12), Vector3(0.18, 0.24, 0.18), Shapes.WARM_GLOW, Shapes.CONE],
	],
	"cactus": [
		[Vector3(0, 0.14, 0), Vector3(0.28, 0.28, 0.28), Shapes.RUST, Shapes.ROD],
		[Vector3(0, 0.56, 0), Vector3(0.14, 0.60, 0.14), Shapes.LEAF, Shapes.BALL],
		[Vector3(0, 0.56, 0.14), Vector3(0.10, 0.09, 0.16), Shapes.LEAF],
		[Vector3(0, 0.66, 0.19), Vector3(0.09, 0.20, 0.09), Shapes.LEAF],
		[Vector3(0, 0.90, 0), Vector3(0.10, 0.07, 0.10), Shapes.PINK_GLOW],
	],
	"globe": [
		[Vector3(0, 0.30, 0), Vector3(0.36, 0.60, 0.36), Shapes.DARK_WOOD, Shapes.ROD],
		[Vector3(0, 0.64, 0), Vector3(0.16, 0.06, 0.16), Shapes.STEEL],
		[Vector3(0, 0.82, 0), Vector3(0.28, 0.28, 0.28), Shapes.WATER, Shapes.BALL],
		[Vector3(0.13, 0.84, 0.04), Vector3(0.04, 0.14, 0.12), Shapes.LEAF],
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
}

## 机器上会动的部分：外形、位置，axis 是转动的轴，bob 是上下起落的幅度。
const MOVING: Dictionary[String, Dictionary] = {
	"grinder": {"at": Vector3(0, 0.68, 0), "axis": Vector3.BACK, "parts": [
		[Vector3.ZERO, Vector3(0.16, 0.36, 0.16), Shapes.DARK_STEEL, Shapes.ROD, Vector3(90, 0, 0)],
		[Vector3.ZERO, Vector3(0.26, 0.05, 0.34), Shapes.STEEL],
		[Vector3.ZERO, Vector3(0.05, 0.26, 0.34), Shapes.STEEL]]},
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
	"turret": [
		[Vector3(0, 0.10, 0), Vector3(0.80, 0.20, 0.80), Shapes.DARK_STEEL, Shapes.ROD],
		[Vector3(0, 0.38, 0), Vector3(0.44, 0.40, 0.50), Shapes.STEEL],
		[Vector3(0, 0.42, -0.65), Vector3(0.10, 0.90, 0.10), Shapes.DARK_STEEL, Shapes.ROD, Vector3(90, 0, 0)],
		[Vector3(0.30, 0.34, 0), Vector3(0.18, 0.26, 0.34), Shapes.RUST],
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
