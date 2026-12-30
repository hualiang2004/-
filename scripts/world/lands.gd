class_name Lands
extends RefCounted
## 十三种地形各长什么样：地面和草的颜色、散着什么、有没有土坡、几只丧尸。哪一格是哪种写在 WorldMap 里。

## biome 是 ZonePlan.ZONES 里最像的一种，天色、声音、丧尸种类跟着它走。
## row 地面用色板的第几行，见 tools/art/palette.py    dirt 泥土色和 turf 草皮色给大地图页和地上的土堆用，要和色板接近    tip、dry 草尖和枯草色    lush 草皮占多少    grass 草有多密    tall 草有多高
## hills 一格里几座土坡：[几座, 最小半径, 最大半径, 最矮, 最高]    shape 是土坡、红岩还是石头山    hill_trees 坡上长什么    scatter 散着什么    rocks 几处石头
## trees 树在这里长什么样，没写的用 TREES    bloom 两种野花的颜色，没写就不开花
## 同一种树有两个样子，轮着用。
const TREES: Dictionary[String, Array] = {"pine": ["pine_a", "pine_c"], "tree": ["tree_b", "tree_a"], "bush": ["bush_a", "bush_b"]}
const ALL: Dictionary[String, Dictionary] = {
	"C": {"name": "城区", "biome": 0, "row": 1, "dirt": "9c8a70", "turf": "5a673a", "tip": "86904e", "dry": "b8a468",
		"lush": 0.62, "grass": 0.6, "tall": 0.8, "hills": [], "hill_trees": [],
		"scatter": {"tree": 9, "bush": 9, "branches": 3, "stones": 4}, "rocks": 0,
		"foes": {"walker": 6, "runner": 2}},
	"F": {"name": "麦田草坡", "biome": 1, "row": 3, "dirt": "a08460", "turf": "4a653a", "tip": "6e8c4a", "dry": "b4a65e",
		"lush": 0.95, "grass": 1.0, "tall": 1.05, "hills": [5, 15.0, 26.0, 3.0, 7.0], "hill_trees": ["tree", "tree", "pine"],
		"scatter": {"tree": 15, "pine": 5, "bush": 20, "branches": 8, "stones": 7, "ore": 3, "backpack": 1}, "bloom": ["a98fd0", "f1ead2"], "rocks": 11,
		"foes": {"walker": 4, "wolf": 3}},
	"J": {"name": "干草荒原", "biome": 1, "row": 8, "dirt": "a37b5c", "turf": "6a503c", "tip": "937048", "dry": "b4925e",
		"lush": 0.6, "grass": 1.0, "tall": 0.85, "hills": [4, 12.0, 24.0, 2.5, 5.5], "hill_trees": ["tree"],
		"scatter": {"tree": 17, "bush": 22, "branches": 8, "stones": 7, "ore": 3, "backpack": 1},
		"trees": {"tree": ["yucca_a", "yucca_b", "yucca_c"], "bush": ["sage_a", "sage_b"]}, "rocks": 11,
		"foes": {"walker": 4, "wolf": 3}},
	"N": {"name": "黑松山林", "biome": 5, "row": 4, "dirt": "846c4e", "turf": "365638", "tip": "5c8048", "dry": "98944e",
		"lush": 0.85, "grass": 1.0, "tall": 1.1, "hills": [5, 17.0, 28.0, 5.0, 11.0], "hill_trees": ["pine"],
		"scatter": {"pine": 100, "bush": 22, "branches": 9, "stones": 8, "ore": 3, "log_pile": 2, "backpack": 1}, "bloom": ["8fa6dc", "f1ead2"], "rocks": 12,
		"foes": {"walker": 3, "wolf": 5, "spitter": 1}},
	"B": {"name": "桦树林", "biome": 5, "row": 5, "dirt": "98805a", "turf": "5c6a36", "tip": "92964a", "dry": "c0a454",
		"lush": 0.8, "grass": 0.8, "tall": 0.9, "hills": [3, 14.0, 24.0, 3.0, 6.5], "hill_trees": ["tree"],
		"scatter": {"tree": 82, "bush": 16, "branches": 9, "stones": 7, "ore": 3, "log_pile": 1, "backpack": 1}, "trees": {"tree": ["birch_a", "birch_b"]}, "bloom": ["e8c24a", "f1ead2"], "rocks": 7,
		"foes": {"walker": 3, "wolf": 4, "spitter": 1}},
	"D": {"name": "焦林", "biome": 3, "row": 6, "dirt": "6e645a", "turf": "5a544c", "tip": "80745a", "dry": "9c8a66",
		"lush": 0.35, "grass": 0.3, "tall": 0.7, "hills": [4, 13.0, 23.0, 3.0, 6.5], "hill_trees": ["pine"],
		"scatter": {"pine": 72, "bush": 6, "branches": 12, "stones": 9, "ore": 6, "backpack": 2}, "trees": {"bush": ["bush_burnt"], "pine": ["burnt_a", "burnt_b"], "tree": ["burnt_b", "burnt_a"]}, "rocks": 14,
		"foes": {"walker": 5, "spitter": 2, "runner": 2, "fat": 1}},
	"L": {"name": "芦苇湖", "biome": 1, "row": 7, "dirt": "a08c6a", "turf": "406036", "tip": "688a4a", "dry": "aaa858",
		"lush": 0.9, "grass": 1.0, "tall": 1.2, "hills": [3, 9.0, 17.0, 2.0, 5.0], "hill_trees": ["tree"],
		"scatter": {"tree": 42, "bush": 24, "branches": 7, "stones": 7, "ore": 3, "backpack": 1}, "trees": {"tree": ["tree_b", "birch_a"]}, "bloom": ["efd45c", "f1ead2"], "rocks": 9,
		"foes": {"walker": 4, "wolf": 2, "spitter": 1}},
	"S": {"name": "雪松高地", "biome": 3, "row": 2, "dirt": "b4bcc2", "turf": "c2ced8", "tip": "b8c2b8", "dry": "d4d2bc",
		"lush": 0.9, "grass": 0.12, "tall": 0.7, "hills": [5, 16.0, 28.0, 6.0, 13.0], "hill_trees": ["pine"],
		"scatter": {"pine": 82, "bush": 3, "branches": 6, "stones": 7, "ore": 5, "backpack": 2}, "trees": {"bush": ["bush_snow"], "pine": ["snow_a", "snow_b"], "tree": ["snow_b", "snow_a"]}, "rocks": 12,
		"foes": {"walker": 3, "riot": 2, "spitter": 2, "runner": 2}},
	"M": {"name": "采石岭", "biome": 2, "row": 1, "dirt": "857c70", "turf": "5a673a", "tip": "828a4e", "dry": "b0a066",
		"lush": 0.3, "grass": 0.35, "tall": 0.8, "hills": [4, 12.0, 20.0, 7.0, 14.0], "hill_trees": ["pine"],
		"scatter": {"pine": 30, "bush": 10, "branches": 4, "stones": 12, "ore": 8}, "shape": Hill.Kind.CRAG, "rocks": 20,
		"foes": {"worker": 4, "runner": 2, "wolf": 2}},
	"Q": {"name": "采石场", "biome": 2, "row": 1, "dirt": "978666", "turf": "5a673a", "tip": "86904e", "dry": "b8a468",
		"lush": 0.4, "grass": 0.45, "tall": 0.8, "hills": [5, 11.0, 21.0, 5.0, 12.0], "hill_trees": ["tree"],
		"scatter": {"tree": 16, "bush": 14, "branches": 5, "stones": 12, "ore": 8, "barrel": 4, "tires": 3, "bricks": 5}, "shape": Hill.Kind.CRAG, "rocks": 18,
		"foes": {"worker": 5, "runner": 2, "bomber": 1}},
	"X": {"name": "红土峡谷", "biome": 4, "row": 0, "dirt": "b5805e", "turf": "95704a", "tip": "b08c54", "dry": "ceac70",
		"lush": 0.25, "grass": 0.35, "tall": 0.9, "hills": [7, 13.0, 26.0, 8.0, 18.0], "hill_trees": [],
		"scatter": {"tree": 12, "bush": 24, "branches": 6, "stones": 10, "ore": 7, "tires": 3, "barrel": 3, "backpack": 2}, "trees": {"tree": ["yucca_b", "yucca_c", "yucca_a"], "bush": ["sage_b", "sage_a"]}, "shape": Hill.Kind.MESA, "bloom": ["d98a4e", "e8c24a"], "rocks": 20,
		"foes": {"walker": 3, "runner": 2, "wolf": 3}},
	"R": {"name": "江滩", "biome": 1, "row": 7, "dirt": "b8a47e", "turf": "4a663a", "tip": "72904c", "dry": "b4aa60",
		"lush": 0.6, "grass": 0.7, "tall": 1.0, "hills": [2, 9.0, 15.0, 2.0, 4.0], "hill_trees": ["tree"],
		"scatter": {"tree": 32, "bush": 18, "branches": 9, "stones": 8, "ore": 2, "tires": 2, "barrel": 2}, "bloom": ["efd45c", "f1ead2"], "rocks": 8,
		"foes": {"walker": 4, "runner": 1}},
	"W": {"name": "毒雾沼泽", "biome": 5, "row": 9, "dirt": "5a4e3a", "turf": "414d2e", "tip": "76834a", "dry": "a09a5a",
		"lush": 0.95, "grass": 0.9, "tall": 1.25, "hills": [3, 8.0, 15.0, 1.6, 3.6], "hill_trees": ["tree"],
		"scatter": {"tree": 64, "bush": 34, "branches": 12, "stones": 4, "ore": 2, "log_pile": 1, "backpack": 1},
		"trees": {"tree": ["mire_a", "mire_b", "mire_c"], "bush": ["fern", "bush_b"]}, "bloom": ["d8dca0", "9fd8c0"], "rocks": 5,
		"foes": {"walker": 5, "spitter": 3, "fat": 1}},
}


static func of(index: int) -> Dictionary:
	return ALL[WorldMap.land(index)]


## 这种东西在这种地形里用哪个模型，lot 随便给个数，同一个数每次都一样。不是树就返回空的。
static func tree_model(prop: String, land: String, lot: int) -> String:
	if not TREES.has(prop):
		return ""
	var looks: Array = ALL[land].get("trees", {}).get(prop, TREES[prop])
	var title: String = looks[absi(lot) % looks.size()]
	return title
