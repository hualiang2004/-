@tool
class_name Hotbar
extends HBoxContainer
## 屏幕底部中间那排快捷格，走路和背包页各摆一个，位置一样。只管画和收手指，每格放什么由外面给。
## 场景里放在它下面的按钮排在格子左边；右边还留了一格放“背包”。

## 点了第几格。走路时武器一碰就算，别的要原地松手才算，免得从格子上起手转视角把急救包用掉。
signal slot_pressed(index: int)
## 按着第几格拖动，at 是手指现在的位置。只有 draggable 打开时才发。
signal slot_carried(index: int, at: Vector2)
## 拖完松手。画面切走了也会发，这时 cancelled 为真。
signal slot_dropped(index: int, at: Vector2, cancelled: bool)

const SIZE := 8
const SLOT := 118.0
## 屏幕窄的时候格子跟着缩，右边要给攻击键和跳留出这么宽。
const _KEEP := 412.0
const _GAP := 8.0
## 手指挪开这么远才算拖。
const _TAP := 16.0
const _EMPTY := Color("2a4a5e")

## 能把格子里的东西拖走，背包页用。
@export var draggable := false:
	set(value):
		draggable = value
		for each in _slots:
			each.keeps = value

## 排在格子右边的按钮，由 HudBase.set_actions 往里放。
var tail := HBoxContainer.new()

var _slots: Array[Slot] = []


## 一格。比普通按钮多了能拖。
class Slot:
	extends TouchButton

	signal carried(at: Vector2)
	## 松手了。cancelled 是画面切走了，不算数。
	signal dropped(at: Vector2, cancelled: bool)

	## 一碰就算点了，不等松手。
	var instant := false
	## 手指挪开以后还归这一格，用来拖东西。关掉就把手指让给 3D 场景。
	var keeps := false

	var _from := Vector2.ZERO
	var _last := Vector2.ZERO
	var _moving := false
	var _done := false

	func touch_began(finger: int, at: Vector2) -> void:
		if disabled or _finger >= 0:
			return
		_from = at
		_moving = false
		_done = instant
		_hold(finger)
		if instant:
			pressed.emit()


	func touch_moved(finger: int, at: Vector2, _relative: Vector2) -> void:
		if finger != _finger or not _moving and at.distance_to(_from) <= _TAP:
			return
		if not keeps:
			_hold(-1)
			return
		_moving = true
		_last = at
		carried.emit(at)


	func touch_ended(finger: int, cancelled: bool) -> void:
		if finger != _finger:
			return
		_hold(-1)
		if _moving:
			_moving = false
			dropped.emit(_last, cancelled)
		elif not _done and not cancelled:
			pressed.emit()


	func wants(finger: int) -> bool:
		return finger == _finger


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	alignment = BoxContainer.ALIGNMENT_CENTER
	add_theme_constant_override("separation", roundi(_GAP))
	for i in SIZE:
		var slot := Slot.new()
		slot.shape = TouchButton.Shape.SLOT
		slot.pressed.connect(slot_pressed.emit.bind(i))
		slot.carried.connect(func(at: Vector2) -> void: slot_carried.emit(i, at))
		slot.dropped.connect(func(at: Vector2, cancelled: bool) -> void: slot_dropped.emit(i, at, cancelled))
		add_child(slot)
		_slots.append(slot)
	tail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tail)


func _ready() -> void:
	# 场景里摆在下面的按钮排到最左边。
	for i in range(get_child_count() - 1, -1, -1):
		var child := get_child(i)
		if child != tail and not child is Slot:
			move_child(child, 0)
			break
	get_parent().resized.connect(_fit)
	_fit()


## 八格整体正好在屏幕中间，两边的按钮往外排。
func _fit() -> void:
	var room: float = get_parent().size.x
	# 从正中间往右，要排下四格半的缝、四格，再加背包那一格。
	var side := clampf((room * 0.5 - _KEEP - _GAP * 4.5) / 5.0, 84.0, SLOT)
	for slot in _slots:
		slot.icon_size = roundi(side * 0.8)
	for child: Control in get_children() + tail.get_children():
		if child is TouchButton:
			child.custom_minimum_size = Vector2.ONE * side
	reset_size()


## 按 UiItem 摆八格，空格给 null。chosen 是亮着黄框的那格，没有是 -1。
func show_slots(items: Array[UiItem], chosen: int) -> void:
	for i in SIZE:
		var item := items[i]
		var slot := _slots[i]
		slot.icon = item.icon if item != null else null
		slot.glyph = item.glyph if item != null and item.icon == null else ""
		slot.badge = item.badge if item != null else ""
		slot.rim = item.rarity if item != null else _EMPTY
		slot.instant = not draggable and item != null and item.id.begins_with("weapon:")
		slot.active = i == chosen
		slot.fade = 0.7 if item == null and i != chosen else (1.0 if item == null or item.enabled else 0.45)


func slot(index: int) -> TouchButton:
	return _slots[index]


## 手指在第几格上，都不在是 -1。格子之间的缝和上下一点点也算，拖的时候手指挡着看不准。
func slot_at(at: Vector2) -> int:
	for i in SIZE:
		if _slots[i].get_global_rect().grow_individual(_GAP * 0.5, 24.0, _GAP * 0.5, 40.0).has_point(at):
			return i
	return -1
