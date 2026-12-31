class_name Catalog
extends RefCounted
## 所有材料和改造项目。想加内容、调数值，只改这个文件（外形在 part_models.gd）。
## 编号会写进存档，上线后只增不改。
##
## 每个项目共用的字段：
##   name 名称    note 说明    cost 造价    tech 要先在解锁树上点亮哪个节点，见 Tech    comfort 温馨度
##   also 还要另外点亮的节点    times 造价乘几倍，写了就不看下面两张表
##   car 车辆要几级，见 CAR_LEVELS    flag 要先拿到哪样大件或者图纸，见 FINDS
##   power 供电（正数）或用电（负数）    storage 每种材料的上限    durability 车体耐久
##   machine 是工坊里的机器，配方见 Factory
##   project 是大工程：材料可以分很多次往里投，投满才动工。comps 是另外要的部件，见 Components

const MATERIALS: Dictionary[String, String] = {
	"wood": "木头",
	"stone": "石头",
	"scrap": "废铁",
	"plastic": "塑料",
	"cloth": "布料",
	"glass": "玻璃",
	"electronics": "电子件",
	"parts": "零件",
	"steel": "钢材",
	"herb": "药草",
	"glow_cap": "荧光菌",
}
## 只在一个地方长的，手上没有就不占界面上的格子。
const LOCAL: Array[String] = ["herb", "glow_cap"]

## 节奏快慢调这两张表：下面写的造价都是底数，乘上倍数才是玩家看到的，部件和大件不乘。
## 升到第几级车的倍数，头一个是骨架车；解锁树的倍数见 Tech.PRICES。
const CAR_PRICES: Array[float] = [1, 5, 2, 3, 3, 3, 3]
## 车上的炮台、营地、改造、家具，看要几级车；要先点亮解锁树的机器另算。防御涨得少，免得守不住夜。
const FIT_PRICES: Array[float] = [2, 2, 2, 2, 2.5, 3, 3]
const MACHINE_PRICE := 2.0
## 整张地图上就那么点，机器也做不快的，只乘一半倍数，不然跑遍地图也凑不齐。
const SCARCE: Array[String] = ["glass", "electronics"]

const CELL := 0.5
const BASE_STORAGE := 300
## 只有骨架的车：装得下多少垃圾、多结实、多快。
const FRAME_TRUNK := 30
const FRAME_DURABILITY := 120
const FRAME_SPEED := 9.0
const TOP_SPEED := 12.0

## 车辆等级，从第 1 级骨架车起。不设经验，凑齐材料和大件就能升，材料可以分很多次投。
## body 用哪种车身    rows 车厢里面多长，一格半米    storeys 几层    soak 挨打少受几成    guns 炮台最高能升几级
## cost、comps 升到这一级要什么    flags 还要哪些大件或者图纸，见 FINDS
static var CAR_LEVELS: Array[Dictionary] = _priced_levels([
	{"name": "骨架车", "note": "能开，坐上去四面透风", "body": "taxi", "rows": 5, "storeys": 1, "durability": FRAME_DURABILITY, "guns": 0, "cost": {}},
	{"name": "铁皮小屋", "note": "给骨架装上墙和门，能进去、能住人、能布置", "body": "taxi", "rows": 5, "storeys": 1, "durability": 180, "guns": 2,
		"cost": {"scrap": 44, "wood": 40, "glass": 8, "cloth": 10}},
	{"name": "加固小屋", "note": "车厢加长 1 米，墙里垫上钢筋", "body": "taxi", "rows": 7, "storeys": 1, "durability": 260, "soak": 0.10, "guns": 2,
		"cost": {"steel": 8, "parts": 8, "scrap": 40, "wood": 20}},
	{"name": "面包车", "note": "两米宽，家具能摆两排，多一个炮位", "body": "van", "rows": 8, "storeys": 1, "durability": 340, "soak": 0.18, "guns": 3,
		"cost": {"scrap": 60, "plastic": 26, "glass": 14, "electronics": 6}, "comps": {"tire": 2, "engine": 1}, "flags": ["plan_van"]},
	{"name": "双层面包车", "note": "车顶上再盖一层，有梯子上下", "body": "van", "rows": 10, "storeys": 2, "durability": 420, "soak": 0.26, "guns": 3,
		"cost": {"wood": 60, "scrap": 30, "glass": 16, "cloth": 20}, "flags": ["roof_kit"]},
	{"name": "消防车", "note": "又宽又结实，四个炮位，拉得动最重的东西", "body": "fire", "rows": 10, "storeys": 2, "durability": 600, "soak": 0.34, "guns": 4,
		"cost": {"scrap": 40, "plastic": 40, "glass": 30, "parts": 12, "electronics": 20}, "flags": ["plan_fire", "wreck_fire"]},
	{"name": "移动堡垒", "note": "三层小楼，外面包着防爆钢板", "body": "fire", "rows": 12, "storeys": 3, "durability": 700, "soak": 0.42, "guns": 5,
		"cost": {"wood": 80, "scrap": 40, "glass": 30, "cloth": 30, "electronics": 26}, "flags": ["blast_plate"]},
])

## 只有一份的大件和图纸，拿到以后记在 CarBuild.flags 里。
const FINDS: Dictionary[String, Dictionary] = {
	"plan_van": {"name": "面包车图纸", "where": "在荒野公路的加油站里"},
	"plan_fire": {"name": "消防车图纸", "where": "在烂尾工地的工具棚里"},
	"plan_tesla": {"name": "电弧塔图纸", "where": "在生物研究所的机房里"},
	"roof_kit": {"name": "整套屋架", "where": "在绿谷农场的谷仓里"},
	"wreck_fire": {"name": "消防车壳", "where": "烂尾工地有一辆报废消防车，要电锯"},
	"blast_plate": {"name": "防爆钢板", "where": "在生物研究所的仓库里"},
	"ship_filter": {"name": "船用滤网", "where": "在毒雾沼泽搁浅的货轮里"},
	"mire_nest": {"name": "净化塔的图纸", "where": "在沼泽巢穴的菌母身上"},
}

## 车身。换车身时，家具照原样搬过去；车外的挂件和焊的部件拆下来，全额返还。
## columns 是车厢里面的宽，一格半米，多长看车辆等级
## half 车身半宽    floor 车厢地板高    height 车厢内高    grid 摆放格从哪里开始（车头在 -Z）    cab 驾驶位有多长
const BODIES: Dictionary[String, Dictionary] = {
	"taxi": {"name": "铁皮小屋", "columns": 3, "rows": 5, "paint": 0,
		"half": 0.98, "floor": 0.46, "height": 1.95, "grid": -0.55, "cab": 1.45,
		"power": 2, "tank": 40, "trunk": 40, "slots": ["gun1", "gun2", "nose", "roof1"]},
	"van": {"name": "面包车", "columns": 4, "rows": 8, "paint": 2,
		"half": 1.23, "floor": 0.50, "height": 2.00, "grid": -1.30, "cab": 1.55,
		"power": 5, "tank": 60, "trunk": 60, "slots": ["gun1", "gun2", "gun3", "nose", "roof1", "roof2", "left", "right", "rear"]},
	"fire": {"name": "消防车", "columns": 5, "rows": 10, "paint": 1,
		"half": 1.48, "floor": 0.70, "height": 2.10, "grid": -1.60, "cab": 1.70,
		"power": 8, "tank": 90, "trunk": 100, "slots": ["gun1", "gun2", "gun3", "gun4", "nose", "roof1", "roof2", "left", "right", "rear"]},
}

## 家的等级：达到温馨度就升级。在车里的床上睡一觉，等级越高第二天精神越好，见 GameState.vigor。
const HOME_LEVELS: Array[Dictionary] = [
	{"name": "铁皮壳子", "comfort": 0},
	{"name": "能住人", "comfort": 10},
	{"name": "像个家", "comfort": 30},
	{"name": "温暖的家", "comfort": 60},
	{"name": "废土豪宅", "comfort": 100},
]

## 车体改造，一级一级往上升，不能拆。带 camp 的是车外营地：平时折叠着焊在车身上，停车以后一键展开，见 Camp。
static var TRACKS: Dictionary[String, Dictionary] = _priced_tracks({
	"walls": {"name": "车厢内饰", "levels": [
		{"note": "钉上木板墙", "comfort": 4, "cost": {"wood": 27}},
		{"note": "布艺软包，挂上窗帘", "comfort": 6, "cost": {"cloth": 48}},
		{"note": "车顶挂满彩灯", "comfort": 8, "cost": {"electronics": 20, "glass": 20}},
	]},
	"floor": {"name": "地板", "levels": [
		{"note": "铺木地板", "comfort": 3, "cost": {"wood": 27}},
		{"note": "铺一条长地毯", "comfort": 5, "cost": {"cloth": 48}},
	]},
	"trailer": {"name": "车厢", "levels": [
		{"name": "小拖斗", "note": "挂在车后面的拖斗，多带 30 件", "project": true, "wagons": ["cart"],
			"cost": {"wood": 30, "scrap": 16}, "comps": {"tire": 2}, "car": 3},
		{"name": "生活车厢", "note": "换成能住人的车厢，里面 2×3 米，车顶多 1 个炮位", "where": "绿谷农场有一节旧房车车厢", "wagons": ["cabin"], "cost": {}},
		{"name": "第二节车厢", "note": "再挂一节，又多 2×3 米", "project": true, "wagons": ["cabin", "cabin"],
			"cost": {"wood": 80, "scrap": 80, "plastic": 40, "steel": 10}, "comps": {"tire": 4}, "car": 6},
		{"name": "钢板车厢", "note": "两节都包上钢板，整车耐久 +90", "project": true, "wagons": ["cabin", "cabin"], "durability": 90,
			"cost": {"steel": 30, "parts": 20}, "car": 7},
	]},
	"battery": {"name": "电瓶组", "levels": [
		{"note": "供电 +2", "power": 2, "cost": {"scrap": 9, "electronics": 9}},
		{"note": "供电 +2", "power": 2, "cost": {"scrap": 15, "electronics": 20}, "tech": "circuit"},
		{"note": "供电 +2", "power": 2, "cost": {"parts": 15, "electronics": 28}, "tech": "solar"},
	]},
	"armor": {"name": "装甲", "levels": [
		{"note": "焊上铁皮，耐久 +90", "durability": 90, "cost": {"scrap": 24}},
		{"note": "换成钢板，耐久 +90", "durability": 90, "cost": {"scrap": 24, "steel": 10}, "tech": "furnace"},
		{"note": "加装尖刺护甲，耐久 +90", "durability": 90, "cost": {"scrap": 30, "steel": 22}, "tech": "power"},
	]},
	"engine": {"name": "发动机", "levels": [
		{"note": "开得快一截", "speed": 1.5, "cost": {"scrap": 9, "parts": 9}, "car": 4},
		{"note": "再快一截", "speed": 1.5, "cost": {"parts": 20, "electronics": 8}, "tech": "lathe"},
		{"note": "再快一截", "speed": 1.5, "cost": {"parts": 28, "electronics": 15}, "tech": "circuit"},
	]},
	"suspension": {"name": "越野悬挂", "levels": [
		{"note": "换大轮胎，路上晃动减半", "cost": {"scrap": 15, "parts": 9}, "car": 3},
		{"note": "加减震，路上几乎不晃", "cost": {"scrap": 20, "parts": 20}, "tech": "lathe"},
	]},
	"fence": {"name": "折叠护栏", "camp": true, "levels": [
		{"note": "木栅栏围车一圈，丧尸得先拆它。隔着栏杆能打到外面", "health": 230, "cost": {"wood": 34, "scrap": 14}, "car": 2},
		{"note": "换成钢护栏，再结实一半", "health": 340, "cost": {"steel": 16, "parts": 10}, "car": 3},
		{"note": "换成高钢墙，很难啃动", "health": 720, "project": true, "cost": {"steel": 44, "parts": 26}, "car": 6},
	]},
	"spikes": {"name": "地刺", "camp": true, "levels": [
		{"note": "护栏外铺一圈尖刺，靠过来的丧尸一直掉血，还走不快", "damage": 7.0, "cost": {"scrap": 26, "parts": 5}, "car": 2},
		{"note": "更长更密的钢刺", "damage": 17.0, "cost": {"steel": 16, "parts": 12}, "car": 3},
		{"note": "通上电的钢刺", "damage": 36.0, "project": true, "cost": {"steel": 30, "electronics": 26}, "car": 5},
	]},
	"lift": {"name": "升降架", "camp": true, "levels": [
		{"note": "车尾升起一座高台，站上去丧尸咬不着，枪打得更远更狠", "height": 2.3, "cost": {"scrap": 44, "wood": 20, "parts": 10}, "car": 4},
		{"note": "升得更高，四周焊上钢板，酸液也只伤一半", "height": 3.1, "project": true, "cost": {"scrap": 90, "parts": 30}, "car": 7},
	]},
	"posts": {"name": "落地炮架", "camp": true, "levels": [
		{"note": "营地前角立一座炮架，多 1 个炮位", "cost": {"scrap": 36, "parts": 10}, "car": 3},
		{"note": "后角再立一座，再多 1 个炮位", "project": true, "cost": {"scrap": 70, "parts": 26}, "car": 5},
	]},
	"beacon": {"name": "营地灯", "camp": true, "levels": [
		{"note": "四角亮灯，照亮营地外面，炮台射程 +6 米", "range": 6.0, "cost": {"scrap": 14, "glass": 14, "electronics": 8}, "car": 4},
	]},
	"campfire": {"name": "篝火", "camp": true, "levels": [
		{"note": "车门边生一堆火，站在旁边慢慢回血", "heal": 2.0, "comfort": 5, "cost": {"wood": 24, "scrap": 8}, "tech": "fire_pit"},
		{"note": "支上锅，搬两把椅子，回血更快", "heal": 4.0, "comfort": 5, "cost": {"wood": 40, "scrap": 24, "cloth": 16}, "tech": "kitchen"},
	]},
	"sawmill": {"name": "锯木架", "camp": true, "levels": [
		{"note": "停车展开营地，自己放倒车边 50 米里的树，木头直接进料堆", "power": -1, "times": 1.0,
			"cost": {"steel": 10, "parts": 12, "scrap": 60}, "car": 4, "tech": "power", "also": "lathe"},
	]},
	"drill": {"name": "钻机", "camp": true, "levels": [
		{"note": "停车展开营地，自己敲车边 50 米里的矿，每块烧 1 份燃油", "power": -1, "times": 1.0,
			"cost": {"steel": 16, "parts": 18, "electronics": 6}, "car": 4, "tech": "power", "also": "lathe"},
	]},
})

## 挂在车后面的车厢。坐标以车轴下面的地面为原点，前面是 -Z：
## half 半宽    front、back 车厢前后沿    height 多高    hook 拖杆的钩子在前面多远    tail 后面给下一节留的钩子
## columns、rows 能住人的才有，意思和车身一样    grid 摆放格从哪里开始    trunk 多带几件
const WAGONS: Dictionary[String, Dictionary] = {
	"cart": {"name": "小拖斗", "note": "没有顶，只装货，多带 30 件", "half": 1.05, "front": -1.00, "back": 1.07, "height": 1.10,
		"hook": 1.91, "tail": 1.30, "trunk": 30},
	"cabin": {"name": "生活车厢", "note": "能进去住，和车里一样摆东西，也多带 30 件", "half": 1.16, "front": -1.60, "back": 1.60, "height": 2.65,
		"hook": 2.71, "tail": 2.00, "trunk": 30, "columns": 4, "rows": 6, "floor": 0.50, "room": 2.00, "grid": -1.50},
}
## 每挂一节，最高车速降几成。
const WAGON_DRAG := 0.1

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

## 墙纸和地板的花色，随时免费换。第 0 种跟着内饰等级走。
## color 主色    second 墙裙、条纹或地板缝的颜色    pattern 花样，见 Car
const WALLPAPERS: Array[Dictionary] = [
	{"name": "原样"},
	{"name": "原木", "color": Color(0.66, 0.47, 0.29), "second": Color(0.45, 0.30, 0.18), "pattern": "planks"},
	{"name": "奶油条纹", "color": Color(0.88, 0.82, 0.70), "second": Color(0.78, 0.55, 0.42), "pattern": "stripes"},
	{"name": "薄荷绿", "color": Color(0.62, 0.76, 0.66), "second": Color(0.88, 0.86, 0.76), "pattern": "panels"},
	{"name": "天空蓝", "color": Color(0.56, 0.70, 0.80), "second": Color(0.90, 0.90, 0.86), "pattern": "stripes"},
	{"name": "樱花粉", "color": Color(0.88, 0.70, 0.70), "second": Color(0.95, 0.90, 0.86), "pattern": "dots"},
	{"name": "复古红砖", "color": Color(0.60, 0.34, 0.26), "second": Color(0.78, 0.68, 0.56), "pattern": "bricks"},
	{"name": "深夜蓝", "color": Color(0.20, 0.25, 0.38), "second": Color(0.80, 0.68, 0.36), "pattern": "dots"},
	{"name": "工业铁皮", "color": Color(0.46, 0.49, 0.51), "second": Color(0.32, 0.34, 0.36), "pattern": "panels"},
]
const FLOORINGS: Array[Dictionary] = [
	{"name": "原样"},
	{"name": "浅木地板", "color": Color(0.70, 0.52, 0.33), "second": Color(0.52, 0.36, 0.22), "pattern": "planks"},
	{"name": "深木地板", "color": Color(0.36, 0.24, 0.16), "second": Color(0.24, 0.15, 0.10), "pattern": "planks"},
	{"name": "黑白格", "color": Color(0.86, 0.85, 0.82), "second": Color(0.18, 0.18, 0.19), "pattern": "checks"},
	{"name": "蓝白格", "color": Color(0.84, 0.86, 0.84), "second": Color(0.32, 0.46, 0.60), "pattern": "checks"},
	{"name": "灰地毯", "color": Color(0.46, 0.45, 0.44), "second": Color(0.40, 0.39, 0.38), "pattern": "plain"},
	{"name": "红地毯", "color": Color(0.58, 0.22, 0.19), "second": Color(0.70, 0.54, 0.28), "pattern": "plain"},
	{"name": "花纹铁板", "color": Color(0.40, 0.42, 0.44), "second": Color(0.54, 0.56, 0.58), "pattern": "checks"},
]

## 车外挂载位。加长车厢后才有 roof3、roof4。
const SLOTS: Dictionary[String, String] = {
	"gun1": "车顶前", "gun2": "车顶后", "gun3": "车身左侧", "gun4": "车身右侧", "gun5": "车厢顶", "post1": "营地前角", "post2": "营地后角",
	"nose": "车头", "roof1": "车顶", "roof2": "车顶", "roof3": "车顶", "roof4": "车顶",
	"left": "左侧", "right": "右侧", "rear": "车尾",
}

## 炮台升一级，伤害变成一级的几倍。
const GUN_POWER: Array[float] = [1.0, 1.5, 2.2, 3.1, 4.3]
## 从某一级升到下一级，花造价的几倍。
const GUN_COSTS: Array[float] = [0.8, 1.4, 2.0, 2.8]

## 车外挂件。fits 是能装的位置，对应 SLOTS 的编号去掉数字。
## 带 gun 的是炮台，自动开火，也能自己上去打：damage 每发伤害    seconds 隔几秒打一次    range 打多远
##     ammo 每次用多少弹药    shots 一次几发    blast 炸开多大一圈    chain 电能跳几只    push 打退多远
static var MOUNTS: Dictionary[String, Dictionary] = _priced_all({
	"turret": {"name": "机枪塔", "note": "射得快、打得远，最好养。车上第一座还能换上你自己做的枪", "fits": ["gun", "post"],
		"gun": {"damage": 9.0, "seconds": 0.24, "range": 21.0, "ammo": 0.13, "push": 0.6}, "cost": {"scrap": 24, "parts": 6}, "car": 2},
	"scatter": {"name": "霰弹炮", "note": "近处一喷一大片，还能把丧尸轰退", "fits": ["gun", "post"],
		"gun": {"damage": 11.0, "seconds": 1.0, "range": 12.0, "ammo": 0.55, "shots": 7, "push": 5.0}, "cost": {"scrap": 34, "wood": 10, "parts": 10}, "car": 3},
	"flamer": {"name": "喷火塔", "note": "烧成一片，护甲挡不住火", "fits": ["gun", "post"],
		"gun": {"damage": 4.5, "seconds": 0.12, "range": 8.5, "ammo": 0.08, "blast": 1.7}, "cost": {"scrap": 30, "plastic": 16, "parts": 12}, "car": 4},
	"mortar": {"name": "榴弹炮", "note": "打得最远，落地炸一圈，适合打成堆的", "fits": ["gun", "post"],
		"gun": {"damage": 62.0, "seconds": 2.6, "range": 30.0, "ammo": 1.4, "blast": 3.0, "push": 3.0}, "cost": {"scrap": 46, "parts": 20}, "car": 4},
	"tesla": {"name": "电弧塔", "note": "不用弹药，电流在丧尸之间跳，电到就麻", "fits": ["gun", "post"],
		"gun": {"damage": 24.0, "seconds": 1.1, "range": 13.0, "ammo": 0.0, "chain": 4}, "power": -2, "cost": {"scrap": 36, "glass": 14, "electronics": 26}, "car": 5, "flag": "plan_tesla"},
	"roof_box": {"name": "储物箱", "note": "每种材料上限 +40", "fits": ["roof", "left", "right", "rear"],
		"storage": 40, "cost": {"scrap": 10, "plastic": 8}, "car": 2},
	"solar": {"name": "太阳能板", "note": "供电 +3", "fits": ["roof"],
		"power": 3, "cost": {"scrap": 8, "glass": 16, "electronics": 13}, "car": 5},
	"wind": {"name": "小风车", "note": "供电 +2", "fits": ["roof", "rear"],
		"power": 2, "cost": {"scrap": 8, "plastic": 10, "parts": 6}, "car": 4},
	"antenna": {"name": "天线", "note": "地图上看得见附近还没去过的地方", "fits": ["roof", "rear"],
		"power": -1, "cost": {"scrap": 8, "plastic": 4, "electronics": 9}, "car": 4},
	"purifier": {"name": "净化塔", "note": "停着车，周围四十五米没有毒雾", "fits": ["roof"], "times": 1.0,
		"power": -2, "cost": {"steel": 10, "electronics": 8, "glow_cap": 12}, "car": 5, "flag": "mire_nest"},
	"lights": {"name": "探照灯", "note": "照亮前路，温馨度 +2", "fits": ["nose"],
		"power": -1, "comfort": 2, "cost": {"glass": 8, "electronics": 6}, "car": 3},
	"ram": {"name": "防撞刺", "note": "耐久 +30", "fits": ["nose"],
		"durability": 30, "cost": {"scrap": 26, "parts": 5}, "car": 3},
	"awning": {"name": "遮阳棚", "note": "停车时的小院子，温馨度 +5", "fits": ["left", "right"],
		"comfort": 5, "cost": {"wood": 6, "cloth": 21}, "car": 2},
	"barrel": {"name": "雨水桶", "note": "温馨度 +3", "fits": ["left", "right", "rear"],
		"comfort": 3, "cost": {"plastic": 10, "wood": 8}, "car": 2},
	"spare": {"name": "备胎", "note": "耐久 +15", "fits": ["rear"],
		"durability": 15, "cost": {"cloth": 6, "parts": 5}, "car": 4},
})

## 车里能摆的东西，占多大地方由外形决定。
## on 怎么放，见 Placement，默认放地上    top 台面多高，上面能摆小东西    decor 算装饰，单独一页
## use 走到跟前能做什么：sit 坐    lie 躺    lamp 开关灯    music 放音乐    eat 吃东西    play 玩    pet 摸
##     factory 打开工坊    forge 合成武器    storage 打开储物箱
static var FACILITIES: Dictionary[String, Dictionary] = _priced_all({
	"bed": {"name": "床", "use": "lie", "note": "温馨度 +8",
		"comfort": 8, "cost": {"wood": 21, "cloth": 21}},
	"sofa": {"name": "沙发", "use": "sit", "note": "温馨度 +5",
		"comfort": 5, "cost": {"wood": 10, "cloth": 18}},
	"table": {"name": "小餐桌", "top": 0.725, "note": "温馨度 +3",
		"comfort": 3, "cost": {"wood": 13}},
	"bookshelf": {"name": "书架", "top": 1.50, "note": "温馨度 +3",
		"comfort": 3, "cost": {"wood": 18}},
	"stove": {"name": "暖炉", "use": "lamp", "note": "温馨度 +4",
		"comfort": 4, "cost": {"scrap": 22}},
	"lamp": {"name": "落地灯", "use": "lamp", "note": "温馨度 +3",
		"comfort": 3, "power": -1, "cost": {"glass": 6, "plastic": 4, "electronics": 4}},
	"glow_lamp": {"name": "荧光灯", "use": "lamp", "note": "一罐活的荧光菌，不用电", "times": 1.0,
		"comfort": 3, "cost": {"glow_cap": 3, "glass": 2}},
	"kitchen": {"name": "小厨房", "use": "eat", "note": "温馨度 +6",
		"comfort": 6, "power": -1, "cost": {"scrap": 21, "glass": 8, "parts": 8}, "tech": "kitchen"},
	"fridge": {"name": "冰箱", "top": 1.40, "use": "eat", "note": "温馨度 +5",
		"comfort": 5, "power": -1, "cost": {"scrap": 12, "plastic": 14, "electronics": 9, "parts": 6}, "tech": "kitchen"},
	"water": {"name": "净水器", "note": "温馨度 +4",
		"comfort": 4, "power": -1, "cost": {"glass": 10, "plastic": 10, "parts": 6}, "tech": "kitchen"},
	"filter": {"name": "空气过滤器", "note": "毒雾进不来，待着还能退感染、补满面罩的罐子", "times": 1.0,
		"power": -1, "cost": {"steel": 6, "plastic": 20}, "flag": "ship_filter"},
	"planter": {"name": "种植箱", "note": "温馨度 +6",
		"comfort": 6, "power": -1, "cost": {"wood": 18, "cloth": 5, "glass": 16}, "tech": "solar"},
	"grinder": {"name": "分解机", "use": "factory", "note": "把后备箱里的垃圾分解成材料", "machine": true,
		"cost": {"scrap": 6}, "tech": "grinder"},
	"furnace": {"name": "熔炉", "use": "factory", "note": "废铁加木头，炼成钢材", "machine": true,
		"cost": {"stone": 20, "scrap": 10}, "tech": "furnace"},
	"lathe": {"name": "零件车床", "use": "factory", "note": "废铁加塑料，车出零件", "machine": true,
		"cost": {"scrap": 18, "wood": 8, "plastic": 6}, "tech": "lathe"},
	"circuit": {"name": "电子台", "use": "factory", "note": "塑料、玻璃、零件做成电子件", "machine": true,
		"cost": {"scrap": 14, "plastic": 14, "parts": 10}, "tech": "circuit"},
	"press": {"name": "弹药机", "use": "factory", "note": "废铁和零件压成弹药", "machine": true,
		"power": -1, "cost": {"scrap": 24, "parts": 12}, "tech": "lathe"},
	"refinery": {"name": "炼油炉", "use": "factory", "note": "塑料和木头炼成燃油", "machine": true,
		"power": -1, "cost": {"scrap": 28, "glass": 12, "parts": 14}, "tech": "refinery"},
	"lab": {"name": "制药台", "use": "factory", "note": "布料和玻璃做成急救包", "machine": true,
		"power": -1, "cost": {"glass": 20, "plastic": 16, "electronics": 12}, "tech": "lab"},
	"drone": {"name": "拾荒无人机", "use": "factory", "note": "停车时自动飞出去，把附近的东西捡回后备箱", "machine": true,
		"power": -1, "cost": {"plastic": 30, "parts": 24, "electronics": 24}, "tech": "drone"},
	"locker": {"name": "储物柜", "top": 1.60, "use": "storage", "note": "每种材料上限 +40",
		"storage": 40, "cost": {"scrap": 10, "wood": 10}},
	"workbench": {"name": "工作台", "use": "forge", "note": "每次搜刮多拆出 1 件东西",
		"salvage": 1, "power": -1, "cost": {"scrap": 16, "wood": 16, "parts": 10}, "tech": "crowbar"},
	"ammo": {"name": "弹药架", "top": 1.10, "note": "机枪塔和队友开火更快",
		"cost": {"scrap": 16, "parts": 3}},
	# 下面这些便宜又好看，想怎么摆就怎么摆。
	"chair": {"name": "椅子", "use": "sit", "note": "坐下歇会儿",
		"comfort": 1, "cost": {"wood": 6}},
	"armchair": {"name": "单人沙发", "use": "sit", "note": "窝进去就不想起来",
		"comfort": 2, "cost": {"wood": 6, "cloth": 10}},
	"beanbag": {"name": "懒人沙发", "use": "sit", "note": "一屁股陷进去",
		"comfort": 1, "cost": {"cloth": 10}},
	"desk": {"name": "书桌", "top": 0.745, "note": "台面上能摆小东西",
		"comfort": 2, "cost": {"wood": 14}},
	"coffee_table": {"name": "茶几", "top": 0.38, "note": "矮矮的，配沙发正好",
		"comfort": 1, "cost": {"wood": 8}},
	"dresser": {"name": "斗柜", "top": 0.80, "use": "storage", "note": "台面上能摆小东西",
		"comfort": 2, "cost": {"wood": 14, "scrap": 2}},
	"tv": {"name": "电视", "use": "lamp", "note": "有电的时候能看雪花",
		"comfort": 2, "cost": {"wood": 6, "glass": 4, "electronics": 4}},
	"toilet": {"name": "马桶", "use": "sit", "note": "终于有自己的厕所了",
		"comfort": 1, "cost": {"scrap": 4, "glass": 4}},
	"bathtub": {"name": "浴缸", "use": "sit", "note": "泡个澡，忘掉外面",
		"comfort": 3, "cost": {"scrap": 14, "plastic": 6}},
	"screen": {"name": "屏风", "decor": true, "note": "把车厢隔成两间",
		"comfort": 1, "cost": {"wood": 6, "cloth": 6}},
	"aquarium": {"name": "鱼缸", "decor": true, "use": "lamp", "note": "两条活下来的金鱼",
		"comfort": 2, "cost": {"glass": 12, "scrap": 4}},
	"big_plant": {"name": "大绿植", "decor": true, "note": "叶子快顶到车顶了",
		"comfort": 1, "cost": {"wood": 4, "plastic": 4}},
	"cat_bed": {"name": "猫窝", "decor": true, "use": "pet", "note": "里面住着一只橘猫",
		"comfort": 2, "cost": {"cloth": 8, "wood": 4}},
	"poster": {"name": "海报", "decor": true, "on": "wall", "note": "末日前的电影",
		"comfort": 1, "cost": {"cloth": 3}},
	"painting": {"name": "挂画", "decor": true, "on": "wall", "note": "远山和太阳",
		"comfort": 1, "cost": {"wood": 4, "cloth": 3}},
	"photos": {"name": "照片墙", "decor": true, "on": "wall", "note": "一路上认识的人",
		"comfort": 1, "cost": {"wood": 3, "glass": 2}},
	# 据点的人送的纪念品：只能办完事得到，不藏在物件里，也不能造。
	"boy_drawing": {"name": "少年的画", "decor": true, "on": "wall", "note": "收费站的少年画的", "comfort": 2, "found": true, "gift": true},
	"boss_keys": {"name": "头目的车钥匙", "decor": true, "on": "wall", "note": "每一把都是一辆车", "comfort": 2, "found": true, "gift": true},
	"lin_cushion": {"name": "林婶的坐垫", "decor": true, "on": "small", "note": "旧衣服拼的，坐着软和", "comfort": 2, "found": true, "gift": true},
	"clock": {"name": "挂钟", "decor": true, "on": "wall", "note": "还走得准",
		"comfort": 1, "cost": {"wood": 3, "parts": 1}},
	"mirror": {"name": "镜子", "decor": true, "on": "wall", "note": "车厢看着更大",
		"comfort": 1, "cost": {"glass": 8, "wood": 2}},
	"shelf": {"name": "墙架", "decor": true, "on": "wall", "top": 0.03, "note": "上面能摆小东西",
		"comfort": 1, "cost": {"wood": 5}},
	"wall_lamp": {"name": "壁灯", "decor": true, "on": "wall", "use": "lamp", "note": "暖黄色的小灯",
		"comfort": 1, "cost": {"glass": 3, "electronics": 1}},
	"guitar": {"name": "吉他", "decor": true, "on": "wall", "use": "music", "note": "少一根弦",
		"comfort": 1, "cost": {"wood": 6}},
	"dartboard": {"name": "飞镖盘", "decor": true, "on": "wall", "use": "play", "note": "闲着没事扔两镖",
		"comfort": 1, "cost": {"wood": 4, "scrap": 1}},
	"curtain": {"name": "窗帘", "decor": true, "on": "wall", "note": "挂在哪儿都行",
		"comfort": 1, "cost": {"cloth": 6}},
	"bunting": {"name": "彩旗", "decor": true, "on": "wall", "note": "像过节一样",
		"comfort": 1, "cost": {"cloth": 4}},
	"star_lights": {"name": "星星灯", "decor": true, "on": "wall", "use": "lamp", "note": "一串会亮的小星星",
		"comfort": 1, "cost": {"glass": 4, "electronics": 1}},
	"pendant": {"name": "吊灯", "decor": true, "on": "ceiling", "use": "lamp", "note": "照亮整个车厢",
		"comfort": 2, "cost": {"glass": 5, "electronics": 2}},
	"lantern": {"name": "纸灯笼", "decor": true, "on": "ceiling", "use": "lamp", "note": "红彤彤的",
		"comfort": 1, "cost": {"cloth": 4, "wood": 2}},
	"hanging_plant": {"name": "吊兰", "decor": true, "on": "ceiling", "note": "垂下来一大把",
		"comfort": 1, "cost": {"plastic": 3, "wood": 3}},
	"chime": {"name": "风铃", "decor": true, "on": "ceiling", "note": "开车时叮当响",
		"comfort": 1, "cost": {"scrap": 3, "glass": 2}},
	"round_rug": {"name": "圆地毯", "decor": true, "on": "rug", "note": "踩上去软软的",
		"comfort": 1, "cost": {"cloth": 8}},
	"long_rug": {"name": "长地毯", "decor": true, "on": "rug", "note": "铺在过道上",
		"comfort": 1, "cost": {"cloth": 10}},
	"bear_rug": {"name": "熊皮地毯", "decor": true, "on": "rug", "note": "假的，但很威风",
		"comfort": 2, "cost": {"cloth": 14}},
	"potted": {"name": "小盆栽", "decor": true, "on": "small", "note": "桌上添点绿",
		"comfort": 1, "cost": {"plastic": 2, "wood": 1}},
	"candle": {"name": "蜡烛", "decor": true, "on": "small", "use": "lamp", "note": "晚上点一根",
		"comfort": 1, "cost": {"cloth": 2, "glass": 1}},
	"books": {"name": "一摞书", "decor": true, "on": "small", "note": "都是捡来的",
		"comfort": 1, "cost": {"wood": 3}},
	"radio": {"name": "收音机", "decor": true, "on": "small", "use": "music", "note": "偶尔能收到一点声音",
		"comfort": 1, "cost": {"plastic": 3, "electronics": 2}},
	"tea": {"name": "茶具", "decor": true, "on": "small", "note": "一壶两杯",
		"comfort": 1, "cost": {"glass": 4}},
	"desk_lamp": {"name": "台灯", "decor": true, "on": "small", "use": "lamp", "note": "适合摆在书桌上",
		"comfort": 1, "cost": {"scrap": 2, "electronics": 1}},
	"vase": {"name": "花瓶", "decor": true, "on": "small", "note": "野花也很好看",
		"comfort": 1, "cost": {"glass": 4}},
	# 以下是装饰：造不出来，只能在废土上捡到。
	"bear": {"name": "旧毛绒熊", "on": "small", "use": "pet", "note": "捡来的，温馨度 +4", "comfort": 4, "found": true},
	"record": {"name": "唱片机", "use": "music", "note": "捡来的，温馨度 +4", "comfort": 4, "found": true},
	"cactus": {"name": "仙人掌", "on": "small", "note": "捡来的，温馨度 +4", "comfort": 4, "found": true},
	"globe": {"name": "地球仪", "on": "small", "note": "捡来的，温馨度 +4", "comfort": 4, "found": true},
	"arcade": {"name": "街机", "use": "play", "note": "捡来的，温馨度 +6", "comfort": 6, "found": true},
	"neon": {"name": "霓虹招牌", "use": "lamp", "note": "捡来的，温馨度 +6", "comfort": 6, "found": true},
	# 据点派的活给的，每样只有一件，见 Jobs。
	"boy_drawing": {"name": "少年画的画", "on": "wall", "note": "收费站的少年画的，上面有你的车", "comfort": 2, "found": true, "gift": true},
	"lin_cushion": {"name": "林婶的坐垫", "on": "small", "note": "一针一针缝的，塞得很厚", "comfort": 2, "found": true, "gift": true},
	"boss_keys": {"name": "一串车钥匙", "on": "wall", "note": "收费站头目腰上那串，哪把都没用了", "comfort": 2, "found": true, "gift": true},
})


## 造价乘上几倍，部件不乘。
static func priced(info: Dictionary, times: float) -> Dictionary:
	var result := info.duplicate()
	if info.has("cost"):
		result["cost"] = {}
		for material: String in info["cost"]:
			result["cost"][material] = ceili(info["cost"][material] * (maxf(1.0, times * 0.5) if material in SCARCE else times))
	return result


static func _fit_price(info: Dictionary) -> float:
	if info.has("times"):
		return info["times"]
	return MACHINE_PRICE if info.has("tech") else FIT_PRICES[int(info.get("car", 1)) - 1]


static func _priced_all(all: Dictionary) -> Dictionary[String, Dictionary]:
	var result: Dictionary[String, Dictionary] = {}
	for id: String in all:
		result[id] = priced(all[id], _fit_price(all[id]))
	return result


static func _priced_tracks(all: Dictionary) -> Dictionary[String, Dictionary]:
	var result: Dictionary[String, Dictionary] = {}
	for id: String in all:
		result[id] = all[id].duplicate()
		result[id]["levels"] = all[id]["levels"].map(func(info: Dictionary) -> Dictionary: return priced(info, _fit_price(info)))
	return result


static func _priced_levels(all: Array) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for i in all.size():
		result.append(priced(all[i], CAR_PRICES[i]))
	return result


## 车厢从前壁到后壁的 Z 范围。
static func inner_span(body: String, rows: int) -> Vector2:
	var info := BODIES[body]
	return Vector2(info["grid"] - info["cab"], info["grid"] + rows * CELL + 0.1)


## 车厢的外框，坐标见 WAGONS。
static func wagon_box(id: String) -> AABB:
	var info := WAGONS[id]
	return AABB(Vector3(-info["half"], 0.25, info["front"]), Vector3(info["half"] * 2.0, info["height"] - 0.25, info["back"] - info["front"]))


## 楼上比底层少一个驾驶位，前面只留一小截放梯子。
const LANDING := 1.0


## 相邻两层的地板相差多高。
static func storey_step(body: String) -> float:
	return BODIES[body]["height"] + 0.16


## 车身外壳：下半截、上半截，加盖的每一层再多一个方块。外形、碰撞和焊接都以它们为准。
static func body_boxes(body: String, rows: int, storeys := 1) -> Array[AABB]:
	var result := _ground_boxes(body, rows)
	var info := BODIES[body]
	var half: float = info["half"]
	var front: float = info["grid"] - LANDING - 0.15
	for i in range(1, storeys):
		var low := result[-1].end.y
		result.append(AABB(Vector3(-half, low, front), Vector3(half * 2, storey_step(body), inner_span(body, rows).y + 0.4 - front)))
	return result


static func _ground_boxes(body: String, rows: int) -> Array[AABB]:
	var info := BODIES[body]
	var span := inner_span(body, rows)
	var front := span.x - 0.2
	var back := span.y + 0.4
	var half: float = info["half"]
	var top: float = info["floor"] + info["height"] + 0.10
	if body == "taxi":
		# 前面是出租车头，后面整个是小屋。
		return [AABB(Vector3(-half + 0.06, 0.30, front - 0.75), Vector3(half * 2 - 0.12, 0.62, back - front + 0.75)),
			AABB(Vector3(-half, 0.92, front), Vector3(half * 2, top - 0.92, back - front))]
	var waist: float = info["floor"] + 1.15
	return [AABB(Vector3(-half, 0.45, front), Vector3(half * 2, waist - 0.45, back - front)),
		AABB(Vector3(-half + 0.05, waist, front + 0.45), Vector3(half * 2 - 0.1, top - waist, back - front - 0.5))]


static func slot_kind(slot: String) -> String:
	return slot.rstrip("0123456789")


static func is_gun(id: String) -> bool:
	return MOUNTS[id].has("gun")


static func is_camp(track: String) -> bool:
	return TRACKS[track].get("camp", false)


static func is_machine(id: String) -> bool:
	return FACILITIES[id].get("machine", false)


static func is_found_item(id: String) -> bool:
	return FACILITIES[id].get("found", false)


## 装饰单独一页：捡来的和做出来的摆设都在里面。
static func is_decor(id: String) -> bool:
	return is_found_item(id) or FACILITIES[id].get("decor", false)


## 东西自身坐标里的外框。
static func bounds(id: String) -> AABB:
	return PartModels.bounds(id)


## 例如“钢铁 4、木头 8”。部件写在材料后面。
static func describe(amounts: Dictionary) -> String:
	var texts: Array[String] = []
	for material in MATERIALS:
		if amounts.get(material, 0) > 0:
			texts.append("%s %d" % [MATERIALS[material], amounts[material]])
	for id: String in amounts:
		if Components.ALL.has(id) and amounts[id] > 0:
			texts.append("%s %d 件" % [Components.ALL[id]["name"], amounts[id]])
	return "、".join(texts)
