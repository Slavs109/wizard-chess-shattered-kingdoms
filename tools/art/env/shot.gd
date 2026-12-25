extends SceneTree
## Preview renderer. Args after --: arena board quality out_prefix [angles] [portrait|landscape|both]
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var arena: Node3D = load("res://scripts/view/arena.gd").new()
	root.add_child(arena)
	arena.build(a[0], a[1], int(a[2]))
	var cam := Camera3D.new()
	cam.far = 160.0
	root.add_child(cam)
	cam.current = true
	# stand-in pieces only for scale and readability in previews
	if a.size() > 6:
		for i in 32:
			var m := MeshInstance3D.new()
			var c := CylinderMesh.new()
			c.top_radius = 0.16
			c.bottom_radius = 0.30
			c.height = 1.5
			m.mesh = c
			m.material_override = load("res://scripts/view/arena.gd").stone("marble" if i < 16 else "obsidian")
			m.position = Vector3(i % 8 - 3.5, 0.75, (3.5 - (i / 8)) if i < 16 else (-3.5 + (i / 8 - 2)))
			root.add_child(m)
	var views := {"a": [0.0, 32.0, 14.0], "b": [38.0, 48.0, 15.0], "c": [118.0, 27.0, 12.0], "d": [205.0, 60.0, 16.0], "e": [270.0, 25.0, 16.0], "f": [180.0, 25.0, 14.0]}
	var modes := {"landscape": Vector2i(1600, 900), "portrait": Vector2i(1080, 2000)}
	for mode: String in modes:
		if a[5] != "both" and a[5] != mode:
			continue
		var size: Vector2i = modes[mode]
		var view := SubViewport.new()
		root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
		root.size = size
		root.positional_shadow_atlas_size = 2048
		for key in a[4]:
			var v: Array = views[key]
			var d := float(v[2])
			var yaw := deg_to_rad(v[0])
			var pitch := deg_to_rad(v[1])
			cam.fov = 48.0 if mode == "landscape" else 62.0
			cam.position = Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * d
			cam.look_at(Vector3(0, -0.3, 0))
			for i in 4:
				await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg("%s_%s_%s.jpg" % [a[3], mode, key], 0.92)
			print(a[0], " ", mode, " ", key, " draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " prims ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
		view.free()
	quit()
