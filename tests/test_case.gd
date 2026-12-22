extends RefCounted
## 各组测试共用的小工具。

const FRAME := 1.0 / 30.0

## 每组测试用自己的存档，可以同时运行。
var TEST_SAVE := "user://test_save_%d.json" % OS.get_process_id()

var tree: SceneTree
var checks := 0
var failures := 0


func run() -> void:
	pass


func _check(passed: bool, what: String) -> void:
	checks += 1
	if not passed:
		failures += 1
		printerr("失败：", what)
