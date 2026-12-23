class_name Cart
extends Node3D
## 手推车：跟在人身边走，背的东西越多堆得越高。只是看着，能背多少在 GameState.bag_size 里算。

const _BEHIND := 0.95
const _ASIDE := 0.85

var _load := MeshInstance3D.new()
var _shown := -1


func _ready() -> void:
	add_child(Shapes.model(parts()))
	add_child(_load)
	_load.position.y = 0.50


static func parts() -> Array:
	var result: Array = [
		[Vector3(0, 0.46, 0), Vector3(0.72, 0.06, 1.05), Shapes.WOOD],
		[Vector3(0, 0.62, 0.52), Vector3(0.72, 0.30, 0.05), Shapes.DARK_WOOD],
		[Vector3(0, 0.62, -0.52), Vector3(0.72, 0.30, 0.05), Shapes.DARK_WOOD]]
	for side: float in [-1.0, 1.0]:
		result.append([Vector3(side * 0.36, 0.62, 0), Vector3(0.05, 0.30, 1.05), Shapes.WOOD.darkened(0.08)])
		result.append([Vector3(side * 0.42, 0.28, 0.12), Vector3(0.12, 0.56, 0.56), Color.WHITE, "wheel", Vector3(0, 0.0 if side > 0.0 else 180.0, 0)])
		result.append([Vector3(side * 0.26, 0.66, -0.92), Vector3(0.05, 0.05, 0.86), Shapes.DARK_WOOD, Shapes.BOX, Vector3(16, 0, 0)])
	return result


## 拖在身后偏右的地方，不挡镜头看人。离人太远就直接跟过来。
func follow(player: Player, bag: Array[String], delta: float) -> void:
	var ahead := player.facing()
	var place := player.position - ahead * _BEHIND + ahead.cross(Vector3.UP) * _ASIDE
	if position.distance_to(place) > 6.0:
		position = place
	position = position.lerp(place, minf(1.0, delta * 7.0))
	position.y = player.position.y
	rotation.y = lerp_angle(rotation.y, atan2(-ahead.x, -ahead.z), minf(1.0, delta * 7.0))
	if bag.size() != _shown:
		_shown = bag.size()
		var things: Array = []
		for i in mini(_shown, 16):
			var prop := bag[i]
			var tone: Color = Props.ALL[prop]["parts"][0][2]
			things.append([Vector3((i % 2 - 0.5) * 0.30, 0.10 + i / 6 * 0.20, (i / 2 % 3 - 1) * 0.30), Vector3(0.28, 0.20, 0.28), tone, Shapes.BOX, Vector3(0, i * 37, 0)])
		_load.mesh = Shapes.merge(things) if not things.is_empty() else null
