class_name Playtest
extends RefCounted
## 现在是不是试玩包。安装包用发布版引擎打，跑得更快，但左上角的 fps 和“测试加料”仍要看得到。
## 靠 export_presets.cfg 里的 custom_features="playtest" 认出来；正式上架时删掉那一项，两样就都没了。


static func is_on() -> bool:
	return OS.has_feature("playtest") or OS.is_debug_build()
