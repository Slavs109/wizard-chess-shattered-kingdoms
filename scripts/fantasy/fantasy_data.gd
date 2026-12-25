class_name FantasyData
extends RefCounted
## Loads and compiles data/{abilities,skills,equipment,specials,hazards}.json once, for every match and screen.

const STATUSES = ["stun", "freeze", "root", "silence", "poison", "burn", "weaken", "curse", "empower", "ward", "regen", "ethereal"]
const MODS = ["atk", "hp", "shield", "armor", "pierce", "regen", "lifesteal", "kill_mana", "kill_shield", "kill_empower", "thorns", "cleave",
	"death_burst", "hazard_res", "status_res", "hit_poison", "hit_burn", "hit_weaken", "hit_curse", "hit_silence", "hit_root", "vs_heavy", "vs_light",
	"charge", "ward", "step", "ability_cost", "ability_cooldown", "ability_power", "ability_range", "ability_turns", "ability_shield",
	"ult_cost", "ult_power", "start_mana", "max_mana"]
const KINDS = ["", "pawn", "knight", "bishop", "rook", "queen", "king"]
const SLOTS = ["weapon", "armor", "relic"]
const SPECIAL_PROFILE = 14  # profiles 0-13 are the six classes of each colour, then specials.json in order

static var rules: Dictionary = _read("abilities")
static var abilities: Array = rules.abilities
static var skills: Array = _read("skills").skills
static var items: Array = _read("equipment").items
static var specials: Array = _read("specials").specials
static var hazards: Array = _read("hazards").hazards
static var ability_index: Dictionary = _index(abilities)
static var skill_index: Dictionary = _index(skills)
static var item_index: Dictionary = _index(items)
static var special_index: Dictionary = _index(specials)
static var hazard_index: Dictionary = _index(hazards)
static var status_info: Dictionary = _by_id(rules.statuses)
static var passives: Dictionary = _by_id(rules.passives)

static func _read(file: String) -> Dictionary:
	return whole(JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % file)))

## JSON has only floats: turns whole numbers back into ints, recursively.
static func whole(value):
	match typeof(value):
		TYPE_FLOAT:
			return int(value) if value == floorf(value) else value
		TYPE_ARRAY:
			var list = []
			for v in value:
				list.append(whole(v))
			return list
		TYPE_DICTIONARY:
			var d = {}
			for k in value:
				d[k] = whole(value[k])
			return d
	return value

static func _index(list: Array) -> Dictionary:
	var d = {}
	for i in range(list.size()):
		d[list[i].id] = i
	return d

static func _by_id(list: Array) -> Dictionary:
	var d = {}
	for entry in list:
		d[entry.id] = entry
	return d

static func ability(id: String) -> Dictionary:
	return abilities[ability_index[id]] if ability_index.has(id) else {}

static func skill(id: String) -> Dictionary:
	return skills[skill_index[id]] if skill_index.has(id) else {}

static func item(id: String) -> Dictionary:
	return items[item_index[id]] if item_index.has(id) else {}

static func special(id: String) -> Dictionary:
	return specials[special_index[id]] if special_index.has(id) else {}

static func hazard(id: String) -> Dictionary:
	return hazards[hazard_index[id]] if hazard_index.has(id) else {}

## The six nodes of one class, in tier order, branch 0 first.
static func skill_tree(army: String, kind: String) -> Array:
	return skills.filter(func(n): return n.army == army and n["class"] == kind)

## Keeps only skills of this class whose prerequisites are also owned.
static func valid_skills(army: String, kind: String, owned: Array) -> Array:
	var out = []
	for node in skill_tree(army, kind):
		if node.id in owned and node.requires.all(func(r): return r in out):
			out.append(node.id)
	return out

static func can_equip(item_id: String, slot: String, army: String, kind: String) -> bool:
	var it = item(item_id)
	if not it.is_empty() and it.mods.has("ult_cost") and class_abilities(army, kind)[1] == "":
		return false # only the class that carries the ultimate can use it
	return not it.is_empty() and it.slot == slot and it.army in ["", army] and (it.classes.is_empty() or kind in it.classes)

## The class ability id and ultimate id ("" if none) of an army's class.
static func class_abilities(army: String, kind: String) -> Array:
	var out = ["", ""]
	for a in abilities:
		if a.army == army and a["class"] == kind:
			out[1 if a.ultimate else 0] = a.id
	return out

## Signature hazard list for an arena, ready for config.hazards.
static func arena_hazards(arena: String) -> Array:
	var out = []
	for h in hazards:
		if h.arena == arena and arena != "":
			out.append({"id": h.id, "squares": h["default"].duplicate()})
	return out
