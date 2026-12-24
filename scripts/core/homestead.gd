class_name Homestead
extends RefCounted
## 家里用的设施：做好先进背包，由玩家自己选地方摆，摆下以后还能挪、能收回来。
## 这里只记摆在哪儿；放不放得下要看地形，由 Placer 判断。不碰画面。

## node 点亮哪个节点就有    size 挡路的范围，零是不挡    turn 旧存档里它朝哪边
const ITEMS: Dictionary[String, Dictionary] = {
	"bench": {"node": "bench", "size": Vector3(0.7, 1.0, 1.5), "turn": 180.0},
	"straw": {"node": "straw", "name": "床", "size": Vector3(1.0, 0.6, 2.0), "turn": 0.0},
	"fire": {"node": "fire_pit", "size": Vector3(0.8, 0.6, 0.8), "turn": 0.0},
	"furnace": {"node": "furnace", "size": Vector3(0.9, 1.6, 0.9), "turn": 180.0},
	"grinder": {"node": "grinder", "name": "家用分解机", "size": Vector3(0.8, 1.2, 0.8), "turn": -90.0},
	"forge": {"node": "forge", "size": Vector3(1.0, 1.4, 1.0), "turn": 180.0},
}

## 摆出来的那些，世界坐标。做好了却不在这里的，就还在背包里。
var placed: Dictionary[String, Transform3D] = {}


static func title(id: String) -> String:
	return ITEMS[id].get("name", Tech.title(ITEMS[id]["node"]))


static func icon(id: String) -> String:
	return Tech.NODES[ITEMS[id]["node"]]["icon"]


## 这个节点点亮后给的是哪样设施，没有返回空。
static func of_node(node: String) -> String:
	for id in ITEMS:
		if ITEMS[id]["node"] == node:
			return id
	return ""


## 做好了还没摆的。
func packed(lit: Dictionary) -> Array[String]:
	var result: Array[String] = []
	for id in ITEMS:
		if lit.has(ITEMS[id]["node"]) and not placed.has(id):
			result.append(id)
	return result


## 开局那张床原地修好，旧存档里的设施也都在老地方。
func put_back(id: String) -> void:
	place(id, WorldMap.LANDMARKS[id], ITEMS[id]["turn"])


func place(id: String, at: Vector3, degrees: float) -> void:
	placed[id] = Transform3D(Basis(Vector3.UP, deg_to_rad(degrees)), Vector3(at.x, 0, at.z))


## 收回背包。
func take(id: String) -> bool:
	return placed.erase(id)


func to_dict() -> Dictionary:
	var result := {}
	for id in placed:
		var pose := placed[id]
		result[id] = [snappedf(pose.origin.x, 0.001), snappedf(pose.origin.z, 0.001), snappedf(rad_to_deg(pose.basis.get_euler().y), 0.01)]
	return result


## 旧存档没有这一项，点亮了的都当作还摆在老地方。
func load_dict(data: Variant, lit: Dictionary) -> void:
	placed.clear()
	for id in packed(lit):
		if not data is Dictionary:
			put_back(id)
			continue
		var spot: Variant = data.get(id)
		if spot is Array and spot.size() == 3:
			place(id, Vector3(float(spot[0]), 0, float(spot[1])), float(spot[2]))
