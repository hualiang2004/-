extends SceneTree
## 把近处用的树渲染成远处用的画片。换了树的模型以后重新运行，需要能画图的环境：
## godot --path . --script res://tools/render_far_trees.gd

const _TALL := 512


func _initialize() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(_TALL / 2, _TALL)
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var surround := WorldEnvironment.new()
	surround.environment = Environment.new()
	surround.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	surround.environment.ambient_light_color = Color.WHITE
	surround.environment.ambient_light_energy = 0.72
	viewport.add_child(surround)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 30, 0)
	sun.light_energy = 0.55
	viewport.add_child(sun)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	viewport.add_child(camera)
	var sheet := Image.create(_TALL / 2 * Landscape.FAR_TREES.size(), _TALL, false, Image.FORMAT_RGBA8)
	for i in Landscape.FAR_TREES.size():
		var tree := Shapes.add_mesh(null, Sculpts.mesh(Landscape.FAR_TREES[i]))
		viewport.add_child(tree)
		var tall := tree.mesh.get_aabb().end.y
		camera.size = tall * Landscape.FAR_MARGIN
		camera.position = Vector3(0, camera.size * 0.5, 30)
		for frame in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		var image := viewport.get_texture().get_image()
		image.convert(Image.FORMAT_RGBA8)
		sheet.blit_rect(image, Rect2i(0, 0, _TALL / 2, _TALL), Vector2i(i * _TALL / 2, 0))
		tree.free()
	sheet.fix_alpha_edges()
	sheet.save_png("res://assets/paint/far_trees.png")
	quit()
