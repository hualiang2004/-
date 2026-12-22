class_name Components
extends RefCounted
## 从废土上拆下来的部件。每件都有外形和属性，可以拼成武器，也可以焊到车上。
## 编号会写进存档，上线后只增不改。
##
## weight 重量    damage 砸人的伤害    sharp 锋利（额外伤害）
## tube 能当枪管    core 发射机构    shock 带电    fire 带火    stun 能震晕
## speed 出手加快    range 射程加成    comfort 焊到车上加温馨度
## parts 是外形：根部在原点，往 +Z 方向伸出去，写法见 Shapes。

const _S := preload("res://scripts/game/shapes.gd")

const FLAT := Vector3(90, 0, 0) ## 把竖着的圆柱放倒，朝向 +Z

## 发射机构。shots 是每根枪管一次打出几发，spread 是散布角度。
const CORES: Dictionary[String, Dictionary] = {
	"nail": {"name": "射钉", "damage": 9.0, "cooldown": 0.22, "shots": 1, "spread": 2.0, "range": 22.0, "ammo": 1},
	"shotgun": {"name": "霰弹", "damage": 9.0, "cooldown": 0.85, "shots": 6, "spread": 9.0, "range": 13.0, "ammo": 3},
	"flame": {"name": "喷火", "damage": 5.0, "cooldown": 0.1, "shots": 1, "spread": 8.0, "range": 7.0, "ammo": 0.5},
	"shock": {"name": "电弧", "damage": 26.0, "cooldown": 0.7, "shots": 1, "spread": 1.0, "range": 15.0, "ammo": 2},
}

## 焊到车上时，每点板材加多少耐久，每点锋利反伤多少。
const PLATE_VALUE := 3
const THORN_VALUE := 0.6

const ALL: Dictionary[String, Dictionary] = {
	# 长条：适合当握把
	"pipe": {"name": "水管", "weight": 1.2, "damage": 9, "tube": true,
		"parts": [[Vector3(0, 0, 0.45), Vector3(0.06, 0.90, 0.06), _S.STEEL, _S.ROD, FLAT],
			[Vector3(0, 0, 0.86), Vector3(0.09, 0.08, 0.09), _S.DARK_STEEL, _S.ROD, FLAT]]},
	"plank": {"name": "木板", "weight": 1.0, "damage": 7,
		"parts": [[Vector3(0, 0, 0.45), Vector3(0.12, 0.04, 0.90), _S.WOOD]]},
	"table_leg": {"name": "桌腿", "weight": 0.9, "damage": 8,
		"parts": [[Vector3(0, 0, 0.32), Vector3(0.09, 0.09, 0.64), _S.DARK_WOOD],
			[Vector3(0, 0, 0.60), Vector3(0.12, 0.12, 0.10), _S.DARK_WOOD]]},
	"mop": {"name": "拖把杆", "weight": 0.6, "damage": 4, "speed": 0.05,
		"parts": [[Vector3(0, 0, 0.60), Vector3(0.04, 1.20, 0.04), _S.BLUE, _S.ROD, FLAT]]},
	"sign_pole": {"name": "路牌杆", "weight": 2.2, "damage": 13,
		"parts": [[Vector3(0, 0, 0.65), Vector3(0.05, 0.05, 1.30), _S.STEEL]]},
	"rebar": {"name": "钢筋", "weight": 1.4, "damage": 8, "sharp": 5,
		"parts": [[Vector3(0, 0, 0.50), Vector3(0.035, 1.00, 0.035), _S.RUST, _S.ROD, FLAT]]},
	"hoe": {"name": "锄头", "weight": 1.6, "damage": 10, "sharp": 6,
		"parts": [[Vector3(0, 0, 0.55), Vector3(0.045, 1.10, 0.045), _S.WOOD, _S.ROD, FLAT],
			[Vector3(0, -0.10, 1.07), Vector3(0.16, 0.22, 0.03), _S.DARK_STEEL]]},
	"umbrella": {"name": "雨伞", "weight": 0.5, "damage": 3, "sharp": 3, "tube": true,
		"parts": [[Vector3(0, 0, 0.40), Vector3(0.025, 0.80, 0.025), _S.STEEL, _S.ROD, FLAT],
			[Vector3(0, 0, 0.55), Vector3(0.11, 0.55, 0.11), _S.PURPLE, _S.CONE, FLAT]]},
	# 管子：能当枪管
	"exhaust": {"name": "排气管", "weight": 1.5, "damage": 8, "tube": true, "range": 2,
		"parts": [[Vector3(0, 0, 0.28), Vector3(0.07, 0.56, 0.07), _S.STEEL, _S.ROD, FLAT],
			[Vector3(0, 0, 0.62), Vector3(0.13, 0.26, 0.13), _S.RUST, _S.ROD, FLAT]]},
	"shower": {"name": "花洒", "weight": 0.4, "damage": 3, "tube": true,
		"parts": [[Vector3(0, 0, 0.18), Vector3(0.035, 0.36, 0.035), _S.STEEL, _S.ROD, FLAT],
			[Vector3(0, 0, 0.38), Vector3(0.15, 0.05, 0.15), _S.STEEL, _S.ROD, FLAT]]},
	# 锋利
	"saw_blade": {"name": "圆锯片", "weight": 0.8, "damage": 5, "sharp": 16,
		"parts": [[Vector3(0, 0, 0.19), Vector3(0.40, 0.02, 0.40), _S.STEEL, _S.ROD],
			[Vector3(0, 0, 0.19), Vector3(0.12, 0.05, 0.12), _S.RED, _S.ROD]]},
	"knife": {"name": "菜刀", "weight": 0.4, "damage": 3, "sharp": 13,
		"parts": [[Vector3(0, 0, 0.06), Vector3(0.04, 0.05, 0.12), _S.DARK_WOOD],
			[Vector3(0, 0.02, 0.23), Vector3(0.015, 0.11, 0.24), _S.STEEL]]},
	"sickle": {"name": "镰刀", "weight": 0.6, "damage": 4, "sharp": 15,
		"parts": [[Vector3(0, 0, 0.12), Vector3(0.04, 0.24, 0.04), _S.WOOD, _S.ROD, FLAT],
			[Vector3(0, 0.08, 0.30), Vector3(0.015, 0.20, 0.06), _S.STEEL, _S.BOX, Vector3(25, 0, 0)],
			[Vector3(0, 0.20, 0.24), Vector3(0.015, 0.06, 0.18), _S.STEEL, _S.BOX, Vector3(-15, 0, 0)]]},
	"glass_shard": {"name": "碎玻璃", "weight": 0.2, "damage": 1, "sharp": 10,
		"parts": [[Vector3(0, 0, 0.12), Vector3(0.12, 0.26, 0.02), _S.WATER, _S.CONE, FLAT]]},
	"fan_blade": {"name": "风扇叶", "weight": 0.5, "damage": 4, "sharp": 9,
		"parts": [[Vector3(0, 0, 0.18), Vector3(0.36, 0.02, 0.09), _S.CREAM, _S.BOX, Vector3(0, 0, 20)],
			[Vector3(0, 0, 0.18), Vector3(0.09, 0.02, 0.36), _S.CREAM, _S.BOX, Vector3(20, 0, 0)],
			[Vector3(0, 0, 0.18), Vector3(0.09, 0.07, 0.09), _S.DARK_STEEL, _S.ROD]]},
	"nails": {"name": "一把钉子", "weight": 0.3, "damage": 2, "sharp": 9,
		"parts": [[Vector3(-0.04, 0, 0.06), Vector3(0.015, 0.13, 0.015), _S.STEEL, _S.CONE, FLAT],
			[Vector3(0.04, 0.02, 0.06), Vector3(0.015, 0.13, 0.015), _S.STEEL, _S.CONE, Vector3(80, 0, 15)],
			[Vector3(0, -0.04, 0.06), Vector3(0.015, 0.13, 0.015), _S.RUST, _S.CONE, Vector3(105, 0, 0)]]},
	# 沉重
	"toilet_seat": {"name": "马桶圈", "weight": 1.0, "damage": 11, "comfort": 1,
		"parts": [[Vector3(-0.15, 0, 0.22), Vector3(0.08, 0.05, 0.40), _S.WHITE],
			[Vector3(0.15, 0, 0.22), Vector3(0.08, 0.05, 0.40), _S.WHITE],
			[Vector3(0, 0, 0.04), Vector3(0.32, 0.05, 0.08), _S.WHITE],
			[Vector3(0, 0, 0.41), Vector3(0.28, 0.05, 0.08), _S.WHITE]]},
	"tank_lid": {"name": "水箱盖", "weight": 2.2, "damage": 18,
		"parts": [[Vector3(0, 0, 0.12), Vector3(0.46, 0.05, 0.22), _S.WHITE]]},
	"sink": {"name": "洗手盆", "weight": 3.2, "damage": 23,
		"parts": [[Vector3(0, 0, 0.18), Vector3(0.46, 0.16, 0.36), _S.WHITE, _S.BALL],
			[Vector3(0, 0.06, 0.18), Vector3(0.32, 0.06, 0.24), _S.TILE, _S.BALL]]},
	"pan": {"name": "平底锅", "weight": 1.1, "damage": 14,
		"parts": [[Vector3(0, 0, 0.10), Vector3(0.03, 0.20, 0.03), _S.BLACK, _S.ROD, FLAT],
			[Vector3(0, 0, 0.32), Vector3(0.28, 0.05, 0.28), _S.BLACK, _S.ROD]]},
	"engine": {"name": "发动机缸体", "weight": 6.0, "damage": 38,
		"parts": [[Vector3(0, 0, 0.18), Vector3(0.30, 0.26, 0.36), _S.DARK_STEEL],
			[Vector3(0, 0.15, 0.10), Vector3(0.09, 0.08, 0.09), _S.STEEL, _S.ROD],
			[Vector3(0, 0.15, 0.26), Vector3(0.09, 0.08, 0.09), _S.STEEL, _S.ROD]]},
	"dumbbell": {"name": "哑铃", "weight": 3.5, "damage": 26,
		"parts": [[Vector3(0, 0, 0.09), Vector3(0.30, 0.04, 0.04), _S.STEEL],
			[Vector3(-0.15, 0, 0.09), Vector3(0.17, 0.09, 0.17), _S.BLACK, _S.ROD, Vector3(0, 0, 90)],
			[Vector3(0.15, 0, 0.09), Vector3(0.17, 0.09, 0.17), _S.BLACK, _S.ROD, Vector3(0, 0, 90)]]},
	"brick": {"name": "砖头", "weight": 1.8, "damage": 15,
		"parts": [[Vector3(0, 0, 0.06), Vector3(0.24, 0.09, 0.12), _S.BRICK]]},
	"hydrant_cap": {"name": "消防栓头", "weight": 2.8, "damage": 21,
		"parts": [[Vector3(0, 0, 0.10), Vector3(0.22, 0.20, 0.22), _S.RED, _S.ROD, FLAT],
			[Vector3(0, 0, 0.23), Vector3(0.09, 0.08, 0.09), _S.YELLOW, _S.ROD, FLAT]]},
	"hammer": {"name": "大锤头", "weight": 3.0, "damage": 25,
		"parts": [[Vector3(0, 0, 0.08), Vector3(0.16, 0.34, 0.16), _S.DARK_STEEL, _S.ROD, Vector3(0, 0, 90)]]},
	# 板子：适合当盾，也适合焊到车上
	"car_door": {"name": "车门", "weight": 4.5, "damage": 20, "plate": 6,
		"parts": [[Vector3(0, 0, 0.30), Vector3(0.80, 0.06, 0.56), _S.CAR_BODY],
			[Vector3(0, 0, 0.72), Vector3(0.64, 0.03, 0.30), _S.GLASS],
			[Vector3(0.28, 0.04, 0.42), Vector3(0.12, 0.03, 0.03), _S.STEEL]]},
	"hood": {"name": "引擎盖", "weight": 4.0, "damage": 18, "plate": 6,
		"parts": [[Vector3(0, 0, 0.40), Vector3(1.00, 0.05, 0.80), _S.RUST],
			[Vector3(0, 0.03, 0.40), Vector3(0.40, 0.04, 0.60), _S.RUST]]},
	"stop_sign": {"name": "停车牌", "weight": 1.3, "damage": 12, "sharp": 5, "plate": 3,
		"parts": [[Vector3(0, 0, 0.26), Vector3(0.52, 0.02, 0.52), _S.RED, _S.ROD],
			[Vector3(0, 0.012, 0.26), Vector3(0.36, 0.01, 0.10), _S.WHITE]]},
	"sheet": {"name": "铁皮", "weight": 2.0, "damage": 9, "sharp": 3, "plate": 5,
		"parts": [[Vector3(0, 0, 0.35), Vector3(0.70, 0.03, 0.70), _S.STEEL],
			[Vector3(-0.18, 0.02, 0.35), Vector3(0.06, 0.03, 0.68), _S.RUST],
			[Vector3(0.18, 0.02, 0.35), Vector3(0.06, 0.03, 0.68), _S.RUST]]},
	"cabinet_door": {"name": "柜门", "weight": 1.6, "damage": 9, "plate": 3,
		"parts": [[Vector3(0, 0, 0.30), Vector3(0.44, 0.04, 0.60), _S.WOOD],
			[Vector3(0.16, 0.03, 0.30), Vector3(0.03, 0.03, 0.12), _S.STEEL]]},
	# 圆的、怪的
	"tire": {"name": "轮胎", "weight": 2.6, "damage": 13, "stun": 0.4, "plate": 3,
		"parts": [[Vector3(0, 0, 0.28), Vector3(0.56, 0.20, 0.56), _S.BLACK, _S.ROD],
			[Vector3(0, 0, 0.28), Vector3(0.28, 0.21, 0.28), _S.STEEL, _S.ROD]]},
	"steering": {"name": "方向盘", "weight": 0.9, "damage": 8, "comfort": 1,
		"parts": [[Vector3(0, 0, 0.36), Vector3(0.30, 0.05, 0.05), _S.BLACK],
			[Vector3(0, 0, 0.03), Vector3(0.30, 0.05, 0.05), _S.BLACK],
			[Vector3(0.17, 0, 0.195), Vector3(0.05, 0.05, 0.30), _S.BLACK],
			[Vector3(-0.17, 0, 0.195), Vector3(0.05, 0.05, 0.30), _S.BLACK],
			[Vector3(0, 0, 0.195), Vector3(0.34, 0.04, 0.05), _S.DARK_STEEL],
			[Vector3(0, 0.02, 0.195), Vector3(0.11, 0.06, 0.11), _S.DARK_STEEL, _S.ROD]]},
	"cone": {"name": "路锥", "weight": 0.7, "damage": 5, "stun": 0.3, "comfort": 1,
		"parts": [[Vector3(0, 0, 0.02), Vector3(0.32, 0.32, 0.04), _S.ORANGE],
			[Vector3(0, 0, 0.27), Vector3(0.24, 0.50, 0.24), _S.ORANGE, _S.CONE, FLAT],
			[Vector3(0, 0, 0.28), Vector3(0.17, 0.09, 0.17), _S.WHITE, _S.ROD, FLAT]]},
	"bucket": {"name": "铁桶", "weight": 0.8, "damage": 8, "stun": 0.3,
		"parts": [[Vector3(0, 0, 0.15), Vector3(0.26, 0.30, 0.26), _S.STEEL, _S.ROD, FLAT],
			[Vector3(0, 0, 0.30), Vector3(0.29, 0.03, 0.29), _S.DARK_STEEL, _S.ROD, FLAT]]},
	"tv": {"name": "旧电视", "weight": 3.4, "damage": 19, "shock": 3, "comfort": 1,
		"parts": [[Vector3(0, 0, 0.18), Vector3(0.50, 0.38, 0.34), _S.DARK_WOOD],
			[Vector3(-0.05, 0, 0.36), Vector3(0.34, 0.28, 0.03), _S.BLUE_GLOW],
			[Vector3(0.19, 0.06, 0.36), Vector3(0.05, 0.05, 0.03), _S.STEEL]]},
	"keyboard": {"name": "键盘", "weight": 0.6, "damage": 6, "speed": 0.03,
		"parts": [[Vector3(0, 0, 0.10), Vector3(0.46, 0.04, 0.18), _S.CREAM],
			[Vector3(0, 0.025, 0.10), Vector3(0.42, 0.02, 0.14), _S.WHITE]]},
	"pumpkin": {"name": "南瓜", "weight": 1.6, "damage": 9, "stun": 0.5, "comfort": 1,
		"parts": [[Vector3(0, 0, 0.17), Vector3(0.38, 0.30, 0.36), _S.ORANGE, _S.BALL],
			[Vector3(0, 0.16, 0.17), Vector3(0.05, 0.08, 0.05), _S.DARK_LEAF, _S.ROD]]},
	"duck": {"name": "橡皮鸭", "weight": 0.1, "damage": 1, "stun": 0.2, "comfort": 2,
		"parts": [[Vector3(0, 0, 0.09), Vector3(0.16, 0.12, 0.20), _S.YELLOW, _S.BALL],
			[Vector3(0, 0.09, 0.14), Vector3(0.10, 0.10, 0.10), _S.YELLOW, _S.BALL],
			[Vector3(0, 0.09, 0.20), Vector3(0.05, 0.02, 0.05), _S.ORANGE]]},
	"boxing": {"name": "拳击手套", "weight": 0.5, "damage": 10, "stun": 0.4,
		"parts": [[Vector3(0, 0, 0.05), Vector3(0.12, 0.10, 0.12), _S.WHITE, _S.ROD, FLAT],
			[Vector3(0, 0, 0.19), Vector3(0.20, 0.18, 0.24), _S.RED, _S.BALL],
			[Vector3(0.10, 0.03, 0.15), Vector3(0.09, 0.09, 0.14), _S.RED, _S.BALL]]},
	# 特殊效果
	"battery": {"name": "电瓶", "weight": 2.4, "damage": 11, "shock": 10,
		"parts": [[Vector3(0, 0, 0.10), Vector3(0.26, 0.18, 0.20), _S.PANEL],
			[Vector3(-0.08, 0, 0.22), Vector3(0.05, 0.04, 0.05), _S.RED, _S.ROD, FLAT],
			[Vector3(0.08, 0, 0.22), Vector3(0.05, 0.04, 0.05), _S.BLUE_GLOW, _S.ROD, FLAT]]},
	"gas_can": {"name": "煤气罐", "weight": 2.6, "damage": 14, "fire": 8,
		"parts": [[Vector3(0, 0, 0.17), Vector3(0.24, 0.32, 0.24), _S.RED, _S.ROD, FLAT],
			[Vector3(0, 0, 0.36), Vector3(0.09, 0.07, 0.09), _S.STEEL, _S.ROD, FLAT]]},
	"horn": {"name": "大喇叭", "weight": 0.9, "damage": 5, "stun": 0.9,
		"parts": [[Vector3(0, 0, 0.08), Vector3(0.12, 0.14, 0.12), _S.DARK_STEEL, _S.ROD, FLAT],
			[Vector3(0, 0, 0.25), Vector3(0.36, 0.26, 0.36), _S.CREAM, _S.CONE, Vector3(-90, 0, 0)]]},
	"headlight": {"name": "车灯", "weight": 0.6, "damage": 4, "range": 2, "comfort": 1,
		"parts": [[Vector3(0, 0, 0.07), Vector3(0.20, 0.14, 0.20), _S.DARK_STEEL, _S.ROD, FLAT],
			[Vector3(0, 0, 0.145), Vector3(0.17, 0.03, 0.17), _S.WARM_GLOW, _S.ROD, FLAT]]},
	"spring": {"name": "减震弹簧", "weight": 0.7, "damage": 5, "speed": 0.1,
		"parts": [[Vector3(0, 0, 0.04), Vector3(0.12, 0.05, 0.12), _S.YELLOW, _S.ROD, FLAT],
			[Vector3(0, 0, 0.13), Vector3(0.12, 0.04, 0.12), _S.YELLOW, _S.ROD, FLAT],
			[Vector3(0, 0, 0.22), Vector3(0.12, 0.05, 0.12), _S.YELLOW, _S.ROD, FLAT],
			[Vector3(0, 0, 0.13), Vector3(0.05, 0.24, 0.05), _S.STEEL, _S.ROD, FLAT]]},
	"scope": {"name": "望远镜", "weight": 0.4, "damage": 2, "range": 7,
		"parts": [[Vector3(-0.04, 0, 0.10), Vector3(0.07, 0.20, 0.07), _S.BLACK, _S.ROD, FLAT],
			[Vector3(0.04, 0, 0.10), Vector3(0.07, 0.20, 0.07), _S.BLACK, _S.ROD, FLAT]]},
	# 发射机构：和管子拼在一起就是枪
	"nailer": {"name": "射钉机芯", "weight": 1.6, "damage": 8, "core": "nail",
		"parts": [[Vector3(0, 0, 0.13), Vector3(0.12, 0.18, 0.26), _S.YELLOW],
			[Vector3(0, -0.12, 0.10), Vector3(0.08, 0.12, 0.16), _S.BLACK]]},
	"receiver": {"name": "猎枪机匣", "weight": 1.8, "damage": 9, "core": "shotgun",
		"parts": [[Vector3(0, 0, 0.16), Vector3(0.10, 0.14, 0.32), _S.DARK_STEEL],
			[Vector3(0, -0.08, 0.05), Vector3(0.08, 0.12, 0.12), _S.WOOD],
			[Vector3(0.06, 0.03, 0.20), Vector3(0.03, 0.04, 0.09), _S.STEEL]]},
	"burner": {"name": "灶台喷头", "weight": 1.2, "damage": 7, "core": "flame", "fire": 3,
		"parts": [[Vector3(0, 0, 0.10), Vector3(0.18, 0.18, 0.18), _S.BLACK, _S.ROD, FLAT],
			[Vector3(0, 0, 0.21), Vector3(0.10, 0.04, 0.10), _S.FIRE_GLOW, _S.ROD, FLAT]]},
	"coil": {"name": "变压线圈", "weight": 2.0, "damage": 9, "core": "shock", "shock": 6,
		"parts": [[Vector3(0, 0, 0.14), Vector3(0.18, 0.28, 0.18), _S.RUST, _S.ROD, FLAT],
			[Vector3(0, 0, 0.03), Vector3(0.24, 0.05, 0.24), _S.DARK_STEEL, _S.ROD, FLAT],
			[Vector3(0, 0, 0.30), Vector3(0.14, 0.14, 0.14), _S.BLUE_GLOW, _S.BALL]]},
}

static var _bounds: Dictionary[String, AABB] = {}


## 部件自身坐标里的外框。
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


## 焊到车上有什么用。
static func describe_on_car(id: String) -> String:
	var info := ALL[id]
	var texts: Array[String] = []
	if info.has("plate"):
		texts.append("耐久 +%d" % (info["plate"] * PLATE_VALUE))
	if info.has("sharp"):
		texts.append("反伤 +%d" % roundi(info["sharp"] * THORN_VALUE))
	if info.has("comfort"):
		texts.append("温馨度 +%d" % info["comfort"])
	return "、".join(texts) if not texts.is_empty() else "好看就行"


## 例如“锋利 16、伤害 5、重 0.8 公斤”。
static func describe(id: String) -> String:
	var info := ALL[id]
	var texts: Array[String] = []
	if info.has("core"):
		texts.append("%s机构，要接管子" % CORES[info["core"]]["name"])
	if info.get("tube", false):
		texts.append("能当枪管")
	if info.has("shock"):
		texts.append("带电 %d" % info["shock"])
	if info.has("fire"):
		texts.append("带火 %d" % info["fire"])
	if info.has("stun"):
		texts.append("震晕")
	if info.has("speed"):
		texts.append("出手更快")
	if info.has("range"):
		texts.append("射程 +%d" % info["range"])
	if info.has("sharp"):
		texts.append("锋利 %d" % info["sharp"])
	texts.append("伤害 %d" % info["damage"])
	texts.append("%.1f 公斤" % info["weight"])
	return "、".join(texts)
