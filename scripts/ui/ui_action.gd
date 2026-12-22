class_name UiAction
extends RefCounted
## 一个由外面决定的附加按钮。三个 HUD 只有固定的那几个键写死在场景里，其余都这样塞进来，
## 加新功能不用改界面脚本。按下后 HUD 发出 action_pressed(id)。

var id := ""
var text := ""
var icon: Texture2D
var glyph := ""
var badge := ""
## 底部快捷栏里的格子，active 是正拿着的那格。
var slot := false
var active := false
var look := TouchButton.Look.NORMAL
var enabled := true
var urgent := false


static func make(action_id: String, title: String, new_look := TouchButton.Look.NORMAL, picture: Texture2D = null) -> UiAction:
	var action := UiAction.new()
	action.id = action_id
	action.text = title
	action.look = new_look
	action.icon = picture
	return action
