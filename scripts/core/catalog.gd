class_name Catalog
extends RefCounted
## 所有材料和改造项目。想加内容、调数值，只改这个文件（外形在 part_models.gd）。
## 编号会写进存档，上线后只增不改。
##
## 每个项目共用的字段：
##   name 名称    note 说明    cost 造价    home 需要的家的等级    comfort 温馨度
##   power 供电（正数）或用电（负数）    storage 每种材料的上限    durability 车体耐久
##   machine 是工坊里的机器，配方见 Factory

const MATERIALS: Dictionary[String, String] = {
	"scrap": "钢铁",
	"wood": "木头",
	"plastic": "塑料",
	"cloth": "布料",
	"glass": "玻璃",
	"electronics": "电子件",
	"parts": "零件",
}

const CELL := 0.5
const BASE_STORAGE := 60
const BASE_ROADSIDE := 3

## 车身。换车身时，车里的设施和车外的挂件会拆下来，材料和部件全额返还。
## columns 横向几格    rows 纵向几格    walk 能不能在车里走动
## half 车身半宽    floor 车厢地板高    height 车厢内高    grid 摆放格从哪里开始（车头在 -Z）
const BODIES: Dictionary[String, Dictionary] = {
	"taxi": {"name": "破出租车", "note": "起步的车，只能坐着，放不下多少东西", "columns": 2, "rows": 3, "walk": false, "paint": 0,
		"half": 0.88, "floor": 0.34, "height": 1.20, "grid": 0.05, "cab": 1.05,
		"power": 2, "durability": 100, "tank": 40, "trunk": 24, "slots": ["nose", "roof1"], "cost": {}},
	"van": {"name": "面包车", "note": "能在车里走动，可以加长两次", "columns": 3, "rows": 6, "walk": true, "paint": 2,
		"half": 1.00, "floor": 0.50, "height": 1.95, "grid": -0.90, "cab": 1.50,
		"power": 5, "durability": 150, "tank": 60, "trunk": 48, "slots": ["nose", "roof1", "roof2", "left", "right", "rear"],
		"cost": {"scrap": 32, "plastic": 12, "parts": 10}},
	"fire": {"name": "消防车", "note": "又宽又结实，真正的移动堡垒", "columns": 4, "rows": 8, "walk": true, "paint": 1,
		"half": 1.28, "floor": 0.70, "height": 2.05, "grid": -1.20, "cab": 1.70,
		"power": 8, "durability": 280, "tank": 90, "trunk": 96, "slots": ["nose", "roof1", "roof2", "left", "right", "rear"],
		"cost": {"scrap": 60, "parts": 45, "electronics": 30, "glass": 25}, "home": 2},
}

## 家的等级：达到温馨度就升级，等级越高能造的东西越多。
const HOME_LEVELS: Array[Dictionary] = [
	{"name": "铁皮壳子", "comfort": 0},
	{"name": "能住人", "comfort": 10},
	{"name": "像个家", "comfort": 30},
	{"name": "温暖的家", "comfort": 55},
	{"name": "废土豪宅", "comfort": 75},
]

## 车体改造，一级一级往上升，不能拆。
const TRACKS: Dictionary[String, Dictionary] = {
	"walls": {"name": "车厢内饰", "levels": [
		{"note": "钉上木板墙", "comfort": 4, "cost": {"wood": 18}},
		{"note": "布艺软包，挂上窗帘", "comfort": 6, "cost": {"cloth": 32}, "home": 1},
		{"note": "车顶挂满彩灯", "comfort": 8, "cost": {"electronics": 13, "glass": 13}, "home": 2},
	]},
	"floor": {"name": "地板", "levels": [
		{"note": "铺木地板", "comfort": 3, "cost": {"wood": 18}},
		{"note": "铺一条长地毯", "comfort": 5, "cost": {"cloth": 32}, "home": 1},
	]},
	"length": {"name": "加长车厢", "levels": [
		{"note": "车厢加长 1 米，多 6 格，多 1 个车顶位", "rows": 2, "home": 1,
			"cost": {"scrap": 19, "wood": 13, "parts": 6}},
		{"note": "再加长 1 米，多 6 格，多 1 个车顶位", "rows": 2, "home": 3,
			"cost": {"scrap": 29, "wood": 19, "parts": 13, "glass": 10}},
	]},
	"battery": {"name": "电瓶组", "levels": [
		{"note": "供电 +2", "power": 2, "cost": {"scrap": 6, "electronics": 6}},
		{"note": "供电 +2", "power": 2, "cost": {"scrap": 10, "electronics": 13}, "home": 1},
		{"note": "供电 +2", "power": 2, "cost": {"parts": 10, "electronics": 19}, "home": 2},
	]},
	"armor": {"name": "装甲", "levels": [
		{"note": "焊上铁皮，耐久 +50", "durability": 50, "cost": {"scrap": 16}},
		{"note": "换成钢板，耐久 +50", "durability": 50, "cost": {"scrap": 22, "parts": 5}, "home": 1},
		{"note": "加装尖刺护甲，耐久 +50", "durability": 50, "cost": {"scrap": 32, "parts": 10}, "home": 2},
	]},
	"engine": {"name": "发动机", "levels": [
		{"note": "路上少花 5 秒", "seconds": 5, "cost": {"scrap": 6, "parts": 6}},
		{"note": "路上再少花 5 秒", "seconds": 5, "cost": {"parts": 13, "electronics": 5}, "home": 1},
		{"note": "路上再少花 5 秒", "seconds": 5, "cost": {"parts": 19, "electronics": 10}, "home": 2},
	]},
	"suspension": {"name": "越野悬挂", "levels": [
		{"note": "换大轮胎，路上晃动减半", "cost": {"scrap": 10, "parts": 6}},
		{"note": "加减震，路上几乎不晃", "cost": {"scrap": 13, "parts": 13}, "home": 1},
	]},
}

## 悬挂等级对应的晃动幅度。
const SWAY: Array[float] = [1.0, 0.5, 0.15]

const PAINTS: Array[Dictionary] = [
	{"name": "出租车黄", "color": Color(0.88, 0.60, 0.12)},
	{"name": "消防红", "color": Color(0.70, 0.13, 0.10)},
	{"name": "旧军绿", "color": Color(0.30, 0.42, 0.43)},
	{"name": "沙漠黄", "color": Color(0.66, 0.52, 0.27)},
	{"name": "锈红", "color": Color(0.52, 0.24, 0.17)},
	{"name": "天空蓝", "color": Color(0.27, 0.42, 0.58)},
	{"name": "奶油白", "color": Color(0.76, 0.71, 0.60)},
	{"name": "炭黑", "color": Color(0.16, 0.16, 0.17)},
]

## 车外挂载位。加长车厢后才有 roof3、roof4。
const SLOTS: Dictionary[String, String] = {
	"nose": "车头", "roof1": "车顶", "roof2": "车顶", "roof3": "车顶", "roof4": "车顶",
	"left": "左侧", "right": "右侧", "rear": "车尾",
}

## 车外挂件。fits 是能装的位置，对应 SLOTS 的编号去掉数字。
const MOUNTS: Dictionary[String, Dictionary] = {
	"roof_box": {"name": "储物箱", "note": "每种材料上限 +10", "fits": ["roof", "left", "right", "rear"],
		"storage": 10, "cost": {"scrap": 10, "plastic": 8}},
	"solar": {"name": "太阳能板", "note": "供电 +3", "fits": ["roof"],
		"power": 3, "cost": {"scrap": 8, "glass": 16, "electronics": 13}, "home": 1},
	"wind": {"name": "小风车", "note": "供电 +2", "fits": ["roof", "rear"],
		"power": 2, "cost": {"scrap": 8, "plastic": 10, "parts": 6}},
	"antenna": {"name": "天线", "note": "路上多发现 2 处物资", "fits": ["roof", "rear"],
		"roadside": 2, "power": -1, "cost": {"scrap": 8, "plastic": 4, "electronics": 9}},
	"turret": {"name": "机枪塔", "note": "守夜时自动开火，也能换上你拼的枪", "fits": ["roof"],
		"power": -1, "cost": {"scrap": 26, "parts": 11}},
	"lights": {"name": "探照灯", "note": "照亮前路，温馨度 +2", "fits": ["nose"],
		"power": -1, "comfort": 2, "cost": {"glass": 8, "electronics": 6}},
	"ram": {"name": "防撞刺", "note": "耐久 +30", "fits": ["nose"],
		"durability": 30, "cost": {"scrap": 26, "parts": 5}},
	"awning": {"name": "遮阳棚", "note": "停车时的小院子，温馨度 +5", "fits": ["left", "right"],
		"comfort": 5, "cost": {"wood": 6, "cloth": 21}},
	"barrel": {"name": "雨水桶", "note": "温馨度 +3", "fits": ["left", "right", "rear"],
		"comfort": 3, "cost": {"plastic": 10, "wood": 8}},
	"spare": {"name": "备胎", "note": "耐久 +15", "fits": ["rear"],
		"durability": 15, "cost": {"cloth": 6, "parts": 5}},
}

## 车内设施。size 是占格：横向 × 纵向（沿车身方向）。tall 表示太高，出租车放不下。
const FACILITIES: Dictionary[String, Dictionary] = {
	"bed": {"name": "床", "note": "温馨度 +8", "size": Vector2i(2, 4),
		"comfort": 8, "cost": {"wood": 21, "cloth": 21}},
	"sofa": {"name": "沙发", "note": "温馨度 +5", "size": Vector2i(1, 2),
		"comfort": 5, "cost": {"wood": 10, "cloth": 18}},
	"table": {"name": "小餐桌", "note": "温馨度 +3", "size": Vector2i(1, 1),
		"comfort": 3, "cost": {"wood": 13}},
	"bookshelf": {"name": "书架", "tall": true, "note": "温馨度 +3", "size": Vector2i(1, 1),
		"comfort": 3, "cost": {"wood": 18}},
	"stove": {"name": "暖炉", "tall": true, "note": "温馨度 +4", "size": Vector2i(1, 1),
		"comfort": 4, "cost": {"scrap": 22}},
	"lamp": {"name": "落地灯", "tall": true, "note": "温馨度 +3", "size": Vector2i(1, 1),
		"comfort": 3, "power": -1, "cost": {"glass": 6, "plastic": 4, "electronics": 4}},
	"kitchen": {"name": "小厨房", "note": "温馨度 +6", "size": Vector2i(1, 2),
		"comfort": 6, "power": -1, "cost": {"scrap": 21, "glass": 8, "parts": 8}, "home": 1},
	"fridge": {"name": "冰箱", "tall": true, "note": "温馨度 +5", "size": Vector2i(1, 1),
		"comfort": 5, "power": -1, "cost": {"scrap": 12, "plastic": 14, "electronics": 9, "parts": 6}, "home": 1},
	"water": {"name": "净水器", "tall": true, "note": "温馨度 +4", "size": Vector2i(1, 1),
		"comfort": 4, "power": -1, "cost": {"glass": 10, "plastic": 10, "parts": 6}},
	"planter": {"name": "种植箱", "tall": true, "note": "温馨度 +6", "size": Vector2i(1, 2),
		"comfort": 6, "power": -1, "cost": {"wood": 18, "cloth": 5, "glass": 16}, "home": 2},
	"grinder": {"name": "分解机", "note": "把后备箱里的垃圾分解成材料", "size": Vector2i(1, 1), "machine": true,
		"cost": {"scrap": 6}},
	"lathe": {"name": "零件车床", "note": "钢铁加塑料，车出零件", "size": Vector2i(1, 1), "machine": true,
		"cost": {"scrap": 18, "wood": 8, "plastic": 6}},
	"circuit": {"name": "电子台", "note": "塑料、玻璃、零件做成电子件", "size": Vector2i(1, 1), "machine": true,
		"cost": {"scrap": 14, "plastic": 14, "parts": 10}},
	"press": {"name": "弹药机", "note": "钢铁和零件压成弹药", "size": Vector2i(1, 1), "machine": true,
		"power": -1, "cost": {"scrap": 24, "parts": 12}},
	"refinery": {"name": "炼油炉", "note": "塑料和木头炼成燃油", "size": Vector2i(1, 1), "machine": true,
		"power": -1, "cost": {"scrap": 28, "glass": 12, "parts": 14}},
	"lab": {"name": "制药台", "note": "布料和玻璃做成急救包", "size": Vector2i(1, 1), "machine": true,
		"power": -1, "cost": {"glass": 20, "plastic": 16, "electronics": 12}},
	"drone": {"name": "拾荒无人机", "note": "停车时自动飞出去，把附近的东西捡回后备箱", "size": Vector2i(1, 1), "machine": true,
		"power": -1, "cost": {"plastic": 30, "parts": 24, "electronics": 24}},
	"locker": {"name": "储物柜", "tall": true, "note": "每种材料上限 +10", "size": Vector2i(1, 1),
		"storage": 10, "cost": {"scrap": 10, "wood": 10}},
	"workbench": {"name": "工作台", "tall": true, "note": "每次搜刮多拆出 1 件东西", "size": Vector2i(1, 2),
		"salvage": 1, "power": -1, "cost": {"scrap": 16, "wood": 16, "parts": 10}},
	"ammo": {"name": "弹药架", "note": "机枪塔和队友开火更快", "size": Vector2i(1, 1),
		"cost": {"scrap": 16, "parts": 3}},
	# 以下是装饰：造不出来，只能在废土上捡到。
	"bear": {"name": "旧毛绒熊", "note": "捡来的，温馨度 +4", "size": Vector2i(1, 1), "comfort": 4, "found": true},
	"record": {"name": "唱片机", "note": "捡来的，温馨度 +4", "size": Vector2i(1, 1), "comfort": 4, "found": true},
	"cactus": {"name": "仙人掌", "note": "捡来的，温馨度 +4", "size": Vector2i(1, 1), "comfort": 4, "found": true},
	"globe": {"name": "地球仪", "note": "捡来的，温馨度 +4", "size": Vector2i(1, 1), "comfort": 4, "found": true},
	"arcade": {"name": "街机", "tall": true, "note": "捡来的，温馨度 +6", "size": Vector2i(1, 1), "comfort": 6, "found": true},
	"neon": {"name": "霓虹招牌", "tall": true, "note": "捡来的，温馨度 +6", "size": Vector2i(1, 1), "comfort": 6, "found": true},
}


## 车厢从前壁到后壁的 Z 范围。
static func inner_span(body: String, rows: int) -> Vector2:
	var info := BODIES[body]
	return Vector2(info["grid"] - info["cab"], info["grid"] + rows * CELL + 0.1)


## 车身外壳由下半截和上半截两个大方块组成，外形、碰撞和焊接都以它们为准。
static func body_boxes(body: String, rows: int) -> Array[AABB]:
	var info := BODIES[body]
	var span := inner_span(body, rows)
	var front := span.x - 0.2
	var back := span.y + 0.4
	var half: float = info["half"]
	var top: float = info["floor"] + info["height"] + 0.10
	if body == "taxi":
		# 有车头和后备箱，中间才是座舱。
		return [AABB(Vector3(-half, 0.30, front - 1.0), Vector3(half * 2, 0.62, back - front + 1.4)),
			AABB(Vector3(-half + 0.12, 0.92, front), Vector3(half * 2 - 0.24, top - 0.92, back - front - 0.4))]
	var waist: float = info["floor"] + 1.15
	return [AABB(Vector3(-half, 0.45, front), Vector3(half * 2, waist - 0.45, back - front)),
		AABB(Vector3(-half + 0.05, waist, front + 0.45), Vector3(half * 2 - 0.1, top - waist, back - front - 0.5))]


static func slot_kind(slot: String) -> String:
	return slot.rstrip("0123456789")


static func is_machine(id: String) -> bool:
	return FACILITIES[id].get("machine", false)


static func is_found_item(id: String) -> bool:
	return FACILITIES[id].get("found", false)


## 占格大小，转 90° 或 270° 时横纵互换。
static func footprint(id: String, turns: int) -> Vector2i:
	var size: Vector2i = FACILITIES[id]["size"]
	return Vector2i(size.y, size.x) if turns % 2 == 1 else size


## 例如“钢铁 4、木头 8”。
static func describe(amounts: Dictionary) -> String:
	var texts: Array[String] = []
	for material in MATERIALS:
		if amounts.get(material, 0) > 0:
			texts.append("%s %d" % [MATERIALS[material], amounts[material]])
	return "、".join(texts)
