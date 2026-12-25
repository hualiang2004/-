class_name TouchLayout
extends RefCounted
## 玩家自己摆的按键：每个键挪到哪、放大几成。没动过的不记，照场景里摆好的来。
## 位置记成“离屏幕哪条边、哪个角最近，再隔开多远”，换一台宽窄不同的手机，键还在手边。
## 这个记法参考了 Luanti 和 osu! 的按键编辑器，只学做法，没有用它们的代码。

signal changed

const SMALLEST := 0.8
const LARGEST := 1.6
const STEP := 0.1
## 屏幕上边留给血条、任务和菜单，挪过的键不放到这里面来。
const TOP := 250.0
## 挪到中间这么宽的一段里才算靠中间，不然算靠边。
const _MIDDLE := Vector2(0.36, 0.64)

## 编号 → 靠着哪里，0 是左和上，0.5 是中间，1 是右和下。
var _sides: Dictionary[String, Vector2] = {}
## 编号 → 从那里再隔开多远。
var _gaps: Dictionary[String, Vector2] = {}
var _sizes: Dictionary[String, float] = {}


func size_of(id: String) -> float:
	return _sizes.get(id, 1.0)


## 放大几成，超出范围就停在头上。
func set_size(id: String, value: float) -> void:
	var fixed := clampf(snappedf(value, STEP), SMALLEST, LARGEST)
	if is_equal_approx(fixed, 1.0):
		_sizes.erase(id)
	else:
		_sizes[id] = fixed
	changed.emit()


func is_moved(id: String) -> bool:
	return _sides.has(id)


func is_default() -> bool:
	return _sides.is_empty() and _sizes.is_empty()


## 把键放到 at。area 是能放键的整块屏幕有多大。
func move(id: String, at: Vector2, area: Vector2) -> void:
	var side := Vector2(_side(at.x / maxf(area.x, 1.0)), _side(at.y / maxf(area.y, 1.0)))
	_sides[id] = side
	_gaps[id] = at - side * area
	changed.emit()


## 键该在哪。没挪过就是 home。
func spot(id: String, home: Vector2, area: Vector2) -> Vector2:
	return _sides[id] * area + _gaps[id] if _sides.has(id) else home


func reset() -> void:
	_sides.clear()
	_gaps.clear()
	_sizes.clear()
	changed.emit()


static func _side(ratio: float) -> float:
	return 0.0 if ratio < _MIDDLE.x else (1.0 if ratio > _MIDDLE.y else 0.5)


## 一块东西要挪多少才整个待在屏幕里、又不挡上边。比屏幕还大时靠左上放。
static func pull_in(box: Rect2, area: Vector2) -> Vector2:
	var low := Vector2(0.0, TOP) - box.position
	var high := area - box.end
	return Vector2(maxf(minf(0.0, high.x), low.x), maxf(minf(0.0, high.y), low.y))


# ---- 存档 ----

func to_dict() -> Dictionary:
	var saved := {}
	for id: String in _sides:
		saved[id] = {"side": [_sides[id].x, _sides[id].y], "gap": [_gaps[id].x, _gaps[id].y]}
	for id: String in _sizes:
		saved.get_or_add(id, {})["size"] = _sizes[id]
	return saved


## 坏掉的那几项当作没调过。
func load_dict(saved: Variant) -> void:
	_sides.clear()
	_gaps.clear()
	_sizes.clear()
	for id: Variant in saved if saved is Dictionary else {}:
		var row: Variant = saved[id]
		if not row is Dictionary:
			continue
		var side: Variant = _pair(row.get("side"))
		var gap: Variant = _pair(row.get("gap"))
		if side != null and gap != null:
			_sides[str(id)] = side.clamp(Vector2.ZERO, Vector2.ONE)
			_gaps[str(id)] = gap
		var large: Variant = row.get("size")
		if large is float or large is int:
			_sizes[str(id)] = clampf(large, SMALLEST, LARGEST)
	changed.emit()


static func _pair(value: Variant) -> Variant:
	if not value is Array or value.size() != 2 or not value.all(func(each: Variant) -> bool: return (each is float or each is int) and is_finite(each)):
		return null
	return Vector2(value[0], value[1])
