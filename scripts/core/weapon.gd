class_name Weapon
extends Assembly
## 玩家拼出来的武器。第一件是握把，手握在根部，+Z 是武器的前方。
## 所有属性都由部件和它们的位置推算出来，不单独保存。

const _HAND := Vector3(0, 0, 0.08)
const _NEXT_SHARE := 0.75


## 一根能开火的枪管。
class Muzzle:
	var pose: Transform3D ## 枪口位置，+Z 朝外
	var core: String


## 赤手空拳。
static func fists() -> Weapon:
	return Weapon.new()


func is_empty() -> bool:
	return pieces.is_empty()


func weight() -> float:
	return sum("weight")


## 够得到多远。
func reach() -> float:
	var farthest := 0.0
	for piece in pieces:
		var box := piece.pose * Components.bounds(piece.id)
		for i in 8:
			farthest = maxf(farthest, box.get_endpoint(i).distance_to(_HAND))
	return 1.0 + minf(farthest * 0.7, 1.7)


## 重的、锋利的部件离手越远，砸得越狠。
## 最狠的一件算全额，后面每件依次打折，堆得多有用但不会无限变强。
func melee_damage() -> float:
	var hits: Array[float] = []
	for piece in pieces:
		var info := Components.ALL[piece.id]
		var middle := piece.pose * Components.bounds(piece.id).get_center()
		var leverage := clampf(0.45 + middle.distance_to(_HAND) * 0.65, 0.45, 1.5)
		hits.append((info["damage"] + info.get("sharp", 0)) * leverage)
	hits.sort()
	hits.reverse()
	var total := 8.0
	var share := 1.0
	for hit in hits:
		total += hit * share
		share *= _NEXT_SHARE
	return total


## 挥一次要多少秒。越重越慢，弹簧能加快。
func swing_seconds() -> float:
	return clampf(0.40 + weight() * 0.06 - sum("speed"), 0.28, 1.6)


func shock() -> float:
	return sum("shock")


func fire() -> float:
	return sum("fire")


func stun() -> float:
	return minf(sum("stun"), 2.0)


## 每根管子配一个机构：机构不够时，几根管子共用。多接几根管子，一次就多打几发。
func muzzles() -> Array[Muzzle]:
	var cores: Array[String] = []
	for piece in pieces:
		if Components.ALL[piece.id].has("core"):
			cores.append(Components.ALL[piece.id]["core"])
	var result: Array[Muzzle] = []
	if cores.is_empty():
		return result
	for piece in pieces:
		if not Components.ALL[piece.id].get("tube", false):
			continue
		var muzzle := Muzzle.new()
		muzzle.core = cores[result.size() % cores.size()]
		muzzle.pose = piece.pose.translated_local(Vector3(0, 0, Components.bounds(piece.id).end.z))
		result.append(muzzle)
	return result


func is_gun() -> bool:
	return not muzzles().is_empty()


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
	return longest + sum("range")


## 全部打中时每秒的伤害，用来给玩家比较。
func gun_dps() -> float:
	var total := 0.0
	for muzzle in muzzles():
		var core := Components.CORES[muzzle.core]
		total += core["damage"] * core["shots"]
	return total / fire_seconds() if total > 0.0 else 0.0


## 按拼法自动起名，例如“带电的三管霰弹枪”“喷火马桶圈锤”。
func title() -> String:
	if is_empty():
		return "拳头"
	var name := ""
	if shock() >= 5.0:
		name += "带电"
	if fire() >= 5.0:
		name += "喷火" if not is_gun() else "燃烧"
	var barrels := muzzles()
	if not barrels.is_empty():
		var counts: Array[String] = ["", "", "双管", "三管", "四管", "五管", "六管"]
		name += counts[barrels.size()] if barrels.size() < counts.size() else "疯狂多管"
		return name + Components.CORES[barrels[0].core]["name"] + "枪"
	var main := 0
	for i in pieces.size():
		if _presence(i) > _presence(main) or main == 0 and pieces.size() > 1 and i > 0:
			main = i
	var info := Components.ALL[pieces[main].id]
	if pieces.size() == 1:
		return name + info["name"]
	if sum("sharp") > sum("damage"):
		return name + info["name"] + ("长矛" if reach() > 2.3 else "砍刀")
	return name + info["name"] + ("巨锤" if weight() > 6.0 else "锤")


## 数值说明，给拼装界面用。
func summary() -> String:
	var texts: Array[String] = [
		"近战伤害 %d" % roundi(melee_damage()),
		"%.1f 下/秒" % (1.0 / swing_seconds()),
		"够到 %.1f 米" % reach(),
		"重 %.1f 公斤" % weight(),
	]
	if is_gun():
		texts.append("枪：每秒伤害 %d，射程 %d 米，每次耗弹 %s" % [
			roundi(gun_dps()), roundi(fire_range()), str(snappedf(ammo_per_shot(), 0.5))])
	if shock() > 0.0:
		texts.append("电击 %d" % roundi(shock()))
	if fire() > 0.0:
		texts.append("点燃 %d" % roundi(fire()))
	if stun() > 0.0:
		texts.append("震晕 %.1f 秒" % stun())
	return "  ".join(texts)


func _presence(index: int) -> float:
	var info := Components.ALL[pieces[index].id]
	return info["damage"] + info.get("sharp", 0) if index > 0 else 0.0
