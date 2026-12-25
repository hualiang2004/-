extends SceneTree
## 把所有图标渲染成一张大图。需要能画图的环境：
## godot --path . --script res://tools/render_icons.gd

const _SCALE := 2


func _initialize() -> void:
	var size := Icons.SIZE * _SCALE
	var viewport := SubViewport.new()
	viewport.size = Vector2i(size, size)
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var environment := Environment.new()
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	# 和游戏里的白天一样：暖太阳，背光面偏蓝紫。
	environment.ambient_light_color = Color(0.66, 0.66, 0.92)
	environment.ambient_light_energy = 0.58
	var surround := WorldEnvironment.new()
	surround.environment = environment
	viewport.add_child(surround)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 28, 0)
	sun.light_color = Color(1.0, 0.93, 0.82)
	viewport.add_child(sun)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	viewport.add_child(camera)

	var sheet := Image.create(Icons.COLUMNS * Icons.SIZE, Icons.rows() * Icons.SIZE, false, Image.FORMAT_RGBA8)
	var order := Icons.order()
	# 图标只有指甲大，落沙会让轮胎、铁件看着像木头，这里不画。
	(Shapes.material("solid") as ShaderMaterial).set_shader_parameter("dust_share", 0.0)
	# 防具贴着身体的面没有做，单独看会透，用深色补上里子。
	var inside := StandardMaterial3D.new()
	inside.cull_mode = BaseMaterial3D.CULL_FRONT
	inside.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	inside.albedo_color = Color(0.07, 0.07, 0.09)
	for i in order.size():
		var gear := order[i].begins_with("armor:")
		var model := ActorModel.gear_mesh(order[i].get_slice(":", 1)) if gear \
			else Shapes.add_mesh(null, Shapes.merge(Icons.parts_of(order[i]), false))
		# 防具本来颜色就深，多给点光才看得清。
		sun.light_energy = 2.3 if gear else 1.45
		if gear:
			model.material_overlay = inside
		viewport.add_child(model)
		var box := model.get_aabb()
		# 部件沿 +Z 伸出，从侧面看；设施正面朝 +X；其余从斜前方看。
		var turn := Basis.from_euler(Vector3(-0.42, 0.62, 0))
		if order[i].begins_with("part:"):
			turn = Basis.from_euler(Vector3(-0.55, 0.95, 0))
		elif order[i].begins_with("facility:"):
			turn = Basis.from_euler(Vector3(-0.40, 1.05, 0))
		elif order[i].begins_with("gem:"):
			turn = Basis.from_euler(Vector3(-0.30, 0.35, 0))
		elif order[i].begins_with("plan:"):
			turn = Basis.from_euler(Vector3(-0.16, PI * 0.5 - 0.30, 0))
		elif gear:
			turn = Basis.from_euler(Vector3(-0.20, PI - 0.55, 0))
		elif order[i].get_slice(":", 0) in ["body", "car", "wagon"]:
			turn = Basis.from_euler(Vector3(-0.32, PI - 0.75, 0))
		var reach := 0.0
		for corner in 8:
			var at := turn.inverse() * (box.get_endpoint(corner) - box.get_center())
			reach = maxf(reach, maxf(absf(at.x), absf(at.y)))
		camera.size = reach * 2.12
		camera.transform = Transform3D(turn, box.get_center() + turn.z * 20.0)
		for frame in 2:
			await process_frame
		await RenderingServer.frame_post_draw
		var image := viewport.get_texture().get_image()
		image.convert(Image.FORMAT_RGBA8)
		image.resize(Icons.SIZE, Icons.SIZE, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(image, Rect2i(0, 0, Icons.SIZE, Icons.SIZE),
			Vector2i(i % Icons.COLUMNS, i / Icons.COLUMNS) * Icons.SIZE)
		model.free()
	sheet = _lift(sheet)
	sheet.save_png(Icons.SHEET)
	FileAccess.open(Icons.DRAWN, FileAccess.WRITE).store_string("\n".join(order) + "\n")
	print("图标 %d 个" % order.size())
	quit()


## 轮胎、平底锅这些黑东西提亮一点，放在深色的格子里才看得见，亮的颜色基本不变。
static func _lift(sheet: Image) -> Image:
	var data := sheet.get_data()
	for at in range(0, data.size(), 4):
		if data[at + 3] == 0:
			continue
		# 按最亮的那个通道决定提多少，三个通道加一样多，鲜艳的颜色才不会发灰。
		var top := maxi(data[at], maxi(data[at + 1], data[at + 2]))
		if top < 110:
			var more := roundi(6.0 * sqrt(top) * pow(1.0 - top / 110.0, 1.5))
			for i in 3:
				data[at + i] += more
	return Image.create_from_data(sheet.get_width(), sheet.get_height(), false, Image.FORMAT_RGBA8, data)
