class_name GameUI
extends Control
## 界面的总入口，3D 那边只需要认识这一个节点：
##   往里：写 data 的字段，调用 state.switch_mode()，打开弹窗
##   往外：连接 cruise、explore、build、event_popup、inventory_popup 和 state 的信号
## 手指也从这里分发。没按到按钮的手指不会被吃掉，会继续传给 3D 场景的 _unhandled_input。

## 自己接收触摸事件。游戏已经有 TouchControls 统一分发时关掉，由它调用 press、drag、release。
@export var handle_input := true

var data := UiData.new()

## 打开地图、工坊这类整屏界面时，把三个 HUD 一起藏起来，弹窗不受影响。
var huds_visible := true:
	set(value):
		huds_visible = value
		$SafeArea.visible = value
		$Shade.visible = value

## 每根手指按着哪个控件。
var _fingers: Dictionary[int, UiTouchable] = {}

@onready var state: UIStateManager = $UIStateManager
@onready var cruise: CruiseHUD = $SafeArea/CruiseHUD
@onready var explore: ExploreHUD = $SafeArea/ExploreHUD
@onready var build: BuildHUD = $SafeArea/BuildHUD
## 整屏页面放在这里：盖住三个 HUD，在弹窗下面。手指照样由这个节点分发。
@onready var pages: Control = $Pages
@onready var event_popup: EventPopup = $Popups/EventPopup
@onready var inventory_popup: InventoryTransferPopup = $Popups/InventoryTransferPopup


func _ready() -> void:
	set_process_input(handle_input)
	state.register(UIStateManager.Mode.CRUISE, cruise)
	state.register(UIStateManager.Mode.EXPLORE, explore)
	state.register(UIStateManager.Mode.BUILD, build)
	for hud: HudBase in [cruise, explore, build]:
		hud.bind(data)
	for popup: UiTouchable in [event_popup, inventory_popup]:
		popup.connect(&"opened", _on_popup_changed)
		popup.connect(&"closed", _on_popup_changed)
	# 换模式时，按着的攻击、油门都要松开。
	state.mode_changed.connect(func(_previous: UIStateManager.Mode, _current: UIStateManager.Mode) -> void: release_all())


## 三个 HUD 的按键都照玩家调好的摆。
func follow_keys(layout: TouchLayout) -> void:
	for hud: HudBase in [cruise, explore, build]:
		hud.follow(layout)


func _input(event: InputEvent) -> void:
	var used := false
	if event is InputEventScreenTouch:
		if event.pressed:
			used = press(event.index, event.position)
		else:
			used = release(event.index)
	elif event is InputEventScreenDrag:
		used = drag(event.index, event.position, event.relative)
	if used:
		get_viewport().set_input_as_handled()


## 手指按下。按到控件返回 true，返回 false 就该交给 3D 场景。
func press(finger: int, at: Vector2) -> bool:
	if not is_visible_in_tree():
		return false
	var hit := _topmost(self, at)
	if hit == null:
		return false
	_fingers[finger] = hit
	hit.touch_began(finger, at)
	return true


## 这个位置最上面接手指的是谁，没有返回 null。
func topmost_at(at: Vector2) -> UiTouchable:
	return _topmost(self, at) if is_visible_in_tree() else null


func drag(finger: int, at: Vector2, relative: Vector2) -> bool:
	if not _is_held(finger):
		return false
	var hit := _fingers[finger]
	hit.touch_moved(finger, at, relative)
	if not hit.wants(finger):
		_fingers.erase(finger)
	return true


## 这根手指现在归不归界面。
func holds(finger: int) -> bool:
	return _is_held(finger)


func release(finger: int) -> bool:
	if not _is_held(finger):
		_fingers.erase(finger)
		return false
	var hit := _fingers[finger]
	_fingers.erase(finger)
	hit.touch_ended(finger, false)
	return true


## 所有手指都当作松开，但不算点击。
func release_all() -> void:
	for finger: int in _fingers.keys():
		if _is_held(finger):
			_fingers[finger].touch_ended(finger, true)
	_fingers.clear()


## 在三个 HUD 里按编号找附加按钮，优先找现在看得见的。
func find_button(id: String) -> TouchButton:
	var found: TouchButton = null
	for hud: HudBase in [cruise, explore, build]:
		var button := hud.find_button(id)
		if button != null and (found == null or button.is_visible_in_tree()):
			found = button
	return found


func _is_held(finger: int) -> bool:
	return _fingers.has(finger) and is_instance_valid(_fingers[finger])


func _on_popup_changed() -> void:
	if event_popup.visible or inventory_popup.visible:
		state.switch_mode(UIStateManager.Mode.MODAL_POPUP)
	else:
		state.close_modal()


## 画在最上面、又接手指的那个控件。
func _topmost(node: Node, at: Vector2) -> UiTouchable:
	if node is CanvasItem and not node.visible:
		return null
	var children := node.get_children()
	for i in range(children.size() - 1, -1, -1):
		var hit := _topmost(children[i], at)
		if hit != null:
			return hit
	if node is UiTouchable and node.get_global_rect().has_point(at) and not (node is StickArea and node.passive):
		return node
	return null
