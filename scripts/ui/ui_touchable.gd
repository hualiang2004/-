@tool
class_name UiTouchable
extends PanelContainer
## 会接手指的控件。只有这类控件挡手指，其余容器一律放行，3D 画面照样能点能拖。
## 不用 Godot 自带的 Button，它只认第一根手指，边走边按会失灵。
## 直接挂这个脚本的面板只负责挡住手指，免得点到面板空白处误转镜头。


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## 手指按在上面。之后这根手指移动、松开都会继续通知这个控件，哪怕已经滑出去。
func touch_began(_finger: int, _at: Vector2) -> void:
	pass


func touch_moved(_finger: int, _at: Vector2, _relative: Vector2) -> void:
	pass


## 手指挪动以后还要不要它。不要了就让出来，这根手指接着归 3D 场景，比如转视角。
func wants(_finger: int) -> bool:
	return true


## cancelled 表示不是玩家自己松手，例如切换了画面。
func touch_ended(_finger: int, _cancelled: bool) -> void:
	pass
