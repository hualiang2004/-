class_name CruiseHUD
extends HudBase
## 巡航和开车时的界面。只显示 UiData，只往外发信号，停车、刹车该做什么由 3D 那边决定。

## 对应规范里的 OnParkingClicked。
signal parking_pressed
signal cabin_pressed
## 油门 gas、刹车 brake 的状态变了。
signal pedal_changed(id: String, on: bool)

enum Pedals {
	HOLD, ## 自己开车：按住才有效
	TOGGLE, ## 自动巡航：点一下加速，再点一下恢复
}

const _POI_GLYPHS: Dictionary[int, String] = {1: "loot", 2: "wreck", 3: "zombie", 4: "place"}
## 危险的东西近到多少米开始闪。
const _POI_ALARM := 60

var pedals := Pedals.TOGGLE:
	set(value):
		if pedals != value:
			pedals = value
			release_pedals()

var _toggled := ""


func _ready() -> void:
	super()
	%Parking.pressed.connect(parking_pressed.emit)
	%Cabin.pressed.connect(cabin_pressed.emit)
	for id: String in ["gas", "brake"]:
		pedal_button(id).held_changed.connect(_on_pedal.bind(id))


func _process(_delta: float) -> void:
	var alarm := data != null and data.poi in [UiData.Poi.WRECK, UiData.Poi.ZOMBIE] and data.poi_distance <= _POI_ALARM
	%PoiRow.modulate.a = 0.45 + 0.55 * UiTheme.pulse(8.0) if alarm else 1.0


## 大按钮上写什么；文字为空就隐藏。
func set_parking(text: String, enabled := true) -> void:
	%Parking.text = text
	%Parking.visible = text != ""
	%Parking.disabled = not enabled


func set_cabin(text: String) -> void:
	%Cabin.text = text
	%Cabin.visible = text != ""


func set_extra(actions: Array[UiAction]) -> void:
	set_actions(%Extra, actions, Vector2(270, 84), 30)


func _key_groups() -> Array[KeyGroup]:
	return [KeyGroup.make("side", "停车", [$Side], Vector2.ONE), KeyGroup.make("gas", "加速", [%Gas, %Speed]), KeyGroup.make("brake", "刹车", [%Brake])]


func pedal_button(id: String) -> TouchButton:
	return %Gas if id == "gas" else %Brake


func is_pedal_on(id: String) -> bool:
	return _toggled == id if pedals == Pedals.TOGGLE else pedal_button(id).is_held()


func release_pedals() -> void:
	_toggled = ""
	for id: String in ["gas", "brake"]:
		pedal_button(id).active = false
		pedal_changed.emit(id, false)


func _on_pedal(on: bool, id: String) -> void:
	if pedals == Pedals.HOLD:
		pedal_changed.emit(id, on)
		return
	if not on:
		return
	var before := _toggled
	_toggled = "" if _toggled == id else id
	for each: String in ["gas", "brake"]:
		pedal_button(each).active = _toggled == each
	if before != "" and before != id:
		pedal_changed.emit(before, false)
	pedal_changed.emit(id, _toggled == id)


func _on_changed(field: StringName) -> void:
	super(field)
	match field:
		&"route_progress":
			%Route.visible = data.route_progress >= 0.0
			%Route.value = data.route_progress
		&"speed":
			%Speed.text = "%d 公里/时" % data.speed
		&"poi", &"poi_name", &"poi_distance":
			%PoiGlyph.glyph = _POI_GLYPHS.get(data.poi, "")
			%PoiGlyph.color = UiTheme.DANGER if data.poi in [UiData.Poi.WRECK, UiData.Poi.ZOMBIE] else UiTheme.TEXT
			%PoiGlyph.visible = data.poi != UiData.Poi.NONE
			%PoiText.text = "%s  %d 米" % [data.poi_name, data.poi_distance] if data.poi != UiData.Poi.NONE else "前方没有动静"
	%RoutePanel.visible = data.route_progress >= 0.0 or data.poi != UiData.Poi.NONE
