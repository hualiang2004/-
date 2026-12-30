class_name Trophies
extends RefCounted
## 打赢首领才有的东西长什么样：六种特殊晶体、四把特殊武器、抗体。
## 编号和 scripts/core 里的词条、特殊图纸一致。写法见 Shapes，武器的朝向见 WeaponModels。

const _S := preload("res://scripts/art/shapes.gd")
const FLAT := Vector3(90, 0, 0)

const _INK := Color(0.13, 0.27, 0.47)
const _CHALK := Color(0.72, 0.84, 0.93)
const _TAR := Color(0.09, 0.08, 0.08)
const _FUR := Color(0.44, 0.43, 0.42)
const _FANG := Color(0.90, 0.86, 0.74)
const _LEATHER := Color(0.33, 0.21, 0.15)
const _SUIT := Color(0.86, 0.66, 0.12)

## 每种特殊晶体一个颜色，底座是从哪个首领身上掰下来的。
const GEMS: Dictionary[String, Color] = {
	"pierce": Color(0.42, 0.50, 0.72), "leech": Color(0.50, 0.82, 0.20), "quick": Color(0.50, 0.86, 0.98),
	"blast": Color(1.00, 0.42, 0.08), "crit": Color(0.88, 0.12, 0.16), "zap": Color(0.96, 0.86, 0.16),
}
## 特殊武器用哪几件部件拼，画图标时照这个来。
const PLANS: Dictionary[String, Array] = {
	"riot_maul": ["hammer", "pipe", "sheet"], "fang_gloves": ["boxing", "nails", "nails"],
	"oil_thrower": ["burner", "pipe", "gas_can"], "zero_arc": ["coil", "pipe", "pipe"],
	"toll_bow": ["nailer", "pipe", "sheet"],
}


static func gem_parts(id: String) -> Array:
	var color := GEMS[id]
	var parts: Array = []
	match id:
		"pierce":
			# 一根又尖又长的，从碎盾牌里穿出来。
			_shard(parts, Vector3(0, 0.30, 0), Vector3(0.30, 1.15, 0.30), color, Vector3(0, 0, -10))
			_shard(parts, Vector3(0.20, 0.20, 0.10), Vector3(0.16, 0.55, 0.16), color.lightened(0.25), Vector3(0, 0, -32))
			parts.append([Vector3(0, 0.05, 0.02), Vector3(0.80, 0.10, 0.62), _S.PANEL, _S.SLAB, Vector3(6, 20, 4)])
			parts.append([Vector3(-0.02, 0.10, 0.04), Vector3(0.60, 0.05, 0.14), _S.WHITE, _S.BOX, Vector3(6, 20, 4)])
		"leech":
			# 圆鼓鼓的，像还在跳，外面缠着水草。
			parts.append([Vector3(0, 0.42, 0), Vector3(0.66, 0.70, 0.62), color, _S.BALL])
			for bump: Vector3 in [Vector3(-0.26, 0.24, 0.16), Vector3(0.28, 0.30, 0.10), Vector3(0.18, 0.66, 0.12)]:
				parts.append([bump, Vector3.ONE * 0.26, color.lightened(0.25), _S.BALL])
			_shard(parts, Vector3(-0.08, 0.66, 0), Vector3(0.22, 0.56, 0.22), color.lightened(0.12), Vector3(0, 0, 14))
			for tilt: float in [-24.0, 6.0, 30.0]:
				parts.append([Vector3(0, 0.36, 0), Vector3(0.70, 0.07, 0.66), _S.DARK_LEAF, _S.ROD, Vector3(0, 0, tilt)])
		"quick":
			# 一排往后斜的冰刺，底下一撮狼毛。
			for i in 4:
				_shard(parts, Vector3(-0.30 + i * 0.20, 0.18, 0.04 * (i % 2)), Vector3(0.19, 0.60 + 0.42 * sin(0.7 + i * 0.75), 0.19), color.lightened(0.10 * (i % 3)), Vector3(0, 0, 26 - i * 4))
			for i in 7:
				parts.append([Vector3(-0.42 + i * 0.14, 0.06, 0.16 - 0.05 * (i % 2)), Vector3(0.18, 0.34, 0.14), _FUR.darkened(0.12 * (i % 2)), _S.CONE, Vector3(70, 0, 20 - i * 6)])
		"blast":
			# 裹在黑油壳里，裂缝里透着火。
			parts.append([Vector3(0, 0.38, 0), Vector3(0.62, 0.66, 0.62), color, _S.BALL])
			parts.append([Vector3(0, 0.38, 0), Vector3(0.50, 0.72, 0.66), _S.FIRE_GLOW, _S.BALL])
			for i in 9:
				var out := Vector3(0, 0, 1).rotated(Vector3.RIGHT, -0.9 + 0.8 * (i / 3)).rotated(Vector3.UP, TAU * (i % 3) / 3.0 + 0.5 * (i / 3))
				parts.append([Vector3(0, 0.38, 0) + out * 0.24, Vector3(0.34, 0.32, 0.24), _TAR, _S.ROUND, Basis.looking_at(-out, Vector3.UP) * Basis(Vector3.BACK, i * 0.9)])
			_shard(parts, Vector3(0.04, 0.55, 0), Vector3(0.24, 0.62, 0.24), color.lightened(0.15), Vector3(0, 0, -14))
		"crit":
			# 三块红的，拿锈钢筋捆在一起。
			_shard(parts, Vector3(0, 0.24, 0), Vector3(0.34, 0.90, 0.34), color, Vector3.ZERO)
			_shard(parts, Vector3(-0.24, 0.20, 0.06), Vector3(0.24, 0.62, 0.24), color.darkened(0.2), Vector3(0, 0, 20))
			_shard(parts, Vector3(0.24, 0.20, 0.08), Vector3(0.24, 0.56, 0.24), color.lightened(0.18), Vector3(0, 0, -22))
			for tilt: float in [-12.0, 14.0]:
				parts.append([Vector3(0, 0.26 + tilt * 0.004, 0.02), Vector3(0.70, 0.07, 0.48), _S.RUST, _S.ROD, Vector3(0, 0, tilt)])
			parts.append([Vector3(0.34, 0.40, 0.18), Vector3(0.06, 0.60, 0.06), _S.RUST, _S.ROD, Vector3(0, 0, -50)])
		"zap":
			# 悬在两个铜线圈中间，旁边迸着电。
			_shard(parts, Vector3(0, 0.42, 0), Vector3(0.34, 0.74, 0.34), color, Vector3.ZERO)
			for y: float in [0.10, 0.18, 0.26]:
				parts.append([Vector3(0, y, 0), Vector3(0.62 - y * 0.6, 0.06, 0.62 - y * 0.6), _S.RUST, _S.ROD])
			parts.append([Vector3(0, 0.02, 0), Vector3(0.70, 0.10, 0.70), _S.DARK_STEEL, _S.ROD])
			for side: float in [1.0, -1.0]:
				for i in 3:
					parts.append([Vector3(side * (0.27 + 0.05 * (i % 2)), 0.42 + i * 0.17, 0.10), Vector3(0.05, 0.22, 0.05), _S.BLUE_GLOW, _S.BOX, Vector3(0, 0, side * (32 if i % 2 == 0 else -32))])
	return parts


## 两头尖的晶体，at 是粗的那一圈。
static func _shard(parts: Array, at: Vector3, size: Vector3, color: Color, turn: Vector3) -> void:
	var basis := Basis.from_euler(turn * (PI / 180.0))
	parts.append([at + basis * Vector3(0, size.y * 0.35, 0), Vector3(size.x, size.y * 0.70, size.z), color, _S.CONE, basis])
	parts.append([at - basis * Vector3(0, size.y * 0.15, 0), Vector3(size.x, size.y * 0.30, size.z), color.darkened(0.25), _S.CONE, basis * Basis(Vector3.RIGHT, PI)])


static func antibody_parts() -> Array:
	var parts: Array = [
		[Vector3(0, 0.42, 0), Vector3(0.40, 0.62, 0.40), Color(0.96, 0.80, 0.36), _S.ROD],
		[Vector3(0, 0.80, 0), Vector3(0.42, 0.14, 0.42), _S.WHITE, _S.ROD],
		[Vector3(0, 0.92, 0), Vector3(0.24, 0.12, 0.24), _S.BLUE, _S.ROD],
		[Vector3(0, 0.06, 0), Vector3(0.44, 0.10, 0.44), _S.WHITE, _S.ROD],
		[Vector3(0, 0.40, 0.03), Vector3(0.41, 0.30, 0.41), _S.WHITE, _S.ROD]]
	# 标签上一个 Y，抗体的样子。
	for part: Array in [[Vector3(0, 0.34, 0), 0.13, 0.0], [Vector3(-0.045, 0.45, 0), 0.13, 38.0], [Vector3(0.045, 0.45, 0), 0.13, -38.0]]:
		parts.append([part[0] + Vector3(0, 0, 0.235), Vector3(0.045, part[1], 0.03), _S.BLUE, _S.BOX, Vector3(0, 0, part[2])])
	return Shapes.posed(parts, Transform3D(Basis(Vector3.UP, 0.62), Vector3.ZERO))


# ---- 特殊武器 ----

## 照图纸做出来的武器，编号不认识返回空的。
static func weapon_parts(plan: String, weapon: Weapon) -> Array:
	match plan:
		"riot_maul":
			return _riot_maul()
		"fang_gloves":
			return _fang_gloves()
		"oil_thrower":
			return _oil_thrower(weapon)
		"zero_arc":
			return _zero_arc(weapon)
		"toll_bow":
			# 就是弩手手里那把。
			return [Sculpts.part("raid_crossbow")]
	return []


## 图标：蓝图纸上钉着这把武器。
static func plan_parts(id: String) -> Array:
	var made := weapon_parts(id, Weapon.of(Array(PLANS[id], TYPE_STRING, "", null)))
	var box := Shapes.merge(made, false).get_aabb()
	var size := 1.42 / maxf(box.size.y, box.size.z)
	var turn := Basis(Vector3.RIGHT, -0.70 if box.size.z > box.size.y * 1.6 else -0.35)
	var parts: Array = [
		[Vector3(-0.42, 0, 0), Vector3(0.04, 1.36, 1.24), _INK],
		[Vector3(-0.42, 0.70, 0), Vector3(0.12, 1.28, 0.12), _INK.lightened(0.15), _S.ROD, FLAT],
		[Vector3(-0.42, -0.70, 0), Vector3(0.12, 1.28, 0.12), _INK.lightened(0.15), _S.ROD, FLAT]]
	for i in 4:
		parts.append([Vector3(-0.395, -0.45 + i * 0.30, 0), Vector3(0.012, 0.012, 1.10), _CHALK])
		parts.append([Vector3(-0.395, 0, -0.45 + i * 0.30), Vector3(0.012, 1.16, 0.012), _CHALK])
	for part: Array in Shapes.posed(made, Transform3D(turn, Vector3.ZERO)):
		parts.append([(part[0] - turn * box.get_center()) * size, part[1] * size, part[2], part[3], part[4]])
	return parts


static func _pole(parts: Array, end: float, color: Color) -> void:
	parts.append([Vector3(0, 0, (end - 0.16) * 0.5), Vector3(0.055, end + 0.16, 0.055), color, _S.ROD, FLAT])
	parts.append([Vector3(0, 0, 0.06), Vector3(0.070, 0.28, 0.070), _S.BLACK, _S.ROD, FLAT])
	parts.append([Vector3(0, 0, -0.17), Vector3(0.09, 0.05, 0.09), _S.DARK_STEEL, _S.ROD, FLAT])


## 防暴长锤：队长的盾断成几截，叠着钉在锤头上。
static func _riot_maul() -> Array:
	var parts: Array = []
	var end := 1.12
	_pole(parts, end, _S.DARK_STEEL)
	parts.append([Vector3(0, 0, end), Vector3(0.20, 0.46, 0.22), _S.DARK_STEEL, _S.ROUND])
	for side: float in [1.0, -1.0]:
		parts.append([Vector3(0, side * 0.27, end), Vector3(0.26, 0.10, 0.28), _S.STEEL, _S.ROUND])
		parts.append([Vector3(side * 0.13, 0, end), Vector3(0.035, 0.50, 0.40), _S.PANEL, _S.SLAB, Vector3(side * 5, 0, 0)])
		parts.append([Vector3(side * 0.152, 0.03, end), Vector3(0.012, 0.11, 0.38), _S.WHITE, _S.BOX, Vector3(side * 5, 0, 0)])
		parts.append([Vector3(side * 0.150, -0.17, end + 0.02), Vector3(0.012, 0.09, 0.26), _S.WATER, _S.BOX, Vector3(side * 5, 0, 0)])
		for corner: Vector2 in [Vector2(0.19, 0.14), Vector2(0.19, -0.14), Vector2(-0.10, 0.15), Vector2(-0.10, -0.15)]:
			parts.append([Vector3(side * 0.155, corner.x, end + corner.y), Vector3.ONE * 0.035, _S.YELLOW, _S.BALL])
	# 碎盾的尖茬朝前翘着。
	for i in 3:
		parts.append([Vector3(0.0, -0.13 + i * 0.13, end + 0.20), Vector3(0.05, 0.20 - 0.04 * (i % 2), 0.11), _S.PANEL.lightened(0.12), _S.CONE, FLAT])
	parts.append([Vector3(0, 0, end - 0.20), Vector3(0.10, 0.16, 0.10), _S.YELLOW, _S.ROD, FLAT])
	return parts


## 狼牙拳套：灰狼毛翻边，指节上四颗弯牙，手背嵌一块冰晶。
static func _fang_gloves() -> Array:
	var parts: Array = [
		[Vector3(0, 0, -0.10), Vector3(0.16, 0.22, 0.16), _LEATHER, _S.ROD, FLAT],
		[Vector3(0, 0, 0.12), Vector3(0.25, 0.21, 0.30), _LEATHER, _S.SOFT],
		[Vector3(0.12, 0.03, 0.10), Vector3(0.09, 0.10, 0.17), _LEATHER, _S.SOFT],
		[Vector3(0, 0.02, 0.25), Vector3(0.25, 0.12, 0.08), _S.DARK_STEEL, _S.ROUND]]
	for i in 12:
		var turn := Basis(Vector3.BACK, TAU * i / 12.0)
		parts.append([turn * Vector3(0, 0.10, -0.01), Vector3(0.09, 0.20, 0.07), _FUR.lightened(0.18 * (i % 2)), _S.CONE, turn * Basis(Vector3.RIGHT, -1.05)])
	for i in 4:
		var x := -0.087 + i * 0.058
		parts.append([Vector3(x, 0.02, 0.33), Vector3(0.052, 0.13, 0.052), _FANG, _S.CONE, Vector3(80, 0, 0)])
		parts.append([Vector3(x, -0.01, 0.42), Vector3(0.034, 0.12, 0.034), _FANG.lightened(0.3), _S.CONE, Vector3(115, 0, 0)])
	_shard(parts, Vector3(0, 0.12, 0.12), Vector3(0.09, 0.20, 0.09), GEMS["quick"], Vector3(-25, 0, 0))
	_shard(parts, Vector3(-0.06, 0.11, 0.07), Vector3(0.06, 0.13, 0.06), GEMS["quick"].lightened(0.2), Vector3(-25, 0, 20))
	return parts


## 火油喷枪：在火焰枪上换成火油尸背的那只破油桶，枪身糊着黑油，几颗油瘤还亮着。
static func _oil_thrower(weapon: Weapon) -> Array:
	var parts := _repainted(weapon, {_S.RED: _TAR})
	var y := WeaponModels.BARREL_Y
	parts.append([Vector3(0, y + 0.02, -0.26), Vector3(0.26, 0.36, 0.26), _S.RUST.darkened(0.25), _S.ROD, FLAT])
	for z: float in [-0.42, -0.26, -0.10]:
		parts.append([Vector3(0, y + 0.02, z), Vector3(0.285, 0.03, 0.285), _S.DARK_STEEL, _S.ROD, FLAT])
	for spot: Vector4 in [Vector4(0.10, 0.12, -0.20, 0.10), Vector4(-0.11, 0.09, -0.32, 0.12), Vector4(0.04, 0.15, -0.36, 0.07), Vector4(0.05, 0.06, 0.12, 0.07), Vector4(-0.05, 0.05, 0.20, 0.06), Vector4(0.11, -0.04, -0.34, 0.08)]:
		parts.append([Vector3(spot.x, y + spot.y, spot.z), Vector3.ONE * spot.w * 1.35, _TAR, _S.BALL])
		parts.append([Vector3(spot.x * 1.18, y + spot.y * 1.18, spot.z), Vector3.ONE * spot.w, _S.FIRE_GLOW, _S.BALL])
	var tip := WeaponModels.BARREL_Z + weapon.barrel_length()
	parts.append([Vector3(0, y, tip - 0.06), Vector3(0.15, 0.16, 0.15), _S.RUST, _S.ROD, FLAT])
	for i in 3:
		parts.append([Vector3(0, y - 0.075, 0.30 + i * 0.12), Vector3(0.03, 0.10 + 0.03 * (i % 2), 0.03), _TAR, _S.CONE, Vector3(180, 0, 0)])
	return parts


## 零号电弧枪：黄防护服的铁壳，后面插着零号背的绿药罐，枪头三圈大线圈。
static func _zero_arc(weapon: Weapon) -> Array:
	var parts := _repainted(weapon, {_S.PANEL: _SUIT, _S.WOOD: _S.DARK_STEEL})
	var y := WeaponModels.BARREL_Y
	var tip := WeaponModels.BARREL_Z + weapon.barrel_length()
	parts.append([Vector3(0, y + 0.02, 0.06), Vector3(0.15, 0.17, 0.36), _SUIT, _S.ROUND])
	for i in 3:
		parts.append([Vector3(0, y + 0.02, -0.03 + i * 0.09), Vector3(0.156, 0.176, 0.03), _S.BLACK, _S.ROUND])
	for side: float in [1.0, -1.0]:
		parts.append([Vector3(side * 0.10, y + 0.12, -0.05), Vector3(0.10, 0.24, 0.10), GEMS["leech"], _S.ROD, FLAT])
		for z: float in [-0.17, 0.07]:
			parts.append([Vector3(side * 0.10, y + 0.12, z), Vector3(0.115, 0.04, 0.115), _S.STEEL, _S.ROD, FLAT])
	for i in 3:
		var z := lerpf(0.34, tip - 0.10, i / 2.0)
		parts.append([Vector3(0, y, z), Vector3(0.25 - i * 0.035, 0.05, 0.25 - i * 0.035), _S.RUST, _S.ROD, FLAT])
		parts.append([Vector3(0, y, z + 0.035), Vector3(0.20 - i * 0.03, 0.03, 0.20 - i * 0.03), _S.BLUE_GLOW, _S.ROD, FLAT])
	for i in 3:
		var turn := Basis(Vector3.BACK, TAU * i / 3.0)
		parts.append([turn * Vector3(0, 0.085, 0) + Vector3(0, y, tip + 0.02), Vector3(0.03, 0.20, 0.03), _S.STEEL, _S.ROD, turn * Basis(Vector3.RIGHT, PI * 0.5 + 0.35)])
	return parts


## 照平常的样子做一把，再换掉几种颜色。
static func _repainted(weapon: Weapon, colors: Dictionary) -> Array:
	var plain := weapon.copy()
	if "plan" in plain:
		plain.set("plan", "")
	var parts := WeaponModels.parts_of(plain)
	for i in parts.size():
		if colors.has(parts[i][2]):
			parts[i] = parts[i].duplicate()
			parts[i][2] = colors[parts[i][2]]
	return parts
