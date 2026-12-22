class_name Weapon
extends RefCounted
## 随便挑几件部件合成的武器。放什么都行，合出来自动变成一把像样的家伙：
## 斧、锤、矛、枪……由 options() 按部件判断，外形在 WeaponModels 里。
## 同一堆部件能变成好几种时，玩家可以换。属性都由部件和种类推算，不单独保存。

const LIMIT := 8

## 适合当手柄的长条部件。
const HANDLES: Array[String] = ["pipe", "plank", "table_leg", "mop", "sign_pole", "rebar", "hoe", "umbrella"]
## 尖的，配长杆是长矛。
const _TIPS: Array[String] = ["knife", "glass_shard"]

## 每一种武器的特点。power 伤害倍数    pace 出手时间倍数    reach 够到几米
## targets 一下最多打几个    break 拆东西的速度倍数    shock、stun 自带的效果
const KINDS: Dictionary[String, Dictionary] = {
	"fists": {"name": "拳头", "power": 1.0, "pace": 1.0, "reach": 1.6, "note": "赤手空拳"},
	"club": {"name": "短棍", "power": 1.1, "pace": 0.9, "reach": 1.9, "note": "顺手"},
	"staff": {"name": "长棍", "power": 1.1, "pace": 0.9, "reach": 2.5, "targets": 4, "note": "够得远，一扫一片"},
	"machete": {"name": "砍刀", "power": 1.2, "pace": 0.75, "reach": 1.9, "note": "出手快"},
	"axe": {"name": "战斧", "power": 1.35, "pace": 1.0, "reach": 2.1, "break": 1.4, "note": "砍得狠，拆东西快"},
	"hammer": {"name": "战锤", "power": 1.3, "pace": 1.1, "reach": 2.1, "break": 1.4, "stun": 0.4, "note": "能砸晕，拆东西快"},
	"mace": {"name": "狼牙棒", "power": 1.4, "pace": 1.0, "reach": 2.0, "note": "又重又扎"},
	"spear": {"name": "长矛", "power": 1.15, "pace": 0.85, "reach": 2.8, "note": "离得远也能捅到"},
	"scythe": {"name": "大镰刀", "power": 1.2, "pace": 1.1, "reach": 2.5, "targets": 6, "note": "一下割倒一片"},
	"greatsword": {"name": "巨剑", "power": 1.35, "pace": 1.2, "reach": 2.6, "targets": 5, "note": "大范围横扫"},
	"chainsaw": {"name": "链锯", "power": 0.55, "pace": 0.32, "reach": 1.9, "break": 2.0, "note": "不停地锯，拆东西最快"},
	"baton": {"name": "电棍", "power": 1.1, "pace": 0.8, "reach": 1.9, "shock": 5.0, "note": "一碰就麻"},
	"gauntlet": {"name": "拳套", "power": 1.15, "pace": 0.6, "reach": 1.7, "stun": 0.3, "note": "连打带晕"},
	"pistol": {"name": "手枪", "power": 0.7, "pace": 0.9, "reach": 1.8, "note": "轻便"},
	"smg": {"name": "冲锋枪", "power": 0.7, "pace": 0.9, "reach": 1.8, "note": "几根管子一起打"},
	"gatling": {"name": "加特林", "power": 0.8, "pace": 1.2, "reach": 1.9, "note": "火力最猛，也最费弹药"},
	"rifle": {"name": "狙击枪", "power": 0.8, "pace": 1.0, "reach": 2.0, "note": "打得最远"},
	"shotgun": {"name": "霰弹枪", "power": 0.9, "pace": 1.0, "reach": 2.0, "note": "近处一喷一片"},
	"flamer": {"name": "喷火器", "power": 0.8, "pace": 1.1, "reach": 1.9, "note": "烧成一片"},
	"arc": {"name": "电弧枪", "power": 0.8, "pace": 1.0, "reach": 1.9, "note": "电一个，麻一串"},
}

const _NEXT_SHARE := 0.75


## 一根能开火的枪管。
class Muzzle:
	var pose: Transform3D ## 枪口位置，+Z 朝外
	var core: String


## 放进去的部件，按放的先后排。
var ids: Array[String] = []
## 玩家选的种类；空的，或者部件变了做不成这种，就用最合适的那种。
var style := ""


## 赤手空拳。
static func fists() -> Weapon:
	return Weapon.new()


static func of(parts: Array[String]) -> Weapon:
	var weapon := Weapon.new()
	for id in parts:
		weapon.add(id)
	return weapon


func is_empty() -> bool:
	return ids.is_empty()


func is_full() -> bool:
	return ids.size() >= LIMIT


func add(id: String) -> bool:
	if is_full() or not Components.ALL.has(id):
		return false
	ids.append(id)
	return true


func remove(index: int) -> String:
	return ids.pop_at(index)


func copy() -> Weapon:
	var result := Weapon.of(ids)
	result.style = style
	return result


# ---- 变成什么 ----

func kind() -> String:
	var all := options()
	return style if style in all else all[0]


func info() -> Dictionary:
	return KINDS[kind()]


## 这堆部件能变成的种类，最合适的排最前面。
func options() -> Array[String]:
	if is_empty():
		return ["fists"]
	var tubes := tube_ids().size()
	var cores := _with("core")
	if tubes > 0 and not cores.is_empty():
		return _guns(Components.ALL[cores[0]]["core"], tubes)
	var result: Array[String] = []
	var long := ids.filter(func(id: String) -> bool: return id in HANDLES).size()
	var blades := ids.filter(func(id: String) -> bool: return Components.ALL[id].get("sharp", 0) >= 9)
	var plates := _with("plate").filter(func(id: String) -> bool: return id != "tire")
	var heads := ids.filter(func(id: String) -> bool: return not id in HANDLES and not id in blades and not id in plates)
	if "saw_blade" in ids and "engine" in ids:
		result.append("chainsaw")
	if "sickle" in ids and long > 0:
		result.append("scythe")
	if "boxing" in ids:
		result.append("gauntlet")
	if long == 0:
		if not blades.is_empty():
			result.append("machete")
		if not heads.is_empty() or not plates.is_empty():
			result.append("hammer")
		return result
	if "nails" in ids or blades.size() >= 2 and not heads.is_empty():
		result.append("mace")
	if not plates.is_empty():
		result.append("greatsword")
	if not blades.is_empty():
		var tipped := blades.any(func(id: String) -> bool: return id in _TIPS)
		result.append("spear" if tipped else "axe")
		result.append("axe" if tipped else "spear")
	# 除了电瓶还有别的重东西时，先当锤头。
	var powered := heads.filter(func(id: String) -> bool: return id in ["battery", "coil"])
	if not powered.is_empty() and powered.size() == heads.size():
		result.append("baton")
	if not heads.is_empty():
		result.append("hammer")
	if not powered.is_empty() and not "baton" in result:
		result.append("baton")
	if long >= 2:
		result.append("staff")
	if result.is_empty():
		result.append("club")
	return result


static func _guns(core: String, tubes: int) -> Array[String]:
	match core:
		"shotgun":
			return ["shotgun"]
		"flame":
			return ["flamer"]
		"shock":
			return ["arc"]
	if tubes >= 4:
		return ["gatling", "smg"]
	if tubes >= 2:
		return ["smg", "rifle"]
	return ["rifle", "pistol"]


## 换成下一种能变的样子。
func next_style() -> void:
	var all := options()
	style = all[(all.find(kind()) + 1) % all.size()]


## 接下来放什么会变成什么，给合成界面用。
func advice() -> String:
	if is_empty():
		return "想放什么放什么。长条的当手柄，发射机构加管子就是枪。"
	if is_full():
		return "放满 %d 件了。" % LIMIT
	if is_gun():
		return "再加管子一次打得更多，加望远镜打得更远。"
	if not _with("core").is_empty():
		return "再放一根管子就是枪：水管、排气管、花洒都行。"
	if "saw_blade" in ids and not "engine" in ids:
		return "再放一台发动机，就能变成链锯。"
	if not ids.any(func(id: String) -> bool: return id in HANDLES):
		return "再放一件长条的当手柄，能变的样子更多。"
	if ids.size() == 1:
		return "放锋利的变战斧、长矛，放沉的变战锤，放板子变巨剑。"
	return "越重越锋利伤害越高。电瓶带电，煤气罐带火。"


# ---- 数值 ----

func sum(key: String) -> float:
	var total := 0.0
	for id in ids:
		total += Components.ALL[id].get(key, 0.0)
	return total


func weight() -> float:
	return sum("weight")


## 够得到多远。
func reach() -> float:
	return info()["reach"]


## 最狠的一件算全额，后面每件依次打折，堆得多有用但不会无限变强。
func melee_damage() -> float:
	var hits: Array[float] = []
	for id in ids:
		hits.append(Components.ALL[id]["damage"] + Components.ALL[id].get("sharp", 0))
	hits.sort()
	hits.reverse()
	var total := 8.0
	var share := 1.0
	for hit in hits:
		total += hit * share
		share *= _NEXT_SHARE
	return total * info()["power"]


## 挥一次要多少秒。越重越慢，弹簧能加快。
func swing_seconds() -> float:
	return clampf((0.40 + weight() * 0.06 - sum("speed")) * info()["pace"], 0.2, 1.5)


## 一下最多打几个。
func targets() -> int:
	return info().get("targets", 3)


## 拆东西的速度倍数。
func break_speed() -> float:
	return (1.0 + clampf(melee_damage() / 60.0, 0.0, 1.2)) * info().get("break", 1.0)


func shock() -> float:
	return sum("shock") + info().get("shock", 0.0)


func fire() -> float:
	return sum("fire")


func stun() -> float:
	return minf(sum("stun") + info().get("stun", 0.0), 2.0)


# ---- 枪 ----

func tube_ids() -> Array[String]:
	return ids.filter(func(id: String) -> bool: return Components.ALL[id].get("tube", false))


## 枪管长度，模型和枪口位置都按它来。
func barrel_length() -> float:
	return {"rifle": 0.95, "gatling": 0.70, "shotgun": 0.72, "pistol": 0.26, "smg": 0.40}.get(kind(), 0.55)


## 每根枪管离中轴多远：加特林围成一圈，其他的并排，多了叠两层。
func barrel_offsets() -> Array[Vector2]:
	var count := tube_ids().size()
	var result: Array[Vector2] = []
	for i in count:
		if kind() == "gatling":
			result.append(Vector2.from_angle(TAU * i / count + PI * 0.5) * 0.085)
			continue
		var per_row := count if count <= 3 else ceili(count / 2.0)
		var row := i / per_row
		var in_row := mini(per_row, count - row * per_row)
		result.append(Vector2((i % per_row - (in_row - 1) * 0.5) * 0.085, row * 0.085))
	return result


## 每根管子配一个机构：机构不够时，几根管子共用。多接几根管子，一次就多打几发。
func muzzles() -> Array[Muzzle]:
	var cores := _with("core")
	var result: Array[Muzzle] = []
	if cores.is_empty():
		return result
	for offset in barrel_offsets():
		var muzzle := Muzzle.new()
		muzzle.core = Components.ALL[cores[result.size() % cores.size()]]["core"]
		muzzle.pose = Transform3D(Basis.IDENTITY, Vector3(offset.x, WeaponModels.BARREL_Y + offset.y, WeaponModels.BARREL_Z + barrel_length()))
		result.append(muzzle)
	return result


func is_gun() -> bool:
	return not tube_ids().is_empty() and not _with("core").is_empty()


## 开一次火的间隔，取最慢的机构。
func fire_seconds() -> float:
	var slowest := 0.0
	for muzzle in muzzles():
		slowest = maxf(slowest, Components.CORES[muzzle.core]["cooldown"])
	return maxf(0.08, slowest * (1.0 - minf(0.5, sum("speed"))))


func ammo_per_shot() -> float:
	var total := 0.0
	for muzzle in muzzles():
		total += Components.CORES[muzzle.core]["ammo"]
	return total


func fire_range() -> float:
	var longest := 0.0
	for muzzle in muzzles():
		longest = maxf(longest, Components.CORES[muzzle.core]["range"])
	return longest + sum("range") + (8.0 if kind() == "rifle" else 0.0)


## 全部打中时每秒的伤害，用来给玩家比较。
func gun_dps() -> float:
	var total := 0.0
	for muzzle in muzzles():
		var core := Components.CORES[muzzle.core]
		total += core["damage"] * core["shots"]
	return total / fire_seconds() if total > 0.0 else 0.0


# ---- 名字和说明 ----

## 按部件和种类起名，例如“带电圆锯片战斧”“双管霰弹枪”。
func title() -> String:
	if is_empty():
		return "拳头"
	var name := ""
	if sum("shock") >= 5.0 and not kind() in ["baton", "arc"]:
		name += "带电"
	if sum("fire") >= 5.0 and kind() != "flamer":
		name += "燃烧"
	if is_gun():
		var counts: Array[String] = ["", "", "双管", "三管", "四管", "五管", "六管", "七管"]
		return name + counts[mini(tube_ids().size(), counts.size() - 1)] + info()["name"]
	if kind() in ["chainsaw", "scythe", "gauntlet", "baton"]:
		return name + info()["name"]
	if ids.size() == 1 and kind() == "club":
		return name + Components.ALL[ids[0]]["name"]
	return name + Components.ALL[main_part()]["name"] + info()["name"]


## 当头的那一件：名字和外形都看它。
func main_part() -> String:
	match kind():
		"chainsaw":
			return "saw_blade"
		"scythe":
			return "sickle"
		"gauntlet":
			return "boxing"
	var wanted := func(id: String) -> float:
		var part := Components.ALL[id]
		var sharp: float = part.get("sharp", 0)
		match kind():
			"axe", "machete":
				return sharp
			"spear":
				return sharp + (20.0 if id in _TIPS else 0.0)
			"greatsword":
				return part.get("plate", 0) * 10.0 + part["damage"]
			"baton":
				return part.get("shock", 0)
			"club", "staff":
				return 0.0
		return -1.0 if id in HANDLES else part["damage"] - sharp * 0.5
	var best := ids[0]
	for id in ids:
		if wanted.call(id) > wanted.call(best):
			best = id
	return best


## 当手柄的那一件，没有就是空的。
func handle_part() -> String:
	for id in ids:
		if id in HANDLES:
			return id
	return ""


## 数值说明，给合成界面用。
func summary() -> String:
	var texts: Array[String] = [
		"近战伤害 %d" % roundi(melee_damage()),
		"%.1f 下/秒" % (1.0 / swing_seconds()),
		"够到 %.1f 米" % reach(),
		"拆东西 ×%.1f" % break_speed(),
	]
	if is_gun():
		texts.push_front("枪：每秒伤害 %d，射程 %d 米，每次耗弹 %s" % [
			roundi(gun_dps()), roundi(fire_range()), str(snappedf(ammo_per_shot(), 0.5))])
	if shock() > 0.0:
		texts.append("电击 %d" % roundi(shock()))
	if fire() > 0.0:
		texts.append("点燃 %d" % roundi(fire()))
	if stun() > 0.0:
		texts.append("震晕 %.1f 秒" % stun())
	return "  ".join(texts)


# ---- 存档 ----

func to_dict() -> Dictionary:
	return {"ids": ids, "style": style}


## 0.4.0 及更早的存档里是一串带位置的部件，只取编号。返回装不下、要退给玩家的部件。
func load_data(data: Variant) -> Array[String]:
	var spare: Array[String] = []
	ids.clear()
	if data is Dictionary:
		style = str(data.get("style", ""))
		data = data.get("ids")
	for item: Variant in data if data is Array else []:
		var id := str(item.get("id")) if item is Dictionary else str(item)
		if Components.ALL.has(id) and not add(id):
			spare.append(id)
	return spare


func _with(key: String) -> Array[String]:
	return ids.filter(func(id: String) -> bool: return Components.ALL[id].has(key))
