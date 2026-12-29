@tool
class_name Hotbar
extends HBoxContainer
## 屏幕底部中间那排快捷格，走路和背包页各摆一个，位置一样。只管画和收手指，每格放什么由外面给。
## 一共两排，一次露出一排，点格子右边的箭头翻过去。对外的“第几格”两排连着数，第二排从 8 开始。
## 场景里放在它下面的按钮排在格子左边；右边还留了一格放“背包”。

## 点了第几格。走路时武器一碰就算，别的要原地松手才算，免得从格子上起手转视角把急救包用掉。
signal slot_pressed(index: int)
## 按着第几格拖动，at 是手指现在的位置。只有 draggable 打开时才发。
signal slot_carried(index: int, at: Vector2)
## 拖完松手。画面切走了也会发，这时 cancelled 为真。
signal slot_dropped(index: int, at: Vector2, cancelled: bool)

## 一排几格。
const ROW := 8
const SIZE := ROW * 2
const SLOT := 118.0
## 屏幕窄的时候格子跟着缩，右边要给攻击键和跳留出这么宽。
const _KEEP := 412.0
const _GAP := 8.0
## 手指挪开这么远才算拖。
const _TAP := 16.0
## 翻排的箭头有格子的几成宽。
const _FLIP := 0.55
## 拎着东西停在箭头上这么久才翻，免得路过就翻。
const _DWELL := 0.35
const _EMPTY := UiTheme.CELL

## 能把格子里的东西拖走，背包页用。
@export var draggable := false:
	set(value):
		draggable = value
		for each in _slots:
			each.keeps = value

## 排在格子右边的按钮，由 HudBase.set_actions 往里放。
var tail := HBoxContainer.new()

## 八格加箭头一共排多宽，0 是跟着屏幕算。背包页用它和上面的格子对齐。
var span := 0.0

## 现在露出第几排，0 或 1。
var row := 0

var _slots: Array[Slot] = []
var _flip := TouchButton.new()
var _items: Array[UiItem] = []
var _chosen := -1
var _called := -1
## 从哪一格拖起来的，翻过排也还是它。没在拖是 -1。
var _carrying := -1
## 拎着的东西停在箭头上，再过多久翻排。
var _over := false
var _dwell := 0.0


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
	for i in ROW:
		var slot := Slot.new()
		slot.shape = TouchButton.Shape.SLOT
		slot.pressed.connect(func() -> void: slot_pressed.emit(row * ROW + i))
		slot.carried.connect(func(at: Vector2) -> void:
			if _carrying < 0:
				_carrying = row * ROW + i
			slot_carried.emit(_carrying, at))
		slot.dropped.connect(func(at: Vector2, cancelled: bool) -> void:
			var from := _carrying
			_carrying = -1
			slot_dropped.emit(from, at, cancelled))
		add_child(slot)
		_slots.append(slot)
	_flip.shape = TouchButton.Shape.SLOT
	_flip.font_size = 26
	_flip.pressed.connect(func() -> void: show_row(1 - row))
	add_child(_flip)
	tail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tail)


func _ready() -> void:
	# 场景里摆在下面的按钮排到最左边。
	for i in range(get_child_count() - 1, -1, -1):
		var child := get_child(i)
		if child != tail and child != _flip and not child is Slot:
			move_child(child, 0)
			break
	get_parent().resized.connect(_fit)
	_fit()


## 八格整体大致在屏幕中间，两边的按钮往外排。
func _fit() -> void:
	var room: float = get_parent().size.x
	# 手电、八格、箭头、背包一共十格多一点，从正中间往右排得下一半。
	var side := clampf((room * 0.5 - _KEEP - _GAP * 5.0) / (5.0 + _FLIP * 0.5), 84.0, SLOT)
	if span > 0.0:
		side = (span - _GAP * ROW) / (ROW + _FLIP)
	for slot in _slots:
		slot.icon_size = roundi(side * 0.8)
	for child: Control in get_children() + tail.get_children():
		if child is TouchButton:
			child.custom_minimum_size = Vector2.ONE * side
	_flip.custom_minimum_size.x = side * _FLIP
	reset_size()


## 按 UiItem 摆两排，空格给 null。chosen 是亮着框的那格，called 是该换的那件工具，会一闪一闪，没有都是 -1。
## 亮框换了地方，或者有新叫到的工具，就自己翻到那一排；玩家自己翻过去的不会被拉回来。
## 背包页里正拖着东西，不能自己翻，由那一页叫 show_row。
func show_slots(items: Array[UiItem], chosen: int, called := -1) -> void:
	var wanted := called if called != _called and called >= 0 else (chosen if chosen != _chosen else -1)
	_items = items
	_chosen = chosen
	_called = called
	if wanted >= 0 and not draggable:
		row = floori(float(wanted) / ROW)
	_paint()


## 翻到第几排。
func show_row(index: int) -> void:
	row = index
	_paint()


func _paint() -> void:
	for i in ROW:
		var index := row * ROW + i
		var item: UiItem = _items[index] if index < _items.size() else null
		var slot := _slots[i]
		slot.icon = item.icon if item != null else null
		slot.glyph = item.glyph if item != null and item.icon == null else ""
		slot.badge = item.badge if item != null else ""
		slot.rim = item.rarity if item != null else _EMPTY
		slot.instant = not draggable and item != null and (item.id.begins_with("weapon:") or item.id.begins_with("tool:"))
		slot.active = index == _chosen
		slot.fade = 0.7 if item == null and index != _chosen else (1.0 if item == null or item.enabled else 0.45)
	_flip.glyph = "brake" if row == 0 else "gas"
	_flip.text = "%d/2" % (row + 1)
	# 手上那件在另一排时，箭头也亮着。
	_flip.active = _chosen >= 0 and floori(float(_chosen) / ROW) != row
	_wake()


func _process(delta: float) -> void:
	# 该换的那件工具一闪一闪。
	if _called >= 0 and floori(float(_called) / ROW) == row:
		var item := _items[_called]
		_slots[_called % ROW].rim = (item.rarity if item != null else _EMPTY).lerp(UiTheme.ACCENT, 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.008))
	if _over:
		_dwell -= delta
		if _dwell <= 0.0:
			_dwell = _DWELL * 2.0
			show_row(1 - row)


## 两排连着数的第几格。那一排没露出来就是 null。
func slot(index: int) -> TouchButton:
	return _slots[index % ROW] if floori(float(index) / ROW) == row else null


func cell_size() -> Vector2:
	return _slots[0].custom_minimum_size


func flip_button() -> TouchButton:
	return _flip


## 手指在第几格上，都不在是 -1。格子之间的缝和上下一点点也算，拖的时候手指挡着看不准。
func slot_at(at: Vector2) -> int:
	for i in ROW:
		if _slots[i].get_global_rect().grow_individual(_GAP * 0.5, 24.0, _GAP * 0.5, 40.0).has_point(at):
			return row * ROW + i
	return -1


## 拎着东西的手指在哪。在箭头上停一下就翻到另一排，好放过去。放下以后给 null。
func hover(at: Variant) -> void:
	var over: bool = at != null and _flip.get_global_rect().grow_individual(0.0, 24.0, 0.0, 40.0).has_point(at)
	if over != _over:
		_over = over
		_dwell = _DWELL
	_wake()


func _wake() -> void:
	set_process(_called >= 0 or _over)
