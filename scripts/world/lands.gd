class_name Lands
extends RefCounted
## 十一种地形各长什么样：地面和草的颜色、散着什么、有没有土坡、几只丧尸。哪一格是哪种写在 WorldMap 里。

## biome 是 ZonePlan.ZONES 里最像的一种，天色、声音、丧尸种类跟着它走。
## dirt 泥土色    turf 草皮色    tip、dry 草尖和枯草色    lush 草皮占多少    grass 草有多密    tall 草有多高    cliff 坡上露出来的石头
## hills 一格里几座土坡：[几座, 最小半径, 最大半径, 最矮, 最高]    shape 是土坡、红岩还是石头山    hill_trees 坡上长什么    scatter 散着什么    rocks 几处石头
## trees 树在这里长什么样，没写的用 TREES    bloom 两种野花的颜色，没写就不开花
## 同一种树有两个样子，轮着用。
const TREES: Dictionary[String, Array] = {"pine": ["pine_a", "pine_c"], "tree": ["tree_b", "tree_a"], "bush": ["bush_a", "bush_b"]}
const ALL: Dictionary[String, Dictionary] = {
	"C": {"name": "城区", "biome": 0, "dirt": "8b7c62", "turf": "606c36", "tip": "93a644", "dry": "cdb858", "cliff": "8a8076",
		"lush": 0.62, "grass": 0.6, "tall": 0.8, "hills": [], "hill_trees": [],
		"scatter": {"tree": 9, "bush": 9, "branches": 3, "stones": 4}, "rocks": 0,
		"foes": {"walker": 6, "runner": 2}},
	"F": {"name": "麦田草坡", "biome": 1, "dirt": "93794c", "turf": "6d8433", "tip": "a9bf48", "dry": "dcc458", "cliff": "9a8a6c",
		"lush": 0.95, "grass": 1.0, "tall": 1.05, "hills": [6, 11.0, 24.0, 3.0, 8.0], "hill_trees": ["tree", "tree", "pine"],
		"scatter": {"tree": 15, "pine": 5, "bush": 20, "branches": 8, "stones": 7, "ore": 3, "backpack": 1}, "bloom": ["a98fd0", "f1ead2"], "rocks": 11,
		"foes": {"walker": 4, "wolf": 3}},
	"N": {"name": "黑松山林", "biome": 5, "dirt": "6a5437", "turf": "42602b", "tip": "7fa03c", "dry": "bcae48", "cliff": "6f6a63",
		"lush": 0.85, "grass": 1.0, "tall": 1.1, "hills": [6, 13.0, 25.0, 5.0, 12.0], "hill_trees": ["pine"],
		"scatter": {"pine": 100, "bush": 22, "branches": 9, "stones": 8, "ore": 3, "log_pile": 2, "backpack": 1}, "bloom": ["8fa6dc", "f1ead2"], "rocks": 12,
		"foes": {"walker": 3, "wolf": 5, "spitter": 1}},
	"B": {"name": "桦树林", "biome": 5, "dirt": "8a6c42", "turf": "8a7a34", "tip": "c9a63e", "dry": "e0b045", "cliff": "8d8272",
		"lush": 0.8, "grass": 0.8, "tall": 0.9, "hills": [4, 11.0, 20.0, 3.0, 7.0], "hill_trees": ["tree"],
		"scatter": {"tree": 82, "bush": 16, "branches": 9, "stones": 7, "ore": 3, "log_pile": 1, "backpack": 1}, "trees": {"tree": ["birch_a", "birch_b"]}, "bloom": ["e8c24a", "f1ead2"], "rocks": 7,
		"foes": {"walker": 3, "wolf": 4, "spitter": 1}},
	"D": {"name": "焦林", "biome": 3, "dirt": "4d4641", "turf": "5b5545", "tip": "7d7550", "dry": "9a8a58", "cliff": "57504c",
		"lush": 0.35, "grass": 0.3, "tall": 0.7, "hills": [5, 10.0, 20.0, 3.0, 7.0], "hill_trees": ["pine"],
		"scatter": {"pine": 72, "bush": 6, "branches": 12, "stones": 9, "ore": 6, "backpack": 2}, "trees": {"pine": ["burnt_a", "burnt_b"], "tree": ["burnt_b", "burnt_a"]}, "rocks": 14,
		"foes": {"walker": 5, "spitter": 2, "runner": 2, "fat": 1}},
	"L": {"name": "芦苇湖", "biome": 1, "dirt": "8c7a52", "turf": "55752f", "tip": "93b545", "dry": "cdbb58", "cliff": "8d8272",
		"lush": 0.9, "grass": 1.0, "tall": 1.2, "hills": [3, 9.0, 17.0, 2.0, 5.0], "hill_trees": ["tree"],
		"scatter": {"tree": 42, "bush": 24, "branches": 7, "stones": 7, "ore": 3, "backpack": 1}, "trees": {"tree": ["tree_b", "birch_a"]}, "bloom": ["efd45c", "f1ead2"], "rocks": 9,
		"foes": {"walker": 4, "wolf": 2, "spitter": 1}},
	"S": {"name": "雪松高地", "biome": 3, "dirt": "a4aeb9", "turf": "b6c3cf", "tip": "b9c4a8", "dry": "d6cfae", "cliff": "7f8790",
		"lush": 0.9, "grass": 0.12, "tall": 0.7, "hills": [6, 13.0, 25.0, 6.0, 14.0], "hill_trees": ["pine"],
		"scatter": {"pine": 82, "bush": 3, "branches": 6, "stones": 7, "ore": 5, "backpack": 2}, "trees": {"pine": ["snow_a", "snow_b"], "tree": ["snow_b", "snow_a"]}, "rocks": 12,
		"foes": {"walker": 3, "riot": 2, "spitter": 2, "runner": 2}},
	"M": {"name": "采石岭", "biome": 2, "dirt": "857c70", "turf": "6b6d48", "tip": "9a9c4c", "dry": "c8b05c", "cliff": "7d766d",
		"lush": 0.3, "grass": 0.35, "tall": 0.8, "hills": [4, 12.0, 20.0, 7.0, 14.0], "hill_trees": ["pine"],
		"scatter": {"pine": 30, "bush": 10, "branches": 4, "stones": 12, "ore": 8}, "shape": Hill.Kind.CRAG, "rocks": 20,
		"foes": {"worker": 4, "runner": 2, "wolf": 2}},
	"Q": {"name": "采石场", "biome": 2, "dirt": "94866c", "turf": "67693c", "tip": "9a9c4c", "dry": "c8b05c", "cliff": "8e8474",
		"lush": 0.4, "grass": 0.45, "tall": 0.8, "hills": [5, 11.0, 21.0, 5.0, 12.0], "hill_trees": ["tree"],
		"scatter": {"tree": 16, "bush": 14, "branches": 5, "stones": 12, "ore": 8, "barrel": 4, "tires": 3, "bricks": 5}, "shape": Hill.Kind.CRAG, "rocks": 18,
		"foes": {"worker": 5, "runner": 2, "bomber": 1}},
	"X": {"name": "红土峡谷", "biome": 4, "dirt": "a8653f", "turf": "8a7f42", "tip": "bfae52", "dry": "dcc068", "cliff": "a8593a",
		"lush": 0.25, "grass": 0.35, "tall": 0.9, "hills": [7, 13.0, 26.0, 8.0, 18.0], "hill_trees": [],
		"scatter": {"tree": 8, "bush": 24, "branches": 6, "stones": 10, "ore": 7, "tires": 3, "barrel": 3, "backpack": 2}, "shape": Hill.Kind.MESA, "bloom": ["d98a4e", "e8c24a"], "rocks": 20,
		"foes": {"walker": 3, "runner": 2, "wolf": 3}},
	"R": {"name": "江滩", "biome": 1, "dirt": "a8956a", "turf": "71803c", "tip": "a8b54c", "dry": "d8c466", "cliff": "938772",
		"lush": 0.6, "grass": 0.7, "tall": 1.0, "hills": [2, 9.0, 15.0, 2.0, 4.0], "hill_trees": ["tree"],
		"scatter": {"tree": 32, "bush": 18, "branches": 9, "stones": 8, "ore": 2, "tires": 2, "barrel": 2}, "bloom": ["efd45c", "f1ead2"], "rocks": 8,
		"foes": {"walker": 4, "runner": 1}},
}


static func of(index: int) -> Dictionary:
	return ALL[WorldMap.land(index)]


## 这种东西在这种地形里用哪个模型，lot 随便给个数，同一个数每次都一样。不是树就返回空的。
static func tree_model(prop: String, land: String, lot: int) -> String:
	if not TREES.has(prop):
		return ""
	var looks: Array = ALL[land].get("trees", {}).get(prop, TREES[prop])
	return looks[absi(lot) % looks.size()]
