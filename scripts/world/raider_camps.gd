class_name RaiderCamps
extends Staging
## 掠夺者的营地。每座有两套摆设：他们占着时一套，清掉、有人住进来以后换一套，见 ZonePlan.Outfit。
## 人站哪儿、躲哪儿也写在这里，打法归玩法管。放在每一格最后，用自己的骰子，前面那些东西的编号不变。
## 改了位置要重画底图，见 tools/bake_ground.gd。

## 哪一格、营地原点离格子中心的 x、z、占地（从原点算）、换成据点的旗子。原点在马路中线上，x 往东，z 往南。
const ALL: Dictionary[String, Dictionary] = {
	"toll": {"cell": Vector2i(5, 5), "at": Vector2(0, 1), "space": Rect2(-31.0, -13.5, 24.5, 27.5), "home": "toll_home",
		"points": {
			# x、离地多高、z、脸朝哪边（0 朝南，90 朝东，180 朝北，-90 朝西）
			"guard": [[-10.4, 4.0, -9.6, 90], [-6.3, 0.0, -5.4, 90], [-6.3, 0.0, 5.0, 90]],
			"boss": [[-23.4, 0.0, -1.0, 90]],
			"bow": [[-10.4, 4.0, -9.6, 90], [-16.6, 0.0, 8.4, 90]],
			# 掩体：蹲在这里，朝着的方向有东西挡着。
			"cover": [[-10.4, 0.0, -3.9, 90], [-10.4, 0.0, 4.6, 90], [-14.4, 0.0, -4.2, 90], [-15.6, 0.0, 5.6, 90], [-19.0, 0.0, -5.6, 90],
				[-20.6, 0.0, 3.2, 90], [-22.8, 0.0, 6.8, 90], [-24.6, 0.0, -5.0, 90], [-12.4, 0.0, 10.4, 0]],
			# 绕侧面：营地外头和里头各两处。
			"flank": [[-8.6, 0.0, -14.6, 0], [-8.6, 0.0, 15.0, 180], [-27.4, 0.0, -8.6, 90], [-27.0, 0.0, 10.4, 90]],
			"gap": [[-25.4, 0.0, -14.4, 0], [-31.4, 0.0, 9.4, 90]],
			"gate": [[-7.0, 0.0, 0.0, 90]],
			"cage": [[-18.2, 0.0, -10.4, 0]],
			"loot": [[-26.8, 0.0, 2.6, 90]],
			"fee": [[1.4, 0.0, 6.4, -90]],
			"resident": [[-10.8, 0.0, 7.6, 90], [-17.0, 0.0, 3.0, 180], [-22.6, 0.0, -8.4, 0]],
			"wander": [[-44.0, 0.0, -14.0, 0], [-40.0, 0.0, -30.0, 0], [28.0, 0.0, 32.0, 0], [22.0, 0.0, -44.0, 0], [-22.0, 0.0, 46.0, 0], [-34.0, 0.0, 47.0, 0]],
		}},
	# 占矿的营地。原点是矿坑正中，离地多高是台阶的高度，见 Yard；摆设在 YardSights。
	"yard": {"cell": Vector2i(8, 6), "at": Vector2(0, -39), "home": "yard_home",
		"points": {
			"shield": [[-13.0, 0.0, 4.6, 180], [-4.6, 0.0, 2.6, -90]],
			"guard": [[-16.4, 3.9, -22.4, 180], [18.0, 2.6, -4.4, -90]],
			"bow": [[1.0, 5.2, 23.2, 180]],
			"boss": [[1.8, 0.0, -4.6, 0]],
			"cover": [[-7.0, 0.0, -2.6, -90], [-6.4, 0.0, 7.0, -90], [-11.0, 0.0, 11.4, 180], [4.6, 0.0, -5.6, -90], [9.6, 0.0, -3.4, -90], [1.0, 0.0, 11.4, 180],
				[-7.2, 2.6, 17.4, 90], [2.4, 2.6, 17.4, -90], [18.0, 2.6, -6.6, -90], [-2.0, 5.2, 24.4, 180], [-6.0, 2.6, -12.4, 0]],
			"flank": [[32.6, 7.6, 6.0, -90], [-22.0, 2.6, 6.0, 90], [3.0, 0.0, 12.4, 180], [-14.0, 3.9, -27.0, 180]],
			# 斜梯最上头，坡道最底下。
			"gap": [[31.4, 7.8, 9.4, -90], [-14.0, 0.0, 2.6, 0]],
			"gate": [[-14.0, 3.9, -25.0, 180]],
			"cage": [[9.0, 2.6, -12.0, 0]],
			"loot": [[8.8, 0.0, 11.4, 90]],
			"resident": [[-3.0, 0.0, 6.0, 180], [18.0, 2.6, 6.0, -90], [5.4, 0.0, -4.6, 0]],
			# 高低问 World.height。
			"wander": [[-46.0, 0.0, -30.0, 0], [-50.0, 0.0, 6.0, 0], [-41.0, 0.0, 36.0, 0], [4.0, 0.0, 56.0, 0], [48.0, 0.0, 52.0, 0], [8.0, 0.0, -34.0, 0]],
			# 机关：钻机、坑边的柴油机、吊臂、砍绳子的地方、矿石斗砸下来的地方。
			"rig": [[4.4, 0.0, 1.0, 180]],
			"diesel": [[-2.6, 2.6, 17.8, 0]],
			"crane": [[2.0, 5.2, -10.9, -90]],
			"rope": [[2.0, 5.2, -13.0, 0]],
			"bucket": [[2.0, 0.0, -7.8, 0]],
		}},
	# 木料堆。原点在路南边的空地正中，南边是滚木的坡，见 Timber；摆设在 TimberSights。
	"timber": {"cell": Vector2i(4, 1), "at": Vector2(6, 19), "home": "timber_home",
		"points": {
			# 七个人全躲在木料垛后面，脸朝火堆。
			"guard": [[-3.4, 0.0, 7.7, 180], [3.4, 0.0, 7.7, 180], [-7.0, 0.0, 7.7, 180]],
			"bow": [[-16.0, 0.0, 5.2, 180], [17.6, 0.0, 5.2, 180], [7.0, 0.0, 7.7, 180]],
			"boss": [[14.8, 0.0, 5.2, 180]],
			"cover": [[-5.2, 0.0, 1.0, 0], [5.4, 0.0, 0.4, 0], [-5.0, 0.0, -9.6, 0], [5.0, 0.0, -10.2, 0], [15.6, 0.0, -9.6, 0],
				[-5.2, 0.0, 7.8, 180], [5.2, 0.0, 7.8, 180], [-5.2, 6.0, 30.0, 180], [5.2, 6.0, 30.0, 180]],
			"flank": [[-15.4, 6.0, 29.0, 180], [15.4, 6.0, 29.0, 180], [-20.0, 0.0, 6.0, 90]],
			# 从马路进来的口子，从后山绕上来的口子。
			"gap": [[0.0, 0.0, -14.0, 0], [-13.8, 6.0, 31.0, 180]],
			"gate": [[0.0, 0.0, -12.6, 180]],
			"cage": [[15.6, 0.0, -3.4, 0]],
			"loot": [[4.0, 0.0, -3.4, 180]],
			"resident": [[11.4, 0.0, 2.4, -90], [-13.2, 0.0, 1.0, 0], [6.4, 0.0, -4.4, 180]],
			"wander": [[-40.0, 0.0, -6.0, 0], [-38.0, 0.0, 36.0, 0], [38.0, 0.0, 34.0, 0], [30.0, 0.0, -40.0, 0], [-10.0, 0.0, -44.0, 0], [8.0, 0.0, -62.0, 0]],
			"fire": [[0.0, 0.0, -2.4, 0]],
			"trap": [[-2.2, 0.0, 2.6, 0], [2.4, 0.0, 3.0, 40], [-9.4, 0.0, -0.6, 20], [9.8, 0.0, -1.6, 70], [-13.4, 0.0, -9.6, 0], [1.2, 0.0, -7.4, 30]],
			# 滚木：垛子、砍绳子的地方、滚到哪儿停。
			"roll": [[-10.4, 6.0, 28.0, 180], [0.0, 6.0, 28.0, 180], [10.4, 6.0, 28.0, 180]],
			"rope": [[-10.4, 6.0, 31.0, 180], [0.0, 6.0, 31.0, 180], [10.4, 6.0, 31.0, 180]],
			"stop": [[-10.4, 0.0, -9.0, 180], [0.0, 0.0, -9.0, 180], [10.4, 0.0, -9.0, 180]],
		}},
}
const _CLAY := Color(0.62, 0.10, 0.08) ## 手印和布条的红
## 围栏的铁皮：多半是锈的，偶尔一张是从车上拆的、刷过漆的。
static var _sheets: Array[Color] = [_S.RUST, _S.RUST.darkened(0.14), _S.RUST.darkened(0.25), _S.STEEL.darkened(0.35), _S.RUST.darkened(0.08), _S.STEEL.darkened(0.5), _S.WOOD.darkened(0.3),
	_S.RUST.darkened(0.2), _S.WOOD.darkened(0.15), _S.STEEL.darkened(0.25), _S.RUST.darkened(0.1), Color(0.52, 0.43, 0.20), Color(0.56, 0.55, 0.51), Color(0.25, 0.34, 0.38)]
static var _tarp := _S.INTERIOR.darkened(0.28)
const _FLAG := Color(0.13, 0.12, 0.13)
const _CHEER := Color(0.95, 0.72, 0.18) ## 据点的黄布条


## 有高低的营地：原点离这一格中心多远。
var _middle := Vector2.ZERO


func _init(plan: ZonePlan) -> void:
	super(plan, 6100 + plan.index)


## 站位，世界坐标。返回的朝向里 -Z 是背后、+Z 是脸。
static func points(id: String, kind: String) -> Array[Transform3D]:
	var camp := ALL[id]
	var from := WorldMap.origin(WorldMap.index_of(camp["cell"])) + Vector3(camp["at"].x, 0, camp["at"].y)
	var result: Array[Transform3D] = []
	for spot: Array in camp["points"][kind]:
		result.append(Transform3D(Basis(Vector3.UP, deg_to_rad(spot[3])), from + Vector3(spot[0], spot[1], spot[2])))
	return result


func settle() -> void:
	for id in ALL:
		var camp := ALL[id]
		if WorldMap.cell(_plan.index) != camp["cell"] or id != "toll":
			continue
		var space: Rect2 = camp["space"]
		_claim(Rect2(space.position + camp["at"], space.size), Vector2(-26.0, 30.0))
		_plan._plot = _pose(camp["at"], 0.0)
		var outfit := ZonePlan.Outfit.new()
		outfit.flag = camp["home"]
		_plan.outfits.append(outfit)
		_toll(outfit)
		_plan._plot = Transform3D.IDENTITY


# ---- 路边收费站 ----

func _toll(outfit: ZonePlan.Outfit) -> void:
	for bare: Vector3 in [Vector3(-13, 0, 6.5), Vector3(-21, 1, 7.0), Vector3(-20, -8, 5.0), Vector3(-19, 9, 5.0), Vector3(-8, 0, 5.0)]:
		_plan.trodden.append(Vector3(bare.x + _plan._plot.origin.x, bare.y + _plan._plot.origin.z, bare.z))
	for side: float in [-0.8, 0.8]:
		_ribbon(_curve([Vector2(-2.0, side), Vector2(-9.0, side), Vector2(-14.0, 1.8 + side), Vector2(-18.4, 5.4 + side)]), 0.42, _deep(0.42, 0.55))
	_canopy()
	_tower(Vector2(-10.4, -9.6))
	_fences()
	_booth(Vector2(-4.4, 0.0))
	_fire_pit(Vector2(-17.0, 0.4))
	_big_tent(Vector2(-26.0, -1.0))
	_small_tent(Vector2(-23.4, 11.0), 172.0, _tarp)
	_small_tent(Vector2(-17.4, 11.4), 188.0, _S.DENIM)
	# 掩体，两套里都在。
	_sandbags(Vector2(-9.3, -3.9), 90.0)
	_sandbags(Vector2(-9.3, 4.6), 90.0)
	_crates(Vector2(-13.3, -4.2), 8.0)
	_crates(Vector2(-23.4, -5.4), -12.0)
	_tire_wall(Vector2(-17.9, -5.6), 90.0)
	_tire_wall(Vector2(-20.9, 7.0), 80.0)
	_burnt_car("sedan", Vector2(-13.4, 6.4), 28.0)
	_sandbags(Vector2(-19.5, 3.2), 84.0)
	_put("gun_crate", Vector2(-27.6, 4.2), 90)
	_put("toolbox", Vector2(-28.8, -5.2), 90)
	_put("pallet", Vector2(-12.4, 12.4), 12)
	_put("pallet", Vector2(-29.0, 6.4), 80)
	var first := _plan.spots.size()
	_put("camp_gate", Vector2(-7.0, 0.0), 90)
	for drum: Vector2 in [Vector2(-9.9, 6.6), Vector2(-12.0, -6.4), Vector2(-22.4, -9.4), Vector2(-21.6, 4.6)]:
		_put("blast_drum", drum)
	for i in range(first, _plan.spots.size()):
		outfit.only_before.append(_plan.spots[i].id)
	_dress(outfit.before, _toll_held)
	_dress(outfit.after, _toll_home)


## 接下来摆的东西记到这一套里。
func _dress(into: ZonePlan.Dress, work: Callable) -> void:
	var details := _plan.details
	var walls := _plan.walls
	_plan.details = into.details
	_plan.walls = into.walls
	work.call()
	_plan.details = details
	_plan.walls = walls


## 掠夺者占着的时候。
func _toll_held() -> void:
	# 西边半条路用车壳和油桶堵死，东边留着过。
	_burnt_car("sedan", Vector2(-3.75, -9.0), 6.0)
	_burnt_car("pickup", Vector2(-3.75, 9.4), 176.0)
	for z: float in [-5.8, 5.9]:
		_striped_bar(Vector2(-4.4, z), 3.2)
	for z: float in [-12.4, 13.0]:
		_fire_drum(Vector2(-3.1, z))
		_part(Vector3(-4.3, 0.46, z), Vector3(0.60, 0.92, 0.60), _S.RUST, _S.ROD)
		_wall(Vector3(-3.7, 0.5, z), Vector3(1.9, 1.0, 0.7), _S.RUST, false)
	for z: float in [-3.4, 3.4]:
		_fire_drum(Vector2(-8.2, z))
	_fire_drum(Vector2(-25.0, 7.4))
	# 横杆抬着，一头绑着车牌。
	_part(Vector3(-0.9, 3.0, 4.4), Vector3(0.14, 4.6, 0.14), _S.WHITE, _S.ROD, Vector3(0, 0, -38))
	for i in 4:
		_part(Vector3(-2.05 + i * 0.78, 1.55 + i * 1.0, 4.4), Vector3(0.16, 0.5, 0.16), _CLAY, _S.ROD, Vector3(0, 0, -38))
	# 收费牌：路两头各一块，一只油桶、两个罐头；营地棚子上一只大手印。
	for sign: Array in [[Vector2(6.9, 30.0), 0.0], [Vector2(-6.9, -31.0), 180.0]]:
		_fee_board(sign[0], sign[1])
	for z: float in [-4.35, 4.35]:
		_hand(Transform3D(Basis(Vector3.UP, 0.0 if z > 0.0 else PI), Vector3(-6.9, 5.55, z)), 1.25, _CLAY)
	_pole(Vector2(-13.8, -11.0), 9.4, _FLAG, true)
	for x: float in [-10.0, -5.4]:
		_rag(Vector3(x, 4.5, 4.3), 1.0, _FLAG)
		_rag(Vector3(x + 1.0, 4.5, -4.3), 0.8, _CLAY)
	_cage(Vector2(-18.2, -10.4))
	# 围栏上的尖木桩、手印和骨头。
	for i in 7:
		var z := -11.6 + i * 1.25
		_spike(Vector2(-6.4, z if z < -3.2 else z + 7.6), 90.0)
	for z: float in [-9.4, 8.6]:
		_hand(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-6.86, 1.35, z)), 0.8, _CLAY)
	_skull(Vector2(-7.0, -3.05), 90.0, 1.3)
	_skull(Vector2(-7.0, 3.05), 90.0, 1.3)
	_bones(Vector2(-18.6, -8.0), 1.6, 5)
	# 抢来的行李堆在大帐篷门口。
	for i in 9:
		var at := Vector2(-22.6 + _random.randf_range(-0.9, 0.9), 1.9 + _random.randf_range(-0.7, 0.7))
		_part(Vector3(at.x, 0.16 + 0.3 * (i / 5), at.y), Vector3(0.62, 0.30, 0.42), [_S.CLOTH, _S.DENIM, _S.WOOD, _S.CREAM, _S.RUST][i % 5], _S.BOX, Vector3(0, _random.randf() * 180.0, 0))
	_wall(Vector3(-22.6, 0.4, 1.9), Vector3(2.0, 0.8, 1.6), _S.WOOD, false)


## 幸存者住进来以后。
func _toll_home() -> void:
	# 大门敞着，两扇靠在围栏上。
	for side: float in [-1.0, 1.0]:
		var pose := _pose(Vector2(-8.3, side * 2.55), 90.0 + 82.0 * side)
		for i in 3:
			_piece(pose, Vector3(-0.72 + i * 0.72, 1.05, 0), Vector3(0.70, 1.9, 0.07), [_S.RUST, _S.STEEL.darkened(0.15), _S.RUST.darkened(0.06)][i])
	# 车壳拖走了，路上只剩一排刷黄的轮胎当路沿。
	for i in 7:
		_part(Vector3(-5.5, 0.16, -9.0 + i * 3.0), Vector3(0.66, 0.30, 0.66), _CHEER if i % 2 == 0 else _S.WHITE, _S.ROD)
	# 灯串从瞭望台拉到棚子、旗杆和帐篷。
	var hub := Vector3(-10.4, 6.2, -9.6)
	for to: Vector3 in [Vector3(-10.6, 4.9, 3.6), Vector3(-17.0, 3.7, 9.6), Vector3(-24.0, 3.4, 1.8)]:
		_lights(hub, to)
	_lights(Vector3(-10.6, 4.9, 3.6), Vector3(-17.0, 3.7, 9.6))
	_part(Vector3(-17.0, 1.9, 9.6), Vector3(0.12, 3.8, 0.12), _S.DARK_WOOD, _S.ROD)
	for z: float in [-3.4, 3.4]:
		_lamp(Vector2(-8.2, z))
	# 黄旗、黄布条、棚子上重新刷的房子记号。
	_pole(Vector2(-13.8, -11.0), 9.4, _CHEER, false)
	for i in 6:
		for z: float in [-4.3, 4.3]:
			_rag(Vector3(-10.6 + i * 1.5, 4.5, z), 0.9 + 0.2 * (i % 2), _CHEER if i % 3 != 2 else _S.WHITE)
	for z: float in [-4.35, 4.35]:
		_home_mark(Transform3D(Basis(Vector3.UP, 0.0 if z > 0.0 else PI), Vector3(-6.9, 5.5, z)))
	for x: float in [-7.0]:
		for z: float in [-8.4, 7.6, 10.6]:
			_rag(Vector3(x + 0.12, 2.2, z), 1.1, _CHEER, 90.0)
	_stall(Vector2(-10.2, 7.6))
	# 关人的笼子拆了，原地开了菜畦。
	for row in 3:
		var z := -11.8 + row * 1.5
		_part(Vector3(-18.6, 0.14, z), Vector3(5.2, 0.28, 0.9), Color(0.30, 0.21, 0.15), _S.BOX)
		_part(Vector3(-18.6, 0.16, z + 0.5), Vector3(5.4, 0.30, 0.10), _S.WOOD)
		for i in 7:
			var plant := Vector3(-20.9 + i * 0.76, 0.42, z)
			_part(plant, Vector3(0.42, 0.36, 0.42), _S.LEAF.lightened(0.05 * (i % 3)), _S.BALL)
			if row != 1:
				_part(plant + Vector3(0.12, 0.10, 0.12), Vector3(0.15, 0.15, 0.15), [_S.RED, _S.YELLOW][row / 2], _S.BALL)
	# 接雨水的桶、晾的衣服、劈好的柴。
	for i in 2:
		_part(Vector3(-14.2 - i * 0.8, 0.5, -11.9), Vector3(0.66, 1.0, 0.66), _S.BLUE, _S.ROD)
		_part(Vector3(-14.2 - i * 0.8, 0.98, -11.9), Vector3(0.56, 0.06, 0.56), _S.WATER, _S.ROD)
	_wall(Vector3(-14.6, 0.5, -11.9), Vector3(1.6, 1.0, 0.7), _S.BLUE, false)
	for x: float in [-29.6, -26.2]:
		_part(Vector3(x, 1.0, 9.0), Vector3(0.09, 2.0, 0.09), _S.DARK_WOOD, _S.ROD)
	_beam(Vector3(-29.6, 1.95, 9.0), Vector3(-26.2, 1.95, 9.0), 0.02, _S.CREAM)
	for i in 4:
		_part(Vector3(-29.0 + i * 0.75, 1.6, 9.0), Vector3(0.52, 0.66, 0.03), [_S.CLOTH, _S.CREAM, _S.DENIM, _CHEER][i], _S.SLAB, Vector3(0, 0, 3 - i * 2))
	for i in 9:
		_part(Vector3(-22.9 + (i % 5) * 0.24 + 0.12 * (i / 5), 0.13 + 0.21 * (i / 5), 1.9), Vector3(0.22, 0.9, 0.22), _S.WOOD, _S.ROD, Vector3(90, 0, 0))
	# 过夜的停车位：马路对面平地上一圈白石头，一块写着 P 的牌子。
	for i in 6:
		for x: float in [8.8, 14.6]:
			_part(Vector3(x, 0.12, -7.0 + i * 2.8), Vector3(0.34, 0.26, 0.30), _S.WHITE.darkened(0.12), _S.BALL)
	_part(Vector3(11.0, 1.3, 9.6), Vector3(0.12, 2.6, 0.12), _S.DARK_WOOD, _S.ROD)
	for side: float in [0.0, 180.0]:
		var board := _pose(Vector2(11.0, 9.6), side)
		_piece(board, Vector3(0, 2.3, 0.07), Vector3(1.0, 1.0, 0.05), _S.BLUE)
		_piece(board, Vector3(-0.17, 2.3, 0.11), Vector3(0.13, 0.72, 0.03), _S.WHITE)
		for y: float in [2.60, 2.30]:
			_piece(board, Vector3(0.04, y, 0.11), Vector3(0.38, 0.12, 0.03), _S.WHITE)
		_piece(board, Vector3(0.20, 2.45, 0.11), Vector3(0.12, 0.40, 0.03), _S.WHITE)
	_wall(Vector3(11.0, 1.3, 9.6), Vector3(0.3, 2.6, 0.3), _S.WOOD, false)


# ---- 两套里都有的 ----

## 横在西边半条路上的收费棚。老远就看得见，东边半条路上面是空的，多高的车都能过。
func _canopy() -> void:
	var roof := ZonePlan.Roof.new()
	roof.pose = _plan._plot
	roof.ceiling = 4.6
	roof.box = AABB(Vector3(-11.7, 4.5, -4.4), Vector3(9.4, 2.0, 8.8))
	roof.parts.append([Vector3(-7.0, 4.78, 0), Vector3(9.2, 0.30, 8.6), _S.STEEL.darkened(0.5)])
	for i in 8:
		roof.parts.append([Vector3(-11.05 + i * 1.16, 5.0, _random.randf_range(-0.2, 0.2)), Vector3(1.24, 0.06, 9.1), [_S.RUST, _S.STEEL.darkened(0.12), _S.RUST.darkened(0.12), _S.RUST.darkened(0.06)][i * 3 % 4], _S.SLAB, Basis(Vector3.UP, _random.randf_range(-0.02, 0.02))])
	for z: float in [-4.25, 4.25]:
		roof.parts.append([Vector3(-6.9, 5.55, z), Vector3(7.4, 1.7, 0.12), _S.WHITE.darkened(0.12), _S.SLAB, Basis(Vector3.BACK, 0.02)])
		# 掉漆的地方淌着锈。
		for i in 7:
			var fall := _random.randf_range(0.4, 1.3)
			roof.parts.append([Vector3(-10.3 + i * 1.15 + _random.randf_range(-0.3, 0.3), 6.38 - fall * 0.5, z + signf(z) * 0.065), Vector3(_random.randf_range(0.08, 0.34), fall, 0.02), _S.RUST.darkened(0.06 * (i % 3))])
		roof.parts.append([Vector3(-6.9, 6.46, z), Vector3(7.7, 0.14, 0.24), _S.DARK_STEEL])
		roof.parts.append([Vector3(-6.9, 4.64, z), Vector3(9.3, 0.24, 0.20), _S.YELLOW.darkened(0.15)])
	roof.parts.append([Vector3(-2.35, 5.2, 0), Vector3(0.12, 0.9, 8.5), _S.WHITE.darkened(0.25)])
	for x: float in [-9.8, -4.0]:
		roof.parts.append([Vector3(x, 5.5, 0), Vector3(0.10, 0.10, 8.5), _S.DARK_STEEL])
	_plan.roofs.append(roof)
	for x: float in [-11.0, -2.75]:
		for z: float in [-3.7, 3.7]:
			_part(Vector3(x, 2.35, z), Vector3(0.34, 4.7, 0.34), _S.RUST.darkened(0.2), _S.BOX)
			_part(Vector3(x, 0.4, z), Vector3(0.62, 0.8, 0.62), _S.CONCRETE, _S.BOX)
			_part(Vector3(x, 0.72, z), Vector3(0.64, 0.16, 0.64), _S.YELLOW, _S.BOX)
			_wall(Vector3(x, 2.35, z), Vector3(0.6, 4.7, 0.6), _S.STEEL, false)
	_part(Vector3(-4.0, 4.4, 0), Vector3(0.9, 0.12, 0.3), _S.WARM_GLOW)
	_part(Vector3(-8.6, 4.4, 0), Vector3(0.9, 0.12, 0.3), _S.WARM_GLOW)


## 收费亭：半人高的铁皮，上半截是破玻璃窗，窗台上一只收钱的盒子。
func _booth(at: Vector2) -> void:
	_part(Vector3(at.x, 0.10, at.y), Vector3(2.0, 0.20, 3.4), _S.CONCRETE, _S.BOX)
	_part(Vector3(at.x, 0.75, at.y), Vector3(1.3, 1.1, 2.3), _S.BLUE.darkened(0.25), _S.BOX)
	_part(Vector3(at.x, 1.78, at.y), Vector3(1.2, 0.96, 2.2), _S.GLASS)
	for x: float in [-0.6, 0.6]:
		for z: float in [-1.1, 0.0, 1.1]:
			_part(Vector3(at.x + x, 1.78, at.y + z), Vector3(0.09, 1.0, 0.09), _S.WHITE)
	_part(Vector3(at.x, 2.36, at.y), Vector3(1.7, 0.18, 2.8), _S.WHITE.darkened(0.15), _S.BOX)
	_part(Vector3(at.x + 0.78, 1.28, at.y), Vector3(0.36, 0.07, 1.2), _S.WOOD)
	_part(Vector3(at.x + 0.80, 1.42, at.y + 0.2), Vector3(0.24, 0.22, 0.34), _S.RED)
	_wall(Vector3(at.x, 1.2, at.y), Vector3(1.6, 2.4, 2.8), _S.BLUE, false)


## 四条腿的瞭望台，台上有护板、草棚顶和一盏探照灯。
func _tower(at: Vector2) -> void:
	var floor_at := 3.95
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			_beam(Vector3(at.x + x * 1.55, 0, at.y + z * 1.55), Vector3(at.x + x * 1.15, floor_at, at.y + z * 1.15), 0.26, _S.DARK_WOOD)
			_part(Vector3(at.x + x * 1.15, floor_at + 1.2, at.y + z * 1.15), Vector3(0.14, 2.4, 0.14), _S.DARK_WOOD, _S.ROD)
			_wall(Vector3(at.x + x * 1.5, 1.2, at.y + z * 1.5), Vector3(0.4, 2.4, 0.4), _S.DARK_WOOD, false)
	for side: float in [-1.0, 1.0]:
		_beam(Vector3(at.x - 1.5, 0.4, at.y + side * 1.45), Vector3(at.x + 1.3, 3.2, at.y + side * 1.25), 0.12, _S.WOOD)
		_beam(Vector3(at.x + side * 1.45, 0.4, at.y + 1.5), Vector3(at.x + side * 1.25, 3.2, at.y - 1.3), 0.12, _S.WOOD)
	for i in 6:
		_part(Vector3(at.x - 1.25 + i * 0.5, floor_at, at.y), Vector3(0.47, 0.10, 3.0), _S.WOOD.darkened(0.06 * (i % 3)))
	for i in 5:
		var along := -1.2 + i * 0.6
		for side: float in [-1.0, 1.0]:
			_part(Vector3(at.x + along, floor_at + 0.5, at.y + side * 1.35), Vector3(0.56, 0.9 + 0.12 * (i % 2), 0.07), [_S.RUST, _S.WOOD, _S.STEEL.darkened(0.2)][(i + int(side)) % 3], _S.SLAB, Vector3(0, 0, _random.randf_range(-3, 3)))
		_part(Vector3(at.x + 1.35, floor_at + 0.5, at.y + along), Vector3(0.07, 0.9 + 0.12 * (i % 2), 0.56), [_S.WOOD, _S.RUST, _S.YELLOW.darkened(0.2)][i % 3], _S.SLAB, Vector3(_random.randf_range(-3, 3), 0, 0))
	_part(Vector3(at.x, floor_at + 2.75, at.y), Vector3(3.9, 1.1, 3.9), _S.RUST.darkened(0.1), _S.CONE)
	# 朝着马路的探照灯，天黑了是一点亮光。
	_part(Vector3(at.x + 1.5, floor_at + 1.25, at.y + 0.9), Vector3(0.50, 0.36, 0.50), _S.DARK_STEEL, _S.ROD, Vector3(0, 0, 78))
	_part(Vector3(at.x + 1.70, floor_at + 1.21, at.y + 0.9), Vector3(0.40, 0.06, 0.40), _S.EYE_GLOW, _S.ROD, Vector3(0, 0, 78))
	# 爬梯在背面。
	for x: float in [-0.28, 0.28]:
		_beam(Vector3(at.x - 1.95, 0, at.y + x), Vector3(at.x - 1.45, floor_at + 0.5, at.y + x), 0.08, _S.WOOD)
	for i in 9:
		_part(Vector3(at.x - 1.92 + i * 0.05, 0.35 + i * 0.42, at.y), Vector3(0.06, 0.06, 0.62), _S.WOOD)


## 四面的铁皮围栏。东边正中是大门；北边靠西一段只垒了沙袋，翻得过去；西边靠南破了个口子。
func _fences() -> void:
	_fence(Vector2(-7.0, -13.0), Vector2(-7.0, -2.4))
	_fence(Vector2(-7.0, 2.4), Vector2(-7.0, 13.5))
	_fence(Vector2(-7.0, 13.5), Vector2(-30.6, 13.5))
	_fence(Vector2(-7.0, -13.0), Vector2(-23.6, -13.0))
	_fence(Vector2(-27.2, -13.0), Vector2(-30.6, -13.0))
	_fence(Vector2(-30.6, -13.0), Vector2(-30.6, 8.2))
	_fence(Vector2(-30.6, 10.7), Vector2(-30.6, 13.5))
	for x: float in [-24.6, -26.2]:
		_sandbags(Vector2(x, -13.0), 0.0)
	for side: float in [-1.0, 1.0]:
		_part(Vector3(-7.0, 1.7, side * 2.45), Vector3(0.34, 3.4, 0.34), _S.DARK_WOOD, _S.ROD)
	_part(Vector3(-7.0, 3.35, 0), Vector3(0.24, 0.26, 5.4), _S.DARK_WOOD)
	# 破口那儿掉下来的铁皮。
	_part(Vector3(-31.7, 0.12, 9.6), Vector3(0.9, 0.05, 2.0), _S.RUST, _S.SLAB, Vector3(0, 24, 6))


func _fence(from: Vector2, to: Vector2) -> void:
	var way := (to - from).normalized()
	var long := from.distance_to(to)
	var count := maxi(1, roundi(long / 1.12))
	var step := long / count
	var yaw := rad_to_deg(atan2(-way.y, way.x))
	for i in count:
		var at := from + way * (i + 0.5) * step
		var tall := 2.25 + _random.randf_range(-0.3, 0.6)
		var tone: Color = _sheets[_random.randi_range(0, _sheets.size() - 1)]
		var pose := _pose(at, yaw)
		_piece(pose, Vector3(0, tall * 0.5, 0.04 * (i % 2)), Vector3(step + 0.06, tall, 0.06), tone, Basis(Vector3.BACK, _random.randf_range(-0.035, 0.035)))
		if i % 2 == 0:
			_piece(pose, Vector3(-step * 0.5, 1.25, -0.10), Vector3(0.14, 2.5, 0.14), _S.DARK_WOOD, Basis.IDENTITY, _S.ROD)
	var middle := (from + to) * 0.5
	for y: float in [0.6, 1.6]:
		_piece(_pose(middle, yaw), Vector3(0, y, -0.12), Vector3(long, 0.10, 0.08), _S.DARK_WOOD)
	_wall(Vector3(middle.x, 1.2, middle.y), Vector3(maxf(absf(way.x) * long, 0.3), 2.4, maxf(absf(way.y) * long, 0.3)), _S.RUST, false)


func _fire_pit(at: Vector2) -> void:
	_disc(at, 1.4, Color(_SOOT, 0.8))
	for i in 9:
		var way := Vector2.from_angle(TAU * i / 9.0) * 0.72
		_part(Vector3(at.x + way.x, 0.12, at.y + way.y), Vector3(0.38, 0.28, 0.34), _S.ROCK.darkened(0.05 * (i % 3)), _S.BALL)
	for i in 3:
		_part(Vector3(at.x, 0.20, at.y), Vector3(0.15, 1.0, 0.15), _SOOT.lightened(0.05), _S.ROD, Vector3(80, i * 60.0, 0))
	for i in 4:
		var off := Vector2.from_angle(TAU * i / 4.0) * 0.16
		_part(Vector3(at.x + off.x, 0.42 + 0.08 * (i % 2), at.y + off.y), Vector3(0.24, 0.7 + 0.2 * (i % 2), 0.24), _S.FIRE_GLOW, _S.CONE)
	_part(Vector3(at.x, 0.36, at.y), Vector3(0.26, 0.5, 0.26), _S.WARM_GLOW, _S.CONE)
	# 三根棍子吊着一口锅。
	for i in 3:
		var foot := Vector2.from_angle(TAU * i / 3.0 + 0.5) * 1.0
		_beam(Vector3(at.x + foot.x, 0, at.y + foot.y), Vector3(at.x - foot.x * 0.08, 1.95, at.y - foot.y * 0.08), 0.07, _S.DARK_WOOD)
	_part(Vector3(at.x, 1.45, at.y), Vector3(0.03, 0.7, 0.03), _S.DARK_STEEL, _S.ROD)
	_part(Vector3(at.x, 1.02, at.y), Vector3(0.56, 0.36, 0.56), _S.DARK_STEEL, _S.ROD)
	_wall(Vector3(at.x, 0.4, at.y), Vector3(1.5, 0.8, 1.5), _S.ROCK, false)
	for seat: Array in [[Vector2(-0.4, 2.3), 4.0], [Vector2(-2.3, -0.4), 86.0], [Vector2(0.6, -2.2), -8.0]]:
		var pose := _pose(at + seat[0], seat[1])
		_piece(pose, Vector3(0, 0.24, 0), Vector3(0.44, 1.9, 0.44), _S.WOOD.darkened(0.1), Basis(Vector3.BACK, PI * 0.5), _S.ROD)


## 头目的大帐篷：卡车篷布搭在钢架上，门帘朝东撩开，里头有张沙发椅。
func _big_tent(at: Vector2) -> void:
	for side: float in [-1.0, 1.0]:
		_part(Vector3(at.x, 0.95, at.y + side * 2.5), Vector3(5.4, 1.9, 0.08), _tarp, _S.SLAB, Vector3(side * -4.0, 0, 0))
		_part(Vector3(at.x, 2.55, at.y + side * 1.32), Vector3(5.8, 0.08, 2.95), _tarp.darkened(0.05 if side > 0.0 else 0.0), _S.SLAB, Vector3(side * 28.0, 0, 0))
		_wall(Vector3(at.x, 1.0, at.y + side * 2.5), Vector3(5.4, 2.0, 0.3), _tarp, false)
		_part(Vector3(at.x + 2.72, 1.0, at.y + side * 1.95), Vector3(0.07, 2.0, 1.1), _tarp.darkened(0.15), _S.SLAB, Vector3(0, side * 26.0, 0))
	_part(Vector3(at.x - 2.7, 1.25, at.y), Vector3(0.08, 2.5, 5.0), _tarp.darkened(0.12))
	_wall(Vector3(at.x - 2.7, 1.2, at.y), Vector3(0.3, 2.4, 5.0), _tarp, false)
	_part(Vector3(at.x, 3.22, at.y), Vector3(0.16, 6.1, 0.16), _S.DARK_STEEL, _S.ROD, Vector3(0, 0, 90))
	for x: float in [-2.6, 2.6]:
		_part(Vector3(at.x + x, 1.6, at.y), Vector3(0.12, 3.2, 0.12), _S.DARK_STEEL, _S.ROD)
	_part(Vector3(at.x - 1.0, 0.03, at.y), Vector3(3.0, 0.04, 3.2), _S.CLOTH.darkened(0.15))
	# 汽车座椅垫在轮胎上，就是他的椅子。
	_part(Vector3(at.x - 1.6, 0.24, at.y), Vector3(1.0, 0.46, 1.0), _S.BLACK, _S.ROD)
	_part(Vector3(at.x - 1.6, 0.58, at.y), Vector3(0.72, 0.22, 0.74), _S.CLOTH, _S.BOX)
	_part(Vector3(at.x - 1.98, 1.05, at.y), Vector3(0.20, 0.86, 0.70), _S.CLOTH, _S.BOX, Vector3(0, 0, 8))
	_part(Vector3(at.x + 1.0, 2.35, at.y), Vector3(0.22, 0.28, 0.22), _S.WARM_GLOW)
	_part(Vector3(at.x - 1.2, 0.30, at.y - 1.7), Vector3(1.9, 0.34, 0.85), _S.DENIM, _S.BOX)


func _small_tent(at: Vector2, yaw: float, tone: Color) -> void:
	var pose := _pose(at, yaw)
	for side: float in [-1.0, 1.0]:
		_piece(pose, Vector3(side * 0.72, 0.88, 0), Vector3(0.06, 2.3, 2.7), tone.darkened(0.10 if side > 0.0 else 0.0), Basis(Vector3.BACK, side * 0.68))
	_piece(pose, Vector3(0, 0.80, -1.25), Vector3(1.35, 1.35, 0.05), tone.darkened(0.2), Basis(Vector3.BACK, PI * 0.25))
	_piece(pose, Vector3(0, 0.10, 0), Vector3(0.80, 0.16, 1.9), _S.CLOTH, Basis.IDENTITY, _S.BOX)
	_piece(pose, Vector3(0, 1.78, 0), Vector3(0.08, 3.0, 0.08), _S.DARK_WOOD, Basis(Vector3.RIGHT, PI * 0.5), _S.ROD)
	_wall(Vector3(at.x, 0.85, at.y), Vector3(2.0, 1.7, 2.6), tone, false)


## 摞起来的木箱，半人多高，蹲在后面打不着。
func _crates(at: Vector2, yaw: float) -> void:
	var pose := _pose(at, yaw)
	for box: Array in [[Vector3(0, 0.45, -0.52), 0.9], [Vector3(0.06, 0.45, 0.48), 0.92], [Vector3(-0.02, 1.22, -0.35), 0.62]]:
		var size: float = box[1]
		_piece(pose, box[0], Vector3.ONE * size, _S.WOOD.darkened(0.05 * size), Basis.IDENTITY, _S.BOX)
		for y: float in [-0.42, 0.42]:
			_piece(pose, box[0] + Vector3(0, y * size, 0), Vector3(size + 0.05, 0.10, size + 0.05), _S.DARK_WOOD)
	_wall(Vector3(at.x, 0.55, at.y), Vector3(1.0, 1.1, 2.0), _S.WOOD, false)


func _tire_wall(at: Vector2, yaw: float) -> void:
	var pose := _pose(at, yaw)
	for column in 3:
		for row in 4 - column % 2:
			_piece(pose, Vector3((column - 1) * 0.72, 0.13 + row * 0.26, 0.04 * ((row + column) % 2)), Vector3(0.70, 0.25, 0.70), _S.BLACK.lightened(0.03 * (row % 2)), Basis(Vector3.UP, row * 0.7), _S.ROD)
			_piece(pose, Vector3((column - 1) * 0.72, 0.262 + row * 0.26, 0.04 * ((row + column) % 2)), Vector3(0.36, 0.012, 0.36), _S.DARK_STEEL, Basis.IDENTITY, _S.ROD)
	_wall(Vector3(at.x, 0.5, at.y), _foot(yaw, Vector3(2.1, 1.0, 0.7)), _S.BLACK, false)


# ---- 占着时的零碎 ----

func _striped_bar(at: Vector2, wide: float) -> void:
	for y: float in [0.55, 0.95]:
		for i in 5:
			_part(Vector3(at.x + (i - 2) * wide / 5.0, y, at.y), Vector3(wide / 5.0, 0.22, 0.06), _CLAY if i % 2 == 0 else _S.WHITE)
	for x: float in [-0.4, 0.4]:
		_part(Vector3(at.x + x * wide, 0.55, at.y), Vector3(0.10, 1.1, 0.10), _S.DARK_WOOD, _S.SLAB, Vector3(12, 0, 0))
	_wall(Vector3(at.x, 0.55, at.y), Vector3(wide, 1.1, 0.4), _S.WOOD, false)


## 凿了眼的油桶，里头烧着火。
func _fire_drum(at: Vector2) -> void:
	_part(Vector3(at.x, 0.44, at.y), Vector3(0.60, 0.88, 0.60), _S.RUST.darkened(0.35), _S.ROD)
	for i in 5:
		var way := Vector2.from_angle(TAU * i / 5.0) * 0.30
		_part(Vector3(at.x + way.x, 0.42, at.y + way.y), Vector3(0.09, 0.16, 0.09), _S.FIRE_GLOW, _S.BALL)
	for i in 4:
		var off := Vector2.from_angle(TAU * i / 4.0) * 0.14
		_part(Vector3(at.x + off.x, 1.02 + 0.07 * (i % 2), at.y + off.y), Vector3(0.24, 0.55 + 0.16 * (i % 2), 0.24), _S.FIRE_GLOW, _S.CONE)
	_part(Vector3(at.x, 1.0, at.y), Vector3(0.26, 0.40, 0.26), _S.WARM_GLOW, _S.CONE)
	_wall(Vector3(at.x, 0.45, at.y), Vector3(0.6, 0.9, 0.6), _S.RUST, false)


## 收费牌：一只油桶、两个罐头，底下一只手印。看图就懂。
func _fee_board(at: Vector2, yaw: float) -> void:
	var pose := _pose(at, yaw)
	for x: float in [-1.0, 1.0]:
		_piece(pose, Vector3(x, 1.4, 0), Vector3(0.16, 2.8, 0.16), _S.DARK_WOOD, Basis.IDENTITY, _S.ROD)
	for i in 4:
		_piece(pose, Vector3(0.03 * (i % 2), 1.35 + i * 0.44, 0.09), Vector3(2.5, 0.42, 0.06), _S.WOOD.lightened(0.05 * (i % 3)), Basis(Vector3.BACK, 0.02 * (i % 3 - 1)))
	# 油桶：桶身、提手和嘴。
	_piece(pose, Vector3(-0.62, 2.25, 0.20), Vector3(0.52, 0.66, 0.16), _S.RED, Basis.IDENTITY, _S.BOX)
	_piece(pose, Vector3(-0.66, 2.66, 0.20), Vector3(0.30, 0.07, 0.10), _S.RED)
	_piece(pose, Vector3(-0.44, 2.66, 0.20), Vector3(0.10, 0.20, 0.10), _S.YELLOW, Basis(Vector3.BACK, -0.6))
	for i in 2:
		_piece(pose, Vector3(0.36 + i * 0.44, 2.18, 0.22), Vector3(0.36, 0.48, 0.20), _S.STEEL, Basis.IDENTITY, _S.ROD)
		_piece(pose, Vector3(0.36 + i * 0.44, 2.18, 0.225), Vector3(0.38, 0.28, 0.20), _S.ORANGE, Basis.IDENTITY, _S.ROD)
	_hand(pose.translated_local(Vector3(0, 1.45, 0.14)), 0.62, _CLAY)
	_wall(Vector3(at.x, 1.4, at.y), _foot(yaw, Vector3(2.4, 2.8, 0.4)), _S.WOOD, false)


## 掠夺者的记号：红漆拍上去的手印，朝 +Z。
func _hand(pose: Transform3D, size: float, tone: Color) -> void:
	_piece(pose, Vector3(0, -0.10, 0) * size, Vector3(0.50, 0.50, 0.04) * Vector3(size, size, 1), tone, Basis(Vector3.BACK, 0.08), _S.BALL)
	for finger: Array in [[-0.21, 0.30, 0.34, 0.24], [-0.07, 0.38, 0.42, 0.08], [0.08, 0.37, 0.42, -0.07], [0.21, 0.28, 0.34, -0.22]]:
		_piece(pose, Vector3(finger[0], finger[1], 0) * size, Vector3(0.105 * size, finger[2] * size, 0.04), tone, Basis(Vector3.BACK, finger[3]), _S.BALL)
	_piece(pose, Vector3(0.36, -0.04, 0) * size, Vector3(0.12 * size, 0.34 * size, 0.04), tone, Basis(Vector3.BACK, -0.95), _S.BALL)
	# 往下淌的两道漆。
	for drip: Vector2 in [Vector2(-0.12, 0.30), Vector2(0.09, 0.20)]:
		_piece(pose, Vector3(drip.x, -0.34 - drip.y * 0.5, 0) * size, Vector3(0.04 * size, drip.y * size, 0.03), tone)


func _pole(at: Vector2, tall: float, tone: Color, hand: bool) -> void:
	_part(Vector3(at.x, tall * 0.5, at.y), Vector3(0.16, tall, 0.16), _S.DARK_WOOD, _S.ROD)
	_wall(Vector3(at.x, 1.2, at.y), Vector3(0.3, 2.4, 0.3), _S.DARK_WOOD, false)
	# 旗面分三段，顺着风弯一点。南北两面都看得见，朝着马路来的方向。
	for i in 3:
		_part(Vector3(at.x + 0.62 + i * 0.98, tall - 1.05 - 0.05 * i, at.y + 0.14 * sin(i * 2.2)), Vector3(1.04, 1.7 - 0.08 * i, 0.05), tone.darkened(0.06 * (i % 2)), _S.SLAB, Vector3(0, 12.0 * cos(i * 2.2), 0))
	if hand:
		for side: float in [0.0, 180.0]:
			_hand(Transform3D(Basis(Vector3.UP, deg_to_rad(side)), Vector3(at.x + 1.55, tall - 1.05, at.y + (0.24 if side == 0.0 else -0.10))), 1.35, _S.RED)


## 挂着的一条布，上宽下窄。
func _rag(at: Vector3, long: float, tone: Color, yaw := 0.0) -> void:
	_part(at - Vector3(0, long * 0.35, 0), Vector3(0.42, long * 0.7, 0.04), tone, _S.SLAB, Vector3(0, yaw, 0))
	_part(at - Vector3(0.0, long * 0.82, 0), Vector3(0.26, long * 0.34, 0.04), tone.darkened(0.08), _S.SLAB, Vector3(0, yaw, 7))


func _spike(at: Vector2, yaw: float) -> void:
	_piece(_pose(at, yaw), Vector3(0, 0.62, 0), Vector3(0.18, 1.7, 0.18), _S.WOOD, Basis(Vector3.RIGHT, 0.95), _S.CONE)


## 关人的笼子：钢筋焊的，门在南面。
func _cage(at: Vector2) -> void:
	_part(Vector3(at.x, 0.08, at.y), Vector3(3.6, 0.16, 2.4), _S.DARK_WOOD, _S.BOX)
	_part(Vector3(at.x, 2.12, at.y), Vector3(3.7, 0.10, 2.5), _S.RUST.darkened(0.2))
	for z: float in [-1.15, 1.15]:
		for i in 11:
			_part(Vector3(at.x - 1.7 + i * 0.34, 1.12, at.y + z), Vector3(0.05, 1.95, 0.05), _S.RUST, _S.ROD)
		_part(Vector3(at.x, 1.2, at.y + z), Vector3(3.6, 0.08, 0.07), _S.RUST.darkened(0.15))
	for x: float in [-1.75, 1.75]:
		for i in 7:
			_part(Vector3(at.x + x, 1.12, at.y - 1.0 + i * 0.34), Vector3(0.05, 1.95, 0.05), _S.RUST, _S.ROD)
	_part(Vector3(at.x + 0.6, 1.1, at.y + 1.24), Vector3(0.22, 0.28, 0.12), _S.YELLOW.darkened(0.2))
	_part(Vector3(at.x - 0.8, 0.24, at.y - 0.6), Vector3(1.5, 0.16, 0.7), _S.CREAM.darkened(0.2), _S.BOX)
	for side: float in [-1.0, 1.0]:
		_wall(Vector3(at.x, 1.05, at.y + side * 1.15), Vector3(3.6, 2.1, 0.12), _S.RUST, false)
		_wall(Vector3(at.x + side * 1.75, 1.05, at.y), Vector3(0.12, 2.1, 2.4), _S.RUST, false)


# ---- 据点的零碎 ----

## 垂下来的一串灯。
func _lights(from: Vector3, to: Vector3) -> void:
	var count := ceili(from.distance_to(to) / 1.3)
	var last := from
	for i in range(1, count + 1):
		var t := float(i) / count
		var at := from.lerp(to, t) - Vector3(0, sin(t * PI) * from.distance_to(to) * 0.09, 0)
		_beam(last, at, 0.03, _S.DARK_STEEL)
		if i < count:
			_part(at - Vector3(0, 0.12, 0), Vector3(0.17, 0.20, 0.17), _S.WARM_GLOW, _S.BALL)
		last = at


func _lamp(at: Vector2) -> void:
	_part(Vector3(at.x, 1.3, at.y), Vector3(0.11, 2.6, 0.11), _S.DARK_WOOD, _S.ROD)
	_part(Vector3(at.x + 0.3, 2.55, at.y), Vector3(0.7, 0.07, 0.07), _S.DARK_WOOD)
	_part(Vector3(at.x + 0.55, 2.28, at.y), Vector3(0.28, 0.36, 0.28), _S.WARM_GLOW)
	_part(Vector3(at.x + 0.55, 2.52, at.y), Vector3(0.44, 0.16, 0.44), _S.DARK_STEEL, _S.CONE)
	_wall(Vector3(at.x, 1.3, at.y), Vector3(0.25, 2.6, 0.25), _S.DARK_WOOD, false)


## 房子的记号，刷在棚子的招牌上，朝 +Z。
func _home_mark(pose: Transform3D) -> void:
	_piece(pose, Vector3(0, -0.20, 0), Vector3(0.95, 0.72, 0.04), _CHEER)
	for side: float in [-1.0, 1.0]:
		_piece(pose, Vector3(side * 0.34, 0.36, 0), Vector3(0.95, 0.17, 0.05), _S.WHITE, Basis(Vector3.BACK, -side * 0.66))
	_piece(pose, Vector3(0, -0.32, 0.02), Vector3(0.26, 0.48, 0.05), _S.BLUE)


## 换东西的摊子，朝马路那边：条纹布棚，台面上摆着罐头、药和零件。
func _stall(at: Vector2) -> void:
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.6, 1.6]:
			_part(Vector3(at.x + x, 1.25, at.y + z), Vector3(0.10, 2.5, 0.10), _S.DARK_WOOD, _S.ROD)
	for i in 7:
		_part(Vector3(at.x + 0.1, 2.55, at.y - 1.62 + i * 0.54), Vector3(2.7, 0.05, 0.54), _CHEER if i % 2 == 0 else _S.WHITE, _S.SLAB, Vector3(0, 0, -11))
	_part(Vector3(at.x + 0.7, 0.86, at.y), Vector3(0.9, 0.10, 3.2), _S.WOOD)
	_part(Vector3(at.x + 0.7, 0.42, at.y), Vector3(0.7, 0.84, 3.0), _S.DARK_WOOD, _S.BOX)
	for i in 5:
		_part(Vector3(at.x + 0.72, 1.02, at.y - 1.3 + i * 0.26), Vector3(0.18, 0.22, 0.18), [_S.RED, _S.STEEL, _S.ORANGE][i % 3], _S.ROD)
	_part(Vector3(at.x + 0.7, 1.04, at.y + 0.35), Vector3(0.42, 0.26, 0.50), _S.WHITE, _S.BOX)
	_part(Vector3(at.x + 0.7, 1.18, at.y + 0.35), Vector3(0.26, 0.03, 0.08), _S.RED)
	_part(Vector3(at.x + 0.7, 1.18, at.y + 0.35), Vector3(0.08, 0.03, 0.26), _S.RED)
	for i in 3:
		_part(Vector3(at.x + 0.7, 0.98, at.y + 0.9 + i * 0.3), Vector3(0.24, 0.12, 0.24), _S.STEEL.darkened(0.1 * i), _S.ROD)
	_wall(Vector3(at.x + 0.7, 0.5, at.y), Vector3(0.9, 1.0, 3.2), _S.WOOD, false)


# ---- 有高低的营地 ----

## 接下来的东西摆在离地 up 米的那一层，坐标还是从 _middle 算。
func _level(up: float, yaw := 0.0, at := Vector2.ZERO) -> void:
	_plan._plot = Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), Vector3(_middle.x + at.x, up, _middle.y + at.y))


## 掩体：站位前面一步远，照站位写的朝向摆。kinds 0 是沙袋，1 是木箱，2 是轮胎，-1 是那儿本来就有东西挡着。
func _covers(id: String, kinds: Array[int]) -> void:
	for i in ALL[id]["points"]["cover"].size():
		if kinds[i] < 0:
			continue
		var spot: Array = ALL[id]["points"]["cover"][i]
		var face := Vector2(sin(deg_to_rad(spot[3])), cos(deg_to_rad(spot[3])))
		var at := Vector2(spot[0], spot[2]) + face * 1.15
		var sideways := absf(face.x) > 0.5
		_level(spot[1])
		if kinds[i] == 1 and sideways:
			_crates(at, 6.0 * (i % 3 - 1))
		elif kinds[i] == 2:
			_tire_wall(at, 90.0 if sideways else 0.0)
		else:
			_sandbags(at, 90.0 if sideways else 0.0)
	_level(0.0)
