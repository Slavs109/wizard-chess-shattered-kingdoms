extends SceneTree
## Builds every arena and board and checks budgets, clear zones, materials and the public API.
## Run headless: godot --headless --path . --script tests/arena_test.gd

const ArenaScript := preload("res://scripts/view/arena.gd")
const MAX_TRIANGLES := 90000
const MAX_SURFACES := 25
const MAX_BOARD_TRIANGLES := 14000

var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ", message)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	for id: String in ArenaScript.IDS:
		for quality in 3:
			_arena(id, quality)
	for id: String in ArenaScript.BOARDS:
		_board(id)
	for map in ["map_legion", "map_undead"]:
		var texture := load("res://assets/env/%s.png" % map) as Texture2D
		check(texture != null and texture.get_size() == Vector2(2048, 1152), map + " is 2048x1152")
	await process_frame
	print("arena failures: %d" % failures)
	quit(1 if failures > 0 else 0)

func _arena(id: String, quality: int) -> void:
	var arena := ArenaScript.new()
	root.add_child(arena)
	check(arena.build(id, "marble", quality), "%s q%d builds" % [id, quality])
	check(arena.sun is DirectionalLight3D and arena.sun.shadow_enabled == (quality > 0), id + " sun and shadow setting")
	check(arena.environment != null and arena.environment.sky != null, id + " environment")
	var omnis := arena.find_children("*", "OmniLight3D", true, false)
	check(omnis.size() <= 3, id + " has at most 3 omni lights")
	for light: OmniLight3D in omnis:
		check(not light.shadow_enabled, id + " omni lights cast no shadow")
	var particles := arena.find_children("*", "CPUParticles3D", true, false).size()
	check(particles == 0 if quality == 0 else particles > 0, "%s q%d particles: %d" % [id, quality, particles])
	arena.set_accent(Color.RED)
	arena.tick(0.1)
	var triangles := 0
	var surfaces := 0
	var shadowed := 0
	for mesh: MeshInstance3D in ArenaScript._meshes(arena._scenery):
		if not mesh.visible:
			continue
		check(mesh.transform.is_equal_approx(Transform3D.IDENTITY), "%s %s is untransformed" % [id, mesh.name])
		for i in mesh.mesh.get_surface_count():
			surfaces += 1
			var material := mesh.get_surface_override_material(i) as ShaderMaterial
			check(material != null and material.shader != null, "%s %s surface %d material" % [id, mesh.name, i])
			if material != null and material.shader.resource_path.ends_with("stone.gdshader"):
				for slot in ["albedo_tex", "normal_tex", "orm_tex"]:
					check(material.get_shader_parameter(slot) is Texture2D, "%s %s has %s" % [id, ArenaScript._slot(mesh, i), slot])
			var arrays := mesh.mesh.surface_get_arrays(i)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			triangles += indices.size() / 3
			if mesh.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				shadowed += 1
			check(arrays[Mesh.ARRAY_COLOR] != null, "%s %s baked occlusion" % [id, mesh.name])
			if quality == 0:
				_clear_zone(id, ArenaScript._slot(mesh, i), vertices)
	check(triangles <= MAX_TRIANGLES, "%s triangles %d" % [id, triangles])
	check(surfaces <= MAX_SURFACES, "%s surfaces %d" % [id, surfaces])
	print("%s q%d: %d triangles, %d surfaces, %d of them also in the shadow pass" % [id, quality, triangles, surfaces, shadowed])
	arena.free()

## Nothing above y=0 in the 11x11 play square; low slope outside it until the orbit sphere ends.
func _clear_zone(id: String, slot: String, vertices: PackedVector3Array) -> void:
	if slot.begins_with("leaf"):
		return # leaf.gdshader dissolves foliage near the lens
	var worst := Vector3.ZERO
	for v in vertices:
		var edge := maxf(absf(v.x), absf(v.z))
		if v.length() >= 16.6 or Vector2(v.x, v.z).length() >= 16.9:
			continue
		var limit := 0.001 if edge < 5.5 else 0.9 + 0.5 * (edge - 5.5)
		if v.y > limit and v.y > worst.y:
			worst = v
	check(worst == Vector3.ZERO, "%s %s blocks the camera at %s" % [id, slot, worst])

func _board(id: String) -> void:
	var arena := ArenaScript.new()
	root.add_child(arena)
	check(arena.build("royal", id, 0), id + " board builds")
	var triangles := 0
	var slots := {}
	var top := -INF
	for mesh: MeshInstance3D in ArenaScript._meshes(arena._board):
		for i in mesh.mesh.get_surface_count():
			var slot := ArenaScript._slot(mesh, i)
			slots[slot] = true
			check(ArenaScript.BOARD_MATS[id].has(slot), "%s slot %s has a material" % [id, slot])
			var arrays := mesh.mesh.surface_get_arrays(i)
			triangles += (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
			for v: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
				if maxf(absf(v.x), absf(v.z)) <= 4.0:
					top = maxf(top, v.y)
				else:
					check(v.y < 0.2, "%s frame height %s" % [id, v])
	check(absf(top) < 0.005, "%s playing surface is at y=0, found %f" % [id, top])
	check(slots.has("light") and slots.has("dark"), id + " has separate light and dark surfaces")
	check(triangles <= MAX_BOARD_TRIANGLES, "%s board triangles %d" % [id, triangles])
	print("board %s: %d triangles, %d surfaces" % [id, triangles, slots.size()])
	arena.free()
