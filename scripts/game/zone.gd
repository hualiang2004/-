class_name Zone
extends Node3D
## 当前可步行的区域。同一时刻只存在一个，在黑屏时整体替换。

const ZONES: Array[Dictionary] = [
	{
		"name": "废弃小镇", "seed": 11, "buildings": 30,
		"ground": Greybox.SAND, "fog": Color(0.70, 0.60, 0.45),
		"yields": "布料、木料、玻璃和电子件多",
		"containers": ["wardrobe", "appliance", "crate", "wreck", "appliance", "wardrobe"],
		"found": ["bear", "record", "arcade"],
	},
	{
		"name": "采石场", "seed": 27, "buildings": 14,
		"ground": Greybox.GRAVEL, "fog": Color(0.55, 0.55, 0.54),
		"yields": "废铁和零件多",
		"containers": ["toolbox", "wreck", "crate", "toolbox", "wreck", "camp"],
		"found": ["cactus", "globe", "neon"],
	},
]

## 离搜刮点边缘多近能搜。
const LOOT_DISTANCE := 1.6
const CRATES := 18

const _ROCKS := 45


## 一个搜刮点。
class Crate:
	var container: String
	var area: Rect2
	var loot_seed: int
	## 藏在里面的装饰，空表示没有。
	var found := ""
	var markers: Array[MeshInstance3D] = []

	func distance_to(point: Vector3) -> float:
		var flat := Vector2(point.x, point.z)
		return flat.distance_to(flat.clamp(area.position, area.end))

	func position() -> Vector3:
		return Vector3(area.get_center().x, 0, area.get_center().y)


var _current := 0
var _body: StaticBody3D
var _crates: Array[Crate] = []
## 每个区域已经搜过的搜刮点编号，离开再回来也保留。
var _looted: Array[Dictionary] = []


func _init() -> void:
	for info in ZONES:
		_looted.append({})


func unload() -> void:
	_crates.clear()
	if _body != null:
		_body.free()
		_body = null


static func layout_of(index: int) -> ZoneLayout:
	var info := ZONES[index]
	var sizes: Array[Vector3] = []
	for i in CRATES:
		sizes.append(Loot.CONTAINERS[container_of(index, i)]["size"])
	return ZoneLayout.new(info["seed"], info["buildings"], _ROCKS, sizes)


static func container_of(index: int, crate: int) -> String:
	var kinds: Array = ZONES[index]["containers"]
	return kinds[crate % kinds.size()]


static func loot_seed_of(index: int, crate: int) -> int:
	return hash([ZONES[index]["seed"], crate])


## 每个区域的几件装饰分散藏在固定的搜刮点里。
static func found_in(index: int, crate: int) -> String:
	var hidden: Array = ZONES[index]["found"]
	var spacing := CRATES / hidden.size()
	return hidden[crate / spacing] if crate % spacing == 2 else ""


func load_zone(index: int) -> void:
	unload()
	_current = index
	var info := ZONES[index]
	_body = StaticBody3D.new()
	_body.name = "Ground"
	add_child(_body)

	var size := ZoneLayout.SIZE
	Greybox.add_solid_cube(_body, Vector3(0, -0.5, 0), Vector3(size + 340, 1, size + 340), info["ground"])
	Greybox.add_cube(_body, Vector3(0, 0.01, 0), Vector3(9, 0.02, size + 300), Greybox.ASPHALT)
	for side: float in [-1.0, 1.0]:
		Greybox.add_blocker(_body, Vector3(side * size * 0.5, 5, 0), Vector3(1, 12, size))
		Greybox.add_blocker(_body, Vector3(0, 5, side * size * 0.5), Vector3(size, 12, 1))

	var layout := layout_of(index)
	for block in layout.buildings:
		_place(block, Greybox.CONCRETE)
	for block in layout.rocks:
		_place(block, Greybox.ROCK)
	for i in layout.crates.size():
		_crates.append(_place_crate(index, i, layout.crates[i]))


func crates_left() -> int:
	return _crates.size() - _looted[_current].size()


## 离玩家最近、还没搜过的搜刮点；够不着返回 -1。
func find_crate(from: Vector3) -> int:
	var best := -1
	var best_distance := LOOT_DISTANCE
	for i in _crates.size():
		if _looted[_current].has(i):
			continue
		var distance := _crates[i].distance_to(from)
		if distance < best_distance:
			best_distance = distance
			best = i
	return best


func crate(index: int) -> Crate:
	return _crates[index]


func open_crate(index: int) -> void:
	_looted[_current][index] = true
	_mark(_crates[index], Greybox.LOOTED)


func to_dict() -> Dictionary:
	return {"looted": _looted.map(func(opened: Dictionary) -> Array: return opened.keys())}


func from_dict(data: Dictionary) -> void:
	var saved: Variant = data.get("looted")
	if not saved is Array:
		return
	for i in mini(saved.size(), _looted.size()):
		_looted[i].clear()
		for index: Variant in saved[i] if saved[i] is Array else []:
			if int(index) >= 0 and int(index) < CRATES:
				_looted[i][int(index)] = true


func _place(block: ZoneLayout.Block, color: Color) -> void:
	var center := block.footprint.get_center()
	Greybox.add_solid_cube(_body, Vector3(center.x, block.height * 0.5, center.y),
		Vector3(block.footprint.size.x, block.height, block.footprint.size.y), color)


func _place_crate(zone_index: int, index: int, block: ZoneLayout.Block) -> Crate:
	var result := Crate.new()
	result.container = container_of(zone_index, index)
	result.area = block.footprint
	result.loot_seed = loot_seed_of(zone_index, index)
	result.found = found_in(zone_index, index)

	var parts: Array = PartModels.CONTAINERS[result.container]
	var model := PartModels.build(parts[0])
	model.position = result.position()
	_body.add_child(model)
	for marker: Array in parts[1]:
		result.markers.append(Greybox.add_cube(model, marker[0], marker[1], Greybox.LOOT))
	if _looted[zone_index].has(index):
		_mark(result, Greybox.LOOTED)
	Greybox.add_blocker(_body, result.position() + Vector3.UP * block.height * 0.5,
		Vector3(block.footprint.size.x, block.height, block.footprint.size.y))
	return result


func _mark(target: Crate, color: Color) -> void:
	for marker in target.markers:
		marker.mesh = Greybox.cube_mesh(color)
