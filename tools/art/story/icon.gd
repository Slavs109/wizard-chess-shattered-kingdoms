extends Node
## App icon: the king's bust. OUT=folder
func _ready():
	var v = SubViewport.new()
	v.size = Vector2i(1024, 1024)
	v.transparent_bg = true
	v.own_world_3d = true
	v.msaa_3d = Viewport.MSAA_4X
	v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(v)
	var e = WorldEnvironment.new()
	e.environment = Environment.new()
	e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.environment.ambient_light_color = Color(0.55, 0.55, 0.7)
	e.environment.ambient_light_energy = 0.8
	e.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	v.add_child(e)
	for l in [[Vector3(-35, -40, 0), Color(1, 0.9, 0.72), 2.0], [Vector3(-20, 140, 0), Color(0.4, 0.65, 1.0), 2.6]]:
		var s = DirectionalLight3D.new()
		s.rotation_degrees = l[0]
		s.light_color = l[1]
		s.light_energy = l[2]
		v.add_child(s)
	var a = PieceActor.new()
	v.add_child(a)
	a.setup(6, 1)
	a.rotation.y = 0.32
	a.player.seek(0.5, true)
	a.player.pause()
	var c = Camera3D.new()
	v.add_child(c)
	c.fov = 24
	c.look_at_from_position(Vector3(0, 1.42, 2.25), Vector3(0.0, 1.30, 0))
	for i in 5:
		await get_tree().process_frame
	v.get_texture().get_image().save_png(OS.get_environment("OUT") + "/king.png")
	get_tree().quit()
