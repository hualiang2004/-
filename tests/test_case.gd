extends RefCounted
## 各组测试共用的小工具。

const FRAME := 1.0 / 30.0

## 每组测试用自己的存档，可以同时运行。
var TEST_SAVE := "user://test_save_%d.json" % OS.get_process_id()

var tree: SceneTree
var checks := 0
var failures := 0
## 正在跑哪一项，失败时一起写出来。
var where := ""


func run() -> void:
	pass


func _check(passed: bool, what: String) -> void:
	checks += 1
	if not passed:
		failures += 1
		printerr("失败：", where, what)


## 遮住画面的面积。按 20 像素一格数，准星和摇杆不算遮挡。
func _covered(ui: GameUI) -> float:
	var rects: Array[Rect2] = []
	var walk := func(node: Node, step: Callable) -> void:
		if node is CanvasItem and not node.visible or node.name == "TestBar":
			return
		if (node is PanelContainer or node is StatBar) and not node is StickArea:
			rects.append(node.get_global_rect())
			return
		for child in node.get_children():
			step.call(child, step)
	walk.call(ui, walk)
	var view := ui.get_viewport_rect().size
	var hit := 0
	var total := 0
	for x in range(10, int(view.x), 20):
		for y in range(10, int(view.y), 20):
			total += 1
			hit += int(rects.any(func(rect: Rect2) -> bool: return rect.has_point(Vector2(x, y))))
	return float(hit) / total
