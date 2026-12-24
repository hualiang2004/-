class_name WeaponModels
extends RefCounted
## 每种武器的外形。先画一把干净、认得出来的武器，再把当头的部件做成它的头，
## 其余部件缩小了整齐地绑在固定的位置上，放什么进去都不会乱。
## 手握在原点附近，+Z 是前方，挥下去时 -Y 先碰到东西。写法见 Shapes。

const _S := preload("res://scripts/art/shapes.gd")
const FLAT := Vector3(90, 0, 0) ## 圆柱放倒，朝向 +Z
const _DOWN := Vector3(180, 0, 0) ## 刃口朝 -Y

## 枪管从哪里伸出来，枪口位置也按它算。
const BARREL_Y := 0.04
const BARREL_Z := 0.22

const _GRIP := Color(0.16, 0.13, 0.11)
const _BLADE := Color(0.74, 0.77, 0.79)

## 手柄有多长。
const _LENGTH: Dictionary[String, float] = {
	"club": 0.80, "staff": 1.70, "axe": 0.95, "hammer": 0.95, "mace": 0.80, "spear": 1.55,
	"scythe": 1.35, "baton": 0.62, "machete": 0.10, "greatsword": 0.18,
}


static func build(weapon: Weapon) -> MeshInstance3D:
	var parts := parts_of(weapon)
	return Shapes.add_mesh(null, null if parts.is_empty() else Shapes.merge(parts, false))


static func parts_of(weapon: Weapon) -> Array:
	if weapon.is_empty():
		return []
	# 照特殊图纸做的有自己的样子。
	var special := Trophies.weapon_parts(str(weapon.get("plan")), weapon)
	if not special.is_empty():
		return special
	var parts: Array = []
	var used: Array[String] = []
	var kind := weapon.kind()
	match kind:
		"machete":
			_machete(parts, weapon, used)
		"axe":
			_axe(parts, weapon, used)
		"hammer":
			_hammer(parts, weapon, used)
		"mace":
			_mace(parts, weapon, used)
		"spear":
			_spear(parts, weapon, used)
		"scythe":
			_scythe(parts, weapon, used)
		"greatsword":
			_greatsword(parts, weapon, used)
		"chainsaw":
			_chainsaw(parts, weapon, used)
		"baton":
			_baton(parts, weapon, used)
		"gauntlet":
			_gauntlet(parts, weapon, used)
		"club", "staff":
			_stick(parts, weapon, used)
		_:
			_gun(parts, weapon, used)
	_extras(parts, weapon, used)
	return parts


## 部件缩到最长边为 size，中心放在 at。
static func _mini(parts: Array, id: String, at: Vector3, size: float, turn := Vector3.ZERO) -> void:
	var box := Components.bounds(id)
	var scale := size / maxf(box.size.x, maxf(box.size.y, box.size.z))
	var basis := Basis.from_euler(turn * (PI / 180.0))
	for part: Array in Shapes.posed(Components.ALL[id]["parts"], Transform3D(basis, Vector3.ZERO)):
		var offset: Vector3 = part[0] - basis * box.get_center()
		parts.append([at + offset * scale, part[1] * scale, part[2], part[3], part[4]])


## 没当成头和手柄的部件，按顺序绑在固定位置，左右对称着来。
static func _extras(parts: Array, weapon: Weapon, used: Array[String]) -> void:
	var left := weapon.ids.duplicate()
	for id in used:
		left.erase(id)
	var spots := _spots(weapon)
	for i in mini(left.size(), spots.size()):
		var spot: Vector3 = spots[i]
		_mini(parts, left[i], spot, 0.15)
		# 一圈铁箍，看着是绑牢的。
		parts.append([Vector3(spot.x * 0.4, spot.y * 0.4, spot.z), Vector3(absf(spot.x) * 1.2 + 0.075, absf(spot.y) * 1.2 + 0.075, 0.03), _S.DARK_STEEL])


static func _spots(weapon: Weapon) -> Array:
	var kind := weapon.kind()
	if weapon.is_gun():
		var y := BARREL_Y + 0.14
		return [Vector3(0, y, 0.10), Vector3(0.11, 0.02, 0.12), Vector3(-0.11, 0.02, 0.12), Vector3(0, y, 0.30),
			Vector3(0.11, 0.02, 0.30), Vector3(-0.11, 0.02, 0.30), Vector3(0, y, -0.08)]
	match kind:
		"gauntlet":
			return [Vector3(0, 0.12, 0.02), Vector3(0.13, 0, 0.02), Vector3(-0.13, 0, 0.02), Vector3(0, -0.12, 0.02),
				Vector3(0, 0.12, -0.12), Vector3(0.12, 0, -0.12), Vector3(-0.12, 0, -0.12)]
		"chainsaw":
			return [Vector3(0.14, 0.02, 0.10), Vector3(-0.14, 0.02, 0.10), Vector3(0.14, 0.02, 0.26), Vector3(-0.14, 0.02, 0.26),
				Vector3(0, 0.17, 0.06), Vector3(0, 0.10, 0.45), Vector3(0, 0.10, 0.62)]
		"machete", "greatsword":
			return [Vector3(0, 0, -0.20), Vector3(0.05, 0, 0.26), Vector3(-0.05, 0, 0.26), Vector3(0.05, 0, 0.42),
				Vector3(-0.05, 0, 0.42), Vector3(0.05, 0, 0.58), Vector3(-0.05, 0, 0.58)]
	# 长柄武器：从头往手的方向一对对排。
	var end: float = _LENGTH[kind]
	var result: Array = []
	for i in 4:
		var z := end - 0.26 - i * 0.16
		if z < 0.24:
			break
		result.append(Vector3(0.075, 0, z))
		result.append(Vector3(-0.075, 0, z))
	return result + [Vector3(0, 0, -0.20)]


## 部件上最大一块的颜色。
static func _color(id: String) -> Color:
	var best: Array = Components.ALL[id]["parts"][0]
	for part: Array in Components.ALL[id]["parts"]:
		if part[1].x * part[1].y * part[1].z > best[1].x * best[1].y * best[1].z:
			best = part
	return best[2]


## 手柄：颜色随放进去的长条部件，手握的地方缠布。
static func _handle(parts: Array, weapon: Weapon, used: Array[String], end: float, thick := 0.05) -> void:
	var id := weapon.handle_part()
	var color := _S.WOOD
	if id != "":
		used.append(id)
		color = _color(id)
	parts.append([Vector3(0, 0, (end - 0.16) * 0.5), Vector3(thick, end + 0.16, thick), color, _S.ROD, FLAT])
	parts.append([Vector3(0, 0, 0.06), Vector3(thick + 0.014, 0.26, thick + 0.014), _GRIP, _S.ROD, FLAT])
	for i in 4:
		parts.append([Vector3(0, 0, -0.03 + i * 0.06), Vector3(thick + 0.022, 0.014, thick + 0.022), _S.CLOTH, _S.ROD, FLAT])
	parts.append([Vector3(0, 0, -0.16), Vector3(thick + 0.03, 0.04, thick + 0.03), _S.DARK_STEEL, _S.ROD, FLAT])


static func _collar(parts: Array, z: float, size := 0.09, length := 0.12) -> void:
	parts.append([Vector3(0, 0, z), Vector3(size, length, size), _S.DARK_STEEL, _S.ROD, FLAT])


static func _stick(parts: Array, weapon: Weapon, used: Array[String]) -> void:
	var end: float = _LENGTH[weapon.kind()]
	if weapon.ids.size() == 1:
		# 只有一件时就是它自己。
		used.append(weapon.ids[0])
		parts.append_array(Shapes.posed(Components.ALL[weapon.ids[0]]["parts"], Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.14))))
		parts.append([Vector3(0, 0, 0.06), Vector3(0.075, 0.22, 0.075), _GRIP, _S.ROD, FLAT])
		return
	_handle(parts, weapon, used, end, 0.055)
	for id in weapon.ids:
		# 两根以上的长条接成一根，中间用铁箍连着。
		if id in Weapon.HANDLES and not id in used:
			used.append(id)
			parts.append([Vector3(0, 0, end * 0.74), Vector3(0.062, end * 0.5, 0.062), _color(id), _S.ROD, FLAT])
	_collar(parts, end * 0.49)
	_collar(parts, end - 0.03, 0.085, 0.10)


static func _axe(parts: Array, weapon: Weapon, used: Array[String]) -> void:
	var end := _LENGTH["axe"]
	var head := weapon.main_part()
	_handle(parts, weapon, used, end)
	used.append(head)
	var z := end - 0.13
	_collar(parts, z, 0.10, 0.20)
	# 斧身厚、斧刃薄，再叠一条发亮的刃。
	parts.append([Vector3(0, -0.15, z), Vector3(0.065, 0.24, 0.36), _S.STEEL, _S.FLARE, _DOWN])
	parts.append([Vector3(0, -0.285, z), Vector3(0.022, 0.05, 0.38), _BLADE, _S.WEDGE, _DOWN])
	parts.append([Vector3(0, 0.12, z), Vector3(0.08, 0.18, 0.08), _S.DARK_STEEL, _S.CONE])
	for side: float in [1.0, -1.0]:
		_mini(parts, head, Vector3(side * 0.035, -0.12, z), 0.17, Vector3(0, 0, 90))


static func _hammer(parts: Array, weapon: Weapon, used: Array[String]) -> void:
	var head := weapon.main_part()
	var light: bool = Components.ALL[head]["weight"] < 2.0
	var size := 0.32 if light else 0.42
	_handle(parts, weapon, used, _LENGTH["hammer"], 0.055)
	if not head in used:
		used.append(head)
	var z: float = _LENGTH["hammer"] - 0.02
	_mini(parts, head, Vector3(0, 0, z), size)
	# 两头包上铁锤面，中间一根铁芯，什么东西当头都像把锤子。
	parts.append([Vector3(0, 0, z), Vector3(0.09, size + 0.12, 0.09), _S.DARK_STEEL, _S.ROD])
	for side: float in [1.0, -1.0]:
		parts.append([Vector3(0, side * (size * 0.5 + 0.05), z), Vector3(0.20, 0.08, 0.20), _S.STEEL, _S.ROD])
		parts.append([Vector3(0, side * (size * 0.5 + 0.005), z), Vector3(0.15, 0.03, 0.15), _S.DARK_STEEL, _S.ROD])
	_collar(parts, z - 0.18, 0.09, 0.14)


static func _mace(parts: Array, weapon: Weapon, used: Array[String]) -> void:
	var head := weapon.main_part()
	_handle(parts, weapon, used, _LENGTH["mace"], 0.055)
	if not head in used:
		used.append(head)
	used.append("nails")
	var z: float = _LENGTH["mace"] + 0.06
	parts.append([Vector3(0, 0, z), Vector3(0.20, 0.34, 0.20), _color(head), _S.ROD, FLAT])
	for ring: float in [-0.13, 0.0, 0.13]:
		parts.append([Vector3(0, 0, z + ring), Vector3(0.215, 0.03, 0.215), _S.DARK_STEEL, _S.ROD, FLAT])
	for i in 18:
		var out := Vector3.UP.rotated(Vector3.BACK, TAU * (i % 6 + (0.5 if i / 6 == 1 else 0.0)) / 6.0)
		parts.append([out * 0.145 + Vector3(0, 0, z - 0.09 + 0.09 * (i / 6)), Vector3(0.045, 0.12, 0.045), _BLADE, _S.CONE, _toward(out)])
	parts.append([Vector3(0, 0, z + 0.24), Vector3(0.07, 0.16, 0.07), _BLADE, _S.CONE, FLAT])


## 让 +Y 朝着某个方向的转法。
static func _toward(out: Vector3) -> Basis:
	return Basis(Quaternion(Vector3.UP, out.normalized()))


static func _spear(parts: Array, weapon: Weapon, used: Array[String]) -> void:
	var end := _LENGTH["spear"]
	var head := weapon.main_part()
	_handle(parts, weapon, used, end, 0.042)
	used.append(head)
	_collar(parts, end - 0.04, 0.075, 0.16)
	# 菱形的矛尖，两边是刃。
	for side: float in [1.0, -1.0]:
		parts.append([Vector3(0, side * 0.035, end + 0.14), Vector3(0.035, 0.07, 0.20), _S.STEEL, _S.WEDGE, Vector3(0 if side > 0 else 180, 0, 0)])
	parts.append([Vector3(0, 0, end + 0.36), Vector3(0.14, 0.26, 0.035), _BLADE, _S.CONE, _spin_flat()])
	parts.append([Vector3(0, 0, end + 0.02), Vector3(0.05, 0.26, 0.05), _S.DARK_STEEL])
	# 红缨。
	for i in 6:
		var out := Vector3.UP.rotated(Vector3.BACK, TAU * i / 6.0)
		parts.append([out * 0.05 + Vector3(0, 0, end - 0.18), Vector3(0.035, 0.16, 0.035), _S.RED, _S.CONE, Vector3(-90, 0, 0)])


## 圆锥放倒朝前，扁的那面立着。
static func _spin_flat() -> Basis:
	return Basis(Vector3.UP, Vector3.BACK, Vector3.RIGHT)


static func _scythe(parts: Array, weapon: Weapon, used: Array[String]) -> void:
	var end := _LENGTH["scythe"]
	_handle(parts, weapon, used, end, 0.048)
	used.append("sickle")
	_collar(parts, end - 0.04, 0.09, 0.16)
	parts.append([Vector3(0, 0.05, 0.42), Vector3(0.04, 0.16, 0.04), _S.DARK_WOOD, _S.ROD])
	# 刀刃一节一节往回弯，越来越窄。
	var at := Vector3(0, -0.02, end - 0.02)
	var angle := 8.0
	for i in 7:
		var along := Vector3(0, -1, 0).rotated(Vector3.RIGHT, deg_to_rad(angle))
		var wide := lerpf(0.17, 0.05, i / 6.0)
		var middle := at + along * 0.055
		# 刀节的长边沿着 along，刃口朝手这一侧。
		var inner := along.cross(Vector3.RIGHT).normalized()
		if inner.z > 0.0:
			inner = -inner
		parts.append([middle, Vector3(0.03, wide, 0.135), _BLADE if i % 2 == 0 else _S.STEEL, _S.WEDGE, Basis(inner.cross(along), inner, along)])
		at += along * 0.11
		angle += 11.0


static func _machete(parts: Array, weapon: Weapon, used: Array[String]) -> void:
	var head := weapon.main_part()
	_handle(parts, weapon, used, _LENGTH["machete"], 0.05)
	used.append(head)
	parts.append([Vector3(0, 0, 0.21), Vector3(0.06, 0.16, 0.035), _S.DARK_STEEL])
	parts.append([Vector3(0, -0.02, 0.50), Vector3(0.028, 0.13, 0.56), _S.STEEL, _S.WEDGE, _DOWN])
	parts.append([Vector3(0, 0.02, 0.50), Vector3(0.034, 0.05, 0.56), _S.DARK_STEEL])
	parts.append([Vector3(0, -0.035, 0.81), Vector3(0.026, 0.16, 0.10), _BLADE, _S.WEDGE, _DOWN])
	_mini(parts, head, Vector3(0, 0.0, 0.30), 0.13, Vector3(0, 0, 90))


static func _greatsword(parts: Array, weapon: Weapon, used: Array[String]) -> void:
	var head := weapon.main_part()
	_handle(parts, weapon, used, _LENGTH["greatsword"], 0.055)
	used.append(head)
	var color := _color(head)
	parts.append([Vector3(0, 0, 0.25), Vector3(0.08, 0.38, 0.06), _S.DARK_STEEL])
	for side: float in [1.0, -1.0]:
		parts.append([Vector3(0, side * 0.19, 0.25), Vector3(0.10, 0.06, 0.09), _S.RUST])
		parts.append([Vector3(0, side * 0.125, 0.78), Vector3(0.045, 0.07, 1.00), _BLADE, _S.WEDGE, Vector3(0 if side > 0 else 180, 0, 0)])
	# 剑身就是那块板子，铆钉一路排到剑尖。
	parts.append([Vector3(0, 0, 0.78), Vector3(0.05, 0.19, 1.00), color])
	parts.append([Vector3(0, 0, 1.38), Vector3(0.32, 0.24, 0.045), _BLADE, _S.CONE, _spin_flat()])
	for i in 5:
		parts.append([Vector3(0, 0, 0.42 + i * 0.18), Vector3(0.07, 0.03, 0.03), _S.DARK_STEEL, _S.BALL])
	for side: float in [1.0, -1.0]:
		_mini(parts, head, Vector3(side * 0.03, 0, 1.12), 0.16, Vector3(0, 0, 90))


static func _chainsaw(parts: Array, weapon: Weapon, used: Array[String]) -> void:
	used.append_array(["saw_blade", "engine"])
	var id := weapon.handle_part()
	if id != "":
		used.append(id)
	parts.append([Vector3(0, 0.0, 0.18), Vector3(0.20, 0.20, 0.34), _S.ORANGE])
	parts.append([Vector3(0, 0.10, 0.20), Vector3(0.16, 0.06, 0.26), _S.DARK_STEEL])
	parts.append([Vector3(0, 0.02, -0.06), Vector3(0.05, 0.05, 0.20), _GRIP])
	parts.append([Vector3(0, -0.07, -0.12), Vector3(0.05, 0.16, 0.05), _GRIP])
	parts.append([Vector3(0, 0.23, 0.26), Vector3(0.24, 0.04, 0.04), _GRIP if id == "" else _color(id)])
	for side: float in [1.0, -1.0]:
		parts.append([Vector3(side * 0.11, 0.13, 0.26), Vector3(0.03, 0.22, 0.04), _GRIP if id == "" else _color(id)])
	_mini(parts, "engine", Vector3(0.12, 0.0, 0.18), 0.17, Vector3(0, 90, 0))
	# 导板和一圈锯齿。
	parts.append([Vector3(0, -0.02, 0.70), Vector3(0.028, 0.13, 0.74), _S.STEEL])
	parts.append([Vector3(0, -0.02, 1.07), Vector3(0.13, 0.028, 0.13), _S.STEEL, _S.ROD, Vector3(0, 0, 90)])
	for i in 11:
		for side: float in [1.0, -1.0]:
			parts.append([Vector3(0, -0.02 + side * 0.075, 0.38 + i * 0.068), Vector3(0.036, 0.034, 0.036), _S.BLACK if i % 2 == 0 else _BLADE])
	for i in 5:
		var out := Vector3.UP.rotated(Vector3.RIGHT, deg_to_rad(30 + i * 30))
		parts.append([Vector3(0, -0.02, 1.07) + out * 0.075, Vector3.ONE * 0.036, _BLADE if i % 2 == 0 else _S.BLACK])


static func _baton(parts: Array, weapon: Weapon, used: Array[String]) -> void:
	var end := _LENGTH["baton"]
	_handle(parts, weapon, used, end, 0.06)
	var head := weapon.main_part()
	used.append(head)
	parts.append([Vector3(0, 0, 0.46), Vector3(0.075, 0.40, 0.075), _S.BLACK, _S.ROD, FLAT])
	for i in 4:
		parts.append([Vector3(0, 0, 0.32 + i * 0.09), Vector3(0.095, 0.03, 0.095), _S.BLUE_GLOW, _S.ROD, FLAT])
	for side: float in [1.0, -1.0]:
		parts.append([Vector3(0, side * 0.03, 0.72), Vector3(0.02, 0.10, 0.02), _S.STEEL, _S.ROD, FLAT])
		parts.append([Vector3(0, side * 0.03, 0.78), Vector3.ONE * 0.035, _S.BLUE_GLOW, _S.BALL])
	parts.append([Vector3(0, 0, 0.21), Vector3(0.13, 0.03, 0.13), _S.DARK_STEEL, _S.ROD, FLAT])
	_mini(parts, head, Vector3(0, 0, -0.22), 0.14)


static func _gauntlet(parts: Array, weapon: Weapon, used: Array[String]) -> void:
	used.append("boxing")
	parts.append([Vector3(0, 0, -0.10), Vector3(0.17, 0.22, 0.17), _S.DARK_STEEL, _S.ROD, FLAT])
	parts.append([Vector3(0, 0, 0.0), Vector3(0.185, 0.04, 0.185), _S.WHITE, _S.ROD, FLAT])
	parts.append([Vector3(0, 0, 0.14), Vector3(0.27, 0.24, 0.30), _S.RED, _S.BALL])
	parts.append([Vector3(0.12, 0.03, 0.10), Vector3(0.10, 0.10, 0.16), _S.RED, _S.BALL])
	# 指节上的铁钉。
	parts.append([Vector3(0, 0.0, 0.265), Vector3(0.22, 0.09, 0.05), _S.STEEL])
	for i in 4:
		parts.append([Vector3(-0.08 + i * 0.053, 0, 0.32), Vector3(0.04, 0.08, 0.04), _BLADE, _S.CONE, FLAT])


# ---- 枪 ----

const _FRAME: Dictionary[String, Color] = {
	"nail": Shapes.YELLOW, "shotgun": Shapes.DARK_STEEL, "flame": Shapes.RED, "shock": Shapes.PANEL,
}


static func _gun(parts: Array, weapon: Weapon, used: Array[String]) -> void:
	var kind := weapon.kind()
	var core := weapon.muzzles()[0].core
	var color: Color = _FRAME[core]
	for id in weapon.ids:
		if Components.ALL[id].has("core") and Components.ALL[id]["core"] == core:
			used.append(id)
			break
	var y := BARREL_Y
	var length := weapon.barrel_length()
	var wide := 0.09 if kind != "gatling" else 0.20
	var tall := 0.13 if kind != "gatling" else 0.22
	# 机匣、握把、扳机护圈。
	parts.append([Vector3(0, y - 0.01, 0.06), Vector3(wide, tall, 0.34), color])
	parts.append([Vector3(0, y + tall * 0.5, 0.06), Vector3(wide * 0.7, 0.03, 0.28), _S.DARK_STEEL])
	parts.append([Vector3(0, -0.10, 0.0), Vector3(0.05, 0.16, 0.07), _GRIP, _S.BOX, Vector3(18, 0, 0)])
	parts.append([Vector3(0, -0.07, 0.09), Vector3(0.02, 0.015, 0.10), _S.DARK_STEEL])
	_barrels(parts, weapon, used, y, length)
	var stock := weapon.handle_part() if not weapon.handle_part() in used else ""
	var wood := _S.WOOD if stock == "" else _color(stock)
	if kind in ["shotgun", "rifle", "smg", "arc"]:
		if stock != "":
			used.append(stock)
		parts.append([Vector3(0, y - 0.03, -0.19), Vector3(0.06, 0.08, 0.20), wood])
		parts.append([Vector3(0, y - 0.05, -0.35), Vector3(0.065, 0.14, 0.18), wood])
		parts.append([Vector3(0, y - 0.05, -0.45), Vector3(0.07, 0.15, 0.03), _S.BLACK])
	match kind:
		"shotgun":
			parts.append([Vector3(0, y - 0.045, 0.52), Vector3(0.085, 0.07, 0.24), wood])
			for i in 4:
				parts.append([Vector3(0.05, y + 0.01, -0.02 + i * 0.05), Vector3(0.03, 0.06, 0.03), _S.RED, _S.ROD])
		"rifle":
			parts.append([Vector3(0, y - 0.05, 0.45), Vector3(0.06, 0.05, 0.36), wood])
			var scope := "scope" if "scope" in weapon.ids else ""
			if scope != "":
				used.append(scope)
			parts.append([Vector3(0, y + 0.12, 0.10), Vector3(0.055, 0.26, 0.055), _S.BLACK, _S.ROD, FLAT])
			parts.append([Vector3(0, y + 0.12, 0.24), Vector3(0.075, 0.05, 0.075), _S.DARK_STEEL, _S.ROD, FLAT])
			parts.append([Vector3(0, y + 0.12, 0.268), Vector3(0.055, 0.01, 0.055), _S.BLUE_GLOW, _S.ROD, FLAT])
			parts.append([Vector3(0, -0.10, 0.17), Vector3(0.05, 0.14, 0.08), _S.DARK_STEEL])
		"smg":
			parts.append([Vector3(0, -0.12, 0.17), Vector3(0.05, 0.20, 0.08), _S.DARK_STEEL, _S.BOX, Vector3(-12, 0, 0)])
			parts.append([Vector3(0, -0.06, 0.36), Vector3(0.045, 0.14, 0.05), _GRIP])
		"pistol":
			parts.append([Vector3(0, -0.13, 0.03), Vector3(0.055, 0.14, 0.09), _S.DARK_STEEL, _S.BOX, Vector3(18, 0, 0)])
		"gatling":
			for z: float in [0.26, 0.55, 0.86]:
				parts.append([Vector3(0, y, z), Vector3(0.25, 0.04, 0.25), _S.DARK_STEEL, _S.ROD, FLAT])
			parts.append([Vector3(0, y, 0.55), Vector3(0.05, 0.70, 0.05), _S.BLACK, _S.ROD, FLAT])
			parts.append([Vector3(0, y + 0.20, 0.10), Vector3(0.05, 0.04, 0.24), _GRIP])
			parts.append([Vector3(0, y + 0.15, 0.0), Vector3(0.05, 0.10, 0.04), _GRIP])
			parts.append([Vector3(0, y + 0.15, 0.20), Vector3(0.05, 0.10, 0.04), _GRIP])
			parts.append([Vector3(-0.17, y - 0.08, 0.05), Vector3(0.14, 0.18, 0.22), _S.LEAF])
			for i in 5:
				parts.append([Vector3(-0.13 + i * 0.012, y + 0.02 + i * 0.012, 0.0 + i * 0.04), Vector3(0.05, 0.02, 0.02), _S.YELLOW])
		"flamer":
			var tank := "gas_can" if "gas_can" in weapon.ids else "burner"
			if tank == "gas_can":
				used.append(tank)
			parts.append([Vector3(0, y - 0.02, -0.28), Vector3(0.17, 0.34, 0.17), _S.RED, _S.ROD, FLAT])
			for z: float in [-0.38, -0.18]:
				parts.append([Vector3(0, y - 0.02, z), Vector3(0.18, 0.025, 0.18), _S.STEEL, _S.ROD, FLAT])
			parts.append([Vector3(0, y - 0.09, 0.40), Vector3(0.03, 0.40, 0.03), _S.BLACK, _S.ROD, FLAT])
			parts.append([Vector3(0, y - 0.09, 0.40), Vector3(0.05, 0.06, 0.22), _GRIP])
			parts.append([Vector3(0, y - 0.05, BARREL_Z + length - 0.01), Vector3(0.035, 0.05, 0.035), _S.FIRE_GLOW, _S.CONE, FLAT])
		"arc":
			for i in 5:
				parts.append([Vector3(0, y, 0.28 + i * 0.09), Vector3(0.13 - i * 0.012, 0.03, 0.13 - i * 0.012), _S.BLUE_GLOW if i % 2 == 0 else _S.RUST, _S.ROD, FLAT])
			parts.append([Vector3(0, y, BARREL_Z + length), Vector3.ONE * 0.10, _S.BLUE_GLOW, _S.BALL])


## 每根管子一根枪管，颜色随放进去的那件。
static func _barrels(parts: Array, weapon: Weapon, used: Array[String], y: float, length: float) -> void:
	var tubes := weapon.tube_ids()
	var offsets := weapon.barrel_offsets()
	var flared := weapon.kind() == "flamer"
	for i in tubes.size():
		used.append(tubes[i])
		var at := Vector3(offsets[i].x, y + offsets[i].y, BARREL_Z + length * 0.5)
		parts.append([at, Vector3(0.06, length, 0.06), _color(tubes[i]), _S.ROD, FLAT])
		var tip := at + Vector3(0, 0, length * 0.5 - 0.04)
		parts.append([tip, Vector3(0.10 if flared else 0.075, 0.08, 0.10 if flared else 0.075), _S.DARK_STEEL, _S.ROD, FLAT])
		parts.append([tip + Vector3(0, 0, 0.0405), Vector3(0.045, 0.002, 0.045), _S.BLACK, _S.ROD, FLAT])
	if tubes.size() > 1 and weapon.kind() != "gatling":
		var middle := offsets[0].lerp(offsets[-1], 0.5)
		var per_row := tubes.size() if tubes.size() <= 3 else ceili(tubes.size() / 2.0)
		for z: float in [BARREL_Z + 0.06, BARREL_Z + length * 0.75]:
			parts.append([Vector3(0, y + (0.0 if tubes.size() <= 3 else middle.y), z), Vector3(per_row * 0.085 + 0.01, 0.05 if tubes.size() <= 3 else 0.14, 0.03), _S.DARK_STEEL])
