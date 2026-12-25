class_name PolyCorners
extends Control
## 暗角：只在屏幕四边画一圈渐变的三角形，中间不画，比整屏跑一遍着色器省得多。

const _STEPS := 32

var strength := 0.3


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var half := size * 0.5
	var clear := Color(0.05, 0.02, 0.08, 0.0)
	var dark := Color(clear, strength)
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	var corners := PackedInt32Array()
	for i in _STEPS:
		var ways: Array[Vector2] = [Vector2.from_angle(TAU * i / _STEPS), Vector2.from_angle(TAU * (i + 1) / _STEPS)]
		var ring := PackedVector2Array()
		for way in ways:
			ring.append(half + way * half * 0.86)
		for way: Vector2 in [ways[1], ways[0]]:
			ring.append(half + way * half * 1.46)
		points.append_array(ring)
		colors.append_array([clear, clear, dark, dark])
		corners.append_array([i * 4, i * 4 + 1, i * 4 + 2, i * 4, i * 4 + 2, i * 4 + 3])
	# 一次画完，不然每一格都算一次绘制。
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), corners, points, colors)
