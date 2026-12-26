class_name Blood
extends RefCounted
## 六个首领的血样，和合成机旁边插试管的架子。模型由 tools/art/blood.py 做，id 是首领编号。
## 首领都打过以后才凑得齐六支，交一份亮一支。

## 架子上从左到右的顺序。
const ORDER: Array[String] = ["croaker", "oiler", "alpha", "captain", "foreman", "zero"]
## 架子占地宽、深和高，正面朝 +Z，原点在脚底正中。
const RACK := Vector3(1.90, 1.52, 0.56)
## 血样各自的颜色，和瓶子里的血一致，界面上写名字、画光点时用。
const TINTS: Dictionary[String, Color] = {
	"croaker": Color(0.50, 0.88, 0.11), "oiler": Color(1.00, 0.48, 0.07), "alpha": Color(0.37, 0.88, 1.00),
	"captain": Color(0.48, 0.30, 1.00), "foreman": Color(0.88, 0.09, 0.16), "zero": Color(1.00, 0.89, 0.23),
}


## 掉在地上的一份，高约 0.6 米，底在 0。
static func sample(id: String) -> Array:
	return [Sculpts.part("blood_" + id)]


## 架子，given 里写着的几支已经交了，亮着。
static func rack(given: Array) -> Array:
	var parts: Array = [Sculpts.part("blood_rack")]
	for id in ORDER:
		if id in given:
			parts.append(Sculpts.part("blood_tube_" + id))
	return parts
