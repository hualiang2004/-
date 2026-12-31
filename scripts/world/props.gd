class_name Props
extends RefCounted
## 场景里能拆的东西。拆开后得到具体部件、里面装着的补给，剩下的壳是垃圾，带回车上分解成材料。
##
## 拆起来要抡几下看总共掉几份，见 GameState.piece_count    noise 拆的时候多远的丧尸会听见（米）
## cost 垃圾能分解出的材料    comps 拆下的部件，见 Components    holds 里面装着的补给
## parts 外形：原点在地面中心，正面朝 +Z，写法见 Shapes    walk 为 true 时不挡路

const _S := preload("res://scripts/art/shapes.gd")

const ALL: Dictionary[String, Dictionary] = {
	# ---- 屋里 ----
	"toilet": {"name": "马桶", "noise": 10, "cost": {"scrap": 1, "plastic": 1}, "comps": ["toilet_seat", "tank_lid", "pipe"],
		"parts": [[Vector3(0.000, 0.447, -0.026), Vector3(0.460, 0.895, 0.648), Color.WHITE, "toilet"]]},
	"sink": {"name": "洗手池", "noise": 8, "cost": {"glass": 2}, "comps": ["sink", "pipe"],
		"parts": [[Vector3(0, 0.38, -0.05), Vector3(0.18, 0.76, 0.18), _S.WHITE, _S.ROD],
			[Vector3(0, 0.80, 0), Vector3(0.60, 0.18, 0.46), _S.WHITE],
			[Vector3(0, 0.96, -0.16), Vector3(0.05, 0.16, 0.05), _S.STEEL, _S.ROD],
			[Vector3(0, 1.45, -0.21), Vector3(0.50, 0.60, 0.03), _S.WATER]]},
	"bathtub": {"name": "浴缸", "noise": 12, "cost": {"scrap": 4, "plastic": 2}, "comps": ["shower", "pipe", "duck"],
		"parts": [[Vector3(0.000, 0.862, 0.000), Vector3(1.600, 1.753, 0.800), Color.WHITE, "bathtub"]]},
	"cabinet": {"name": "柜子", "noise": 7, "cost": {"wood": 3}, "comps": ["cabinet_door"], "holds": ["food", "ammo"],
		"parts": [[Vector3(0, 0.48, 0), Vector3(1.00, 0.90, 0.46), _S.WOOD],
			[Vector3(0, 0.95, 0), Vector3(1.06, 0.06, 0.52), _S.DARK_WOOD],
			[Vector3(-0.24, 0.50, 0.24), Vector3(0.44, 0.74, 0.03), _S.DARK_WOOD],
			[Vector3(0.24, 0.50, 0.24), Vector3(0.44, 0.74, 0.03), _S.DARK_WOOD],
			[Vector3(-0.06, 0.55, 0.27), Vector3(0.03, 0.12, 0.03), _S.STEEL],
			[Vector3(0.06, 0.55, 0.27), Vector3(0.03, 0.12, 0.03), _S.STEEL]]},
	"wardrobe": {"name": "衣柜", "noise": 8, "cost": {"wood": 4, "cloth": 5}, "comps": ["cabinet_door", "boxing"],
		"parts": [[Vector3(0, 1.00, 0), Vector3(1.20, 2.00, 0.56), _S.DARK_WOOD],
			[Vector3(-0.29, 1.02, 0.29), Vector3(0.54, 1.80, 0.03), _S.WOOD],
			[Vector3(0.29, 1.02, 0.29), Vector3(0.54, 1.80, 0.03), _S.WOOD],
			[Vector3(0.06, 1.05, 0.32), Vector3(0.03, 0.20, 0.03), _S.STEEL]]},
	"fridge": {"name": "冰箱", "noise": 10, "cost": {"scrap": 3, "electronics": 3, "parts": 1, "plastic": 3}, "comps": ["sheet"], "holds": ["food", "food"],
		"parts": [[Vector3(0, 0.90, 0), Vector3(0.72, 1.80, 0.66), _S.CREAM],
			[Vector3(0, 1.20, 0.34), Vector3(0.70, 0.02, 0.02), _S.DARK_STEEL],
			[Vector3(-0.26, 1.42, 0.36), Vector3(0.04, 0.30, 0.04), _S.STEEL],
			[Vector3(-0.26, 0.90, 0.36), Vector3(0.04, 0.44, 0.04), _S.STEEL],
			[Vector3(0.10, 1.50, 0.34), Vector3(0.14, 0.12, 0.01), _S.YELLOW]]},
	"stove": {"name": "煤气灶", "noise": 10, "cost": {"scrap": 3}, "comps": ["burner", "gas_can", "pan"],
		"parts": [[Vector3(0, 0.45, 0), Vector3(0.70, 0.90, 0.60), _S.STEEL],
			[Vector3(0, 0.40, 0.31), Vector3(0.54, 0.46, 0.03), _S.BLACK],
			[Vector3(-0.17, 0.92, 0), Vector3(0.24, 0.04, 0.24), _S.BLACK, _S.ROD],
			[Vector3(0.17, 0.92, 0), Vector3(0.24, 0.04, 0.24), _S.BLACK, _S.ROD],
			[Vector3(0.17, 0.98, 0), Vector3(0.28, 0.08, 0.28), _S.DARK_STEEL, _S.ROD]]},
	"washer": {"name": "洗衣机", "noise": 12, "cost": {"scrap": 4, "electronics": 2, "parts": 2, "plastic": 2}, "comps": ["coil", "sheet"],
		"parts": [[Vector3(0, 0.45, 0), Vector3(0.66, 0.90, 0.62), _S.WHITE],
			[Vector3(0, 0.42, 0.32), Vector3(0.44, 0.05, 0.44), _S.STEEL, _S.ROD, Vector3(90, 0, 0)],
			[Vector3(0, 0.42, 0.34), Vector3(0.32, 0.05, 0.32), _S.GLASS, _S.ROD, Vector3(90, 0, 0)],
			[Vector3(0, 0.80, 0.32), Vector3(0.60, 0.10, 0.02), _S.BLUE]]},
	"tv": {"name": "电视柜", "noise": 8, "cost": {"wood": 2, "electronics": 3, "plastic": 2}, "comps": ["tv"],
		"parts": [[Vector3(0, 0.24, 0), Vector3(1.20, 0.44, 0.46), _S.DARK_WOOD],
			[Vector3(0, 0.76, 0), Vector3(0.74, 0.56, 0.44), _S.BLACK],
			[Vector3(-0.06, 0.77, 0.23), Vector3(0.52, 0.42, 0.02), _S.WATER],
			[Vector3(0.20, 1.20, 0), Vector3(0.02, 0.40, 0.02), _S.STEEL, _S.ROD, Vector3(0, 0, -25)],
			[Vector3(-0.10, 1.20, 0), Vector3(0.02, 0.40, 0.02), _S.STEEL, _S.ROD, Vector3(0, 0, 25)]]},
	"sofa": {"name": "沙发", "noise": 6, "cost": {"cloth": 6, "wood": 2}, "comps": ["spring"],
		"parts": [[Vector3(0, 0.26, 0.04), Vector3(1.70, 0.36, 0.74), _S.CLOTH],
			[Vector3(0, 0.66, -0.28), Vector3(1.70, 0.60, 0.22), _S.CLOTH],
			[Vector3(-0.80, 0.50, 0.04), Vector3(0.20, 0.44, 0.76), _S.CLOTH],
			[Vector3(0.80, 0.50, 0.04), Vector3(0.20, 0.44, 0.76), _S.CLOTH],
			[Vector3(-0.35, 0.50, 0.10), Vector3(0.66, 0.14, 0.58), _S.CREAM],
			[Vector3(0.35, 0.50, 0.10), Vector3(0.66, 0.14, 0.58), _S.CREAM]]},
	"bed": {"name": "旧床", "noise": 7, "cost": {"cloth": 6, "wood": 3}, "comps": ["spring", "table_leg"],
		"parts": [[Vector3(0, 0.22, 0), Vector3(1.10, 0.28, 2.00), _S.DARK_WOOD],
			[Vector3(0, 0.44, 0.02), Vector3(1.02, 0.20, 1.90), _S.CREAM],
			[Vector3(0, 0.50, 0.32), Vector3(1.08, 0.14, 1.26), _S.DENIM],
			[Vector3(0, 0.58, -0.72), Vector3(0.66, 0.14, 0.36), _S.WHITE],
			[Vector3(0, 0.60, -1.00), Vector3(1.14, 0.90, 0.08), _S.DARK_WOOD]]},
	"table": {"name": "餐桌", "noise": 6, "cost": {"wood": 3}, "comps": ["table_leg", "table_leg", "knife"],
		"parts": [[Vector3(0, 0.74, 0), Vector3(1.30, 0.07, 0.80), _S.WOOD],
			[Vector3(-0.56, 0.36, -0.32), Vector3(0.08, 0.72, 0.08), _S.DARK_WOOD],
			[Vector3(0.56, 0.36, -0.32), Vector3(0.08, 0.72, 0.08), _S.DARK_WOOD],
			[Vector3(-0.56, 0.36, 0.32), Vector3(0.08, 0.72, 0.08), _S.DARK_WOOD],
			[Vector3(0.56, 0.36, 0.32), Vector3(0.08, 0.72, 0.08), _S.DARK_WOOD],
			[Vector3(0.20, 0.80, 0.05), Vector3(0.26, 0.04, 0.26), _S.WHITE, _S.ROD]]},
	"chair": {"name": "椅子", "noise": 4, "cost": {"wood": 1}, "comps": ["table_leg"],
		"parts": [[Vector3(0, 0.44, 0), Vector3(0.44, 0.06, 0.44), _S.WOOD],
			[Vector3(0, 0.76, -0.19), Vector3(0.42, 0.52, 0.05), _S.WOOD],
			[Vector3(-0.17, 0.21, -0.17), Vector3(0.05, 0.42, 0.05), _S.DARK_WOOD],
			[Vector3(0.17, 0.21, -0.17), Vector3(0.05, 0.42, 0.05), _S.DARK_WOOD],
			[Vector3(-0.17, 0.21, 0.17), Vector3(0.05, 0.42, 0.05), _S.DARK_WOOD],
			[Vector3(0.17, 0.21, 0.17), Vector3(0.05, 0.42, 0.05), _S.DARK_WOOD]]},
	"desk": {"name": "电脑桌", "noise": 6, "cost": {"wood": 2, "electronics": 3, "plastic": 2}, "comps": ["keyboard", "fan_blade"],
		"parts": [[Vector3(0, 0.72, 0), Vector3(1.20, 0.06, 0.60), _S.WOOD],
			[Vector3(-0.54, 0.35, 0), Vector3(0.06, 0.70, 0.56), _S.DARK_WOOD],
			[Vector3(0.40, 0.35, 0), Vector3(0.36, 0.70, 0.50), _S.DARK_WOOD],
			[Vector3(-0.10, 1.02, -0.10), Vector3(0.56, 0.38, 0.06), _S.BLACK],
			[Vector3(-0.10, 1.02, -0.065), Vector3(0.50, 0.32, 0.01), _S.PANEL],
			[Vector3(-0.10, 0.77, 0.16), Vector3(0.42, 0.03, 0.15), _S.CREAM]]},
	"bookcase": {"name": "书架", "noise": 6, "cost": {"wood": 5}, "comps": ["plank"],
		"parts": [[Vector3(0, 0.95, -0.12), Vector3(1.00, 1.90, 0.10), _S.DARK_WOOD],
			[Vector3(-0.48, 0.95, 0), Vector3(0.05, 1.90, 0.34), _S.WOOD],
			[Vector3(0.48, 0.95, 0), Vector3(0.05, 1.90, 0.34), _S.WOOD],
			[Vector3(0, 0.06, 0), Vector3(0.96, 0.05, 0.34), _S.WOOD],
			[Vector3(0, 0.66, 0), Vector3(0.96, 0.05, 0.34), _S.WOOD],
			[Vector3(0, 1.28, 0), Vector3(0.96, 0.05, 0.34), _S.WOOD],
			[Vector3(0, 1.88, 0), Vector3(1.00, 0.05, 0.34), _S.WOOD],
			[Vector3(-0.22, 0.86, 0), Vector3(0.40, 0.34, 0.22), _S.CLOTH],
			[Vector3(0.18, 1.46, 0), Vector3(0.46, 0.32, 0.22), _S.DENIM],
			[Vector3(0.10, 0.26, 0), Vector3(0.60, 0.34, 0.22), _S.LEAF]]},
	"fan": {"name": "落地扇", "noise": 5, "cost": {"electronics": 1, "parts": 1, "plastic": 2}, "comps": ["fan_blade", "mop"],
		"parts": [[Vector3(0, 0.03, 0), Vector3(0.44, 0.06, 0.44), _S.CREAM, _S.ROD],
			[Vector3(0, 0.55, 0), Vector3(0.05, 1.00, 0.05), _S.STEEL, _S.ROD],
			[Vector3(0, 1.18, 0.05), Vector3(0.50, 0.12, 0.50), _S.STEEL, _S.ROD, Vector3(90, 0, 0)],
			[Vector3(0, 1.18, 0.12), Vector3(0.40, 0.03, 0.40), _S.CREAM, _S.ROD, Vector3(90, 0, 0)]]},
	"dumbbells": {"name": "哑铃架", "noise": 9, "cost": {"scrap": 3}, "comps": ["dumbbell", "dumbbell", "boxing"],
		"parts": [[Vector3(0, 0.35, 0), Vector3(1.00, 0.06, 0.36), _S.DARK_STEEL],
			[Vector3(-0.42, 0.18, 0), Vector3(0.06, 0.36, 0.36), _S.DARK_STEEL],
			[Vector3(0.42, 0.18, 0), Vector3(0.06, 0.36, 0.36), _S.DARK_STEEL],
			[Vector3(-0.24, 0.46, 0), Vector3(0.16, 0.34, 0.16), _S.BLACK, _S.ROD, Vector3(90, 0, 0)],
			[Vector3(0.06, 0.46, 0), Vector3(0.16, 0.34, 0.16), _S.BLACK, _S.ROD, Vector3(90, 0, 0)],
			[Vector3(0.32, 0.46, 0), Vector3(0.12, 0.30, 0.12), _S.RED, _S.ROD, Vector3(90, 0, 0)]]},
	"shelf": {"name": "货架", "noise": 8, "cost": {"scrap": 4, "plastic": 1}, "comps": ["pipe"], "holds": ["food", "medkit", "ammo"],
		"parts": [[Vector3(-0.72, 0.85, 0), Vector3(0.05, 1.70, 0.44), _S.STEEL],
			[Vector3(0.72, 0.85, 0), Vector3(0.05, 1.70, 0.44), _S.STEEL],
			[Vector3(0, 0.20, 0), Vector3(1.44, 0.04, 0.46), _S.STEEL],
			[Vector3(0, 0.80, 0), Vector3(1.44, 0.04, 0.46), _S.STEEL],
			[Vector3(0, 1.40, 0), Vector3(1.44, 0.04, 0.46), _S.STEEL],
			[Vector3(-0.40, 0.96, 0), Vector3(0.30, 0.28, 0.30), _S.CLOTH],
			[Vector3(0.20, 0.93, 0), Vector3(0.20, 0.22, 0.20), _S.YELLOW, _S.ROD],
			[Vector3(0.44, 0.93, 0), Vector3(0.20, 0.22, 0.20), _S.RED, _S.ROD],
			[Vector3(0.20, 1.56, 0), Vector3(0.44, 0.28, 0.30), _S.WOOD],
			[Vector3(-0.30, 0.34, 0), Vector3(0.50, 0.24, 0.34), _S.DENIM]]},
	"medcab": {"name": "药品柜", "noise": 6, "cost": {"glass": 4, "scrap": 1, "plastic": 1}, "comps": ["glass_shard"], "holds": ["medkit", "medkit", "serum"],
		"parts": [[Vector3(0, 0.90, 0), Vector3(0.90, 1.80, 0.40), _S.WHITE],
			[Vector3(0, 1.20, 0.21), Vector3(0.78, 1.00, 0.02), _S.WATER],
			[Vector3(0, 0.40, 0.21), Vector3(0.10, 0.30, 0.02), _S.RED],
			[Vector3(0, 0.40, 0.21), Vector3(0.30, 0.10, 0.02), _S.RED]]},
	"locker": {"name": "铁皮柜", "noise": 12, "cost": {"scrap": 5}, "comps": ["sheet"], "holds": ["ammo", "ammo"],
		"parts": [[Vector3(0, 0.95, 0), Vector3(0.90, 1.90, 0.46), _S.CAR_BODY],
			[Vector3(0, 0.95, 0.235), Vector3(0.02, 1.80, 0.02), _S.BLACK],
			[Vector3(0.10, 1.00, 0.25), Vector3(0.04, 0.16, 0.04), _S.STEEL],
			[Vector3(-0.22, 1.60, 0.24), Vector3(0.24, 0.03, 0.02), _S.BLACK],
			[Vector3(0.22, 1.60, 0.24), Vector3(0.24, 0.03, 0.02), _S.BLACK]]},
	# ---- 街上 ----
	"sedan": {"name": "报废轿车", "noise": 16, "cost": {"scrap": 6, "glass": 3, "parts": 2, "plastic": 2}, "holds": ["fuel"],
		"comps": ["car_door", "hood", "steering", "exhaust", "tire", "headlight", "engine"],
		"parts": [[Vector3(0.000, 0.673, 0.000), Vector3(2.080, 1.480, 4.470), _S.CAR_BODY, "sedan"]]},
	"pickup": {"name": "报废皮卡", "noise": 16, "cost": {"scrap": 8, "glass": 2, "parts": 3, "plastic": 2}, "holds": ["fuel", "fuel"],
		"comps": ["car_door", "battery", "exhaust", "tire", "tire", "horn", "spring"],
		"parts": [[Vector3(0.000, 0.774, 0.005), Vector3(2.080, 1.682, 4.920), Color(0.62, 0.24, 0.17), "pickup"]]},
	"trash": {"name": "垃圾桶", "noise": 7, "cost": {"scrap": 1, "cloth": 1, "plastic": 3}, "comps": ["bucket"],
		"parts": [[Vector3(0, 0.42, 0), Vector3(0.52, 0.84, 0.52), _S.DARK_STEEL, _S.ROD],
			[Vector3(0, 0.87, 0), Vector3(0.58, 0.08, 0.58), _S.STEEL, _S.ROD],
			[Vector3(0, 0.95, 0), Vector3(0.16, 0.06, 0.06), _S.STEEL]]},
	"dumpster": {"name": "大垃圾箱", "noise": 14, "cost": {"scrap": 6, "cloth": 2, "plastic": 4}, "comps": ["sheet", "umbrella"], "holds": ["food"],
		"parts": [[Vector3(0, 0.66, 0), Vector3(2.00, 1.10, 1.10), _S.DARK_LEAF],
			[Vector3(0, 1.24, 0), Vector3(2.08, 0.08, 1.18), _S.BLACK],
			[Vector3(-1.02, 0.80, 0), Vector3(0.08, 0.14, 0.80), _S.STEEL], [Vector3(1.02, 0.80, 0), Vector3(0.08, 0.14, 0.80), _S.STEEL]]},
	"stop_sign": {"name": "停车牌", "noise": 8, "cost": {"scrap": 1, "plastic": 1}, "comps": ["stop_sign", "sign_pole"],
		"parts": [[Vector3(0, 1.20, 0), Vector3(0.07, 2.40, 0.07), _S.STEEL],
			[Vector3(0, 2.20, 0.06), Vector3(0.70, 0.04, 0.70), _S.RED, _S.ROD, Vector3(90, 0, 0)],
			[Vector3(0, 2.20, 0.085), Vector3(0.48, 0.13, 0.02), _S.WHITE]]},
	"lamp_post": {"name": "路灯", "noise": 12, "cost": {"scrap": 3, "electronics": 2, "glass": 1}, "comps": ["sign_pole", "headlight"],
		"parts": [[Vector3(0, 2.60, 0), Vector3(0.14, 5.20, 0.14), _S.DARK_STEEL, _S.ROD],
			[Vector3(0, 0.16, 0), Vector3(0.36, 0.32, 0.36), _S.CONCRETE, _S.ROD],
			[Vector3(0, 5.14, 0.60), Vector3(0.10, 0.10, 1.30), _S.DARK_STEEL],
			[Vector3(0, 5.08, 1.20), Vector3(0.26, 0.14, 0.50), _S.CREAM]]},
	"hydrant": {"name": "消防栓", "noise": 10, "cost": {"scrap": 2}, "comps": ["hydrant_cap", "pipe"],
		"parts": [[Vector3(0.000, 0.385, 0.030), Vector3(0.520, 0.770, 0.440), _S.RED, "hydrant"]]},
	"bench": {"name": "长椅", "noise": 6, "cost": {"wood": 3}, "comps": ["plank", "plank"],
		"parts": [[Vector3(0, 0.45, 0.02), Vector3(1.60, 0.06, 0.44), _S.WOOD],
			[Vector3(0, 0.80, -0.22), Vector3(1.60, 0.36, 0.05), _S.WOOD],
			[Vector3(-0.66, 0.40, -0.08), Vector3(0.07, 0.80, 0.40), _S.DARK_STEEL], [Vector3(0.66, 0.40, -0.08), Vector3(0.07, 0.80, 0.40), _S.DARK_STEEL]]},
	"vending": {"name": "自动售货机", "noise": 15, "cost": {"scrap": 3, "glass": 3, "electronics": 4, "plastic": 4}, "comps": ["coil", "sheet"], "holds": ["food", "food", "food"],
		"parts": [[Vector3(0, 1.00, 0), Vector3(1.00, 2.00, 0.80), _S.RED],
			[Vector3(-0.12, 1.20, 0.41), Vector3(0.62, 1.30, 0.02), _S.GLASS],
			[Vector3(-0.12, 1.50, 0.42), Vector3(0.50, 0.12, 0.01), _S.YELLOW], [Vector3(-0.12, 1.16, 0.42), Vector3(0.50, 0.12, 0.01), _S.BLUE],
			[Vector3(0.34, 1.30, 0.41), Vector3(0.16, 0.36, 0.02), _S.STEEL],
			[Vector3(-0.12, 0.34, 0.41), Vector3(0.62, 0.20, 0.02), _S.BLACK]]},
	"mailbox": {"name": "邮筒", "noise": 6, "cost": {"scrap": 2, "plastic": 1}, "comps": ["sheet"], "holds": ["ammo"],
		"parts": [[Vector3(0, 0.62, 0), Vector3(0.50, 0.84, 0.46), _S.BLUE],
			[Vector3(0, 1.04, 0), Vector3(0.46, 0.50, 0.46), _S.BLUE, _S.ROD, Vector3(0, 0, 90)],
			[Vector3(0, 0.10, 0), Vector3(0.36, 0.20, 0.36), _S.DARK_STEEL],
			[Vector3(0, 0.98, 0.24), Vector3(0.32, 0.05, 0.02), _S.BLACK]]},
	"cones": {"name": "路锥", "noise": 3, "cost": {"cloth": 1, "plastic": 2}, "comps": ["cone"],
		"parts": [[Vector3(0, 0.03, 0), Vector3(0.44, 0.06, 0.44), _S.ORANGE],
			[Vector3(0, 0.38, 0), Vector3(0.32, 0.68, 0.32), _S.ORANGE, _S.CONE],
			[Vector3(0, 0.38, 0), Vector3(0.22, 0.12, 0.22), _S.WHITE, _S.ROD]]},
	"tires": {"name": "轮胎堆", "noise": 4, "cost": {"plastic": 3}, "comps": ["tire", "tire"],
		"parts": [[Vector3(0, 0.11, 0), Vector3(0.70, 0.22, 0.70), Color.WHITE, "tire"],
			[Vector3(0.05, 0.32, 0.03), Vector3(0.68, 0.21, 0.68), Color.WHITE, "tire"],
			[Vector3(-0.03, 0.53, 0.0), Vector3(0.69, 0.21, 0.69), Color.WHITE, "tire"],
			[Vector3(0.46, 0.33, 0.16), Vector3(0.66, 0.21, 0.66), Color.WHITE, "tire", Vector3(0, 25, 72)]]},
	"tree": {"name": "大树", "noise": 8, "cost": {"wood": 6}, "comps": ["plank", "plank"],
		"parts": [[Vector3(-0.077, 3.260, -0.053), Vector3(3.671, 7.006, 4.220), Color.WHITE, "tree_b"]]},
	"pine": {"name": "松树", "noise": 9, "cost": {"wood": 8}, "comps": ["plank", "plank"],
		"parts": [[Vector3(0.024, 3.423, -0.208), Vector3(4.945, 7.317, 4.538), Color.WHITE, "pine_a"]]},
	"log_pile": {"name": "原木堆", "noise": 8, "cost": {"wood": 12}, "comps": ["plank", "hoe"],
		"parts": [[Vector3(-0.42, 0.21, 0), Vector3(0.42, 1.90, 0.42), _S.WOOD, _S.ROD, Vector3(90, 0, 0)],
			[Vector3(0, 0.21, 0.05), Vector3(0.42, 1.90, 0.42), _S.DARK_WOOD, _S.ROD, Vector3(90, 0, 0)],
			[Vector3(0.42, 0.21, -0.05), Vector3(0.42, 1.90, 0.42), _S.WOOD, _S.ROD, Vector3(90, 0, 0)],
			[Vector3(-0.21, 0.56, 0), Vector3(0.42, 1.90, 0.42), _S.DARK_WOOD, _S.ROD, Vector3(90, 0, 0)],
			[Vector3(0.21, 0.56, 0), Vector3(0.42, 1.90, 0.42), _S.WOOD, _S.ROD, Vector3(90, 0, 0)],
			[Vector3(0, 0.90, 0), Vector3(0.42, 1.90, 0.42), Color(0.51, 0.35, 0.20), _S.ROD, Vector3(90, 0, 0)]]},
	"backpack": {"name": "登山包", "noise": 3, "cost": {"cloth": 5}, "comps": ["knife"], "holds": ["medkit", "food", "ammo"], "walk": true,
		"parts": [[Vector3(0.000, 0.383, 0.030), Vector3(0.500, 0.687, 0.320), Color(0.36, 0.44, 0.30), "backpack"]]},
	"gas_pump": {"name": "加油机", "noise": 13, "cost": {"scrap": 5, "electronics": 3, "plastic": 2, "parts": 2}, "comps": ["pipe", "gas_can", "sheet"], "holds": ["fuel", "fuel"],
		"parts": [[Vector3(0, 0.08, 0), Vector3(0.90, 0.16, 0.70), _S.CONCRETE],
			[Vector3(0, 0.90, 0), Vector3(0.66, 1.50, 0.44), _S.RED],
			[Vector3(0, 1.30, 0.23), Vector3(0.48, 0.34, 0.02), _S.WHITE],
			[Vector3(0, 1.74, 0), Vector3(0.70, 0.20, 0.48), _S.WHITE],
			[Vector3(0.38, 0.92, 0), Vector3(0.10, 0.34, 0.12), _S.BLACK],
			[Vector3(0.40, 0.50, 0.06), Vector3(0.06, 0.60, 0.06), _S.BLACK, _S.ROD]]},
	"ore": {"name": "矿石堆", "noise": 14, "cost": {"scrap": 8, "stone": 6}, "comps": ["brick"],
		"parts": [[Vector3(-0.20, 0.36, 0), Vector3(1.00, 0.80, 0.90), _S.ROCK, _S.BALL],
			[Vector3(0.40, 0.26, 0.16), Vector3(0.70, 0.60, 0.66), Color(0.40, 0.36, 0.33), _S.BALL],
			[Vector3(-0.10, 0.60, 0.26), Vector3(0.22, 0.30, 0.22), _S.WATER, _S.CONE, Vector3(24, 0, 10)],
			[Vector3(0.22, 0.52, 0.30), Vector3(0.18, 0.34, 0.18), _S.WATER, _S.CONE, Vector3(20, 0, -26)],
			[Vector3(-0.46, 0.50, 0.20), Vector3(0.16, 0.26, 0.16), _S.WATER, _S.CONE, Vector3(18, 0, 34)]]},
	"vein_stone": {"name": "石头矿", "noise": 14, "cost": {"stone": 16}, "comps": ["brick"],
		"parts": [[Vector3(-0.043, 0.555, -0.020), Vector3(1.789, 1.311, 1.411), Color.WHITE, "ore_stone"]]},
	"vein_iron": {"name": "铁矿", "noise": 14, "cost": {"scrap": 10, "stone": 4}, "comps": [],
		"parts": [[Vector3(0.006, 0.610, -0.005), Vector3(1.705, 1.420, 1.459), Color.WHITE, "ore_iron"]]},
	"vein_copper": {"name": "铜矿", "noise": 14, "cost": {"parts": 4, "electronics": 2, "stone": 4}, "comps": [],
		"parts": [[Vector3(-0.052, 0.559, 0.064), Vector3(1.788, 1.318, 1.382), Color.WHITE, "ore_copper"]]},
	"vein_sulfur": {"name": "硫磺矿", "noise": 14, "cost": {"stone": 4}, "comps": [], "holds": ["ammo", "ammo", "ammo"],
		"parts": [[Vector3(-0.059, 0.561, 0.033), Vector3(1.834, 1.322, 1.410), Color.WHITE, "ore_sulfur"]]},
	"rubble": {"name": "塌墙碎块", "noise": 14, "cost": {"scrap": 8, "stone": 6}, "comps": ["brick"],
		"parts": [[Vector3(-0.30, 0.26, 0.05), Vector3(1.10, 0.40, 0.70), _S.CONCRETE, _S.SLAB, Vector3(10, 24, -16)],
			[Vector3(0.42, 0.22, -0.18), Vector3(0.80, 0.42, 0.62), _S.BRICK, _S.SLAB, Vector3(-12, -30, 12)],
			[Vector3(0.10, 0.58, 0.02), Vector3(0.90, 0.24, 0.60), _S.PLASTER, _S.SLAB, Vector3(18, 60, 8)],
			[Vector3(0.50, 0.14, 0.42), Vector3(0.44, 0.28, 0.40), _S.BRICK, _S.SLAB, Vector3(0, 40, 14)],
			[Vector3(-0.55, 0.12, -0.42), Vector3(0.36, 0.26, 0.34), _S.CONCRETE, _S.SLAB, Vector3(20, 10, 0)],
			[Vector3(-0.10, 0.78, 0.10), Vector3(0.04, 0.90, 0.04), _S.RUST, _S.ROD, Vector3(24, 0, 34)],
			[Vector3(0.22, 0.72, -0.12), Vector3(0.04, 0.80, 0.04), _S.RUST, _S.ROD, Vector3(-30, 0, -18)]]},
	"branches": {"name": "枯树枝", "noise": 2, "cost": {"wood": 4}, "comps": [], "walk": true,
		"parts": [[Vector3(-0.12, 0.10, 0.02), Vector3(0.13, 1.30, 0.13), _S.WOOD, _S.ROD, Vector3(90, 18, 0)],
			[Vector3(0.14, 0.09, -0.05), Vector3(0.11, 1.10, 0.11), _S.DARK_WOOD, _S.ROD, Vector3(90, -24, 0)],
			[Vector3(0.02, 0.22, 0.04), Vector3(0.10, 1.16, 0.10), _S.WOOD, _S.ROD, Vector3(84, 62, 0)],
			[Vector3(0.24, 0.24, 0.24), Vector3(0.06, 0.46, 0.06), _S.DARK_WOOD, _S.ROD, Vector3(40, -30, 0)],
			[Vector3(-0.30, 0.20, -0.24), Vector3(0.06, 0.40, 0.06), _S.DARK_WOOD, _S.ROD, Vector3(-46, 20, 0)]]},
	"stones": {"name": "碎石堆", "noise": 3, "cost": {"stone": 4}, "comps": [], "walk": true,
		"parts": [[Vector3(-0.18, 0.13, 0), Vector3(0.44, 0.30, 0.38), _S.ROCK, _S.BALL],
			[Vector3(0.20, 0.11, 0.12), Vector3(0.36, 0.26, 0.32), Color(0.46, 0.44, 0.42), _S.BALL],
			[Vector3(0.08, 0.10, -0.24), Vector3(0.30, 0.22, 0.28), _S.ROCK, _S.BALL],
			[Vector3(0.00, 0.28, 0.02), Vector3(0.28, 0.20, 0.24), Color(0.46, 0.44, 0.42), _S.BALL]]},
	"scrap_pile": {"name": "废铁堆", "noise": 14, "cost": {"scrap": 34, "stone": 10, "parts": 2}, "comps": ["sheet", "pipe"], "kit": "frame",
		"parts": [[Vector3(-0.62, 0.42, 0), Vector3(0.12, 0.14, 3.6), _S.RUST, _S.BOX, Vector3(-7, 0, 0)],
			[Vector3(0.62, 0.42, 0), Vector3(0.12, 0.14, 3.6), _S.RUST, _S.BOX, Vector3(-7, 0, 0)],
			[Vector3(0, 0.62, -1.4), Vector3(1.30, 0.12, 0.12), _S.RUST],
			[Vector3(0, 0.44, 0.1), Vector3(1.30, 0.12, 0.12), _S.RUST],
			[Vector3(0, 0.26, 1.5), Vector3(1.30, 0.12, 0.12), _S.RUST],
			[Vector3(0.9, 0.22, 0.6), Vector3(0.9, 0.06, 1.3), _S.STEEL, _S.BOX, Vector3(12, 30, -14)],
			[Vector3(-0.9, 0.26, -0.7), Vector3(1.0, 0.06, 0.9), _S.CAR_BODY, _S.BOX, Vector3(-10, 14, 18)],
			[Vector3(0.2, 0.18, -0.2), Vector3(0.9, 0.36, 0.8), _S.DARK_STEEL, _S.BOX, Vector3(8, 40, 6)],
			[Vector3(-0.7, 0.34, 1.0), Vector3(0.70, 0.22, 0.70), Color.WHITE, "tire", Vector3(30, 0, 16)]]},
	"dead_sedan": {"name": "引擎还能用的轿车", "noise": 16, "cost": {"scrap": 6, "glass": 2, "parts": 2, "plastic": 2}, "comps": ["engine", "steering"],
		"parts": [[Vector3(0.000, 0.673, 0.000), Vector3(2.080, 1.480, 4.470), Color(0.72, 0.52, 0.20), "sedan"],
			[Vector3(0, 1.32, 1.42), Vector3(1.50, 0.06, 1.10), Color(0.72, 0.52, 0.20), _S.BOX, Vector3(-52, 0, 0)]]},
	"dead_pickup": {"name": "电瓶还有电的皮卡", "noise": 16, "cost": {"scrap": 6, "glass": 2, "parts": 2, "plastic": 2}, "comps": ["battery", "horn"], "holds": ["fuel", "fuel"],
		"parts": [[Vector3(0.000, 0.774, 0.005), Vector3(2.080, 1.682, 4.920), Color(0.22, 0.42, 0.45), "pickup"],
			[Vector3(0, 1.46, 1.62), Vector3(1.50, 0.06, 1.05), Color(0.26, 0.42, 0.56), _S.BOX, Vector3(-52, 0, 0)]]},
	"blockade": {"name": "堵路的废车", "noise": 18, "cost": {"scrap": 14, "parts": 4, "glass": 2}, "comps": ["hood", "car_door", "exhaust"],
		"parts": [[Vector3(0.000, 0.673, 0.000), Vector3(2.080, 1.480, 4.470), Color(0.36, 0.30, 0.26), "sedan"],
			[Vector3(0.1, 1.82, -0.2), Vector3(2.0, 1.30, 4.1), Color(0.50, 0.24, 0.16), "sedan", Vector3(3, 9, -4)]]},
	"bush": {"name": "灌木", "noise": 3, "cost": {"wood": 2}, "comps": [], "walk": true,
		"parts": [[Vector3(0.027, 0.445, 0.007), Vector3(1.532, 1.265, 1.572), Color.WHITE, "bush_a"]]},
	"suitcase": {"name": "行李箱", "noise": 3, "cost": {"cloth": 3, "plastic": 2}, "comps": ["umbrella"], "holds": ["medkit"], "walk": true,
		"parts": [[Vector3(0, 0.22, 0), Vector3(0.74, 0.44, 0.28), _S.WOOD],
			[Vector3(0, 0.47, 0), Vector3(0.24, 0.06, 0.05), _S.DARK_WOOD],
			[Vector3(-0.22, 0.22, 0.15), Vector3(0.05, 0.44, 0.02), _S.DARK_WOOD], [Vector3(0.22, 0.22, 0.15), Vector3(0.05, 0.44, 0.02), _S.DARK_WOOD]]},
	# ---- 工地 ----
	"mixer": {"name": "搅拌机", "noise": 15, "cost": {"scrap": 6, "parts": 4, "plastic": 1}, "comps": ["engine", "tire", "bucket"], "holds": ["fuel"],
		"parts": [[Vector3(0, 0.50, 0), Vector3(0.90, 0.12, 1.50), _S.DARK_STEEL],
			[Vector3(0, 1.05, 0.10), Vector3(1.10, 1.10, 1.10), _S.ORANGE, _S.BALL],
			[Vector3(0, 1.45, 0.55), Vector3(0.70, 0.60, 0.70), _S.ORANGE, _S.CONE, Vector3(50, 0, 0)],
			[Vector3(-0.50, 0.30, -0.40), Vector3(0.60, 0.14, 0.60), _S.BLACK, _S.ROD, Vector3(0, 0, 90)], [Vector3(0.50, 0.30, -0.40), Vector3(0.60, 0.14, 0.60), _S.BLACK, _S.ROD, Vector3(0, 0, 90)],
			[Vector3(0, 0.80, -0.62), Vector3(0.50, 0.44, 0.30), _S.DARK_STEEL]]},
	"rebar_pile": {"name": "钢筋堆", "noise": 12, "cost": {"scrap": 4}, "comps": ["rebar", "rebar"],
		"parts": [[Vector3(-0.20, 0.10, 0), Vector3(0.10, 2.40, 0.10), _S.RUST, _S.ROD, Vector3(90, 0, 0)], [Vector3(0, 0.10, 0.1), Vector3(0.10, 2.40, 0.10), _S.RUST, _S.ROD, Vector3(90, 0, 0)],
			[Vector3(0.20, 0.10, -0.1), Vector3(0.10, 2.40, 0.10), _S.RUST, _S.ROD, Vector3(90, 0, 0)], [Vector3(-0.10, 0.22, 0), Vector3(0.10, 2.40, 0.10), _S.RUST, _S.ROD, Vector3(90, 4, 0)],
			[Vector3(0.10, 0.22, 0), Vector3(0.10, 2.40, 0.10), _S.RUST, _S.ROD, Vector3(90, -4, 0)]]},
	"bricks": {"name": "砖垛", "noise": 6, "cost": {"stone": 8}, "comps": ["brick", "brick"],
		"parts": [[Vector3(0, 0.07, 0), Vector3(1.10, 0.14, 0.90), _S.WOOD],
			[Vector3(0, 0.40, 0), Vector3(1.00, 0.52, 0.80), _S.BRICK], [Vector3(-0.15, 0.74, 0), Vector3(0.66, 0.16, 0.76), _S.BRICK]]},
	"toolbox": {"name": "工具柜", "noise": 9, "cost": {"parts": 4, "scrap": 2, "plastic": 1}, "comps": ["nailer", "hammer", "saw_blade", "nails"],
		"parts": [[Vector3(0, 0.55, 0), Vector3(1.10, 0.96, 0.50), _S.RED],
			[Vector3(0, 0.30, 0.26), Vector3(1.00, 0.02, 0.02), _S.BLACK], [Vector3(0, 0.55, 0.26), Vector3(1.00, 0.02, 0.02), _S.BLACK], [Vector3(0, 0.80, 0.26), Vector3(1.00, 0.02, 0.02), _S.BLACK],
			[Vector3(0, 0.67, 0.28), Vector3(0.30, 0.04, 0.04), _S.STEEL], [Vector3(0, 0.42, 0.28), Vector3(0.30, 0.04, 0.04), _S.STEEL],
			[Vector3(0.10, 1.10, 0), Vector3(0.50, 0.14, 0.24), _S.YELLOW]]},
	"generator": {"name": "发电机", "noise": 16, "cost": {"electronics": 5, "parts": 3, "plastic": 1}, "comps": ["battery", "coil", "engine"], "holds": ["fuel"],
		"parts": [[Vector3(0, 0.45, 0), Vector3(1.20, 0.70, 0.76), _S.YELLOW],
			[Vector3(0, 0.84, 0), Vector3(1.24, 0.08, 0.80), _S.BLACK],
			[Vector3(-0.40, 0.45, 0.39), Vector3(0.28, 0.40, 0.02), _S.BLACK], [Vector3(0.20, 0.55, 0.39), Vector3(0.40, 0.22, 0.02), _S.STEEL],
			[Vector3(0.46, 1.00, -0.20), Vector3(0.10, 0.36, 0.10), _S.STEEL, _S.ROD]]},
	"barrel": {"name": "油桶", "noise": 9, "cost": {"scrap": 3, "plastic": 1}, "comps": ["gas_can"], "holds": ["fuel"],
		"parts": [[Vector3(0.000, 0.457, 0.000), Vector3(0.608, 0.915, 0.608), Color(0.62, 0.20, 0.15), "barrel"]]},
	"pallet": {"name": "木托盘", "noise": 5, "cost": {"wood": 4}, "comps": ["plank", "nails"],
		"parts": [[Vector3(0, 0.05, 0), Vector3(1.20, 0.10, 0.14), _S.DARK_WOOD], [Vector3(0, 0.05, 0.42), Vector3(1.20, 0.10, 0.14), _S.DARK_WOOD], [Vector3(0, 0.05, -0.42), Vector3(1.20, 0.10, 0.14), _S.DARK_WOOD],
			[Vector3(-0.48, 0.13, 0), Vector3(0.18, 0.05, 1.00), _S.WOOD], [Vector3(-0.16, 0.13, 0), Vector3(0.18, 0.05, 1.00), _S.WOOD], [Vector3(0.16, 0.13, 0), Vector3(0.18, 0.05, 1.00), _S.WOOD], [Vector3(0.48, 0.13, 0), Vector3(0.18, 0.05, 1.00), _S.WOOD],
			[Vector3(0.05, 0.42, 0), Vector3(0.80, 0.54, 0.70), _S.CREAM]]},
	"gun_crate": {"name": "军用箱", "noise": 8, "cost": {"wood": 2, "scrap": 2}, "comps": ["receiver", "scope"], "holds": ["ammo", "ammo", "ammo"],
		"parts": [[Vector3(0, 0.30, 0), Vector3(1.30, 0.52, 0.60), _S.DARK_LEAF],
			[Vector3(0, 0.60, 0), Vector3(1.34, 0.10, 0.64), _S.LEAF],
			[Vector3(-0.40, 0.40, 0.31), Vector3(0.10, 0.20, 0.03), _S.STEEL], [Vector3(0.40, 0.40, 0.31), Vector3(0.10, 0.20, 0.03), _S.STEEL],
			[Vector3(0, 0.32, 0.31), Vector3(0.26, 0.16, 0.01), _S.YELLOW]]},
	# ---- 农场 ----
	"tomatoes": {"name": "番茄架", "noise": 2, "cost": {}, "comps": [], "holds": ["food"], "walk": true,
		"parts": [[Vector3(0, 0.45, 0), Vector3(0.04, 0.90, 0.04), _S.WOOD, _S.ROD],
			[Vector3(0, 0.45, 0), Vector3(0.70, 0.80, 0.60), _S.LEAF, _S.BALL],
			[Vector3(0.24, 0.50, 0.22), Vector3(0.14, 0.14, 0.14), _S.RED, _S.BALL], [Vector3(-0.22, 0.36, 0.24), Vector3(0.14, 0.14, 0.14), _S.ORANGE, _S.BALL], [Vector3(-0.05, 0.66, 0.26), Vector3(0.13, 0.13, 0.13), _S.RED, _S.BALL]]},
	"pumpkins": {"name": "南瓜", "noise": 2, "cost": {}, "comps": ["pumpkin"], "holds": ["food"], "walk": true,
		"parts": [[Vector3(0, 0.22, 0), Vector3(0.54, 0.42, 0.54), _S.ORANGE, _S.BALL],
			[Vector3(0, 0.45, 0), Vector3(0.07, 0.12, 0.07), _S.DARK_LEAF, _S.ROD],
			[Vector3(0.36, 0.10, 0.20), Vector3(0.44, 0.14, 0.36), _S.LEAF, _S.BALL]]},
	"potatoes": {"name": "土豆筐", "noise": 3, "cost": {"wood": 2}, "comps": [], "holds": ["food", "food"],
		"parts": [[Vector3(0, 0.18, 0), Vector3(0.80, 0.34, 0.56), _S.CREAM],
			[Vector3(-0.18, 0.38, 0.05), Vector3(0.30, 0.18, 0.22), _S.YELLOW, _S.BALL], [Vector3(0.14, 0.38, -0.06), Vector3(0.30, 0.18, 0.22), _S.YELLOW, _S.BALL], [Vector3(0.12, 0.40, 0.14), Vector3(0.24, 0.16, 0.20), _S.YELLOW, _S.BALL]]},
	# ---- 掠夺者营地 ----
	"camp_gate": {"name": "铁皮大门", "noise": 16, "cost": {"scrap": 6, "wood": 3}, "comps": ["sheet"],
		"parts": [[Vector3(-1.68, 1.15, 0), Vector3(1.10, 2.10, 0.08), _S.RUST], [Vector3(-0.56, 1.20, 0.02), Vector3(1.10, 2.24, 0.08), Color(0.49, 0.51, 0.53)],
			[Vector3(0.56, 1.12, 0.02), Vector3(1.10, 2.06, 0.08), Color(0.49, 0.27, 0.17)], [Vector3(1.68, 1.18, 0), Vector3(1.10, 2.16, 0.08), Color(0.64, 0.49, 0.11)],
			[Vector3(0, 0.62, 0.10), Vector3(4.40, 0.18, 0.10), _S.DARK_WOOD], [Vector3(0, 1.72, 0.10), Vector3(4.40, 0.18, 0.10), _S.DARK_WOOD],
			[Vector3(-1.10, 1.17, 0.11), Vector3(0.14, 1.50, 0.08), _S.DARK_WOOD, _S.SLAB, Vector3(0, 0, 58)], [Vector3(1.10, 1.17, 0.11), Vector3(0.14, 1.50, 0.08), _S.DARK_WOOD, _S.SLAB, Vector3(0, 0, -58)],
			[Vector3(0, 1.17, 0.18), Vector3(0.50, 0.16, 0.12), _S.DARK_STEEL]]},
	"blast_drum": {"name": "易爆油桶", "noise": 9, "cost": {"scrap": 3}, "comps": ["gas_can"],
		"parts": [[Vector3(0, 0.457, 0), Vector3(0.608, 0.915, 0.608), Color(0.78, 0.13, 0.08), "barrel"],
			[Vector3(0, 0.50, 0), Vector3(0.625, 0.15, 0.625), _S.YELLOW, _S.ROD], [Vector3(0, 0.50, 0), Vector3(0.632, 0.05, 0.632), _S.BLACK, _S.ROD]]},
	# 张着口平放在地上，踩中就夹住，见 LogYard。站在旁边能拆掉。
	"bear_trap": {"name": "捕兽夹", "noise": 3, "cost": {"scrap": 4}, "comps": [], "walk": true,
		"parts": [[Vector3(0, 0.05, 0), Vector3(0.34, 0.05, 0.34), _S.RUST, _S.ROD], [Vector3(0, 0.04, 0), Vector3(1.10, 0.05, 0.08), _S.DARK_STEEL],
			[Vector3(0.412, 0.07, 0.082), Vector3(0.18, 0.06, 0.05), _S.STEEL, _S.SLAB, Vector3(0, 78.8, 0)], [Vector3(0.412, 0.15, 0.082), Vector3(0.07, 0.17, 0.07), Color(0.700, 0.723, 0.738), _S.CONE],
			[Vector3(0.349, 0.07, 0.233), Vector3(0.18, 0.06, 0.05), _S.STEEL, _S.SLAB, Vector3(0, 56.2, 0)], [Vector3(0.233, 0.07, 0.349), Vector3(0.18, 0.06, 0.05), _S.STEEL, _S.SLAB, Vector3(0, 33.8, 0)],
			[Vector3(0.233, 0.15, 0.349), Vector3(0.07, 0.17, 0.07), Color(0.700, 0.723, 0.738), _S.CONE], [Vector3(0.082, 0.07, 0.412), Vector3(0.18, 0.06, 0.05), _S.STEEL, _S.SLAB, Vector3(0, 11.2, 0)],
			[Vector3(-0.082, 0.07, 0.412), Vector3(0.18, 0.06, 0.05), _S.STEEL, _S.SLAB, Vector3(0, 348.8, 0)], [Vector3(-0.082, 0.15, 0.412), Vector3(0.07, 0.17, 0.07), Color(0.700, 0.723, 0.738), _S.CONE],
			[Vector3(-0.233, 0.07, 0.349), Vector3(0.18, 0.06, 0.05), _S.STEEL, _S.SLAB, Vector3(0, 326.2, 0)], [Vector3(-0.349, 0.07, 0.233), Vector3(0.18, 0.06, 0.05), _S.STEEL, _S.SLAB, Vector3(0, 303.8, 0)],
			[Vector3(-0.349, 0.15, 0.233), Vector3(0.07, 0.17, 0.07), Color(0.700, 0.723, 0.738), _S.CONE], [Vector3(-0.412, 0.07, 0.082), Vector3(0.18, 0.06, 0.05), _S.STEEL, _S.SLAB, Vector3(0, 281.2, 0)],
			[Vector3(-0.412, 0.07, -0.082), Vector3(0.18, 0.06, 0.05), _S.STEEL, _S.SLAB, Vector3(0, 258.8, 0)], [Vector3(-0.412, 0.15, -0.082), Vector3(0.07, 0.17, 0.07), Color(0.700, 0.723, 0.738), _S.CONE],
			[Vector3(-0.349, 0.07, -0.233), Vector3(0.18, 0.06, 0.05), _S.STEEL, _S.SLAB, Vector3(0, 236.2, 0)], [Vector3(-0.233, 0.07, -0.349), Vector3(0.18, 0.06, 0.05), _S.STEEL, _S.SLAB, Vector3(0, 213.8, 0)],
			[Vector3(-0.233, 0.15, -0.349), Vector3(0.07, 0.17, 0.07), Color(0.700, 0.723, 0.738), _S.CONE], [Vector3(-0.082, 0.07, -0.412), Vector3(0.18, 0.06, 0.05), _S.STEEL, _S.SLAB, Vector3(0, 191.2, 0)],
			[Vector3(0.082, 0.07, -0.412), Vector3(0.18, 0.06, 0.05), _S.STEEL, _S.SLAB, Vector3(0, 168.8, 0)], [Vector3(0.082, 0.15, -0.412), Vector3(0.07, 0.17, 0.07), Color(0.700, 0.723, 0.738), _S.CONE],
			[Vector3(0.233, 0.07, -0.349), Vector3(0.18, 0.06, 0.05), _S.STEEL, _S.SLAB, Vector3(0, 146.2, 0)], [Vector3(0.349, 0.07, -0.233), Vector3(0.18, 0.06, 0.05), _S.STEEL, _S.SLAB, Vector3(0, 123.8, 0)],
			[Vector3(0.349, 0.15, -0.233), Vector3(0.07, 0.17, 0.07), Color(0.700, 0.723, 0.738), _S.CONE], [Vector3(0.412, 0.07, -0.082), Vector3(0.18, 0.06, 0.05), _S.STEEL, _S.SLAB, Vector3(0, 101.2, 0)]]},
	# 坡顶上拿绳子勒着的一垛原木，砍断绳子就滚下去，见 LogYard。
	"log_rack": {"name": "滚木垛", "noise": 9, "cost": {"wood": 6}, "comps": [],
		"parts": [[Vector3(0, 0.42, -0.66), Vector3(0.64, 5.0, 0.64), Color(0.600, 0.410, 0.240), _S.ROD, Vector3(0, 0, 90)], [Vector3(0, 0.42, 0.00), Vector3(0.64, 5.0, 0.64), Color(0.570, 0.389, 0.228), _S.ROD, Vector3(0, 0, 90)],
			[Vector3(0, 0.42, 0.66), Vector3(0.64, 5.0, 0.64), Color(0.540, 0.369, 0.216), _S.ROD, Vector3(0, 0, 90)], [Vector3(0, 0.98, -0.33), Vector3(0.64, 5.0, 0.64), Color(0.570, 0.389, 0.228), _S.ROD, Vector3(0, 0, 90)],
			[Vector3(0, 0.98, 0.33), Vector3(0.64, 5.0, 0.64), Color(0.540, 0.369, 0.216), _S.ROD, Vector3(0, 0, 90)], [Vector3(0, 1.54, 0.00), Vector3(0.64, 5.0, 0.64), Color(0.540, 0.369, 0.216), _S.ROD, Vector3(0, 0, 90)],
			[Vector3(-1.4, 1.35, -0.62), Vector3(0.06, 1.5, 0.06), _S.CREAM, _S.ROD, Vector3(38, 0, 0)], [Vector3(-1.4, 1.35, 0.62), Vector3(0.06, 1.5, 0.06), _S.CREAM, _S.ROD, Vector3(-38, 0, 0)],
			[Vector3(1.4, 1.35, -0.62), Vector3(0.06, 1.5, 0.06), _S.CREAM, _S.ROD, Vector3(38, 0, 0)], [Vector3(1.4, 1.35, 0.62), Vector3(0.06, 1.5, 0.06), _S.CREAM, _S.ROD, Vector3(-38, 0, 0)]]},
	# ---- 沼泽 ----
	# 打破了往外冒毒雾，见 Stronghold.vent。
	"gas_drum": {"name": "毒气桶", "noise": 9, "cost": {"scrap": 3}, "comps": [],
		"parts": [[Vector3(0.091, 0.592, -0.035), Vector3(0.782, 1.181, 0.901), Color.WHITE, "yard_gas_drum"]]},
	# 横在路上的大树，要电锯。躺着的一头朝 +X，枝条已经被人砍掉了。
	"fallen_trunk": {"name": "倒下的大树", "noise": 18, "cost": {"wood": 26}, "comps": [],
		"parts": [[Vector3(0, 0.62, 0), Vector3(1.24, 12.0, 1.24), Color(0.30, 0.23, 0.16), _S.ROD, Vector3(0, 0, 90)],
			[Vector3(0, 0.62, 0), Vector3(1.04, 12.05, 1.04), Color(0.72, 0.55, 0.34), _S.ROD, Vector3(0, 0, 90)],
			[Vector3(0.6, 1.20, 0.1), Vector3(5.2, 0.16, 0.62), Color(0.33, 0.42, 0.19), _S.BALL], [Vector3(-3.4, 1.18, -0.12), Vector3(3.0, 0.15, 0.56), Color(0.36, 0.46, 0.20), _S.BALL],
			[Vector3(-1.4, 1.42, 0.30), Vector3(0.26, 1.10, 0.26), Color(0.30, 0.23, 0.16), _S.ROD, Vector3(26, 0, 14)], [Vector3(2.9, 1.40, -0.30), Vector3(0.22, 0.95, 0.22), Color(0.30, 0.23, 0.16), _S.ROD, Vector3(-30, 0, -10)],
			[Vector3(4.4, 0.80, 0.66), Vector3(0.50, 0.12, 0.40), Color(0.80, 0.56, 0.30), _S.BALL], [Vector3(-4.6, 0.92, 0.62), Vector3(0.42, 0.10, 0.34), Color(0.80, 0.56, 0.30), _S.BALL]]},
	"herb": {"name": "药草", "noise": 1, "cost": {"herb": 1}, "comps": [], "walk": true,
		"parts": [[Vector3(0, 0.42, 0), Vector3(1.036, 1.020, 0.955), Color.WHITE, "herb"]]},
	"glow_cap": {"name": "荧光菌", "noise": 2, "cost": {"glow_cap": 3}, "comps": [], "walk": true,
		"parts": [[Vector3(0.024, 0.266, -0.07), Vector3(0.957, 0.771, 0.763), Color.WHITE, "glow_cap_c"]]},
	"fence": {"name": "栅栏", "noise": 5, "cost": {"wood": 2}, "comps": ["plank"],
		"parts": [[Vector3(-1.10, 0.55, 0), Vector3(0.14, 1.10, 0.14), _S.DARK_WOOD, _S.ROD], [Vector3(1.10, 0.55, 0), Vector3(0.14, 1.10, 0.14), _S.DARK_WOOD, _S.ROD],
			[Vector3(0, 0.80, 0), Vector3(2.30, 0.12, 0.07), _S.WOOD], [Vector3(0, 0.42, 0), Vector3(2.30, 0.12, 0.07), _S.WOOD]]},
	"scarecrow": {"name": "稻草人", "noise": 3, "cost": {"cloth": 3, "wood": 1}, "comps": ["hoe", "sickle"],
		"parts": [[Vector3(0, 0.90, 0), Vector3(0.08, 1.80, 0.08), _S.WOOD, _S.ROD],
			[Vector3(0, 1.30, 0), Vector3(1.40, 0.12, 0.12), _S.WOOD],
			[Vector3(0, 1.15, 0), Vector3(0.50, 0.70, 0.30), _S.CLOTH],
			[Vector3(0, 1.75, 0), Vector3(0.36, 0.36, 0.34), _S.CREAM, _S.BALL],
			[Vector3(0, 1.94, 0), Vector3(0.70, 0.04, 0.70), _S.YELLOW, _S.ROD], [Vector3(0, 2.04, 0), Vector3(0.34, 0.22, 0.34), _S.YELLOW, _S.CONE]]},
	"farm_tools": {"name": "农具架", "noise": 5, "cost": {"wood": 2}, "comps": ["hoe", "sickle", "bucket"],
		"parts": [[Vector3(0, 0.95, -0.14), Vector3(1.20, 0.10, 0.08), _S.DARK_WOOD], [Vector3(-0.56, 0.60, -0.14), Vector3(0.08, 1.20, 0.08), _S.DARK_WOOD], [Vector3(0.56, 0.60, -0.14), Vector3(0.08, 1.20, 0.08), _S.DARK_WOOD],
			[Vector3(-0.28, 0.72, 0), Vector3(0.05, 1.40, 0.05), _S.WOOD, _S.ROD, Vector3(-8, 0, 0)], [Vector3(0.05, 0.72, 0), Vector3(0.05, 1.40, 0.05), _S.WOOD, _S.ROD, Vector3(-8, 0, 0)],
			[Vector3(-0.28, 0.08, 0.12), Vector3(0.24, 0.20, 0.04), _S.STEEL], [Vector3(0.36, 0.16, 0.10), Vector3(0.32, 0.32, 0.32), _S.STEEL, _S.ROD]]},
	"tractor": {"name": "旧拖拉机", "noise": 18, "cost": {"scrap": 8, "parts": 5, "plastic": 1}, "comps": ["engine", "tire", "tire", "exhaust", "steering", "battery"], "holds": ["fuel", "fuel"],
		"parts": [[Vector3(0, 0.95, 0.70), Vector3(0.90, 0.80, 1.80), _S.RED],
			[Vector3(0, 0.80, -0.70), Vector3(1.10, 0.50, 1.20), _S.RED],
			[Vector3(0, 1.30, -0.80), Vector3(0.60, 0.50, 0.14), _S.BLACK], [Vector3(0, 1.10, -0.55), Vector3(0.60, 0.12, 0.50), _S.BLACK],
			[Vector3(0.28, 1.70, 1.10), Vector3(0.10, 0.90, 0.10), _S.DARK_STEEL, _S.ROD],
			[Vector3(-0.80, 0.75, -0.80), Vector3(1.50, 0.36, 1.50), _S.BLACK, _S.ROD, Vector3(0, 0, 90)], [Vector3(0.80, 0.75, -0.80), Vector3(1.50, 0.36, 1.50), _S.BLACK, _S.ROD, Vector3(0, 0, 90)],
			[Vector3(-0.80, 0.75, -0.80), Vector3(0.70, 0.40, 0.70), _S.YELLOW, _S.ROD, Vector3(0, 0, 90)], [Vector3(0.80, 0.75, -0.80), Vector3(0.70, 0.40, 0.70), _S.YELLOW, _S.ROD, Vector3(0, 0, 90)],
			[Vector3(-0.55, 0.42, 1.20), Vector3(0.84, 0.24, 0.84), _S.BLACK, _S.ROD, Vector3(0, 0, 90)], [Vector3(0.55, 0.42, 1.20), Vector3(0.84, 0.24, 0.84), _S.BLACK, _S.ROD, Vector3(0, 0, 90)]]},
	# ---- 研究所 ----
	"lab_bench": {"name": "实验台", "noise": 8, "cost": {"glass": 4, "electronics": 2, "plastic": 2}, "comps": ["glass_shard", "burner"], "holds": ["medkit"],
		"parts": [[Vector3(0, 0.44, 0), Vector3(1.60, 0.84, 0.66), _S.WHITE],
			[Vector3(0, 0.89, 0), Vector3(1.66, 0.06, 0.72), _S.DARK_STEEL],
			[Vector3(-0.40, 1.06, 0), Vector3(0.16, 0.28, 0.16), _S.WATER, _S.CONE], [Vector3(-0.10, 1.02, 0.08), Vector3(0.14, 0.20, 0.14), _S.LEAF, _S.CONE],
			[Vector3(0.44, 1.06, 0), Vector3(0.30, 0.28, 0.30), _S.STEEL]]},
	"server": {"name": "服务器机柜", "noise": 12, "cost": {"electronics": 6, "scrap": 2, "plastic": 2}, "comps": ["coil", "battery", "fan_blade"],
		"parts": [[Vector3(0, 1.00, 0), Vector3(0.70, 2.00, 0.80), _S.BLACK],
			[Vector3(0, 1.60, 0.41), Vector3(0.56, 0.06, 0.02), _S.BLUE_GLOW], [Vector3(0, 1.20, 0.41), Vector3(0.56, 0.06, 0.02), _S.GOOD_GLOW], [Vector3(0, 0.80, 0.41), Vector3(0.56, 0.06, 0.02), _S.BLUE_GLOW],
			[Vector3(0, 1.40, 0.41), Vector3(0.60, 0.24, 0.01), _S.DARK_STEEL], [Vector3(0, 1.00, 0.41), Vector3(0.60, 0.24, 0.01), _S.DARK_STEEL]]},
}

## 地里长的、地上捡的：不用分解机，倒进料堆就是材料，工具越好一次得的越多。
const RAW: Array[String] = ["tree", "pine", "bush", "branches", "stones", "ore", "rubble", "log_pile", "fallen_trunk", "herb", "glow_cap", "bricks", "vein_stone", "vein_iron", "vein_copper", "vein_sulfur"]
## 要第几档工具才拆得动，没写的是 1（石头做的）。0 徒手，2 铁的，3 电动的。
const TOOL: Dictionary[String, int] = {
	"bush": 0, "branches": 0, "stones": 0, "trash": 0, "suitcase": 0, "backpack": 0, "cones": 0, "chair": 0, "pallet": 0,
	"tomatoes": 0, "pumpkins": 0, "potatoes": 0, "mailbox": 0, "fan": 0, "bear_trap": 0,
	"locker": 2, "fridge": 2, "stove": 2, "washer": 2, "vending": 2, "dumpster": 2, "toolbox": 2, "tires": 2, "gas_pump": 2,
	"lamp_post": 2, "hydrant": 2, "gun_crate": 2, "shelf": 2, "dumbbells": 2, "lab_bench": 2, "medcab": 0, "scrap_pile": 2,
	"sedan": 2, "pickup": 2, "dead_sedan": 2, "dead_pickup": 2,
	"generator": 3, "rebar_pile": 3, "tractor": 3, "mixer": 3, "server": 3, "blockade": 3, "logger_trunk": 3, "camp_gate": 2,
	"fallen_trunk": 3, "herb": 0, "glow_cap": 0,
	"vein_copper": 2, "vein_sulfur": 2,
}
## 矿敲到一半裂开，敲完剩一地碎块，等着长回来。后面接 _b、_c 是那两种样子的模型。
const VEINS: Dictionary[String, String] = {"vein_stone": "ore_stone", "vein_iron": "ore_iron", "vein_copper": "ore_copper", "vein_sulfur": "ore_sulfur"}
## 要用镐子敲的，油桶是凿开，路牌是刨出来。
const MINED: Array[String] = ["ore", "vein_stone", "vein_iron", "vein_copper", "vein_sulfur", "rubble", "bricks", "toilet", "sink", "bathtub", "hydrant", "barrel", "blast_drum", "gas_drum", "stop_sign"]
## 要用扳手拆的。
const WRENCH: Array[String] = ["sedan", "pickup", "dead_sedan", "dead_pickup"]

## 补给种类。
const SUPPLIES: Dictionary[String, String] = {
	"food": "食物", "medkit": "急救包", "serum": "血清", "ammo": "弹药", "fuel": "燃油",
}
## 一份补给有多少。
const _AMOUNTS: Dictionary[String, int] = {"food": 1, "medkit": 1, "serum": 1, "ammo": 12, "fuel": 10}
## 每一份有多大机会真的在里面。
const _CHANCES: Dictionary[String, float] = {"food": 0.6, "medkit": 0.45, "serum": 0.5, "ammo": 0.55, "fuel": 0.7}

## 太重，开车撞不动，除非车头装了防撞刺。
const HEAVY: Array[String] = ["sedan", "pickup", "dead_sedan", "dead_pickup", "blockade", "camp_gate", "fallen_trunk", "scrap_pile", "tractor", "mixer", "generator", "tree", "pine", "gas_pump", "ore", "log_pile", "vein_stone", "vein_iron", "vein_copper", "vein_sulfur"]
## 装了防撞刺也撞不开，只能锯。
const ROOTED: Array[String] = ["fallen_trunk"]
## 只有细细的一根挡路的：树冠和灯罩底下能走。写的是半径。
const TRUNKS: Dictionary[String, float] = {"tree": 0.2, "pine": 0.2, "lamp_post": 0.15, "stop_sign": 0.15}

## 这几样东西每件漆色不同，免得满街一个颜色。
const _PAINTS: Dictionary[String, Array] = {
	"sedan": [Color(0.30, 0.42, 0.43), Color(0.62, 0.22, 0.16), Color(0.72, 0.70, 0.62), Color(0.55, 0.47, 0.28), Color(0.18, 0.33, 0.37)],
	"pickup": [Color(0.62, 0.24, 0.17), Color(0.34, 0.42, 0.30), Color(0.70, 0.66, 0.56), Color(0.20, 0.38, 0.40)],
	"barrel": [Color(0.62, 0.20, 0.15), Color(0.36, 0.44, 0.27), Color(0.24, 0.38, 0.56)],
	"backpack": [Color(0.36, 0.44, 0.30), Color(0.56, 0.32, 0.18), Color(0.26, 0.38, 0.52)],
}

static var _bounds: Dictionary[String, AABB] = {}


## 第 lot 件这种东西的外形，漆色轮着换。
static func painted(id: String, lot: int) -> Array:
	var parts: Array = ALL[id]["parts"]
	if not _PAINTS.has(id):
		return parts
	var body: Array = parts[0].duplicate()
	body[2] = _PAINTS[id][lot % _PAINTS[id].size()]
	return [body]


static func paint_count(id: String) -> int:
	return _PAINTS[id].size() if _PAINTS.has(id) else 1


static func bounds(id: String) -> AABB:
	if not _bounds.has(id):
		var box := AABB()
		var first := true
		for part: Array in ALL[id]["parts"]:
			var turn := Basis.IDENTITY
			if part.size() > 4:
				turn = Basis.from_euler(part[4] * (PI / 180.0))
			var piece := Transform3D(turn, part[0]) * AABB(-part[1] * 0.5, part[1])
			box = piece if first else box.merge(piece)
			first = false
		_bounds[id] = box
	return _bounds[id]


## 要拿哪件工具拆，编号见 Tech.TOOLS；空的是徒手就行。没点名的：铁的用撬棍，木头和布的用斧头。
static func tool_of(prop: String) -> String:
	var needed: int = TOOL.get(prop, 1)
	if needed == 0:
		return ""
	if prop in WRENCH:
		return "wrench"
	if prop in ["logger_trunk", "fallen_trunk"]:
		return "axe"
	return "pick" if prop in MINED else ("crowbar" if needed >= 2 else "axe")


## 里面装着什么。同一个种子结果固定，读档重来不会变。
static func supplies(id: String, loot_seed: int) -> Dictionary:
	var random := RandomNumberGenerator.new()
	random.seed = loot_seed
	var result := {}
	for kind: String in ALL[id].get("holds", []):
		if random.randf() < _CHANCES[kind]:
			result[kind] = result.get(kind, 0) + _AMOUNTS[kind]
	return result


## 拆的时候一下一下掰下来的材料，剩下的还在壳里。木头石头这些整件都是材料，没有壳。
static func chipped(id: String) -> Dictionary:
	var result := {}
	for material: String in ALL[id]["cost"]:
		if ALL[id]["cost"][material] > 1:
			result[material] = ALL[id]["cost"][material] / 2
	return result


## 一次最多拆下几件部件，汽车这类大件每次种类不同。
static func components(id: String, loot_seed: int, extra: int) -> Array[String]:
	var pool: Array = ALL[id]["comps"].duplicate()
	var random := RandomNumberGenerator.new()
	random.seed = loot_seed + 1
	var result: Array[String] = []
	while not pool.is_empty() and result.size() < 3 + extra:
		result.append(pool.pop_at(random.randi_range(0, pool.size() - 1)))
	return result
