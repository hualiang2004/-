class_name UIStateManager
extends Node
## 界面现在是哪种模式的唯一来源。切换时控制各个 HUD 的显隐，并用信号告诉 3D 那边换镜头、换操作权限。
## 不认识任何 3D 节点。

## 镜头和控制器听这个：previous、current 都是 Mode。
signal mode_changed(previous: Mode, current: Mode)
## 现在允许哪些操作，是 Permission 的组合。
signal permissions_changed(permissions: int)

enum Mode { CRUISE, EXPLORE, BUILD, MODAL_POPUP }
enum Permission { MOVE = 1, LOOK = 2, COMBAT = 4, DRIVE = 8, PLACE = 16 }

const PERMISSIONS: Dictionary[Mode, int] = {
	Mode.CRUISE: Permission.DRIVE | Permission.LOOK,
	Mode.EXPLORE: Permission.MOVE | Permission.LOOK | Permission.COMBAT,
	Mode.BUILD: Permission.MOVE | Permission.LOOK | Permission.PLACE,
	Mode.MODAL_POPUP: 0,
}

var mode := Mode.CRUISE
## 弹窗下面垫着的是哪个模式，关掉弹窗就回到它。
var base_mode := Mode.CRUISE

var _huds: Dictionary[Mode, Control] = {}


## 登记某个模式对应的 HUD 根节点。
func register(hud_mode: Mode, root: Control) -> void:
	_huds[hud_mode] = root
	root.visible = hud_mode == base_mode


## 切换模式。弹窗开着时切到别的模式，只换掉垫在下面的那个，弹窗关掉后才生效。
func switch_mode(new_mode: Mode) -> void:
	if new_mode == Mode.MODAL_POPUP:
		_set_mode(new_mode)
		return
	base_mode = new_mode
	for key in _huds:
		_huds[key].visible = key == base_mode
	if mode != Mode.MODAL_POPUP:
		_set_mode(new_mode)


## 弹窗关掉了，回到原来的模式。
func close_modal() -> void:
	if mode == Mode.MODAL_POPUP:
		_set_mode(base_mode)


func can(permission: Permission) -> bool:
	return PERMISSIONS[mode] & permission != 0


func _set_mode(new_mode: Mode) -> void:
	if new_mode == mode:
		return
	var previous := mode
	mode = new_mode
	mode_changed.emit(previous, mode)
	if PERMISSIONS[previous] != PERMISSIONS[mode]:
		permissions_changed.emit(PERMISSIONS[mode])
