class_name MeshBuffer
extends RefCounted
## 合成网格时攒顶点的地方，只给 Shapes 和 Sculpts 用。
##
## 顶点里除了位置、法线和颜色，还带着手绘材质要的东西：
## UV 是这一面上的位置（米，x 顺着木纹），UV2 是面中心到两边的距离，
## CUSTOM0 是 [环境遮蔽, 棱边, 随机数, 材质种类]。

var points := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var marks := PackedVector2Array()
var rims := PackedVector2Array()
var paint := PackedByteArray()
var indices := PackedInt32Array()

var _pose := Transform3D.IDENTITY
var _color := Color.WHITE
var _kind := 0
var _seed := 0
var _low := 0.0
var _high := 1.0
var _shaded := false


## 开始画下一个部分，后面的三角形都用这个姿势和颜色。
func begin(pose: Transform3D, color: Color, kind: int, low: float, high: float, shaded: bool) -> void:
	_pose = pose
	_color = color
	_kind = kind
	_low = low
	_high = maxf(high, low + 0.01)
	_shaded = shaded
	_seed = absi(hash(pose.origin.snappedf(0.001)) ^ hash(color)) % 256


func quad(at: Array, slopes: Array, uvs: Array, rim: Vector2, edge: float) -> void:
	if (at[1] - at[0]).cross(at[2] - at[0]).length_squared() < 1e-14:
		triangle([at[0], at[2], at[3]], [slopes[0], slopes[2], slopes[3]], [uvs[0], uvs[2], uvs[3]], rim, edge)
		return
	if (at[2] - at[0]).cross(at[3] - at[0]).length_squared() < 1e-14:
		triangle([at[0], at[1], at[2]], [slopes[0], slopes[1], slopes[2]], [uvs[0], uvs[1], uvs[2]], rim, edge)
		return
	var first := points.size()
	for i in 4:
		_vertex(at[i], slopes[i], uvs[i], rim, edge)
	# 自动把正面转到法线那一侧，生成形状时不用操心顶点顺序。
	if (at[1] - at[0]).cross(at[2] - at[0]).dot(slopes[0] + slopes[1] + slopes[2]) > 0.0:
		indices.append_array([first, first + 2, first + 1, first, first + 3, first + 2])
	else:
		indices.append_array([first, first + 1, first + 2, first, first + 2, first + 3])


func triangle(at: Array, slopes: Array, uvs: Array, rim: Vector2, edge: float) -> void:
	var cross: Vector3 = (at[1] - at[0]).cross(at[2] - at[0])
	if cross.length_squared() < 1e-14:
		return
	var first := points.size()
	for i in 3:
		_vertex(at[i], slopes[i], uvs[i], rim, edge)
	if cross.dot(slopes[0] + slopes[1] + slopes[2]) > 0.0:
		indices.append_array([first, first + 2, first + 1])
	else:
		indices.append_array([first, first + 1, first + 2])


func commit(mesh: ArrayMesh, material: Material) -> void:
	if points.is_empty():
		return
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays())
	mesh.surface_set_material(mesh.get_surface_count() - 1, material)


func arrays() -> Array:
	var result := []
	result.resize(Mesh.ARRAY_MAX)
	result[Mesh.ARRAY_VERTEX] = points
	result[Mesh.ARRAY_NORMAL] = normals
	result[Mesh.ARRAY_COLOR] = colors
	result[Mesh.ARRAY_TEX_UV] = marks
	result[Mesh.ARRAY_TEX_UV2] = rims
	result[Mesh.ARRAY_CUSTOM0] = paint
	result[Mesh.ARRAY_INDEX] = indices
	return result


func _vertex(at: Vector3, slope: Vector3, uv: Vector2, rim: Vector2, edge: float) -> void:
	var place := _pose * at
	var facing := (_pose.basis * slope).normalized()
	var open := 1.0
	if _shaded:
		open = lerpf(0.45, 1.0, smoothstep(0.0, 0.5, (place.y - _low) / (_high - _low)))
	# 朝下的面背光。
	open *= 1.0 - 0.45 * maxf(0.0, -facing.y)
	points.append(place)
	normals.append(facing)
	colors.append(_color)
	marks.append(uv)
	rims.append(rim)
	paint.append(roundi(open * 255.0))
	paint.append(roundi(edge * 255.0))
	paint.append(_seed)
	paint.append(_kind * 16 + 8)
