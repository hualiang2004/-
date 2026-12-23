class_name ExploreHUD
extends HudBase
## 下车搜刮和打架时的界面。准星、拾取按钮指着什么，由 3D 那边算好告诉它。

signal move_changed(direction: Vector2)
## 攻击键按下和松开。
signal attack_changed(on: bool)
## 浮动按钮按下和松开。拾取这类按一下就行的，只管 on 为真的那次。
signal interact_changed(on: bool)
signal flashlight_toggled(on: bool)
signal bag_pressed

@onready var stick: StickArea = %Stick


func _ready() -> void:
	super()
	stick.moved.connect(move_changed.emit)
	%Attack.held_changed.connect(attack_changed.emit)
	%Interact.held_changed.connect(interact_changed.emit)
	%Bag.pressed.connect(bag_pressed.emit)
	%Light.pressed.connect(func() -> void:
		set_flashlight(not %Light.active)
		flashlight_toggled.emit(%Light.active))
	set_interact("")


## 靠近能拾取的东西时调用，例如“拾取 罐头”。空文字就隐藏。
## progress 是按住拆到几成，0 时不显示进度。
func set_interact(text: String, progress := 0.0) -> void:
	%Interact.text = text
	%Interact.visible = text != ""
	%InteractProgress.visible = text != "" and progress > 0.0
	%InteractProgress.value = progress


## 准星移到屏幕上的哪一点，不给就在正中间。
func set_crosshair(on: bool, locked := false, at: Variant = null) -> void:
	%Crosshair.visible = on
	%Crosshair.locked = locked
	%Crosshair.global_position = (at if at != null else get_viewport_rect().size * 0.5) - %Crosshair.size * 0.5


## 还没有车的时候，不显示油量和车体。
func show_car_bars(on: bool) -> void:
	%StatBars/Fuel.visible = on
	%StatBars/Hull.visible = on


func set_flashlight(on: bool) -> void:
	%Light.active = on


func set_attack_icon(icon: Texture2D) -> void:
	%Attack.icon = icon


func set_bag(badge := "") -> void:
	%Bag.badge = badge


## 屏幕底部中间那一排格子，例如急救包、换武器。
func set_quick(actions: Array[UiAction]) -> void:
	set_actions(%Quick, actions, Vector2(104, 104), 22, 70)


## 浮动按钮旁边的附加按钮，例如“开车”。
func set_extra(actions: Array[UiAction]) -> void:
	set_actions(%Extra, actions, Vector2(210, 84))


func set_top(actions: Array[UiAction]) -> void:
	set_actions(%TopActions, actions, Vector2(108, 108), 21, 46)


func attack_button() -> TouchButton:
	return %Attack


func interact_button() -> TouchButton:
	return %Interact


func bag_button() -> TouchButton:
	return %Bag


func light_button() -> TouchButton:
	return %Light


func _on_changed(field: StringName) -> void:
	super(field)
	match field:
		&"car_angle":
			%ReturnArrow.turn = data.car_angle
			%Compass.home = data.car_angle
		&"bearings":
			%Compass.bearings = data.bearings
		&"heading":
			%Compass.heading = data.heading
		&"car_distance":
			%ReturnPanel.visible = data.car_distance >= 0
			%ReturnText.text = "载具 %d 米" % data.car_distance
			%Compass.show_home = data.car_distance >= 0
