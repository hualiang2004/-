class_name Loot
extends RefCounted
## 废土收集物。每件东西捡到时直接拆成材料，不占背包，玩家不用在小屏幕上整理物品。

## 收集物 -> 拆出的材料。
const ITEMS: Dictionary[String, Dictionary] = {
	"木板": {"wood": 3},
	"旧木椅": {"wood": 2, "cloth": 1},
	"麻绳": {"cloth": 2},
	"空罐头": {"scrap": 3},
	"玻璃瓶": {"glass": 2},
	"变形的车门": {"scrap": 6},
	"挡风玻璃": {"glass": 3},
	"火花塞": {"parts": 1, "electronics": 1, "scrap": 1},
	"车载音响": {"electronics": 2},
	"座椅套": {"cloth": 3},
	"减震弹簧": {"parts": 2, "scrap": 2},
	"旧电瓶": {"electronics": 2, "scrap": 2},
	"压缩机": {"parts": 2, "scrap": 2},
	"电路板": {"electronics": 3},
	"冰箱隔板": {"glass": 2},
	"旧电视": {"electronics": 2, "glass": 1},
	"洗衣机滚筒": {"scrap": 5, "parts": 1},
	"旧窗帘": {"cloth": 3},
	"棉被": {"cloth": 4},
	"衣柜门": {"wood": 3},
	"穿衣镜": {"glass": 3},
	"皮夹克": {"cloth": 2},
	"扳手": {"parts": 1, "scrap": 2},
	"齿轮": {"parts": 2},
	"钢管": {"scrap": 5},
	"电钻": {"electronics": 1, "parts": 2},
	"一盒螺丝": {"scrap": 3, "parts": 1},
	"帆布": {"cloth": 3},
	"折叠椅": {"scrap": 2, "cloth": 1},
	"手电筒": {"electronics": 1, "glass": 1},
	"木箱板": {"wood": 2},
	"货运托盘": {"wood": 4},
}

## 搜刮点种类。size 是占地和高度，items 是可能搜到的东西。
const CONTAINERS: Dictionary[String, Dictionary] = {
	"crate": {"name": "木箱", "size": Vector3(1.0, 0.8, 1.0),
		"items": ["木板", "木箱板", "货运托盘", "麻绳", "空罐头", "玻璃瓶"]},
	"wreck": {"name": "报废轿车", "size": Vector3(1.8, 1.4, 4.0),
		"items": ["变形的车门", "挡风玻璃", "火花塞", "车载音响", "座椅套", "减震弹簧", "旧电瓶"]},
	"appliance": {"name": "旧家电", "size": Vector3(1.4, 1.7, 0.8),
		"items": ["压缩机", "电路板", "冰箱隔板", "旧电视", "洗衣机滚筒"]},
	"wardrobe": {"name": "旧衣柜", "size": Vector3(1.6, 2.0, 0.7),
		"items": ["旧窗帘", "棉被", "衣柜门", "穿衣镜", "皮夹克", "旧木椅"]},
	"toolbox": {"name": "工具柜", "size": Vector3(1.2, 1.1, 0.6),
		"items": ["扳手", "齿轮", "钢管", "电钻", "一盒螺丝"]},
	"camp": {"name": "废弃帐篷", "size": Vector3(2.4, 1.3, 2.4),
		"items": ["帆布", "折叠椅", "手电筒", "麻绳", "空罐头", "旧木椅"]},
}

const ROLLS := 2
const ROADSIDE_ROLLS := 2


## 从一个搜刮点拿到几件东西。同一个种子结果固定，读档重来不会刷出更好的。
static func search(container: String, loot_seed: int, extra: int) -> Array[String]:
	return _roll(CONTAINERS[container]["items"], loot_seed, ROLLS + extra)


static func roadside(loot_seed: int, extra: int) -> Array[String]:
	return _roll(ITEMS.keys(), loot_seed, ROADSIDE_ROLLS + extra)


## 把一批东西拆成材料合计。
static func dismantle(items: Array[String]) -> Dictionary:
	var total := {}
	for item in items:
		for material: String in ITEMS[item]:
			total[material] = total.get(material, 0) + ITEMS[item][material]
	return total


static func _roll(pool: Array, loot_seed: int, count: int) -> Array[String]:
	var random := RandomNumberGenerator.new()
	random.seed = loot_seed
	var result: Array[String] = []
	for i in count:
		result.append(pool[random.randi_range(0, pool.size() - 1)])
	return result
