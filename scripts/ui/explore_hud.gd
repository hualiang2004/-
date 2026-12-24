class_name ExploreHUD
extends HudBase
## 下车搜刮和打架时的界面。准星、拾取按钮指着什么，由 3D 那边算好告诉它。

signal move_changed(direction: Vector2)
## 攻击键按下和松开。
signal attack_changed(on: bool)
## 浮动按钮按下和松开。拾取这类按一下就行的，只管 on 为真的那次。
signal interact_changed(on: bool)
signal flashlight_toggled(on: bool)
signal swap_pressed
signal jump_pressed

@onready var stick: StickArea = %Stick


func _ready() -> void:
	super()
	stick.moved.connect(move_changed.emit)
	%Attack.held_changed.connect(attack_changed.emit)
	%Interact.held_changed.connect(interact_changed.emit)
	%Swap.pressed.connect(swap_pressed.emit)
	%Jump.pressed.connect(jump_pressed.emit)
	%Light.pressed.connect(func() -> void:
		set_flashlight(not %Light.active)
		flashlight_toggled.emit(%Light.active))
	set_interact("")


## 靠近能拾取的东西时调用，例如“拾取 罐头”。空文字就隐藏。
## progress 是按住拆到几成，0 时不显示进度。hold 是要按住才行的，右边写“按住”。
func set_interact(text: String, progress := 0.0, hold := false) -> void:
	%Interact.text = text
	%Interact.badge = "按住" if hold else ""
	%Interact.visible = text != ""
	%InteractProgress.visible = text != "" and progress > 0.0
	%InteractProgress.value = progress


## 准星移到屏幕上的哪一点，不给就在正中间。
func set_crosshair(on: bool, locked := false, at: Variant = null) -> void:
	%Crosshair.visible = on
	%Crosshair.locked = locked
	%Crosshair.global_position = (at if at != null else get_viewport_rect().size * 0.5) - %Crosshair.size * 0.5


func set_flashlight(on: bool) -> void:
	%Light.active = on


func set_attack_icon(icon: Texture2D) -> void:
	%Attack.icon = icon


## 换武器键上画下一把，没有别的武器就不显示。
func set_swap(icon: Texture2D, on := true) -> void:
	%Swap.visible = on
	%Swap.icon = icon


## 站在炮台后面时不用跳，收起来。
func set_jump(on: bool) -> void:
	%Jump.visible = on


## 屏幕底部中间那一排格子：急救包、食物、血清。
func set_quick(actions: Array[UiAction]) -> void:
	set_actions(vitals.quick, actions, Vector2(96, 96), 22, 74, TouchButton.Shape.SLOT)


## 攻击键上方的附加按钮，例如“开车”。
func set_extra(actions: Array[UiAction]) -> void:
	set_actions(%Extra, actions, Vector2(120, 120), 22, 54, TouchButton.Shape.ROUND)


func attack_button() -> TouchButton:
	return %Attack


func interact_button() -> TouchButton:
	return %Interact


func swap_button() -> TouchButton:
	return %Swap


func jump_button() -> TouchButton:
	return %Jump


func light_button() -> TouchButton:
	return %Light


func _on_changed(field: StringName) -> void:
	super(field)
	match field:
		&"car_angle":
			%Compass.home = data.car_angle
		&"bearings":
			%Compass.bearings = data.bearings
		&"heading":
			%Compass.heading = data.heading
		&"car_distance":
			%Compass.show_home = data.car_distance >= 0
