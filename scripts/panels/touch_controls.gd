class_name TouchControls
extends Node
## 走动时：左半屏拖动是移动摇杆，右半屏拖动是转视角，按在按钮上的手指归按钮。
## 每根手指单独跟踪，所以能一边走一边转视角、按按钮。
## 开车时：左半屏左右拖动打方向，油门和刹车是按住的按钮。
## 改造时：触摸通过下面几个信号交给 BuildMode 和 Workshop。
## 电脑上鼠标当作一根手指用，另外支持 WASD 移动。

## 改造时手指按下或拖动。relative 是移动的像素，刚按下时为零。
signal pointed(at: Vector2, relative: Vector2)
## 改造时从图标格子上按下、还没松开的手指在移动，用来把东西直接拖出来。
signal carried(at: Vector2)
## 改造时上面两种手指松开了，at 是最后的位置。
signal released(at: Vector2)
## 改造时两指张合，大于 1 是放大。
signal pinched(ratio: float)

enum Mode {
	OFF, ## 黑屏或打开地图，只有按钮有反应
	WALK,
	POINT, ## 改造界面
}

const STICK_RADIUS := 130.0

const _NO_FINGER := -1
const _DEGREES_PER_PIXEL := 0.18

@export var hud: Hud

var mode := Mode.WALK:
	set(value):
		if mode != value:
			_release_all()
		mode = value

var stick_center := Vector2.ZERO

var _stick := Vector2.ZERO
var _look := Vector2.ZERO
var _move_finger := _NO_FINGER
var _look_finger := _NO_FINGER
var _point_finger := _NO_FINGER
var _point_at := Vector2.ZERO
var _pinch_finger := _NO_FINGER
var _pinch_at := Vector2.ZERO
var _carry_finger := _NO_FINGER


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_press(event.index, event.position)
		else:
			_release(event.index)
	elif event is InputEventScreenDrag:
		_drag(event.index, event.position, event.relative)


func is_stick_active() -> bool:
	return _move_finger != _NO_FINGER


## 移动方向，x 向右、y 向前，长度不超过 1。
func get_move() -> Vector2:
	if mode != Mode.WALK:
		return Vector2.ZERO
	if is_stick_active():
		return _stick
	var right := float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
	var forward := float(Input.is_physical_key_pressed(KEY_W)) - float(Input.is_physical_key_pressed(KEY_S))
	return Vector2(right, forward).limit_length()


## 取走上次调用之后累计的视角变化，单位是度。
func take_look() -> Vector2:
	var result := _look
	_look = Vector2.ZERO
	return result


## 手指滑过这么多像素该转多少视角。
func turn(relative: Vector2) -> void:
	_look += relative * _DEGREES_PER_PIXEL * Comfort.look_speed


func _press(finger: int, at: Vector2) -> void:
	# 按钮在黑屏时由 Hud 自己屏蔽，地图和改造界面里仍然要能点。
	if hud.press_at(at, finger):
		# 按着攻击键的手指还能拖动转视角。
		if hud.is_attacking() and mode == Mode.WALK and _look_finger == _NO_FINGER:
			_look_finger = finger
		if mode == Mode.POINT and _carry_finger == _NO_FINGER and _point_finger == _NO_FINGER:
			_carry_finger = finger
			_point_at = at
		return
	if mode == Mode.OFF:
		return
	if mode == Mode.POINT:
		if _point_finger == _NO_FINGER:
			_point_finger = finger
			_point_at = at
			pointed.emit(at, Vector2.ZERO)
		elif _pinch_finger == _NO_FINGER:
			_pinch_finger = finger
			_pinch_at = at
		return
	_take(finger, at)


## 走动时没按在按钮上的手指：左半屏走路，右半屏转视角。
func _take(finger: int, at: Vector2) -> void:
	var left_half := at.x < get_viewport().get_visible_rect().size.x * 0.5
	if left_half and _move_finger == _NO_FINGER:
		_move_finger = finger
		stick_center = at
		_stick = Vector2.ZERO
	elif not left_half and _look_finger == _NO_FINGER:
		_look_finger = finger


func _drag(finger: int, at: Vector2, relative: Vector2) -> void:
	if hud.drag(finger, at, relative) and mode == Mode.WALK:
		_take(finger, at)
	if finger == _move_finger:
		var offset := (at - stick_center) / STICK_RADIUS
		_stick = Vector2(offset.x, -offset.y).limit_length()
	elif finger == _look_finger:
		turn(relative)
	elif finger == _point_finger or finger == _pinch_finger:
		if _pinch_finger == _NO_FINGER:
			_point_at = at
			pointed.emit(at, relative)
			return
		var before := _point_at.distance_to(_pinch_at)
		if finger == _point_finger:
			_point_at = at
		else:
			_pinch_at = at
		pinched.emit(_point_at.distance_to(_pinch_at) / maxf(before, 1.0))
	elif finger == _carry_finger:
		_point_at = at
		carried.emit(at)


func _release(finger: int) -> void:
	hud.release(finger)
	if finger == _move_finger:
		_move_finger = _NO_FINGER
		_stick = Vector2.ZERO
	elif finger == _look_finger:
		_look_finger = _NO_FINGER
	elif finger == _point_finger:
		# 先松开的是主手指时，另一根接着用。
		_point_finger = _pinch_finger
		if _pinch_finger != _NO_FINGER:
			_point_at = _pinch_at
			_pinch_finger = _NO_FINGER
		else:
			released.emit(_point_at)
	elif finger == _pinch_finger:
		_pinch_finger = _NO_FINGER
	elif finger == _carry_finger:
		_carry_finger = _NO_FINGER
		released.emit(_point_at)


func _release_all() -> void:
	hud.release_all()
	_move_finger = _NO_FINGER
	_look_finger = _NO_FINGER
	_point_finger = _NO_FINGER
	_pinch_finger = _NO_FINGER
	_carry_finger = _NO_FINGER
	_stick = Vector2.ZERO
	_look = Vector2.ZERO
