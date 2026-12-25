extends Node
## Renders each level's `illustration` scene from data/campaign.json. OUT=folder IDS=a,b godot --script tools/art/story/stage.gd
const AT = {"idle": 0.8, "attack": -1.0, "walk": 0.2, "hit": 0.18, "cheer": 0.5, "death": 0.7, "block": 0.3, "cast": 0.7}
var root: Window

func _ready():
	root = get_tree().root
	var out = OS.get_environment("OUT")
	var only = OS.get_environment("IDS")
	var levels = JSON.parse_string(FileAccess.get_file_as_string("res://data/campaign.json")).levels
	root.msaa_3d = Viewport.MSAA_4X
	for l in levels:
		if only != "" and not l.id in only.split(","):
			continue
		var s = l.illustration
		var v = BattleView.new()
		root.add_child(v)
		await get_tree().process_frame
		v.setup(s.arena, "", {}, {"quality": 2})
		var hero = Vector3.ZERO
		for p in s.pieces:
			var a = v.spawn({"square": int(p.square), "kind": UI.CLASS_ID.find(p.class), "color": 1 if p.army == "legion" else -1})
			a.rotation.y += deg_to_rad(float(p.get("yaw", 0)))
			var pose = p.get("pose", "idle")
			var clip = "attack%d" % (1 + int(p.square) % 2) if pose == "attack" else pose
			if not a.player.has_animation(clip):
				clip = "idle"
			a.player.play(clip)
			var t = AT.get(pose, 0.8)
			a.player.seek(a.time_of(clip) if t < 0 else t, true)
			a.player.pause()
			if pose == "attack":
				v.fx.sparks(a.position + (Vector3.FORWARD if a.color > 0 else Vector3.BACK) * 0.8 + Vector3(0, 0.8, 0), a.look.glow, 1.6)
			if pose == "cast":
				v.fx.burst(a.position + Vector3(0, a.height(), 0), a.look.glow, 40, {"size": 0.12, "speed": 1.6, "life": 1.4})
		var c = s.camera
		v.rig.film = true
		# frame the cast, not the board: closer lens, aimed between the script's target and the statues
		var middle = Vector3.ZERO
		for a in v.actors.values():
			middle += a.position + Vector3(0, a.height() * 0.6, 0)
		middle /= maxf(1, v.actors.size())
		var from = Vector3(c.from[0], c.from[1], c.from[2])
		var look = Vector3(c.look[0], c.look[1], c.look[2]).lerp(middle, 0.7)
		var wide = 0.0
		for a in v.actors.values():
			for up in [0.0, a.height()]:
				var p = a.position + Vector3(0, up, 0) - from
				if p.length() > 2.2:
					wide = maxf(wide, p.angle_to(look - from))
		v.rig.cam.keep_aspect = Camera3D.KEEP_HEIGHT
		v.rig.cam.fov = clampf(rad_to_deg(wide) * 1.45, 17, float(c.get("fov", 40)))
		v.rig.cam.look_at_from_position(from, look)
		v.rig.cam.h_offset = 0
		for i in 14:
			await get_tree().process_frame
		root.get_texture().get_image().save_png("%s/%s.png" % [out, l.id])
		print("stage ", l.id)
		v.queue_free()
		await get_tree().process_frame
	get_tree().quit()
