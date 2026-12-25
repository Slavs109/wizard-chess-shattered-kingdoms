class_name BattleEffects
extends Node3D
## Shattering, rubble, magic and dust. Everything is pooled or frees itself; nothing here affects rules.
const MAX_RUBBLE = 48
static var dot: GradientTexture2D
static var broken: Dictionary = {}
var chunks: Array = []
var rubble: Array = []
var quality = 1
var reduced = false

func _init():
	if dot == null:
		dot = GradientTexture2D.new()
		dot.width = 64
		dot.height = 64
		dot.fill = GradientTexture2D.FILL_RADIAL
		dot.fill_from = Vector2(0.5, 0.5)
		dot.fill_to = Vector2(1.0, 0.5)
		dot.gradient = Gradient.new()
		dot.gradient.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
		dot.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.55), Color(1, 1, 1, 0)])

static func soft(color: Color, add := true) -> StandardMaterial3D:
	var m = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if add else BaseMaterial3D.BLEND_MODE_MIX
	m.albedo_texture = dot
	m.albedo_color = color
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.no_depth_test = false
	return m

func burst(at: Vector3, color: Color, count: int, o: Dictionary = {}) -> CPUParticles3D:
	var p = CPUParticles3D.new()
	var q = QuadMesh.new()
	q.size = Vector2.ONE * o.get("size", 0.12)
	q.material = soft(color, o.get("add", true))
	p.mesh = q
	p.amount = maxi(2, int(count * [0.45, 0.8, 1.0][quality]))
	p.lifetime = o.get("life", 0.7)
	p.one_shot = not o.get("loop", false)
	p.explosiveness = 0.0 if o.get("loop", false) else o.get("snap", 0.95)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = o.get("radius", 0.12)
	p.direction = o.get("dir", Vector3.UP)
	p.spread = o.get("spread", 180.0)
	p.initial_velocity_min = o.get("speed", 2.0) * 0.35
	p.initial_velocity_max = o.get("speed", 2.0)
	p.gravity = Vector3(0, o.get("gravity", -4.0), 0)
	p.damping_min = o.get("damp", 0.5)
	p.damping_max = o.get("damp", 0.5) * 2.0
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.4
	var c = Curve.new()
	c.add_point(Vector2(0, 0.6 if o.get("grow", false) else 1.0))
	c.add_point(Vector2(1, 1.8 if o.get("grow", false) else 0.0))
	c.max_value = 2.0
	p.scale_amount_curve = c
	var g = Gradient.new()
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	p.color_ramp = g
	p.emitting = false
	p.position = at
	add_child(p)
	p.emitting = true
	if p.one_shot:
		get_tree().create_timer(p.lifetime * 2.0 + 0.2).timeout.connect(func(): if is_instance_valid(p): p.queue_free())
	return p

func dust(at: Vector3, power := 1.0):
	burst(at + Vector3(0, 0.1, 0), Color(0.62, 0.57, 0.50, 0.42), int(16 * power), {"size": 0.55, "speed": 1.6 * power, "life": 1.1, "gravity": 0.25, "damp": 1.6, "radius": 0.25, "add": false, "grow": true, "spread": 80.0})

func sparks(at: Vector3, color: Color, power := 1.0):
	burst(at, color.lerp(Color.WHITE, 0.35), int(22 * power), {"size": 0.055, "speed": 4.2 * power, "life": 0.45, "gravity": -7.0, "radius": 0.05})

func glow(at: Vector3, color: Color, size: float, time := 0.35):
	var m = MeshInstance3D.new()
	var q = QuadMesh.new()
	q.size = Vector2.ONE * size
	var mat = soft(color)
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	q.material = mat
	m.mesh = q
	add_child(m)
	m.position = at
	var t = create_tween()
	t.tween_property(mat, "albedo_color:a", 0.0, time).from(0.75 if reduced else 1.0)
	t.parallel().tween_property(m, "scale", Vector3.ONE * 1.5, time).from(Vector3.ONE * 0.5)
	t.tween_callback(m.queue_free)

## Flat ring that races outward over the board.
func ring(at: Vector3, color: Color, radius: float, time := 0.5):
	var m = MeshInstance3D.new()
	var q = TorusMesh.new()
	q.inner_radius = 0.86
	q.outer_radius = 1.0
	q.rings = 40
	q.ring_segments = 6
	var mat = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = color
	q.material = mat
	m.mesh = q
	add_child(m)
	m.position = at + Vector3(0, 0.06, 0)
	m.scale = Vector3(0.1, 0.15, 0.1)
	var t = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	t.tween_property(m, "scale", Vector3(radius, 0.12, radius), time)
	t.parallel().tween_property(mat, "albedo_color:a", 0.0, time)
	t.tween_callback(m.queue_free)

func pillar(at: Vector3, color: Color, height := 3.2, time := 0.8, width := 0.42):
	var m = MeshInstance3D.new()
	var c = CylinderMesh.new()
	c.top_radius = width
	c.bottom_radius = width
	c.height = height
	c.cap_top = false
	c.cap_bottom = false
	var g = GradientTexture2D.new()
	g.fill_from = Vector2(0, 0)
	g.fill_to = Vector2(0, 1)
	g.gradient = Gradient.new()
	g.gradient.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.9)])
	var mat = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_texture = g
	mat.albedo_color = color
	c.material = mat
	m.mesh = c
	add_child(m)
	m.position = at + Vector3(0, height / 2.0, 0)
	var t = create_tween()
	t.tween_property(m, "scale", Vector3(1, 1, 1), time * 0.25).from(Vector3(0.1, 1, 0.1))
	t.tween_property(mat, "albedo_color:a", 0.0, time * 0.75)
	t.tween_callback(m.queue_free)
	burst(at + Vector3(0, 0.3, 0), color, 26, {"size": 0.09, "speed": 2.4, "gravity": 1.5, "life": 0.9, "radius": width, "spread": 25.0})

## A bolt with a trail. Await it: it returns on impact.
func bolt(from: Vector3, to: Vector3, color: Color, time := 0.3):
	var n = Node3D.new()
	add_child(n)
	n.global_position = from
	var core = MeshInstance3D.new()
	var q = QuadMesh.new()
	q.size = Vector2.ONE * 0.62
	var mat = soft(color.lerp(Color.WHITE, 0.4))
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	q.material = mat
	core.mesh = q
	n.add_child(core)
	var trail = burst(Vector3.ZERO, color, 34, {"size": 0.24, "speed": 0.4, "life": 0.4, "gravity": 0.0, "loop": true, "radius": 0.06})
	trail.reparent(n, false)
	trail.position = Vector3.ZERO
	trail.local_coords = false
	var arc = 0.35
	var t = create_tween()
	t.tween_method(func(k): n.global_position = from.lerp(to, k) + Vector3(0, sin(k * PI) * arc, 0), 0.0, 1.0, time)
	await t.finished
	core.queue_free()
	trail.emitting = false
	get_tree().create_timer(0.8).timeout.connect(func(): if is_instance_valid(n): n.queue_free())
	glow(to, color, 1.7)
	ring(Vector3(to.x, 0, to.z), color, 0.9, 0.4)
	sparks(to, color, 1.3)

func shatter(a: PieceActor, push: Vector3, power := 1.0):
	var id = "%s_%s" % [a.army, a.cls]
	if not broken.has(id):
		broken[id] = load("res://assets/models/characters/%s_broken.glb" % id)
	var n: Node3D = broken[id].instantiate()
	var mat = StatueLook.stone(a.army, a.look)
	mat.set_shader_parameter("crack", 0.8)
	var t = create_tween()
	t.tween_method(func(v): mat.set_shader_parameter("crack", v), 0.9, 0.0, 1.4)
	add_child(n)
	n.global_transform = Transform3D(a.global_transform.basis, a.global_position)
	var kept = 0
	for m in n.find_children("*", "MeshInstance3D", true, false):
		m.material_override = mat
		var xf: Transform3D = m.global_transform
		n.remove_child(m) if m.get_parent() == n else m.get_parent().remove_child(m)
		add_child(m)
		m.global_transform = xf.scaled_local(Vector3.ONE * a.scale_up)
		var size = m.get_aabb().size.length() * a.scale_up
		var away = m.global_position - a.global_position
		var v = Vector3(away.x, 0, away.z) * randf_range(2.0, 4.5) + push * randf_range(0.5, 1.7) * power + Vector3(0, randf_range(0.6, 2.6) + away.y * 0.7, 0)
		chunks.append({"n": m, "v": v, "w": Vector3(randf_range(-7, 7), randf_range(-7, 7), randf_range(-7, 7)), "r": maxf(0.03, size * 0.20), "age": 0.0, "stay": kept < 5 and size > 0.12 and size < 0.62, "still": 0.0})
		if chunks[-1].stay:
			kept += 1
	n.queue_free()
	dust(a.global_position, 1.5)
	burst(a.global_position + Vector3(0, a.height() * 0.5, 0), Color(0.85, 0.82, 0.76, 0.9) if a.army == "legion" else Color(0.32, 0.30, 0.38, 0.9), 40, {"size": 0.06, "speed": 4.0, "life": 0.9, "gravity": -9.0, "radius": 0.3, "add": false})
	burst(a.global_position + Vector3(0, a.height() * 0.6, 0), a.look.glow, 24, {"size": 0.16, "speed": 1.2, "life": 1.3, "gravity": 1.6, "radius": 0.25})

func _process(dt):
	var i = chunks.size() - 1
	while i >= 0:
		var c = chunks[i]
		var n: MeshInstance3D = c.n
		c.age += dt
		c.v.y -= 11.0 * dt
		n.global_position += c.v * dt
		if c.w.length() > 0.05:
			n.global_rotate(c.w.normalized(), c.w.length() * dt)
		var floor_y = 0.0 if maxf(absf(n.global_position.x), absf(n.global_position.z)) < 4.6 else -0.35
		if n.global_position.y < floor_y + c.r and c.v.y < 0.0:
			n.global_position.y = floor_y + c.r
			c.v = Vector3(c.v.x * 0.55, -c.v.y * 0.28 if c.v.y < -0.8 else 0.0, c.v.z * 0.55)
			c.w *= 0.45
		if c.age > 1.6:
			if c.stay:
				rubble.append(n)
				# resting pieces shrink a little so they never hide a living statue
				var t = create_tween()
				t.tween_property(n, "scale", n.scale * 0.62, 0.5)
				t.parallel().tween_property(n, "global_position:y", floor_y + c.r * 0.35, 0.5)
				while rubble.size() > MAX_RUBBLE * (quality + 1) / 3:
					var old = rubble.pop_front()
					if is_instance_valid(old):
						old.queue_free()
			else:
				var t = create_tween()
				t.tween_property(n, "scale", Vector3.ONE * 0.01, 0.35)
				t.tween_callback(n.queue_free)
			chunks.remove_at(i)
		i -= 1

func clear():
	for c in chunks:
		c.n.queue_free()
	for r in rubble:
		if is_instance_valid(r):
			r.queue_free()
	chunks.clear()
	rubble.clear()
