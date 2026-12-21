class_name Zone
extends Node3D
## 当前可步行的区域。同一时刻只存在一个，在黑屏时整体替换。

const ZONES: Array[Dictionary] = [
	{
		"name": "废弃小镇", "seed": 11, "buildings": 30,
		"ground": Greybox.SAND, "fog": Color(0.70, 0.60, 0.45),
	},
	{
		"name": "采石场", "seed": 27, "buildings": 14,
		"ground": Greybox.GRAVEL, "fog": Color(0.55, 0.55, 0.54),
	},
]

const LOOT_DISTANCE := 2.2

const _ROCKS := 45
const _CRATES := 12

var _current := 0
var _body: StaticBody3D
var _crates: Array[MeshInstance3D] = []
## 每个区域已经搜过的箱子编号，离开再回来也保留。
var _looted: Array[Dictionary] = []


func _ready() -> void:
	for info in ZONES:
		_looted.append({})


func unload() -> void:
	_crates.clear()
	if _body != null:
		_body.free()
		_body = null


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

	var layout := ZoneLayout.new(info["seed"], info["buildings"], _ROCKS, _CRATES)
	for block in layout.buildings:
		_place(block, Greybox.CONCRETE)
	for block in layout.rocks:
		_place(block, Greybox.ROCK)
	for i in layout.crates.size():
		var opened: bool = _looted[index].has(i)
		_crates.append(_place(layout.crates[i], Greybox.LOOTED if opened else Greybox.LOOT))


func crates_left() -> int:
	return _crates.size() - _looted[_current].size()


## 离玩家最近、还没搜过的箱子；够不着返回 -1。
func find_crate(from: Vector3) -> int:
	var best := -1
	var best_distance := LOOT_DISTANCE
	for i in _crates.size():
		if _looted[_current].has(i):
			continue
		var offset := _crates[i].position - from
		var distance := Vector2(offset.x, offset.z).length()
		if distance < best_distance:
			best_distance = distance
			best = i
	return best


func open_crate(crate: int) -> void:
	_looted[_current][crate] = true
	_crates[crate].mesh = Greybox.cube_mesh(Greybox.LOOTED)


func crate_position(crate: int) -> Vector3:
	return _crates[crate].position


func _place(block: ZoneLayout.Block, color: Color) -> MeshInstance3D:
	var center := block.footprint.get_center()
	return Greybox.add_solid_cube(_body, Vector3(center.x, block.height * 0.5, center.y),
		Vector3(block.footprint.size.x, block.height, block.footprint.size.y), color)
