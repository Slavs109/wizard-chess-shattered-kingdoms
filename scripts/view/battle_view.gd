class_name BattleView
extends Node3D
## Turns rule events into a performance. Rules decide everything; this only shows it.
signal idle
const MotionProfile = preload("res://scripts/view/motion_profile.gd")
const MELEE_REACH = {"pawn": 0.98, "knight": 1.12, "rook": 0.98, "king": 0.92}
const HIT_SOUND = {"pawn": "spear_thrust", "knight": "lance_charge", "rook": "hammer", "king": "sword_hit", "bishop": "magic_impact", "queen": "magic_impact"}
const SWING_SOUND = {"pawn": "", "knight": "gallop", "rook": "sword_swing", "king": "sword_swing", "bishop": "staff_cast", "queen": "staff_cast"}
const HAZARD_COLOR = {"falling_masonry": Color(0.85, 0.65, 0.40), "grave_mist": Color(0.35, 0.95, 0.55), "strangling_vines": Color(0.35, 0.80, 0.25), "lava": Color(1.0, 0.36, 0.06), "ancient_rune": Color(0.70, 0.40, 1.0), "black_ice": Color(0.55, 0.85, 1.0), "rubble": Color(0.6, 0.55, 0.5), "spike_trap": Color(0.95, 0.25, 0.25), "sanctuary": Color(1.0, 0.88, 0.45), "mana_well": Color(0.30, 0.60, 1.0)}
const STATUS_COLOR = {"poison": Color(0.4, 0.95, 0.3), "burn": Color(1.0, 0.45, 0.1), "freeze": Color(0.6, 0.9, 1.0), "stun": Color(1.0, 0.9, 0.4), "root": Color(0.4, 0.8, 0.3), "silence": Color(0.7, 0.4, 1.0), "weaken": Color(0.6, 0.6, 0.7)}
var arena: Arena
var rig = CameraRig.new()
var fx = BattleEffects.new()
var actors: Dictionary = {}
var looks = {1: {}, -1: {}}
var spot_root = Node3D.new()
var hazard_root = Node3D.new()
var marks: Dictionary = {}
var busy = false
var skipping = false
var speed = 1.0
var cinematic = true
var filmed: Dictionary = {}
var overlay: Control = null # draws health and icons; told about hits
var quality = 1
var ghost: PieceActor
static var mark_tex: Dictionary = {}

func square_pos(i: int) -> Vector3:
	return Vector3(i % 8 - 3.5, 0, i / 8 - 3.5)

func setup(arena_id: String, board_id: String, chosen: Dictionary, options: Dictionary):
	quality = options.get("quality", 1)
	cinematic = options.get("cinematic", true)
	speed = options.get("speed", 1.0)
	fx.quality = quality
	fx.reduced = options.get("reduced", false)
	rig.reduced = fx.reduced
	arena = Arena.new()
	add_child(arena)
	arena.build(arena_id, board_id if board_id != "" else DEFAULT_BOARD.get(arena_id, "marble"), quality)
	looks[1] = StatueLook.resolve("legion", chosen.get("legion", {}))
	looks[-1] = StatueLook.resolve("undead", chosen.get("undead", {}))
	for n in [rig, fx, spot_root, hazard_root]:
		add_child(n)

const DEFAULT_BOARD = {"royal": "marble", "crypt": "obsidian_gold", "forest": "sandstone", "volcano": "obsidian_gold", "temple": "sandstone", "citadel": "crystal"}

## units: [{square, kind, color, special}]
func populate(units: Array):
	for a in actors.values():
		a.queue_free()
	actors.clear()
	for u in units:
		spawn(u)

func spawn(u: Dictionary) -> PieceActor:
	var a = PieceActor.new()
	add_child(a)
	a.setup(u.kind, u.color, looks[u.color], 1.28 if u.get("special", "") != "" and u.get("boss", false) else (1.08 if u.get("special", "") != "" else 1.0))
	a.square = u.square
	a.position = square_pos(u.square)
	a.speed = speed
	actors[u.square] = a
	return a

func home_yaw(a: PieceActor) -> float:
	return PI if a.color > 0 else 0.0

# ---- square markers ---------------------------------------------------------

static func mark_texture(shape: String) -> Texture2D:
	if mark_tex.has(shape):
		return mark_tex[shape]
	var n = 96
	var img = Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var p = Vector2(x + 0.5, y + 0.5) / n * 2.0 - Vector2.ONE
			var r = p.length()
			var b = maxf(absf(p.x), absf(p.y))
			var a = 0.0
			match shape:
				"dot":
					a = smoothstep(0.34, 0.26, r) * 0.95 + smoothstep(0.52, 0.42, r) * smoothstep(0.38, 0.44, r) * 0.6
				"cross": # four corner brackets: a capture, readable without colour
					a = smoothstep(0.94, 0.90, b) * smoothstep(0.74, 0.78, b) * (1.0 if absf(p.x) > 0.42 and absf(p.y) > 0.42 else 0.0)
				"frame":
					a = smoothstep(0.96, 0.92, b) * smoothstep(0.78, 0.84, b) + smoothstep(1.0, 0.2, b) * 0.22
				"fill":
					a = smoothstep(0.98, 0.90, b) * 0.55
				"star":
					var t = atan2(p.y, p.x)
					a = smoothstep(0.04, 0.0, r - 0.62 - 0.22 * cos(t * 6.0)) * smoothstep(0.42, 0.47, r)
				"ring":
					a = smoothstep(0.90, 0.84, r) * smoothstep(0.68, 0.74, r)
			img.set_pixel(x, y, Color(1, 1, 1, clampf(a, 0, 1)))
	img.generate_mipmaps()
	mark_tex[shape] = ImageTexture.create_from_image(img)
	return mark_tex[shape]

func mark(i: int, shape: String, color: Color, parent: Node3D = spot_root, lift := 0.012, through := false) -> MeshInstance3D:
	var m = MeshInstance3D.new()
	var q = PlaneMesh.new()
	q.size = Vector2(0.97, 0.97)
	var mat = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = mark_texture(shape)
	mat.albedo_color = color
	mat.render_priority = 1
	mat.no_depth_test = through
	q.material = mat
	m.mesh = q
	m.position = square_pos(i) + Vector3(0, lift, 0)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	return m

## m: {selected, moves: [], captures: [], targets: [], last: [from,to], check, hint: [from,to], goal: []}
func show_marks(m: Dictionary):
	for c in spot_root.get_children():
		c.queue_free()
	for i in m.get("last", []):
		mark(i, "fill", Color(0.95, 0.78, 0.35, 0.55), spot_root, 0.008)
	for i in m.get("goal", []):
		mark(i, "star", Color(1.0, 0.85, 0.35, 0.95), spot_root, 0.010)
	if m.get("check", -1) >= 0:
		mark(m.check, "frame", Color(1.0, 0.16, 0.10, 0.95))
	for i in m.get("hint", []):
		mark(i, "frame", Color(0.45, 0.75, 1.0, 0.95))
	if m.get("selected", -1) >= 0:
		mark(m.selected, "frame", Color(1.0, 0.84, 0.40, 1.0))
	for i in m.get("moves", []):
		mark(i, "dot", Color(0.55, 0.95, 0.70, 0.95), spot_root, 0.012, true)
	for i in m.get("captures", []):
		mark(i, "cross", Color(1.0, 0.42, 0.28, 1.0), spot_root, 0.012, true)
	for i in m.get("targets", []):
		mark(i, "ring", Color(0.62, 0.80, 1.0, 1.0), spot_root, 0.012, true)
	for s in actors:
		var a: PieceActor = actors[s]
		var on = s == m.get("selected", -1)
		a.rim(Color(1.0, 0.82, 0.42) if on else Color(1.0, 0.3, 0.2), 0.9 if on or s in m.get("captures", []) else 0.0)

func show_hazards(list: Array):
	for c in hazard_root.get_children():
		c.queue_free()
	for h in list:
		var c: Color = HAZARD_COLOR.get(h.id, Color.WHITE)
		for i in h.squares:
			if h.id == "rubble":
				var n = load("res://assets/models/characters/undead_rook_broken.glb").instantiate()
				var k = 0
				for r in n.find_children("*", "MeshInstance3D", true, false):
					k += 1
					r.material_override = StatueLook.stone("legion", looks[1])
					r.position = Vector3(sin(k * 2.4) * 0.26, 0.10, cos(k * 2.4) * 0.26)
					r.rotation = Vector3(k * 1.3, k * 2.1, k)
					r.scale = Vector3.ONE * 0.8
					r.visible = k <= 8
				n.position = square_pos(i)
				hazard_root.add_child(n)
				continue
			var strong = h.get("next", -1) in [0, 1]
			mark(i, "fill", Color(c, 0.95 if strong else 0.7), hazard_root, 0.005)
			mark(i, "star" if h.id in ["ancient_rune", "sanctuary", "mana_well"] else "frame", Color(c, 0.9), hazard_root, 0.007)
			if quality > 0:
				var p = fx.burst(Vector3.ZERO, c, 9, {"size": 0.34 if h.id == "grave_mist" else 0.10, "speed": 0.45, "life": 1.8, "gravity": 0.35, "radius": 0.38, "loop": true, "spread": 25.0, "add": h.id != "falling_masonry"})
				if p:
					p.reparent(hazard_root, false)
					p.position = square_pos(i) + Vector3(0, 0.05, 0)

# ---- performance ------------------------------------------------------------

func wait(t: float):
	if t > 0.0:
		await get_tree().create_timer(t / speed, true, false, false).timeout

func skip():
	if busy and not skipping:
		skipping = true
		Engine.time_scale = 30.0

func perform(events: Array):
	busy = true
	filmed_now = false
	for k in events.size():
		var e: Dictionary = events[k]
		if speed >= 4.0:
			instant(e)
			continue
		match e.t:
			"attack": await do_attack(e, events.slice(k + 1))
			"move": await do_move(e)
			"castle": await do_move({"from": e.from, "to": e.to})
			"death": await do_death(e)
			"promote": await do_promote(e)
			"ability": await do_ability(e)
			"damage", "block", "heal", "status", "shield": await do_effect(e)
			"summon": await do_summon(e)
			"push": await do_push(e)
			"hazard", "hazard_end": await do_hazard(e)
			"mana":
				if overlay:
					overlay.mana_changed(e.color, e.amount)
	if rig.film:
		cut_back()
		await wait(0.35)
	settle()
	Engine.time_scale = 1.0
	skipping = false
	busy = false
	idle.emit()

func instant(e: Dictionary):
	match e.t:
		"move", "castle", "push":
			if actors.has(e.from):
				rekey(e.from, e.to)
		"death":
			var a = actors.get(e.at)
			if a:
				Sound.cue_at("stone_shatter", a.position)
				fx.shatter(a, Vector3.ZERO)
				actors.erase(e.at)
				a.queue_free()
		"promote", "summon":
			if actors.has(e.at):
				actors[e.at].queue_free()
				actors.erase(e.at)
			spawn({"square": e.at, "kind": e.kind, "color": e.get("color", turn_color), "special": e.get("special", "")})
		"attack", "ability":
			pass
		_:
			if overlay:
				overlay.event(e)

var turn_color = 1
var filmed_now = false

func rekey(f: int, t: int):
	var a = actors[f]
	actors.erase(f)
	actors[t] = a
	a.square = t
	a.position = square_pos(t)

## Everyone back to their square, facing the enemy. Guards against any drift in the choreography.
func settle():
	for s in actors:
		var a: PieceActor = actors[s]
		a.position = square_pos(s)
		a.rotation.y = home_yaw(a)
		a.visible = true
		if not a.player.current_animation in ["idle"]:
			a.idle()

func start_turn(a: PieceActor, yaw: float, time := 0.16) -> Tween:
	var from = a.rotation.y
	var to = from + wrapf(yaw - from, -PI, PI)
	if absf(to - from) < 0.05:
		return null
	var t = a.create_tween().set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	t.tween_property(a, "rotation:y", to, time / speed)
	return t

func turn(a: PieceActor, yaw: float, time := 0.16):
	var t = start_turn(a, yaw, time)
	if t:
		await t.finished

func travel(a: PieceActor, to: Vector3, run := false):
	var from = a.position
	var d = from.distance_to(to)
	if d < 0.06:
		return
	await turn(a, atan2(to.x - from.x, to.z - from.z), 0.13)
	var hop = a.cls == "knight"
	var time = MotionProfile.travel_duration(d, hop, run, speed)
	a.player.play("walk", 0.1, clampf(d / time / float(a.info.walk.speed), 0.8, 2.4))
	var t = create_tween()
	var reduced = fx.reduced
	t.tween_method(func(k): a.position = MotionProfile.travel_position(from, to, k, hop, reduced), 0.0, 1.0, time)
	footsteps(a, time)
	await t.finished
	# Explicitly plant the model before playing landing audio or effects.
	a.position = to
	if hop:
		fx.dust(to, 0.9)
		rig.kick(0.25)
		Sound.cue_at("step_heavy", to)

func footsteps(a: PieceActor, time: float):
	var key = "gallop" if a.cls == "knight" else ("step_heavy" if a.cls == "rook" else "step")
	var n = maxi(1, int(time / (0.5 if a.cls == "knight" else 0.24)))
	var t = a.create_tween()
	for i in n:
		t.tween_callback(footfall.bind(a, key))
		t.tween_interval(time / n)

func footfall(a: PieceActor, key: String):
	Sound.cue_at(key, a.position, 0.55)
	if a.cls == "rook":
		fx.dust(a.position, 0.35)

## Close-up with a clear line of sight: statues right in front of the lens step out of the picture.
func film_duel(a: Vector3, b: Vector3, tall: float, stars: Array):
	var eye = rig.close_up(a, b, tall)
	var mid = (a + b) / 2.0
	for q in actors.values():
		var p: Vector3 = q.position
		var near = Geometry3D.get_closest_point_to_segment(p, Vector3(eye.x, 0, eye.z), mid)
		q.visible = q in stars or near.distance_to(p) > 0.62 or p.distance_to(mid) < 0.75

func do_move(e: Dictionary):
	var a: PieceActor = actors.get(e.from)
	if a == null:
		return
	actors.erase(e.from)
	actors[e.to] = a
	a.square = e.to
	if rig.film:
		cut_back()
	await travel(a, square_pos(e.to))
	a.idle()
	await turn(a, home_yaw(a), 0.14)

func do_attack(e: Dictionary, rest: Array):
	var a: PieceActor = actors.get(e.from)
	var v: PieceActor = actors.get(e.to)
	if a == null:
		return
	var goal = square_pos(e.to)
	var kills = rest.any(func(q): return q.t == "death" and q.at == e.to)
	var first = kills and not filmed.has("%s%s" % [a.army, a.cls])
	var clip = a.pick_attack()
	var ranged: bool = a.info[clip].get("ranged", false)
	var from = a.position
	var dir = (goal - from).normalized()
	var stand = from if ranged and from.distance_to(goal) > 1.3 else goal - dir * (1.35 if ranged else float(MELEE_REACH.get(a.cls, 1.0)) * a.scale_up)
	if a.cls == "knight" and not ranged:
		var toward = Vector3(goal.x - from.x, 0, goal.z - from.z).normalized()
		stand = goal - toward * MELEE_REACH.knight
	if cinematic and first and not fx.reduced and speed < 2.0 and v:
		filmed["%s%s" % [a.army, a.cls]] = true
		filmed_now = true
		film_duel(stand if not ranged else goal - dir * 1.6, goal, maxf(a.height(), v.height()), [a, v])
	if stand.distance_to(from) > 0.2:
		await travel(a, stand, true)
	a.player.play("idle", 0.1)
	if v:
		start_turn(v, atan2(stand.x - goal.x, stand.z - goal.z), 0.2)
	await turn(a, atan2(goal.x - a.position.x, goal.z - a.position.z), 0.12)
	Sound.voice(a.army, a.cls, "cry" if kills else "grunt")
	if SWING_SOUND[a.cls] != "":
		Sound.cue_at(SWING_SOUND[a.cls], a.position, 0.8)
	a.play(clip, 0.1)
	var hit = a.time_of(clip)
	if ranged:
		fx.burst(a.position + Vector3(0, a.height() * 0.95, 0), a.look.glow, 26, {"size": 0.14, "speed": 0.9, "life": 0.5, "gravity": 0.4, "loop": false, "radius": 0.3, "snap": 0.1})
	await get_tree().create_timer(hit).timeout
	if ranged:
		await fx.bolt(a.position + Vector3(0, a.height() * 0.82, 0) + dir * 0.35, goal + Vector3(0, 0.7, 0), a.look.glow, clampf(a.position.distance_to(goal) * 0.07, 0.14, 0.42) / speed)
	impact(a, goal, dir, kills)
	last_push = dir

var last_push = Vector3.ZERO

func impact(a: PieceActor, at: Vector3, dir: Vector3, kills: bool):
	Sound.cue_at(HIT_SOUND[a.cls], at)
	fx.sparks(at + Vector3(0, 0.75, 0) - dir * 0.2, a.look.glow if a.info.attack1.get("ranged", false) else Color(1.0, 0.75, 0.4), 1.4)
	fx.glow(at + Vector3(0, 0.75, 0) - dir * 0.2, Color(1.0, 0.85, 0.6), 1.0, 0.18)
	if a.cls == "rook":
		fx.ring(at, Color(0.9, 0.75, 0.5), 1.6)
		fx.dust(at, 1.3)
	rig.kick({"rook": 0.85, "knight": 0.7, "king": 0.6}.get(a.cls, 0.45) * (1.0 if kills else 0.6))
	if kills and filmed_now and not skipping and not fx.reduced:
		slow_motion()

func cut_back(time := 0.4):
	rig.cut_back(time)
	for a in actors.values():
		a.visible = true

## Counted in real time by _process, so it can never outlive the scene.
var slow_until = 0

func slow_motion():
	Engine.time_scale = 0.28
	slow_until = Time.get_ticks_msec() + 420

func _process(_dt):
	if slow_until > 0 and Time.get_ticks_msec() >= slow_until:
		slow_until = 0
		if Engine.time_scale < 1.0:
			Engine.time_scale = 30.0 if skipping else 1.0

func _exit_tree():
	Engine.time_scale = 1.0

func do_death(e: Dictionary):
	var v: PieceActor = actors.get(e.at)
	if v == null:
		return
	actors.erase(e.at)
	if overlay:
		overlay.event(e)
	v.flash(Color(1, 0.9, 0.7), 0.2)
	v.play("death", 0.05)
	Sound.cue_at("stone_crack", v.position)
	Sound.voice(v.army, v.cls, "death")
	var t = v.create_tween()
	t.tween_method(func(k): v.set_fx("crack", k), 0.0, 1.0, float(v.info.death.shatter) / speed)
	await get_tree().create_timer(float(v.info.death.shatter) * 0.8 / speed).timeout
	Sound.cue_at("stone_shatter", v.position)
	rig.kick(0.55)
	fx.shatter(v, last_push * 1.6)
	v.queue_free()
	await wait(0.45 if filmed_now else 0.22)
	Sound.cue_at("rubble", square_pos(e.at), 0.7)
	last_push = Vector3.ZERO

func do_promote(e: Dictionary):
	var a: PieceActor = actors.get(e.at)
	if a == null:
		return
	fx.pillar(a.position, a.look.glow, 4.0, 1.1, 0.46)
	Sound.cue("level_up")
	await wait(0.3)
	var c = a.color
	a.queue_free()
	actors.erase(e.at)
	var n = spawn({"square": e.at, "kind": e.kind, "color": c})
	n.flash(n.look.glow, 0.7)
	await wait(n.play("cheer") * 0.7)
	n.idle()

func do_ability(e: Dictionary):
	var a: PieceActor = actors.get(e.from)
	var info = FantasyData.ability(e.id)
	var ops = info.get("effects", []).map(func(q): return q.op)
	var c: Color = a.look.glow if a else Color.WHITE
	if a:
		start_turn(a, a.face_to(square_pos(e.target)) if e.target != e.from and e.target >= 0 else home_yaw(a))
		Sound.voice(a.army, a.cls, "cry")
		fx.ring(a.position, c, 0.9, 0.6)
		fx.burst(a.position, c, 30, {"size": 0.12, "speed": 1.8, "life": 0.8, "gravity": 1.8, "radius": 0.35, "spread": 20.0})
		var strike = "dash" in ops or a.cls in ["rook", "pawn"] and "damage" in ops
		var clip = a.pick_attack() if strike else "cast"
		if info.get("ultimate", false) and cinematic and not fx.reduced and speed < 2.0:
			filmed_now = true
			film_duel(a.position + Vector3(0.4, 0, 0.4), a.position, a.height() * 1.3, [a])
			await wait(0.35)
		a.play(clip)
		Sound.cue_at("staff_cast", a.position)
		await get_tree().create_timer(a.time_of(clip)).timeout
	var squares: Array = e.get("squares", [])
	if ("damage" in ops or "drain" in ops) and a and e.target >= 0 and e.target != e.from and not "teleport" in ops:
		await fx.bolt(a.position + Vector3(0, a.height() * 0.85, 0), square_pos(e.target) + Vector3(0, 0.6, 0), c, 0.28 / speed)
		Sound.cue_at("magic_impact", square_pos(e.target))
		rig.kick(0.5)
	if info.get("ultimate", false):
		if rig.film:
			cut_back(0.3)
		for i in squares:
			fx.pillar(square_pos(i), c, 3.6, 0.9)
		Sound.cue("explosion")
		rig.kick(0.9)
		await wait(0.4)
	else:
		for i in squares:
			if i != e.from:
				fx.ring(square_pos(i), c, 0.55, 0.5)
	if "heal" in ops or "shield" in ops:
		Sound.cue("heal")
	await wait(0.18)

func do_effect(e: Dictionary):
	var a: PieceActor = actors.get(e.at)
	if overlay:
		overlay.event(e)
	if a == null:
		return
	match e.t:
		"damage":
			a.flash(Color(1, 0.35, 0.25), 0.3)
			a.play("hit", 0.05)
			fx.burst(a.position + Vector3(0, a.height() * 0.55, 0), Color(0.8, 0.76, 0.7), 14, {"size": 0.05, "speed": 3.0, "gravity": -9.0, "life": 0.6, "add": false})
			Sound.cue_at("stone_crack", a.position, 0.8)
			Sound.voice(a.army, a.cls, "grunt")
			await wait(0.3)
		"block":
			a.play("block", 0.05)
			fx.sparks(a.position + Vector3(0, 0.8, 0), Color(0.6, 0.85, 1.0), 1.4)
			fx.glow(a.position + Vector3(0, 0.7, 0), Color(0.5, 0.8, 1.0), 1.4)
			Sound.cue_at("shield_block", a.position)
			await wait(0.3)
		"heal", "shield":
			var benefit_color = Color(0.5, 1.0, 0.6) if e.t == "heal" else Color(0.45, 0.75, 1.0)
			fx.ring(a.position, benefit_color, 0.6, 0.55)
			fx.burst(a.position, benefit_color, 22, {"size": 0.12, "speed": 1.5, "gravity": 1.2, "life": 1.0, "radius": 0.3, "spread": 15.0})
			Sound.cue_at("heal", a.position)
			await wait(0.16)
		"status":
			var c: Color = STATUS_COLOR.get(e.id, Color(1.0, 0.9, 0.6))
			fx.ring(a.position, c, 0.6, 0.45)
			a.flash(c, 0.35)
			if e.id in ["freeze", "burn", "poison"]:
				Sound.cue_at({"freeze": "freeze", "burn": "fire", "poison": "poison"}[e.id], a.position)
			await wait(0.12)

func do_summon(e: Dictionary):
	fx.pillar(square_pos(e.at), looks[e.color].glow, 2.4, 0.8)
	Sound.cue_at("summon", square_pos(e.at))
	if actors.has(e.at):
		actors[e.at].queue_free()
	var a = spawn({"square": e.at, "kind": e.kind, "color": e.color, "special": e.get("special", "")})
	if not fx.reduced:
		a.position.y = -1.3
		var t = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		t.tween_property(a, "position:y", 0.0, 0.5 / speed)
		await t.finished
	else:
		# Keep the board cue and audio, but do not vertically launch the statue.
		await wait(0.15)
	fx.dust(a.position, 0.8)

func do_push(e: Dictionary):
	var a: PieceActor = actors.get(e.from)
	if a == null:
		return
	actors.erase(e.from)
	actors[e.to] = a
	a.square = e.to
	a.play("hit", 0.05)
	Sound.cue_at("push", a.position)
	fx.dust(a.position, 0.8)
	var t = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	t.tween_property(a, "position", square_pos(e.to), 0.35 / speed)
	await t.finished

func do_hazard(e: Dictionary):
	var c: Color = HAZARD_COLOR.get(e.id, Color.WHITE)
	if e.t == "hazard":
		Sound.cue("hazard")
		for i in e.squares:
			fx.ring(square_pos(i), c, 0.6, 0.6)
			if e.id == "falling_masonry":
				fx.dust(square_pos(i), 1.2)
				rig.kick(0.4)
		await wait(0.25)

## The winning side celebrates.
func celebrate(color: int):
	for a in actors.values():
		if a.color == color:
			a.play("cheer", 0.2, randf_range(0.85, 1.15))
	await wait(1.6)
	for a in actors.values():
		if is_instance_valid(a):
			a.idle()
