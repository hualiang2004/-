class_name Kits
extends RefCounted
## 背包里等着摆的东西叫什么、用哪个图标、摆在哪儿。key 的写法见 CarBuild.packed()。

static func title(key: String) -> String:
	var id := key.get_slice(":", 1)
	match key.get_slice(":", 0):
		"home":
			return Homestead.title(id)
		"camp":
			return CampPlan.NAMES[id]
		"mount":
			return Catalog.MOUNTS[id.get_slice("/", 0)]["name"]
	return Catalog.FACILITIES[id]["name"]


## 图标编号，见 Icons。
static func icon(key: String) -> String:
	var id := key.get_slice(":", 1)
	match key.get_slice(":", 0):
		"home":
			return Homestead.icon(id)
		"camp":
			return "track:" + CampPlan.track_of(id)
		"mount":
			return "mount:" + id.get_slice("/", 0)
	return "facility:" + id


static func note(key: String) -> String:
	var id := key.get_slice(":", 1)
	match key.get_slice(":", 0):
		"home":
			return Tech.NODES[Homestead.ITEMS[id]["node"]]["gives"]
		"camp":
			return Catalog.TRACKS[CampPlan.track_of(id)]["levels"][0]["note"]
		"mount":
			return Catalog.MOUNTS[id.get_slice("/", 0)]["note"]
	return Catalog.FACILITIES[id]["note"]


## 能摆在哪儿。
static func where(key: String) -> String:
	match key.get_slice(":", 0):
		"home":
			match key.get_slice(":", 1):
				"straw":
					return "摆在屋里。拿出来以后边走边挑地方。"
				"fire":
					return "摆在屋外空地上。拿出来以后边走边挑地方。"
			return "屋里屋外都能摆。拿出来以后边走边挑地方。"
		"camp":
			return "摆在车的周围，停车展开营地时就在那儿。"
		"mount":
			return "装在车上，自己选位置。"
	return "摆在车里，放哪儿都行。"
