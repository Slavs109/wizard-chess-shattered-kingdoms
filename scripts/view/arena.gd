class_name Arena
extends Node3D
## Battle arena: scenery, board, sky, light and ambient effects.
## Usage: `arena.build("royal", "marble", 1)`. Effects animate themselves; no per-frame call is needed.

const IDS: Array[String] = ["royal", "crypt", "forest", "volcano", "temple", "citadel"]
const BOARDS: Array[String] = ["marble", "obsidian_gold", "wood", "crystal", "runes", "sandstone"]

## Shared material keys used in the glb files. `tex` defaults to the key.
const MATS := {
	"gold": {"tint": Color(1.12, 1.05, 0.95), "metal": 0.62}, "bronze": {"metal": 0.6}, "steel": {"metal": 0.6},
	"marble_dark": {"tex": "marble", "tint": Color(0.30, 0.31, 0.36), "rough": 0.8},
	"marble_red": {"tex": "marble", "tint": Color(0.50, 0.20, 0.17)},
	"trim": {"variation": 0.3}, "relief": {"variation": 0.3},
	"trim@gold": {"tex": "trim", "tint": Color(1.12, 0.78, 0.33), "metal_add": 0.55, "rough": 0.62},
	"relief@gold": {"tex": "relief", "tint": Color(1.12, 0.78, 0.33), "metal_add": 0.55, "rough": 0.62},
	"trim@dark": {"tex": "trim", "tint": Color(0.32, 0.31, 0.37), "rough": 0.7},
	"relief@dark": {"tex": "relief", "tint": Color(0.36, 0.35, 0.41), "rough": 0.7},
	"trim@glow": {"tex": "trim", "tint": Color(0.40, 0.42, 0.50), "rough": 0.7},
	"iron": {"tex": "steel", "metal": 0.6, "tint": Color(0.36, 0.35, 0.37), "rough": 1.2},
	"cloth@red": {"tex": "cloth", "tint": Color(0.62, 0.07, 0.07)},
	"cloth@blue": {"tex": "cloth", "tint": Color(0.10, 0.17, 0.45)},
	"cloth@black": {"tex": "cloth", "tint": Color(0.13, 0.11, 0.15)},
	"glow": {"tex": "crystal", "tint": Color(0.5, 0.5, 0.5), "glow": Color(1.0, 0.75, 0.4), "glow_energy": 2.0},
	"basalt": {"tex": "granite", "tint": Color(0.34, 0.31, 0.32)},
	"cliff": {"tex": "granite", "tint": Color(0.80, 0.80, 0.80)},
	"roof": {"tex": "stonebrick", "tint": Color(0.36, 0.45, 0.66)},
	"crystal@glow": {"tex": "crystal", "glow": Color(0.35, 0.8, 1.0), "glow_energy": 0.9},
	"magic": {"emit": Color(0.35, 0.75, 1.0), "emit_energy": 2.0, "pulse": 0.3},
	"lava_rock": {"emit": Color(1.0, 0.30, 0.05), "emit_energy": 2.2, "pulse": 0.25},
	"wax": {"tex": "bone", "tint": Color(1.05, 0.95, 0.80), "glow": Color(1.0, 0.45, 0.12), "glow_energy": 1.2},
}

const BOARD_MATS := {
	"marble": {"light": ["marble", Color(0.93, 0.87, 0.76), 1.25], "dark": ["marble", Color(0.29, 0.325, 0.37), 1.1], "frame": ["marble", Color(0.50, 0.49, 0.50), 1.2], "metal": ["gold"], "band": ["trim@gold"]},
	"obsidian_gold": {"light": ["sandstone", Color(1.0, 0.86, 0.62), 0.55], "dark": ["obsidian", Color(1.7, 1.55, 1.9), 1.6], "frame": ["obsidian", Color(1.5, 1.4, 1.6), 1.3], "metal": ["gold"], "band": ["trim@gold"]},
	"wood": {"light": ["wood", Color(1.95, 1.75, 1.45), 0.85], "dark": ["wood", Color(0.62, 0.48, 0.42), 0.85], "frame": ["wood", Color(0.72, 0.52, 0.42), 0.8], "metal": ["bronze"], "band": ["trim", Color(0.55, 0.31, 0.17), 0.85]},
	"crystal": {"light": ["ice", Color(1.0, 1.03, 1.06), 1.3], "dark": ["crystal", Color(0.20, 0.27, 0.48), 1.6], "frame": ["steel", Color(0.62, 0.68, 0.82), 1.1], "metal": ["steel", Color(1.15, 1.2, 1.3)], "band": ["trim", Color(0.55, 0.68, 0.92), 0.7]},
	"runes": {"light": ["granite", Color(1.30, 1.27, 1.22), 0.9], "dark": ["magic", Color(1.2, 1.1, 1.35), 1.0], "frame": ["granite", Color(0.50, 0.49, 0.56), 0.9], "metal": ["iron"], "band": ["trim@glow"], "glow": ["glow"]},
	"sandstone": {"light": ["sandstone", Color(1.12, 1.10, 1.02), 0.85], "dark": ["sandstone", Color(0.52, 0.30, 0.22), 0.8], "frame": ["sandstone", Color(0.82, 0.74, 0.66), 0.9], "metal": ["bronze", Color(1.3, 1.15, 0.8)], "band": ["trim", Color(1.0, 0.80, 0.55)]},
}

const ARENAS := {
	"royal": {
		"sun": [Vector3(-50, 52, 0), Color(1.0, 0.84, 0.62), 1.25], "ambient": [Color(0.50, 0.50, 0.66), 0.50], "exposure": 1.0,
		"fog": [Color(0.30, 0.25, 0.27), 0.006], "haze": [Color(0.17, 0.13, 0.14), Vector3(22, 52, 0.55)], "sky": {"top": Color(0.05, 0.06, 0.13), "horizon": Color(0.22, 0.17, 0.19), "ground": Color(0.06, 0.05, 0.06), "clouds": 0.3, "cloud_color": Color(0.18, 0.15, 0.20), "stars": 0.8, "halo": 0.2, "disc": 0.0},
		"grade": [1.04, 1.06, 1.08], "omnis": [[Vector3(0, 4.5, -20), Color(1.0, 0.62, 0.28), 5.0, 17.0], [Vector3(10, 4, 10), Color(1.0, 0.58, 0.25), 3.0, 14.0], [Vector3(-11, 5, 3), Color(0.45, 0.55, 1.0), 1.6, 16.0]],
		"fx": ["dust"], "flame": [Color(1.0, 0.76, 0.40), Color(1.0, 0.36, 0.07)], "beam": [Color(1.0, 0.80, 0.52), 0.16],
		"mats": {"marble": {"tint": Color(0.68, 0.64, 0.58)}, "stonebrick": {"tint": Color(0.95, 0.86, 0.78)}, "glass": {"energy": 1.5}},
	},
	"crypt": {
		"sun": [Vector3(-66, -28, 0), Color(0.62, 0.74, 1.0), 1.15], "ambient": [Color(0.27, 0.36, 0.46), 0.85], "exposure": 1.15,
		"fog": [Color(0.05, 0.13, 0.13), 0.014], "haze": [Color(0.01, 0.045, 0.045), Vector3(17, 30, 0.6)], "sky": {"top": Color(0.01, 0.02, 0.03), "horizon": Color(0.03, 0.07, 0.08), "ground": Color(0.02, 0.03, 0.03), "clouds": 0.0, "halo": 0.3, "disc": 0.0},
		"grade": [1.03, 1.08, 1.02], "omnis": [[Vector3(-9, 1.5, -9), Color(0.20, 1.0, 0.62), 2.2, 13.0], [Vector3(10, 3, 9), Color(1.0, 0.55, 0.22), 5.0, 16.0], [Vector3(0, 6, -18), Color(1.0, 0.58, 0.28), 4.5, 16.0]],
		"fx": ["wisps", "dust"], "mist": [Color(0.12, 0.30, 0.27), 0.36, -0.35], "flame": [Color(1.0, 0.76, 0.42), Color(1.0, 0.38, 0.08)], "wisp": [Color(0.55, 1.0, 0.75), Color(0.08, 0.75, 0.42)], "beam": [Color(0.50, 0.70, 1.0), 0.13],
		"mats": {"marble": {"tint": Color(0.52, 0.56, 0.56), "cover": 0.25}, "glow": {"glow": Color(0.15, 1.0, 0.55)}}, "water": {"deep": Color(0.0, 0.05, 0.035), "shallow": Color(0.01, 0.16, 0.09), "sheen": Color(0.06, 0.24, 0.17), "emission": Color(0.05, 0.75, 0.36)},
	},
	"forest": {
		"sun": [Vector3(-48, 35, 0), Color(1.0, 0.87, 0.58), 1.30], "ambient": [Color(0.46, 0.55, 0.56), 0.62], "exposure": 1.14,
		"fog": [Color(0.50, 0.60, 0.50), 0.0045], "haze": [Color(0.44, 0.56, 0.42), Vector3(16, 39, 0.92)], "sky": {"top": Color(0.22, 0.42, 0.50), "horizon": Color(0.74, 0.82, 0.60), "ground": Color(0.42, 0.52, 0.40), "clouds": 0.5, "cloud_color": Color(0.75, 0.80, 0.70), "halo": 0.9, "ridge": 0.55, "ridge_color": Color(0.34, 0.50, 0.42)},
		"grade": [1.03, 1.06, 1.10], "omnis": [[Vector3(-10, 1.6, 8), Color(0.30, 0.95, 1.0), 2.0, 9.0], [Vector3(11, 1.6, -9), Color(0.30, 0.95, 1.0), 2.0, 9.0]],
		"fx": ["leaves", "fireflies"], "mist": [Color(0.62, 0.74, 0.66), 0.10, 0.25], "beam": [Color(1.0, 0.92, 0.60), 0.15], "fall": Color(0.75, 0.90, 0.92),
		"cover": ["moss", Color(0.80, 0.82, 0.70), 0.75, 0.66], "mats": {"earth": {"tint": Color(1.0, 0.92, 0.80), "cover": 1.0, "cover_low": 0.40}, "bark": {"tint": Color(0.85, 0.78, 0.70), "cover": 0.5}, "leaf": {"dark": Color(0.03, 0.07, 0.015), "light": Color(0.30, 0.44, 0.09)}, "glow": {"glow": Color(0.25, 0.9, 1.0), "glow_energy": 1.8}, "leaf2": {"dark": Color(0.10, 0.12, 0.02), "light": Color(0.62, 0.46, 0.08)}},
		"water": {"deep": Color(0.01, 0.06, 0.06), "shallow": Color(0.05, 0.20, 0.16), "sheen": Color(0.34, 0.46, 0.40)},
	},
	"volcano": {
		"sun": [Vector3(-46, -140, 0), Color(1.0, 0.80, 0.66), 1.45], "ambient": [Color(0.46, 0.40, 0.56), 1.0], "exposure": 1.1,
		"fog": [Color(0.32, 0.09, 0.05), 0.006], "haze": [Color(0.42, 0.10, 0.04), Vector3(20, 52, 0.8)], "sky": {"top": Color(0.07, 0.03, 0.05), "horizon": Color(0.62, 0.17, 0.05), "ground": Color(0.35, 0.08, 0.02), "clouds": 0.85, "cloud_color": Color(0.20, 0.09, 0.09), "halo": 0.8, "disc": 0.0, "ridge": 0.8, "ridge_color": Color(0.07, 0.03, 0.04)},
		"grade": [1.03, 1.08, 1.05], "omnis": [[Vector3(11, -1, 9), Color(1.0, 0.38, 0.10), 3.6, 13.0], [Vector3(-11, -1, -9), Color(1.0, 0.38, 0.10), 3.6, 13.0], [Vector3(0, 3, -19), Color(1.0, 0.42, 0.10), 6.0, 18.0]],
		"fx": ["embers", "ash"], "flame": [Color(1.0, 0.80, 0.42), Color(1.0, 0.30, 0.04)], "mats": {"glow": {"glow": Color(1.0, 0.30, 0.05), "glow_energy": 1.5}, "basalt": {"tint": Color(0.52, 0.49, 0.54)}, "obsidian": {"tint": Color(1.9, 1.7, 2.0), "rough": 1.7}, "trim@dark": {"tint": Color(0.42, 0.38, 0.44)}},
		"cover": ["earth", Color(0.60, 0.56, 0.60), 0.30, 0.7],
	},
	"temple": {
		"sun": [Vector3(-50, 40, 0), Color(1.0, 0.91, 0.74), 1.20], "ambient": [Color(0.55, 0.62, 0.78), 0.56], "exposure": 0.98,
		"fog": [Color(0.78, 0.72, 0.60), 0.003], "haze": [Color(0.76, 0.68, 0.54), Vector3(24, 66, 0.85)], "sky": {"top": Color(0.14, 0.36, 0.66), "horizon": Color(0.86, 0.78, 0.62), "ground": Color(0.55, 0.44, 0.30), "clouds": 0.75, "cloud_color": Color(0.98, 0.94, 0.88), "halo": 0.7, "ridge": 0.13, "ridge_color": Color(0.66, 0.54, 0.46)},
		"grade": [1.02, 1.06, 1.06], "omnis": [[Vector3(0, 3, -19), Color(1.0, 0.65, 0.3), 2.5, 13.0]],
		"fx": ["sand", "dust"], "flame": [Color(1.0, 0.80, 0.45), Color(1.0, 0.42, 0.08)], "beam": [Color(1.0, 0.9, 0.7), 0.05], "fall": Color(0.80, 0.93, 0.95),
		"cover": ["earth", Color(1.75, 1.55, 1.15), 0.45, 0.66], "mats": {"trim": {"tint": Color(1.02, 0.76, 0.50)}, "relief": {"tint": Color(1.02, 0.76, 0.50)}, "sandstone": {"tint": Color(0.92, 0.88, 0.84)}, "leaf": {"dark": Color(0.05, 0.10, 0.02), "light": Color(0.36, 0.46, 0.10)}, "marble": {"tint": Color(1.0, 0.62, 0.72)}, "bark": {"tint": Color(1.2, 1.05, 0.85)}}, "water": {"deep": Color(0.004, 0.07, 0.10), "shallow": Color(0.03, 0.25, 0.27), "sheen": Color(0.28, 0.42, 0.50)},
	},
	"citadel": {
		"sun": [Vector3(-50, -125, 0), Color(1.0, 0.78, 0.68), 1.15], "ambient": [Color(0.42, 0.54, 0.84), 0.58], "exposure": 1.0,
		"fog": [Color(0.42, 0.50, 0.70), 0.004], "haze": [Color(0.50, 0.46, 0.60), Vector3(23, 62, 0.85)], "sky": {"top": Color(0.05, 0.09, 0.27), "horizon": Color(0.78, 0.55, 0.62), "ground": Color(0.42, 0.50, 0.66), "clouds": 0.35, "cloud_color": Color(0.62, 0.52, 0.66), "stars": 1.0, "aurora": 0.75, "halo": 0.7, "ridge": 0.75, "ridge_color": Color(0.30, 0.37, 0.58)},
		"grade": [1.02, 1.06, 1.06], "omnis": [[Vector3(0, 4, -18), Color(1.0, 0.62, 0.32), 3.5, 14.0], [Vector3(-10, 1.5, 9), Color(0.35, 0.75, 1.0), 2.5, 11.0], [Vector3(10, 1.5, 9), Color(0.35, 0.75, 1.0), 2.5, 11.0]],
		"fx": ["snow"], "flame": [Color(1.0, 0.80, 0.45), Color(1.0, 0.42, 0.10)], "wisp": [Color(0.75, 0.95, 1.0), Color(0.15, 0.50, 1.0)], "mist": [Color(0.62, 0.70, 0.88), 0.12, -0.2],
		"cover": ["snow", Color(0.80, 0.84, 0.92), 1.0, 0.48], "mats": {"snow": {"tint": Color(0.80, 0.84, 0.92)}, "ice": {"tint": Color(0.80, 0.90, 1.0), "rough": 2.2, "cover": 0.45, "cover_low": 0.7}, "glass": {"tint": Color(1.0, 0.62, 0.34), "energy": 1.9}, "trim": {"tint": Color(0.72, 0.78, 0.92)}, "stonebrick": {"tint": Color(0.86, 0.92, 1.06)}, "glow": {"glow": Color(1.0, 0.60, 0.25), "glow_energy": 1.8}, "crystal@glow": {"glow": Color(0.25, 0.65, 1.0), "glow_energy": 0.8}},
	},
}

var sun: DirectionalLight3D
var environment: Environment
var arena_id := ""
var board_id := ""
var accent := Color(0.35, 0.75, 1.0)
var _scenery: Node3D
var _board: Node3D
var _omnis: Array[OmniLight3D] = []
var _omni_energy: Array[float] = []
var _accented: Array[ShaderMaterial] = []
var _time := 0.0

static func tex(key: String, suffix: String) -> Texture2D:
	var path := "res://assets/textures/%s_%s.png" % [key, suffix]
	return load(path) as Texture2D if ResourceLoader.exists(path) else null

static func noise() -> Texture2D:
	return load("res://assets/env/noise.png") as Texture2D

static func _shader(file: String) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = load("res://assets/env/%s.gdshader" % file) as Shader
	return material

static func _v(c: Color, k := 1.0) -> Vector3:
	return Vector3(c.r, c.g, c.b) * k

## Shared PBR material. `extra` overrides the MATS entry of `key`.
static func stone(key: String, extra := {}) -> ShaderMaterial:
	var d: Dictionary = (MATS.get(key, {}) as Dictionary).duplicate()
	d.merge(extra, true)
	var id: String = d.get("tex", key)
	var m := _shader("stone")
	m.set_shader_parameter("albedo_tex", tex(id, "albedo"))
	m.set_shader_parameter("normal_tex", tex(id, "normal"))
	m.set_shader_parameter("orm_tex", tex(id, "orm"))
	m.set_shader_parameter("tint", _v(d.get("tint", Color.WHITE)))
	m.set_shader_parameter("rough_mul", d.get("rough", 1.0))
	m.set_shader_parameter("metal_mul", d.get("metal", 1.0))
	m.set_shader_parameter("metal_add", d.get("metal_add", 0.0))
	m.set_shader_parameter("variation", d.get("variation", 0.55))
	m.set_shader_parameter("pulse", d.get("pulse", 0.0))
	if d.has("emit"):
		m.set_shader_parameter("emit_tex", tex(id, "emit"))
		m.set_shader_parameter("emission", _v(d["emit"], d.get("emit_energy", 1.0)))
	if d.has("glow"):
		m.set_shader_parameter("glow", _v(d["glow"], d.get("glow_energy", 1.0)))
	if d.has("cover_tex"):
		m.set_shader_parameter("cover_tex", tex(d["cover_tex"], "albedo"))
		m.set_shader_parameter("cover", d.get("cover", 0.0))
		m.set_shader_parameter("cover_tint", _v(d.get("cover_tint", Color.WHITE)))
		m.set_shader_parameter("cover_low", d.get("cover_low", 0.55))
	return m

## Builds everything. quality: 0 low (no particles, shadows or distant detail), 1 medium, 2 high. Returns false when an id is unknown.
func build(id: String, board: String, quality := 1) -> bool:
	if not ARENAS.has(id) or not BOARD_MATS.has(board):
		push_error("Unknown arena or board: %s / %s" % [id, board])
		return false
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_omnis.clear()
	_omni_energy.clear()
	_accented.clear()
	arena_id = id
	var d: Dictionary = ARENAS[id]
	_build_light(d, quality)
	_scenery = _load_scene("res://assets/models/arenas/%s.glb" % id)
	if _scenery == null:
		return false
	add_child(_scenery)
	_dress(_scenery, d, quality)
	set_board(board, quality)
	_build_effects(d, quality)
	set_accent(accent)
	return _board != null

## Swaps only the board.
func set_board(board: String, quality := 1) -> void:
	if _board != null and is_instance_valid(_board):
		_board.queue_free()
	board_id = board
	_board = _load_scene("res://assets/models/boards/%s.glb" % board)
	if _board == null:
		return
	add_child(_board)
	var table: Dictionary = BOARD_MATS[board]
	for mesh in _meshes(_board):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in mesh.mesh.get_surface_count():
			var slot := _slot(mesh, i)
			var spec: Array = table.get(slot, ["trim@gold"])
			var extra := {"variation": 0.15}
			if spec.size() > 1:
				extra["tint"] = spec[1]
			if spec.size() > 2:
				extra["rough"] = spec[2]
			if board == "runes" and slot == "dark":
				extra["emit_energy"] = 0.55
			var material := stone(spec[0], extra)
			if board == "runes" and (slot == "dark" or slot == "glow"):
				_accented.append(material)
				material.set_meta("accent", "emission" if slot == "dark" else "glow")
				material.set_meta("energy", 0.55 if slot == "dark" else 1.6)
			mesh.set_surface_override_material(i, material)
	if quality == 0:
		return
	set_accent(accent)

## Colour of magical glows (runes, wisps, crystal light).
func set_accent(color: Color) -> void:
	accent = color
	for material in _accented:
		material.set_shader_parameter(material.get_meta("accent"), _v(color, material.get_meta("energy")))

func _load_scene(path: String) -> Node3D:
	if not ResourceLoader.exists(path):
		push_error("Missing model " + path)
		return null
	var packed := load(path) as PackedScene
	return packed.instantiate() as Node3D if packed != null else null

static func _meshes(root: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for node in root.find_children("*", "MeshInstance3D", true, false):
		out.append(node as MeshInstance3D)
	return out

static func _slot(mesh: MeshInstance3D, surface: int) -> String:
	var array := mesh.mesh as ArrayMesh
	var material := mesh.mesh.surface_get_material(surface)
	if material != null and material.resource_name != "":
		return material.resource_name
	return array.surface_get_name(surface) if array != null else ""

func _build_light(d: Dictionary, quality: int) -> void:
	sun = DirectionalLight3D.new()
	var s: Array = d["sun"]
	sun.rotation_degrees = s[0]
	sun.light_color = s[1]
	sun.light_energy = s[2]
	sun.shadow_enabled = quality > 0
	sun.shadow_opacity = 0.88
	sun.shadow_bias = 0.05
	sun.shadow_normal_bias = 1.2
	sun.shadow_blur = 1.4
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if quality < 2 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 34.0
	add_child(sun)
	environment = Environment.new()
	var sky_spec: Dictionary = d["sky"]
	var sky_material := _shader("sky")
	sky_material.set_shader_parameter("noise_tex", noise())
	for key: String in sky_spec:
		var value: Variant = sky_spec[key]
		sky_material.set_shader_parameter(key, _v(value) if value is Color else value)
	var sky := Sky.new()
	sky.sky_material = sky_material
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = d["ambient"][0]
	environment.ambient_light_energy = d["ambient"][1]
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.tonemap_white = 2.4
	environment.tonemap_exposure = d["exposure"]
	environment.fog_enabled = true
	environment.fog_light_color = d["fog"][0]
	environment.fog_density = d["fog"][1]
	environment.fog_sky_affect = 0.0
	var grade: Array = d["grade"]
	environment.adjustment_enabled = true
	environment.adjustment_brightness = grade[0]
	environment.adjustment_contrast = grade[1]
	environment.adjustment_saturation = grade[2]
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	var omnis: Array = d["omnis"]
	for spec: Array in omnis:
		var omni := OmniLight3D.new()
		omni.position = spec[0]
		omni.light_color = spec[1]
		omni.light_energy = spec[2]
		omni.omni_range = spec[3]
		omni.omni_attenuation = 1.3
		omni.light_specular = 0.4
		add_child(omni)
		_omnis.append(omni)
		_omni_energy.append(spec[2])

func _dress(root: Node3D, d: Dictionary, quality: int) -> void:
	var cache := {}
	for mesh in _meshes(root):
		var layer := String(mesh.name)
		if layer.begins_with("detail") and quality == 0:
			mesh.visible = false
			continue
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if layer.begins_with("near") else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in mesh.mesh.get_surface_count():
			var key := _slot(mesh, i)
			if not cache.has(key):
				cache[key] = _material(key, d)
			mesh.set_surface_override_material(i, cache[key])

func _material(key: String, d: Dictionary) -> Material:
	var m := _raw_material(key, d)
	var haze: Array = d.get("haze", [Color.GRAY, Vector3(20, 50, 0)])
	m.set_shader_parameter("haze", _v(haze[0]))
	m.set_shader_parameter("haze_range", haze[1])
	return m

func _raw_material(key: String, d: Dictionary) -> ShaderMaterial:
	var over: Dictionary = (d.get("mats", {}) as Dictionary).get(key, {})
	var m: ShaderMaterial
	match key:
		"lava", "lavafall":
			m = _shader("lava")
			m.set_shader_parameter("noise_tex", noise())
			m.set_shader_parameter("crust_tex", tex("lava_rock", "albedo"))
			if key == "lavafall":
				m.set_shader_parameter("flow", Vector2(0.0, -0.10))
				m.set_shader_parameter("crust", 0.40)
			return m
		"water":
			m = _shader("water")
			m.set_shader_parameter("normal_tex", tex("water", "normal"))
			m.set_shader_parameter("noise_tex", noise())
			_set_colors(m, d.get("water", {}))
			return m
		"leaf", "leaf2":
			m = _shader("leaf")
			_set_colors(m, over)
			return m
		"glass":
			m = _shader("glass")
			m.set_shader_parameter("albedo_tex", tex("glass", "albedo"))
			_set_colors(m, over)
			return m
		"beam", "fall":
			m = _shader("beam")
			m.set_shader_parameter("noise_tex", noise())
			var beam: Array = d.get("beam", [Color.WHITE, 0.1])
			m.set_shader_parameter("color", _v(d.get("fall", Color.WHITE) if key == "fall" else beam[0]))
			m.set_shader_parameter("energy", 0.75 if key == "fall" else beam[1])
			if key == "fall":
				m.set_shader_parameter("streak", 1.0)
				m.set_shader_parameter("flow", Vector2(0.0, -0.45))
			return m
	var extra := over.duplicate()
	var cover: Array = d.get("cover", [])
	if not cover.is_empty() and not key.begins_with("cloth") and not extra.has("cover_tex"):
		extra["cover_tex"] = cover[0]
		extra["cover_tint"] = cover[1]
		extra["cover"] = extra.get("cover", cover[2])
		extra["cover_low"] = extra.get("cover_low", cover[3])
	m = stone(key, extra)
	if key == "magic" or key == "trim@glow":
		m.set_meta("accent", "emission")
		m.set_meta("energy", 2.0)
		_accented.append(m)
	return m

static func _set_colors(m: ShaderMaterial, table: Dictionary) -> void:
	for key: String in table:
		var value: Variant = table[key]
		m.set_shader_parameter(key, _v(value) if value is Color else value)

func _markers(prefix: String) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for node in _scenery.find_children(prefix + "*", "Node3D", true, false):
		if not node is MeshInstance3D:
			out.append(node as Node3D)
	return out

func _build_effects(d: Dictionary, quality: int) -> void:
	_flames("flame", d.get("flame", [Color.WHITE, Color.WHITE]))
	_flames("wisp", d.get("wisp", [Color.WHITE, Color.WHITE]))
	if quality == 0:
		return
	if d.has("mist"):
		var spec: Array = d["mist"]
		var plane := PlaneMesh.new()
		plane.size = Vector2(70, 70)
		for i in quality:
			var mist := MeshInstance3D.new()
			mist.mesh = plane
			mist.position.y = float(spec[2]) + i * 0.45
			mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var material := _shader("mist")
			material.set_shader_parameter("noise_tex", noise())
			material.set_shader_parameter("color", _v(spec[0]))
			material.set_shader_parameter("density", float(spec[1]) / (1.0 + i))
			mist.material_override = material
			add_child(mist)
	for kind: String in d.get("fx", []):
		_particles(kind, quality)

func _flames(prefix: String, colors: Array) -> void:
	var spots := _markers(prefix)
	if spots.is_empty():
		return
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = quad
	many.instance_count = spots.size() * 2
	for i in spots.size():
		var size := spots[i].transform.basis.get_scale().x
		var at := spots[i].position
		many.set_instance_transform(i * 2, Transform3D(Basis().scaled(Vector3.ONE * size), at + Vector3(0, size * 0.42, 0)))
		many.set_instance_custom_data(i * 2, Color(fposmod(i * 0.618, 1.0), 0, 0))
		many.set_instance_transform(i * 2 + 1, Transform3D(Basis().scaled(Vector3.ONE * size * 3.6), at + Vector3(0, size * 0.35, 0)))
		many.set_instance_custom_data(i * 2 + 1, Color(fposmod(i * 0.618, 1.0), 1, 0))
	var node := MultiMeshInstance3D.new()
	node.name = "Fx_" + prefix
	node.multimesh = many
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := _shader("flame")
	material.set_shader_parameter("noise_tex", noise())
	material.set_shader_parameter("core", _v(colors[0], 1.6))
	material.set_shader_parameter("outer", _v(colors[1], 1.25))
	node.material_override = material
	add_child(node)

func _particles(kind: String, quality: int) -> void:
	var p := CPUParticles3D.new()
	p.name = "Fx_" + kind
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var amount := 40
	var texture := "dot"
	var size := 0.06
	var color := Color.WHITE
	var additive := true
	p.emission_box_extents = Vector3(13, 4, 13)
	p.position.y = 4.0
	p.lifetime = 9.0
	p.gravity = Vector3.ZERO
	p.direction = Vector3(1, 0.2, 0.4)
	p.spread = 60.0
	p.initial_velocity_min = 0.05
	p.initial_velocity_max = 0.2
	match kind:
		"dust":
			size = 0.045
			color = Color(1.0, 0.88, 0.65, 0.45)
		"wisps":
			amount = 26
			size = 0.16
			color = Color(0.25, 1.0, 0.6, 0.6)
			p.position.y = 0.8
			p.emission_box_extents.y = 1.0
			p.gravity = Vector3(0, 0.05, 0)
		"fireflies":
			amount = 34
			size = 0.10
			color = Color(1.0, 0.95, 0.35, 0.95)
			p.position.y = 1.6
			p.emission_box_extents = Vector3(15, 1.6, 15)
			p.initial_velocity_max = 0.5
		"embers":
			amount = 90
			size = 0.07
			color = Color(1.0, 0.45, 0.08, 1.0)
			p.position.y = -1.5
			p.emission_box_extents = Vector3(17, 1, 17)
			p.gravity = Vector3(0.1, 0.32, 0)
			p.initial_velocity_max = 0.9
			p.lifetime = 7.0
		"ash":
			amount = 40
			size = 0.05
			color = Color(0.35, 0.30, 0.30, 0.7)
			additive = false
			p.position.y = 7.0
			p.gravity = Vector3(0.05, -0.08, 0)
			p.lifetime = 12.0
		"leaves":
			amount = 26
			texture = "leaf"
			size = 0.20
			color = Color(0.66, 0.52, 0.12)
			additive = false
			p.position.y = 9.0
			p.emission_box_extents = Vector3(16, 2, 16)
			p.gravity = Vector3(0.05, -0.16, 0)
			p.initial_velocity_max = 0.6
			p.angular_velocity_min = -90.0
			p.angular_velocity_max = 90.0
			p.angle_max = 360.0
			p.lifetime = 12.0
		"sand":
			amount = 36
			size = 0.05
			color = Color(0.95, 0.80, 0.55, 0.6)
			additive = false
			p.position.y = 0.8
			p.emission_box_extents = Vector3(16, 1.2, 16)
			p.initial_velocity_min = 0.8
			p.initial_velocity_max = 1.8
			p.spread = 12.0
			p.lifetime = 6.0
		"snow":
			amount = 190
			size = 0.075
			color = Color(0.95, 0.98, 1.0, 0.9)
			additive = false
			p.position.y = 9.0
			p.emission_box_extents = Vector3(18, 2, 18)
			p.gravity = Vector3(0.12, -0.35, 0.05)
			p.initial_velocity_max = 0.7
			p.lifetime = 9.0
	p.amount = amount * quality / 2 if quality < 2 else amount
	p.preprocess = p.lifetime
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.4
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.15, 0.75, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)])
	p.color_ramp = fade
	p.color = color
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if additive else BaseMaterial3D.BLEND_MODE_MIX
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.vertex_color_use_as_albedo = true
	material.disable_fog = true
	material.albedo_texture = load("res://assets/env/%s.png" % texture) as Texture2D
	quad.material = material
	p.mesh = quad
	add_child(p)

func _process(delta: float) -> void:
	tick(delta)

## Advances the light flicker. Called automatically every frame.
func tick(delta: float) -> void:
	_time += delta
	for i in _omnis.size():
		var t := _time * 7.0 + i * 2.1
		var warm := _omnis[i].light_color.r > 0.9
		var k := 0.10 * sin(t) + 0.06 * sin(t * 2.3 + 1.0) if warm else 0.10 * sin(t * 0.25)
		_omnis[i].light_energy = _omni_energy[i] * (1.0 + k)
