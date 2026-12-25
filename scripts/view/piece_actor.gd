class_name PieceActor
extends Node3D
## One living statue: model, weapons, animation and material state. Knows nothing about rules.
signal contact
const CLASSES = ["", "pawn", "knight", "bishop", "rook", "queen", "king"]
const WEAPONS = {"pawn": ["spear", "shield"], "knight": ["lance", ""], "bishop": ["staff", ""], "rook": ["hammer", ""], "queen": ["scepter", ""], "king": ["sword", ""]}
static var clips: Dictionary = {}
var army = "legion"
var cls = "pawn"
var kind = 1
var color = 1
var square = -1
var look: Dictionary
var info: Dictionary
var player: AnimationPlayer
var body: ShaderMaterial
var arms: ShaderMaterial
var model: Node3D
var last_attack = 0
var speed = 1.0
var scale_up = 1.0

static func clip_info(id: String) -> Dictionary:
	if clips.is_empty():
		clips = JSON.parse_string(FileAccess.get_file_as_string("res://data/clips.json"))
	return clips.get(id, {})

func setup(k: int, c: int, l: Dictionary = {}, size := 1.0) -> PieceActor:
	kind = k
	color = c
	army = "legion" if c > 0 else "undead"
	cls = CLASSES[k]
	look = l if l.has("blade_glow") else StatueLook.resolve(army, l)
	scale_up = size
	info = clip_info(army + "_" + cls)
	model = load("res://assets/models/characters/%s_%s.glb" % [army, cls]).instantiate()
	model.scale = Vector3.ONE * size
	add_child(model)
	rotation.y = PI if c > 0 else 0.0
	body = StatueLook.statue(army, cls, look)
	arms = StatueLook.stone(army, look, true)
	for m in model.find_children("*", "MeshInstance3D", true, false):
		m.material_override = body
		m.extra_cull_margin = 0.6
		m.custom_aabb = AABB(Vector3(-1.2, -0.2, -1.6), Vector3(2.4, 3.6, 3.2))
	player = model.find_child("AnimationPlayer", true, false)
	for n in player.get_animation_list():
		player.get_animation(n).loop_mode = Animation.LOOP_LINEAR if info.get(n, {}).get("loop", false) else Animation.LOOP_NONE
	attach("hand_R", WEAPONS[cls][0], info._rig.grip_R)
	if WEAPONS[cls][1] != "":
		attach("hand_L", WEAPONS[cls][1], info._rig.grip_L)
	idle(true)
	return self

func attach(bone: String, weapon: String, at: Array):
	var sk: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	var b = BoneAttachment3D.new()
	sk.add_child(b)
	b.bone_name = bone
	var w: Node3D = load("res://assets/models/weapons/%s_%d.glb" % [weapon, int(look.weapon)]).instantiate()
	w.position = Vector3(at[0], at[1], at[2])
	if weapon == "shield":
		w.rotation_degrees.z = float(info._rig.get("shield_roll", 0.0))
	b.add_child(w)
	for m in w.find_children("*", "MeshInstance3D", true, false):
		m.material_override = arms

func height() -> float:
	return float(info._rig.height) * scale_up

func idle(now := false):
	player.play("idle", 0.0 if now else 0.25, randf_range(0.9, 1.1))
	if now:
		player.seek(randf() * 3.9, true)

func play(clip: String, blend := 0.12, rate := 1.0) -> float:
	player.play(clip, blend, rate * speed)
	return float(info[clip].length) / (rate * speed)

func pick_attack() -> String:
	last_attack = 1 - last_attack
	return "attack%d" % (last_attack + 1)

func time_of(clip: String, mark := "contact") -> float:
	return float(info[clip].get(mark, 0.4)) / speed

func set_fx(name_: String, value):
	body.set_shader_parameter(name_, value)
	arms.set_shader_parameter(name_, value)

func flash(c: Color, time := 0.25):
	var t = create_tween()
	t.tween_method(func(a): set_fx("flash", Color(c, a)), 0.8, 0.0, time)

func rim(c: Color, power: float):
	set_fx("rim", Color(c, power))

func face_to(p: Vector3) -> float:
	var d = p - global_position
	return atan2(d.x, d.z) if Vector2(d.x, d.z).length() > 0.01 else rotation.y
