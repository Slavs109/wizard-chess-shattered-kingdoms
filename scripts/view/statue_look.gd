class_name StatueLook
extends RefCounted
## Builds statue materials from a cosmetic choice. Textures are shared; each piece gets its own small material so it can glow, crack or freeze alone.
const STATUE = preload("res://shaders/statue.gdshader")
const STONE = preload("res://shaders/stone.gdshader")
const TEX = "res://assets/textures/"
const BODY = {
	"legion": {
		"stone": {"base": "marble", "tint": Color(1.0, 0.98, 0.94), "rough": 0.40, "metal": 0.0},
		"crystal": {"base": "crystal", "tint": Color(0.85, 0.95, 1.0), "rough": 0.10, "metal": 0.05},
		"metal": {"base": "steel", "tint": Color(1.0, 1.0, 1.0), "rough": 0.30, "metal": 0.85},
		"magic": {"base": "marble", "tint": Color(0.95, 0.93, 1.0), "rough": 0.35, "metal": 0.0, "veins": 1.0},
	},
	"undead": {
		"stone": {"base": "obsidian", "tint": Color(2.9, 2.75, 3.2), "rough": 0.26, "metal": 0.0},
		"crystal": {"base": "crystal", "tint": Color(0.45, 0.28, 0.62), "rough": 0.10, "metal": 0.05},
		"metal": {"base": "bronze", "tint": Color(0.55, 0.62, 0.60), "rough": 0.38, "metal": 0.8},
		"magic": {"base": "obsidian", "tint": Color(2.6, 2.6, 3.0), "rough": 0.24, "metal": 0.0, "veins": 1.2},
	},
}
const ARMY = {
	"legion": {"cloth": Color(0.50, 0.075, 0.085), "dark": Color(0.55, 0.48, 0.42), "glow": Color(0.35, 0.85, 1.0), "trim": "gold", "trim_tint": Color(1.0, 0.95, 0.85)},
	"undead": {"cloth": Color(0.16, 0.29, 0.23), "dark": Color(0.62, 0.62, 0.74), "glow": Color(0.35, 1.0, 0.45), "trim": "bronze", "trim_tint": Color(0.95, 1.0, 0.9)},
}
const TRIMS = {"trim_gold": ["gold", Color(1.0, 0.95, 0.85)], "trim_silver": ["steel", Color(1.15, 1.17, 1.22)], "trim_bronze": ["bronze", Color(0.95, 1.0, 0.9)], "trim_crimson": ["steel", Color(0.75, 0.10, 0.13)], "trim_verdant": ["steel", Color(0.13, 0.52, 0.30)], "trim_midnight": ["steel", Color(0.13, 0.18, 0.52)]}
const STYLES = {"weapon_plain": [-1, 0.0], "weapon_gilded": [1, 0.0], "weapon_runed": [1, 0.8], "weapon_ember": [2, 1.4], "weapon_frost": [0, 1.2]}

## Cosmetic ids (data/cosmetics.json) -> what the shaders need.
static func resolve(army: String, chosen: Dictionary = {}) -> Dictionary:
	var home = 0 if army == "legion" else 2
	var style: Array = STYLES.get(chosen.get("weapon_style", ""), STYLES.weapon_plain)
	var out = {"material": chosen.get("material", "stone"), "trim": chosen.get("armor_trim", ""), "glow": ARMY[army].glow, "weapon": home if style[0] < 0 else style[0], "blade_glow": style[1], "blade": Color.WHITE}
	var fx = Progress.cosmetic(chosen.get("effect", ""))
	if fx.has("color"):
		out.glow = Color(fx.color)
	var w = Progress.cosmetic(chosen.get("weapon_style", ""))
	if w.has("color"):
		out.blade = Color(w.color)
	return out

static func fill(m: ShaderMaterial, army: String, look: Dictionary):
	var a: Dictionary = ARMY[army]
	var b: Dictionary = BODY[army].get(look.material, BODY[army].stone)
	var t: Array = TRIMS.get(look.trim, [a.trim, a.trim_tint])
	m.set_shader_parameter("base_tex", load(TEX + b.base + "_albedo.png"))
	m.set_shader_parameter("base_nrm", load(TEX + b.base + "_normal.png"))
	m.set_shader_parameter("trim_tex", load(TEX + t[0] + "_albedo.png"))
	m.set_shader_parameter("cloth_tex", load(TEX + "cloth_albedo.png"))
	m.set_shader_parameter("dark_tex", load(TEX + ("leather" if army == "legion" else "steel") + "_albedo.png"))
	m.set_shader_parameter("base_tint", b.tint)
	m.set_shader_parameter("trim_tint", t[1])
	m.set_shader_parameter("cloth_tint", a.cloth * 2.2)
	m.set_shader_parameter("dark_tint", a.dark)
	m.set_shader_parameter("glow_color", look.glow)
	m.set_shader_parameter("rough", Vector4(b.rough, 0.30, 0.82, 0.5))
	m.set_shader_parameter("metal", Vector4(b.metal, 0.9, 0.0, 0.1 if army == "legion" else 0.6))
	m.set_shader_parameter("fill", 0.06 if army == "legion" else 0.34)
	m.set_shader_parameter("sheen", Color(0.10, 0.09, 0.07) if army == "legion" else Color(0.42, 0.46, 0.62))
	m.set_shader_parameter("vein_glow", b.get("veins", 0.0))

static func statue(army: String, cls: String, look: Dictionary) -> ShaderMaterial:
	var m = ShaderMaterial.new()
	m.shader = STATUE
	var p = "res://assets/models/characters/%s_%s" % [army, cls]
	m.set_shader_parameter("nrm_tex", load(p + "_nrm.png"))
	m.set_shader_parameter("mask_tex", load(p + "_mask.png"))
	fill(m, army, look)
	return m

static func stone(army: String, look: Dictionary, weapon := false) -> ShaderMaterial:
	var m = ShaderMaterial.new()
	m.shader = STONE
	fill(m, army, look)
	if weapon:
		m.set_shader_parameter("base_tex", load(TEX + "steel_albedo.png"))
		m.set_shader_parameter("base_tint", Color(1.1, 1.1, 1.15) if army == "legion" else Color(0.62, 0.64, 0.72))
		m.set_shader_parameter("rough", Vector4(0.24, 0.3, 0.82, 0.6))
		m.set_shader_parameter("metal", Vector4(0.9, 0.9, 0.0, 0.0))
		if look.blade_glow > 0.0:
			m.set_shader_parameter("glow_color", look.blade)
			m.set_shader_parameter("fill", 0.06 if army == "legion" else 0.34)
	m.set_shader_parameter("sheen", Color(0.10, 0.09, 0.07) if army == "legion" else Color(0.42, 0.46, 0.62))
	m.set_shader_parameter("vein_glow", look.blade_glow)
	return m
