class_name Icons
extends RefCounted
## 所有小图标，提前渲染在一张大图里，运行时不费时间。
## 加了新的部件、设施、防具或车辆等级以后，重新运行 tools/render_icons.gd。

const SHEET := "res://assets/icons.png"
## 大图里依次画了哪些，由 tools/render_icons.gd 写出来，测试拿它核对图标有没有过期。
const DRAWN := "res://tools/icon_order.txt"
const COLUMNS := 10
const SIZE := 128

static var _order: Array[String] = []
static var _cache: Dictionary[String, AtlasTexture] = {}


## 图标在大图里的顺序，前缀区分种类。
static func order() -> Array[String]:
	if _order.is_empty():
		for level in range(1, Catalog.CAR_LEVELS.size() + 1):
			_order.append("car:%d" % level)
		for id in Catalog.WAGONS:
			_order.append("wagon:" + id)
		for id in Gear.ARMOR:
			_order.append("armor:" + id)
		for id in Catalog.TRACKS:
			_order.append("track:" + id)
		for id in Catalog.MOUNTS:
			_order.append("mount:" + id)
		for id in Catalog.FACILITIES:
			_order.append("facility:" + id)
		for id in Components.ALL:
			_order.append("part:" + id)
		for id in _SUPPLY_ICONS:
			_order.append("supply:" + id)
		for id in Hero.STATS:
			_order.append("stat:" + id)
		for id in Hero.CRYSTALS:
			_order.append("crystal:" + id)
		for id in _TOOL_ICONS:
			_order.append("tool:" + id)
		for id in _MATERIAL_ICONS:
			_order.append("material:" + id)
		for id in Props.ALL:
			if not Props.ALL[id]["cost"].is_empty():
				_order.append("junk:" + id)
	return _order


static func rows() -> int:
	return ceili(order().size() / float(COLUMNS))


static func icon(key: String) -> Texture2D:
	if key.begins_with("wall:") or key.begins_with("ground:"):
		return _swatch(key.get_slice(":", 0), int(key.get_slice(":", 1)))
	if not _cache.has(key):
		var index := order().find(key)
		if index < 0 or not ResourceLoader.exists(SHEET):
			return null
		var texture := AtlasTexture.new()
		texture.atlas = load(SHEET)
		texture.region = Rect2(index % COLUMNS * SIZE, index / COLUMNS * SIZE, SIZE, SIZE)
		_cache[key] = texture
	return _cache[key]


## 墙纸和地板直接用花纹当图标。
static func _swatch(kind: String, index: int) -> Texture2D:
	if index == 0:
		return icon("track:walls" if kind == "wall" else "track:floor")
	return Surfaces.texture((Catalog.WALLPAPERS if kind == "wall" else Catalog.FLOORINGS)[index])


## 图标上画什么，只有渲染工具用。
static func parts_of(key: String) -> Array:
	var kind := key.get_slice(":", 0)
	var id := key.get_slice(":", 1)
	match kind:
		"car":
			if id == "1":
				return parts_of("tool:frame")
			var build := CarBuild.new()
			build.car_level = int(id)
			build.paint = Catalog.BODIES[build.body]["paint"]
			return Car.shell_parts(build)
		"wagon":
			return Wagons.shell_parts(id, CarBuild.new())
		"armor":
			return _ARMOR_ICONS[id]
		"mount":
			return PartModels.mount_parts(id)
		"facility":
			return PartModels.FACILITIES[id]
		"part":
			return Components.ALL[id]["parts"]
		"supply":
			return _SUPPLY_ICONS[id]
		"stat":
			return _STAT_ICONS[id]
		"crystal":
			var color: Color = Hero.CRYSTALS[id]["color"]
			return [
				[Vector3(0, 0.50, 0), Vector3(0.34, 0.80, 0.34), color, Shapes.CONE],
				[Vector3(0, 0.02, 0), Vector3(0.34, 0.20, 0.34), color.darkened(0.25), Shapes.CONE, Vector3(180, 0, 0)],
				[Vector3(-0.26, 0.24, 0.04), Vector3(0.22, 0.50, 0.22), color.darkened(0.12), Shapes.CONE, Vector3(0, 0, 24)],
				[Vector3(0.27, 0.20, 0.06), Vector3(0.20, 0.42, 0.20), color.lightened(0.15), Shapes.CONE, Vector3(0, 0, -28)]]
		"tool":
			match id:
				"cart":
					return Cart.parts()
				"board":
					return Shop.station_parts("board")
				"forge":
					return Shop.station_parts("forge")
				"straw":
					return Shop.station_parts("straw")
				"frame":
					var all: Array = []
					for part in Tech.CAR_PARTS:
						all.append_array(Car.frame_parts(part))
					return all
			return _TOOL_ICONS[id]
		"material":
			return _MATERIAL_ICONS[id]
		"junk":
			return Props.ALL[id]["parts"]
	return _CAMP_ICONS[id] if _CAMP_ICONS.has(id) else _TRACK_ICONS[id]


## 空的在 parts_of 里现拼。
const _TOOL_ICONS: Dictionary[String, Array] = {
	"stone": [
		[Vector3(0, 0.45, 0), Vector3(0.09, 1.10, 0.09), Shapes.WOOD, Shapes.ROD, Vector3(0, 0, -25)],
		[Vector3(0.30, 0.92, 0), Vector3(0.52, 0.34, 0.16), Shapes.ROCK, Shapes.BALL, Vector3(0, 0, -25)],
		[Vector3(0.20, 0.84, 0), Vector3(0.20, 0.12, 0.18), Shapes.CLOTH, Shapes.BOX, Vector3(0, 0, -25)]],
	"iron": [
		[Vector3(-0.10, 0.45, 0), Vector3(0.09, 1.10, 0.09), Shapes.DARK_WOOD, Shapes.ROD, Vector3(0, 0, -25)],
		[Vector3(0.20, 0.92, 0), Vector3(0.50, 0.36, 0.10), Shapes.STEEL, Shapes.WEDGE, Vector3(0, 0, -115)],
		[Vector3(0.42, 0.40, 0.12), Vector3(0.08, 1.05, 0.08), Shapes.DARK_STEEL, Shapes.ROD, Vector3(0, 0, 28)],
		[Vector3(0.22, 0.90, 0.12), Vector3(0.24, 0.08, 0.08), Shapes.DARK_STEEL, Shapes.BOX, Vector3(0, 0, 10)]],
	"wrench": [
		[Vector3(0, 0.40, 0), Vector3(0.15, 0.90, 0.10), Shapes.STEEL, Shapes.BOX, Vector3(0, 0, -30)],
		[Vector3(0.36, 0.92, 0), Vector3(0.16, 0.34, 0.12), Shapes.STEEL, Shapes.BOX, Vector3(0, 0, 0)],
		[Vector3(0.12, 0.92, 0), Vector3(0.16, 0.34, 0.12), Shapes.STEEL, Shapes.BOX, Vector3(0, 0, -60)],
		[Vector3(-0.22, 0.02, 0), Vector3(0.30, 0.30, 0.12), Shapes.STEEL, Shapes.ROD, Vector3(90, 0, 0)]],
	"power": [
		[Vector3(-0.30, 0.40, 0), Vector3(0.62, 0.44, 0.34), Shapes.ORANGE, Shapes.ROUND],
		[Vector3(-0.30, 0.70, 0), Vector3(0.50, 0.08, 0.10), Shapes.BLACK, Shapes.ROUND],
		[Vector3(0.45, 0.38, 0), Vector3(1.00, 0.20, 0.06), Shapes.STEEL],
		[Vector3(0.45, 0.49, 0), Vector3(1.02, 0.05, 0.08), Shapes.BLACK],
		[Vector3(0.45, 0.27, 0), Vector3(1.02, 0.05, 0.08), Shapes.BLACK]],
	"spear": [
		[Vector3(0, 0.5, 0), Vector3(0.08, 1.50, 0.08), Shapes.WOOD, Shapes.ROD, Vector3(0, 0, -35)],
		[Vector3(0.52, 1.24, 0), Vector3(0.20, 0.42, 0.10), Shapes.ROCK, Shapes.CONE, Vector3(0, 0, -35)],
		[Vector3(0.42, 1.10, 0), Vector3(0.16, 0.14, 0.16), Shapes.CLOTH, Shapes.BOX, Vector3(0, 0, -35)]],
	"pack": [
		[Vector3(0, 0.46, 0), Vector3(0.72, 0.86, 0.42), Shapes.DENIM, Shapes.SOFT],
		[Vector3(0, 0.34, 0.24), Vector3(0.50, 0.38, 0.16), Color(0.22, 0.29, 0.40), Shapes.SOFT],
		[Vector3(0, 0.86, 0.04), Vector3(0.74, 0.18, 0.46), Shapes.CLOTH, Shapes.SOFT],
		[Vector3(0, 1.00, -0.04), Vector3(0.80, 0.22, 0.22), Shapes.WOOD, Shapes.ROD, Vector3(0, 0, 90)]],
	"cart": [], "board": [], "forge": [], "straw": [], "frame": [],
}

## 七件防具，美术的模型到了以后换掉。
const _ARMOR_ICONS: Dictionary[String, Array] = {
	"cloth_coat": [
		[Vector3(0, 0.45, 0), Vector3(0.70, 0.90, 0.36), Shapes.CLOTH, Shapes.SOFT],
		[Vector3(-0.44, 0.60, 0), Vector3(0.24, 0.58, 0.26), Shapes.CLOTH, Shapes.SOFT, Vector3(0, 0, -16)],
		[Vector3(0.44, 0.60, 0), Vector3(0.24, 0.58, 0.26), Shapes.CLOTH, Shapes.SOFT, Vector3(0, 0, 16)],
		[Vector3(0.12, 0.40, 0.19), Vector3(0.26, 0.24, 0.03), Shapes.DENIM]],
	"pot_helmet": [
		[Vector3(0, 0.36, 0), Vector3(0.84, 0.44, 0.84), Shapes.DARK_STEEL, Shapes.ROD],
		[Vector3(0, 0.60, 0), Vector3(0.88, 0.08, 0.88), Shapes.STEEL, Shapes.ROD],
		[Vector3(0.70, 0.52, 0), Vector3(0.62, 0.09, 0.14), Shapes.BLACK],
		[Vector3(0, 0.10, 0), Vector3(0.80, 0.12, 0.80), Shapes.CLOTH, Shapes.ROD]],
	"tire_vest": [
		[Vector3(0, 0.45, 0), Vector3(0.74, 0.86, 0.42), Shapes.BLACK, Shapes.SOFT],
		[Vector3(0, 0.62, 0.20), Vector3(0.66, 0.12, 0.06), Shapes.DARK_STEEL], [Vector3(0, 0.42, 0.20), Vector3(0.66, 0.12, 0.06), Shapes.DARK_STEEL],
		[Vector3(0, 0.22, 0.20), Vector3(0.66, 0.12, 0.06), Shapes.DARK_STEEL],
		[Vector3(-0.24, 0.88, 0), Vector3(0.14, 0.16, 0.44), Shapes.CLOTH], [Vector3(0.24, 0.88, 0), Vector3(0.14, 0.16, 0.44), Shapes.CLOTH]],
	"weld_mask": [
		[Vector3(0, 0.44, 0), Vector3(0.66, 0.86, 0.30), Shapes.DARK_STEEL, Shapes.SOFT],
		[Vector3(0, 0.56, 0.16), Vector3(0.46, 0.22, 0.05), Shapes.GOOD_GLOW],
		[Vector3(0, 0.80, -0.10), Vector3(0.70, 0.10, 0.40), Shapes.ORANGE]],
	"tin_plate": [
		[Vector3(0, 0.45, 0.10), Vector3(0.76, 0.84, 0.10), Shapes.STEEL], [Vector3(0, 0.45, -0.14), Vector3(0.76, 0.84, 0.10), Shapes.RUST],
		[Vector3(-0.24, 0.90, -0.02), Vector3(0.12, 0.08, 0.34), Shapes.WOOD], [Vector3(0.24, 0.90, -0.02), Vector3(0.12, 0.08, 0.34), Shapes.WOOD],
		[Vector3(0.14, 0.34, 0.16), Vector3(0.30, 0.26, 0.03), Shapes.RUST]],
	"riot_helmet": [
		[Vector3(0, 0.46, 0), Vector3(0.80, 0.80, 0.84), Shapes.BLACK, Shapes.BALL],
		[Vector3(0, 0.38, 0.22), Vector3(0.62, 0.46, 0.44), Shapes.GLASS, Shapes.SOFT],
		[Vector3(0, 0.66, 0.30), Vector3(0.70, 0.08, 0.26), Shapes.STEEL]],
	"riot_suit": [
		[Vector3(0, 0.45, 0), Vector3(0.80, 0.90, 0.46), Shapes.BLACK, Shapes.SOFT],
		[Vector3(0, 0.56, 0.22), Vector3(0.62, 0.50, 0.08), Shapes.STEEL], [Vector3(0, 0.18, 0.22), Vector3(0.50, 0.20, 0.08), Shapes.DARK_STEEL],
		[Vector3(-0.50, 0.76, 0), Vector3(0.32, 0.26, 0.44), Shapes.STEEL, Shapes.SOFT], [Vector3(0.50, 0.76, 0), Vector3(0.32, 0.26, 0.44), Shapes.STEEL, Shapes.SOFT]],
}

const _TRACK_ICONS: Dictionary[String, Array] = {
	"walls": [
		[Vector3(0, 0.5, 0), Vector3(1.2, 1.0, 0.10), Shapes.WOOD],
		[Vector3(0, 0.55, 0.03), Vector3(0.7, 0.5, 0.10), Shapes.WATER],
		[Vector3(-0.42, 0.6, 0.08), Vector3(0.18, 0.7, 0.10), Shapes.CLOTH],
		[Vector3(0.42, 0.6, 0.08), Vector3(0.18, 0.7, 0.10), Shapes.CLOTH]],
	"floor": [
		[Vector3(0, 0.05, -0.36), Vector3(1.2, 0.10, 0.32), Shapes.WOOD],
		[Vector3(0, 0.05, 0), Vector3(1.2, 0.10, 0.32), Shapes.DARK_WOOD],
		[Vector3(0, 0.05, 0.36), Vector3(1.2, 0.10, 0.32), Shapes.WOOD],
		[Vector3(0.1, 0.12, 0), Vector3(0.6, 0.05, 0.9), Shapes.CLOTH]],
	"battery": [
		[Vector3(0, 0.3, 0), Vector3(0.9, 0.6, 0.5), Shapes.PANEL],
		[Vector3(-0.25, 0.65, 0), Vector3(0.14, 0.14, 0.14), Shapes.RED, Shapes.ROD],
		[Vector3(0.25, 0.65, 0), Vector3(0.14, 0.14, 0.14), Shapes.STEEL, Shapes.ROD],
		[Vector3(0, 0.3, 0.27), Vector3(0.16, 0.40, 0.03), Shapes.YELLOW, Shapes.BOX, Vector3(0, 0, -20)]],
	"armor": [
		[Vector3(0, 0.5, 0), Vector3(1.0, 1.0, 0.10), Shapes.DARK_STEEL],
		[Vector3(-0.3, 0.75, 0.15), Vector3(0.16, 0.3, 0.16), Shapes.STEEL, Shapes.CONE, Vector3(90, 0, 0)],
		[Vector3(0.3, 0.75, 0.15), Vector3(0.16, 0.3, 0.16), Shapes.STEEL, Shapes.CONE, Vector3(90, 0, 0)],
		[Vector3(-0.3, 0.25, 0.15), Vector3(0.16, 0.3, 0.16), Shapes.STEEL, Shapes.CONE, Vector3(90, 0, 0)],
		[Vector3(0.3, 0.25, 0.15), Vector3(0.16, 0.3, 0.16), Shapes.STEEL, Shapes.CONE, Vector3(90, 0, 0)]],
	"engine": [
		[Vector3(0, 0.3, 0), Vector3(0.9, 0.55, 0.6), Shapes.DARK_STEEL],
		[Vector3(-0.28, 0.68, 0), Vector3(0.22, 0.28, 0.22), Shapes.STEEL, Shapes.ROD],
		[Vector3(0, 0.68, 0), Vector3(0.22, 0.28, 0.22), Shapes.STEEL, Shapes.ROD],
		[Vector3(0.28, 0.68, 0), Vector3(0.22, 0.28, 0.22), Shapes.STEEL, Shapes.ROD],
		[Vector3(0, 0.3, 0.33), Vector3(0.36, 0.10, 0.36), Shapes.RUST, Shapes.ROD, Vector3(90, 0, 0)]],
	"suspension": [
		[Vector3(0, 0.4, 0), Vector3(0.8, 0.34, 0.8), Shapes.BLACK, Shapes.ROD, Vector3(90, 0, 0)],
		[Vector3(0, 0.4, 0.14), Vector3(0.4, 0.14, 0.4), Shapes.STEEL, Shapes.ROD, Vector3(90, 0, 0)],
		[Vector3(0.6, 0.6, 0), Vector3(0.12, 0.9, 0.12), Shapes.YELLOW, Shapes.ROD]],
}

const _CAMP_ICONS: Dictionary[String, Array] = {
	"fence": [
		[Vector3(-0.45, 0.45, 0), Vector3(0.12, 0.90, 0.10), Shapes.WOOD],
		[Vector3(-0.15, 0.50, 0), Vector3(0.12, 1.00, 0.10), Shapes.WOOD],
		[Vector3(0.15, 0.45, 0), Vector3(0.12, 0.90, 0.10), Shapes.WOOD],
		[Vector3(0.45, 0.50, 0), Vector3(0.12, 1.00, 0.10), Shapes.WOOD],
		[Vector3(0, 0.30, 0.07), Vector3(1.20, 0.10, 0.06), Shapes.STEEL],
		[Vector3(0, 0.66, 0.07), Vector3(1.20, 0.10, 0.06), Shapes.STEEL]],
	"spikes": [
		[Vector3(0, 0.05, 0), Vector3(1.10, 0.10, 0.60), Shapes.DARK_WOOD],
		[Vector3(-0.36, 0.40, 0.08), Vector3(0.20, 0.70, 0.20), Shapes.STEEL, Shapes.CONE, Vector3(18, 0, 10)],
		[Vector3(0, 0.46, -0.10), Vector3(0.20, 0.82, 0.20), Shapes.STEEL, Shapes.CONE, Vector3(18, 0, 0)],
		[Vector3(0.36, 0.40, 0.08), Vector3(0.20, 0.70, 0.20), Shapes.STEEL, Shapes.CONE, Vector3(18, 0, -10)]],
	"lift": [
		[Vector3(0, 0.05, 0), Vector3(1.00, 0.10, 0.70), Shapes.DARK_STEEL],
		[Vector3(0, 0.50, 0.20), Vector3(0.10, 1.10, 0.08), Shapes.YELLOW, Shapes.BOX, Vector3(0, 0, 42)],
		[Vector3(0, 0.50, 0.20), Vector3(0.10, 1.10, 0.08), Shapes.YELLOW, Shapes.BOX, Vector3(0, 0, -42)],
		[Vector3(0, 0.94, 0), Vector3(1.10, 0.10, 0.80), Shapes.ORANGE],
		[Vector3(0, 1.26, 0.36), Vector3(1.10, 0.07, 0.07), Shapes.STEEL],
		[Vector3(-0.50, 1.12, 0.36), Vector3(0.07, 0.34, 0.07), Shapes.STEEL],
		[Vector3(0.50, 1.12, 0.36), Vector3(0.07, 0.34, 0.07), Shapes.STEEL]],
	"posts": [
		[Vector3(0, 0.45, 0), Vector3(0.18, 0.90, 0.18), Shapes.STEEL, Shapes.ROD],
		[Vector3(-0.24, 0.24, 0.14), Vector3(0.10, 0.66, 0.10), Shapes.DARK_STEEL, Shapes.ROD, Vector3(-20, 0, -36)],
		[Vector3(0.24, 0.24, 0.14), Vector3(0.10, 0.66, 0.10), Shapes.DARK_STEEL, Shapes.ROD, Vector3(-20, 0, 36)],
		[Vector3(0, 0.94, 0), Vector3(0.70, 0.10, 0.70), Shapes.YELLOW, Shapes.ROD],
		[Vector3(0, 1.18, 0), Vector3(0.40, 0.34, 0.40), Shapes.ORANGE],
		[Vector3(0.40, 1.20, 0), Vector3(0.10, 0.60, 0.10), Shapes.DARK_STEEL, Shapes.ROD, Vector3(0, 0, 90)]],
	"beacon": [
		[Vector3(0, 0.45, 0), Vector3(0.09, 0.90, 0.09), Shapes.DARK_STEEL, Shapes.ROD],
		[Vector3(0, 0.98, 0), Vector3(0.60, 0.40, 0.14), Shapes.DARK_STEEL],
		[Vector3(-0.15, 0.98, 0.08), Vector3(0.24, 0.05, 0.24), Shapes.WARM_GLOW, Shapes.ROD, Vector3(90, 0, 0)],
		[Vector3(0.15, 0.98, 0.08), Vector3(0.24, 0.05, 0.24), Shapes.WARM_GLOW, Shapes.ROD, Vector3(90, 0, 0)],
		[Vector3(0, 0.04, 0), Vector3(0.50, 0.08, 0.50), Shapes.DARK_STEEL, Shapes.ROD]],
	"campfire": [
		[Vector3(0, 0.12, 0), Vector3(0.18, 0.90, 0.18), Shapes.DARK_WOOD, Shapes.ROD, Vector3(90, 40, 0)],
		[Vector3(0, 0.18, 0), Vector3(0.18, 0.90, 0.18), Shapes.WOOD, Shapes.ROD, Vector3(90, -40, 0)],
		[Vector3(0, 0.50, 0), Vector3(0.50, 0.70, 0.50), Shapes.FIRE_GLOW, Shapes.CONE],
		[Vector3(0.08, 0.42, 0.10), Vector3(0.28, 0.44, 0.28), Shapes.WARM_GLOW, Shapes.CONE]],
}

const _STAT_ICONS: Dictionary[String, Array] = {
	"body": [
		[Vector3(-0.19, 0.62, 0), Vector3(0.48, 0.48, 0.30), Shapes.RED, Shapes.BALL],
		[Vector3(0.19, 0.62, 0), Vector3(0.48, 0.48, 0.30), Shapes.RED, Shapes.BALL],
		[Vector3(0, 0.28, 0), Vector3(0.76, 0.62, 0.26), Shapes.RED, Shapes.CONE, Vector3(180, 0, 0)]],
	"power": [
		[Vector3(0, 0.5, 0), Vector3(0.56, 0.50, 0.44), Shapes.SKIN],
		[Vector3(0, 0.16, 0), Vector3(0.36, 0.34, 0.36), Shapes.DARK_STEEL, Shapes.ROD],
		[Vector3(-0.19, 0.62, 0.22), Vector3(0.16, 0.24, 0.14), Color(0.88, 0.69, 0.52)],
		[Vector3(0.0, 0.62, 0.22), Vector3(0.16, 0.24, 0.14), Color(0.88, 0.69, 0.52)],
		[Vector3(0.19, 0.62, 0.22), Vector3(0.16, 0.24, 0.14), Color(0.88, 0.69, 0.52)],
		[Vector3(0.30, 0.42, 0.14), Vector3(0.14, 0.20, 0.32), Color(0.88, 0.69, 0.52)]],
	"aim": [
		[Vector3(0, 0.5, 0), Vector3(1.0, 0.08, 1.0), Shapes.WHITE, Shapes.ROD, Vector3(90, 0, 0)],
		[Vector3(0, 0.5, 0.03), Vector3(0.74, 0.08, 0.74), Shapes.RED, Shapes.ROD, Vector3(90, 0, 0)],
		[Vector3(0, 0.5, 0.06), Vector3(0.46, 0.08, 0.46), Shapes.WHITE, Shapes.ROD, Vector3(90, 0, 0)],
		[Vector3(0, 0.5, 0.09), Vector3(0.20, 0.08, 0.20), Shapes.RED, Shapes.ROD, Vector3(90, 0, 0)]],
	"speed": [
		[Vector3(0.05, 0.20, 0), Vector3(0.90, 0.24, 0.36), Shapes.RED],
		[Vector3(-0.22, 0.46, 0), Vector3(0.38, 0.40, 0.34), Shapes.RED],
		[Vector3(0.05, 0.05, 0), Vector3(0.96, 0.10, 0.40), Shapes.WHITE],
		[Vector3(-0.60, 0.52, 0), Vector3(0.30, 0.05, 0.05), Shapes.YELLOW],
		[Vector3(-0.66, 0.34, 0), Vector3(0.42, 0.05, 0.05), Shapes.YELLOW],
		[Vector3(-0.70, 0.16, 0), Vector3(0.30, 0.05, 0.05), Shapes.YELLOW]],
	"will": [
		[Vector3(0, 0.62, 0), Vector3(0.78, 0.44, 0.14), Shapes.BLUE],
		[Vector3(0, 0.24, 0), Vector3(0.78, 0.44, 0.14), Shapes.BLUE, Shapes.CONE, Vector3(180, 0, 0)],
		[Vector3(0, 0.58, 0.08), Vector3(0.16, 0.44, 0.06), Shapes.WHITE],
		[Vector3(0, 0.62, 0.08), Vector3(0.44, 0.15, 0.06), Shapes.WHITE]],
	"luck": [
		[Vector3(-0.18, 0.66, 0), Vector3(0.36, 0.36, 0.12), Shapes.LEAF, Shapes.BALL],
		[Vector3(0.18, 0.66, 0), Vector3(0.36, 0.36, 0.12), Shapes.LEAF, Shapes.BALL],
		[Vector3(-0.18, 0.34, 0), Vector3(0.36, 0.36, 0.12), Shapes.LEAF, Shapes.BALL],
		[Vector3(0.18, 0.34, 0), Vector3(0.36, 0.36, 0.12), Shapes.LEAF, Shapes.BALL],
		[Vector3(0.05, 0.06, -0.02), Vector3(0.06, 0.40, 0.06), Shapes.DARK_LEAF, Shapes.ROD, Vector3(0, 0, 14)]],
}

const _MATERIAL_ICONS: Dictionary[String, Array] = {
	"stone": [
		[Vector3(-0.22, 0.20, 0), Vector3(0.56, 0.42, 0.50), Shapes.ROCK, Shapes.BALL],
		[Vector3(0.28, 0.16, 0.10), Vector3(0.44, 0.34, 0.40), Color(0.51, 0.47, 0.43), Shapes.BALL],
		[Vector3(0.02, 0.46, 0.02), Vector3(0.40, 0.32, 0.38), Color(0.41, 0.38, 0.34), Shapes.BALL]],
	"steel": [
		[Vector3(0, 0.10, -0.20), Vector3(1.0, 0.18, 0.28), Shapes.STEEL],
		[Vector3(0, 0.10, 0.20), Vector3(1.0, 0.18, 0.28), Shapes.STEEL],
		[Vector3(0, 0.30, 0), Vector3(1.0, 0.18, 0.28), Color(0.66, 0.69, 0.70)]],
	"scrap": [
		[Vector3(-0.28, 0.12, 0), Vector3(0.50, 0.24, 0.90), Shapes.STEEL],
		[Vector3(0.28, 0.12, 0), Vector3(0.50, 0.24, 0.90), Shapes.STEEL],
		[Vector3(0, 0.36, 0), Vector3(0.50, 0.24, 0.90), Shapes.WHITE]],
	"wood": [
		[Vector3(-0.24, 0.22, 0), Vector3(0.44, 1.10, 0.44), Shapes.WOOD, Shapes.ROD, Vector3(90, 0, 0)],
		[Vector3(0.24, 0.22, 0), Vector3(0.44, 1.10, 0.44), Shapes.WOOD, Shapes.ROD, Vector3(90, 0, 0)],
		[Vector3(0, 0.60, 0), Vector3(0.44, 1.10, 0.44), Shapes.DARK_WOOD, Shapes.ROD, Vector3(90, 0, 0)]],
	"plastic": [
		[Vector3(-0.22, 0.42, 0), Vector3(0.40, 0.76, 0.40), Shapes.WATER, Shapes.ROD],
		[Vector3(-0.22, 0.86, 0), Vector3(0.18, 0.16, 0.18), Shapes.WHITE, Shapes.ROD],
		[Vector3(0.26, 0.30, 0.10), Vector3(0.44, 0.54, 0.44), Shapes.YELLOW, Shapes.ROD],
		[Vector3(0.26, 0.62, 0.10), Vector3(0.50, 0.10, 0.50), Shapes.RED, Shapes.ROD]],
	"cloth": [
		[Vector3(0, 0.12, 0), Vector3(0.90, 0.22, 0.66), Shapes.CLOTH],
		[Vector3(0, 0.34, 0), Vector3(0.86, 0.20, 0.62), Shapes.CREAM],
		[Vector3(0, 0.54, 0), Vector3(0.82, 0.20, 0.60), Shapes.DENIM]],
	"glass": [
		[Vector3(-0.20, 0.45, 0), Vector3(0.50, 0.90, 0.06), Shapes.WATER, Shapes.BOX, Vector3(0, 0, 14)],
		[Vector3(0.24, 0.36, 0.16), Vector3(0.44, 0.72, 0.06), Shapes.BLUE_GLOW, Shapes.BOX, Vector3(0, 0, -16)]],
	"electronics": [
		[Vector3(0, 0.05, 0), Vector3(1.00, 0.08, 0.80), Shapes.LEAF],
		[Vector3(-0.18, 0.14, 0), Vector3(0.40, 0.14, 0.40), Shapes.BLACK],
		[Vector3(0.30, 0.16, -0.18), Vector3(0.14, 0.18, 0.14), Shapes.YELLOW, Shapes.ROD],
		[Vector3(0.30, 0.16, 0.16), Vector3(0.14, 0.18, 0.14), Shapes.RED, Shapes.ROD]],
	"parts": [
		[Vector3(0, 0.45, 0), Vector3(0.70, 0.18, 0.70), Shapes.STEEL, Shapes.ROD, Vector3(90, 0, 0)],
		[Vector3(0, 0.45, 0), Vector3(0.90, 0.20, 0.16), Shapes.STEEL],
		[Vector3(0, 0.45, 0), Vector3(0.90, 0.20, 0.16), Shapes.STEEL, Shapes.BOX, Vector3(0, 0, 60)],
		[Vector3(0, 0.45, 0), Vector3(0.90, 0.20, 0.16), Shapes.STEEL, Shapes.BOX, Vector3(0, 0, -60)],
		[Vector3(0, 0.45, 0.06), Vector3(0.28, 0.20, 0.28), Shapes.BLACK, Shapes.ROD, Vector3(90, 0, 0)]],
}

const _SUPPLY_ICONS: Dictionary[String, Array] = {
	"bag": [
		[Vector3(0, 0.42, 0), Vector3(0.80, 0.80, 0.44), Shapes.ORANGE],
		[Vector3(0, 0.80, 0.02), Vector3(0.84, 0.18, 0.50), Shapes.DARK_WOOD],
		[Vector3(0, 0.28, 0.26), Vector3(0.52, 0.34, 0.14), Shapes.WOOD],
		[Vector3(0, 0.98, 0), Vector3(0.24, 0.90, 0.24), Shapes.CREAM, Shapes.ROD, Vector3(0, 0, 90)],
		[Vector3(0, 0.40, 0.34), Vector3(0.12, 0.10, 0.04), Shapes.YELLOW]],
	"ammo": [
		[Vector3(0, 0.25, 0), Vector3(0.9, 0.5, 0.5), Shapes.LEAF],
		[Vector3(-0.25, 0.65, 0), Vector3(0.16, 0.44, 0.16), Shapes.YELLOW, Shapes.ROD],
		[Vector3(0, 0.65, 0), Vector3(0.16, 0.44, 0.16), Shapes.YELLOW, Shapes.ROD],
		[Vector3(0.25, 0.65, 0), Vector3(0.16, 0.44, 0.16), Shapes.YELLOW, Shapes.ROD]],
	"medkit": [
		[Vector3(0, 0.35, 0), Vector3(1.0, 0.7, 0.4), Shapes.WHITE],
		[Vector3(0, 0.35, 0.20), Vector3(0.16, 0.44, 0.04), Shapes.RED],
		[Vector3(0, 0.35, 0.20), Vector3(0.44, 0.16, 0.04), Shapes.RED],
		[Vector3(0, 0.75, 0), Vector3(0.4, 0.12, 0.10), Shapes.DARK_STEEL]],
	"serum": [
		[Vector3(0, 0.45, 0), Vector3(0.34, 0.8, 0.34), Shapes.GOOD_GLOW, Shapes.ROD],
		[Vector3(0, 0.90, 0), Vector3(0.38, 0.16, 0.38), Shapes.WHITE, Shapes.ROD],
		[Vector3(0, 0.05, 0), Vector3(0.38, 0.10, 0.38), Shapes.WHITE, Shapes.ROD],
		[Vector3(0, 1.10, 0), Vector3(0.10, 0.30, 0.10), Shapes.STEEL, Shapes.ROD]],
	"fuel": [
		[Vector3(0, 0.45, 0), Vector3(0.7, 0.9, 0.4), Shapes.RED],
		[Vector3(0.22, 1.0, 0), Vector3(0.14, 0.24, 0.14), Shapes.YELLOW, Shapes.ROD],
		[Vector3(-0.10, 0.98, 0), Vector3(0.36, 0.08, 0.10), Shapes.BLACK]],
	"repair": [
		[Vector3(0, 0.6, 0), Vector3(0.18, 0.9, 0.08), Shapes.STEEL],
		[Vector3(-0.14, 1.16, 0), Vector3(0.16, 0.34, 0.08), Shapes.STEEL],
		[Vector3(0.14, 1.16, 0), Vector3(0.16, 0.34, 0.08), Shapes.STEEL],
		[Vector3(0, 0.10, 0), Vector3(0.40, 0.08, 0.40), Shapes.STEEL, Shapes.ROD, Vector3(90, 0, 0)]],
	"food": [
		[Vector3(0, 0.40, 0), Vector3(0.6, 0.7, 0.6), Shapes.STEEL, Shapes.ROD],
		[Vector3(0, 0.40, 0), Vector3(0.62, 0.44, 0.62), Shapes.ORANGE, Shapes.ROD]],
	"attack": [
		[Vector3(0, 0.5, 0), Vector3(0.12, 1.2, 0.12), Shapes.WOOD, Shapes.ROD, Vector3(0, 0, -40)],
		[Vector3(0.40, 0.98, 0), Vector3(0.6, 0.3, 0.3), Shapes.STEEL, Shapes.BOX, Vector3(0, 0, -40)]],
	"swap": [
		[Vector3(0, 0.72, 0), Vector3(0.9, 0.12, 0.12), Shapes.CREAM],
		[Vector3(0.45, 0.72, 0), Vector3(0.36, 0.30, 0.2), Shapes.CREAM, Shapes.CONE, Vector3(0, 0, -90)],
		[Vector3(0, 0.30, 0), Vector3(0.9, 0.12, 0.12), Shapes.ORANGE],
		[Vector3(-0.45, 0.30, 0), Vector3(0.36, 0.30, 0.2), Shapes.ORANGE, Shapes.CONE, Vector3(0, 0, 90)]],
}
