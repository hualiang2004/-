class_name UiTheme
extends RefCounted
## 废土轻量工业风的颜色和底框，全游戏共用。场景里的控件用 scenes/ui/wasteland_theme.tres，数值和这里一致。

const PANEL := Color("1a1d21cc")
const PANEL_SOLID := Color("1a1d21f2")
const BORDER := Color("3d454d")
const SAFE := Color("4ade80")
const WARN := Color("f59e0b")
const DANGER := Color("ef4444")
const TEXT := Color("e5e7eb")
const DIM := Color("9ca3af")
const DARK := Color("1a1d21")
const CORNER := 6


## 半透明底板加一圈细边框。
static func box(color := PANEL, border := BORDER, corner := CORNER, line := 1) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = border
	style.set_border_width_all(line)
	style.set_corner_radius_all(corner)
	return style


## 越少越危险的数值该用什么颜色，ratio 是 0 到 1。
static func level_color(ratio: float) -> Color:
	if ratio < 0.25:
		return DANGER
	return WARN if ratio < 0.5 else SAFE


## 警示灯、紧急按钮一亮一灭，返回 0 到 1。
static func pulse(speed := 5.0) -> float:
	return 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.001 * speed)
