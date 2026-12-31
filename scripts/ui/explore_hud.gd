class_name ExploreHUD
extends HudBase
## 下车搜刮和打架时的界面。准星、拾取按钮指着什么，由 3D 那边算好告诉它。

signal move_changed(direction: Vector2)
## 攻击键按下和松开。
signal attack_changed(on: bool)
## 浮动按钮按下和松开。拾取这类按一下就行的，只管 on 为真的那次。
signal interact_changed(on: bool)
signal flashlight_toggled(on: bool)
## 站在炮台后面时，换下一座。
signal swap_pressed
## 点了底部第几格。
signal slot_pressed(index: int)
signal jump_pressed
## 点了哪个技能。还没好也会发，由外面说为什么不能用。
signal skill_pressed(id: String)

@onready var stick: StickArea = %Stick
## 屏幕底部中间那排快捷格。
@onready var bar: Hotbar = %Bar
## 围在攻击键左上方的三个技能键，学会一个才出现一个。
@onready var _skills: Dictionary[String, SkillKey] = {"dash": %Dash, "stomp": %Stomp, "brace": %Brace}


func _ready() -> void:
	super()
	stick.moved.connect(move_changed.emit)
	%Attack.held_changed.connect(attack_changed.emit)
	%Interact.held_changed.connect(interact_changed.emit)
	%Swap.pressed.connect(swap_pressed.emit)
	%Jump.pressed.connect(jump_pressed.emit)
	bar.slot_pressed.connect(slot_pressed.emit)
	for id in _skills:
		_skills[id].pressed.connect(skill_pressed.emit.bind(id))
	%Light.pressed.connect(func() -> void:
		set_flashlight(not %Light.active)
		flashlight_toggled.emit(%Light.active))
	set_interact("")


## 靠近能拾取的东西时调用，例如“拾取 罐头”。空文字就隐藏。
## progress 是按住拆到几成，0 时不显示进度。hold 是要按住才行的，右边写“按住”。icon 是换工具时那件工具的图标。
func set_interact(text: String, progress := 0.0, hold := false, icon: Texture2D = null) -> void:
	%Interact.icon = icon
	%Interact.icon_size = 48 if icon == null else 68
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


## 站在炮台后面：跳换成“换炮台”。
func set_gunning(on: bool) -> void:
	%Jump.visible = not on
	%Swap.visible = on


## 排在快捷格右边的“背包”。
func set_bag(action: UiAction) -> void:
	set_actions(bar.tail, [action], bar.cell_size(), 22, 62, TouchButton.Shape.ROUND)


## 攻击键上方的附加按钮，例如“开车”。
func set_extra(actions: Array[UiAction]) -> void:
	set_actions(%Extra, actions, Vector2(120, 120), 22, 54, TouchButton.Shape.ROUND)


## 学会了的技能，没在里面的键就不出现。空的是全收起来，例如站在炮台后面。
func set_skills(list: Array[UiSkill]) -> void:
	for id in _skills:
		var at := list.find_custom(func(skill: UiSkill) -> bool: return skill.id == id)
		_skills[id].visible = at >= 0
		if at >= 0:
			_skills[id].show_skill(list[at])


## 拾取键按左上角算位置，字长了往右边长。
func _key_groups() -> Array[KeyGroup]:
	return [KeyGroup.make("bar", "快捷栏", [bar], Vector2(0.5, 1.0)), KeyGroup.make("interact", "拾取", [$Prompt], Vector2.ZERO),
		KeyGroup.make("attack", "攻击", [%Attack]), KeyGroup.make("jump", "跳", [%Jump, %Swap]), KeyGroup.make("extra", "开车", [%Extra], Vector2.ONE),
		KeyGroup.make("dash", "急闪", [%Dash]), KeyGroup.make("stomp", "震开", [%Stomp]), KeyGroup.make("brace", "硬撑", [%Brace])]


func attack_button() -> TouchButton:
	return %Attack


func interact_button() -> TouchButton:
	return %Interact


func swap_button() -> TouchButton:
	return %Swap


func jump_button() -> TouchButton:
	return %Jump


## 没有这个技能返回 null。
func skill_button(id: String) -> SkillKey:
	return _skills.get(id)


func light_button() -> TouchButton:
	return %Light


func _on_changed(field: StringName) -> void:
	super(field)
	match field:
		&"weapon_icon":
			%Attack.icon = data.weapon_icon
			# 单色的斧子图标自己就撑满了，武器的照片四周有空，放大些。
			%Attack.icon_size = 130 if data.weapon_icon == null else 184
		&"weapon_note":
			%Attack.badge = data.weapon_note
		&"car_angle":
			%Compass.home = data.car_angle
		&"bearings":
			%Compass.bearings = data.bearings
		&"heading":
			%Compass.heading = data.heading
		&"car_distance":
			%Compass.show_home = data.car_distance >= 0
