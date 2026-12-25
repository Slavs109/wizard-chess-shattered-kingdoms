class_name Progress
extends RefCounted
## Campaign progress: pure functions over a slot Dictionary, which is what `Save` stores.
## Functions that spend something return "" on success or a text key saying why not.

const ARMIES = ["legion", "undead"]
const COLOR = {"legion": 1, "undead": -1}
const CLASSES = ["pawn", "knight", "bishop", "rook", "queen", "king"]
const SLOT_TYPES = ["weapon", "armor", "relic"]
## Officers each army has in hardcore mode, and the ransom for a lost one.
const ROSTER = {"knight": 2, "bishop": 2, "rook": 2, "queen": 1}
const RANSOM = {"knight": 80, "bishop": 80, "rook": 120, "queen": 200}
const START_GOLD = 100
const START_XP = 100
const STAR_GOLD = 25
const HIDDEN_GOLD = 60
const HIDDEN_XP = 50
const REPEAT_SHARE = 5 # a level won again pays one fifth of its reward
const COSMETIC_TYPES = ["material", "weapon_style", "armor_trim", "effect", "board"]
const STATS = ["battles", "wins", "wins_classic", "wins_fantasy", "wins_hard", "wins_flawless", "captures", "abilities", "ultimates",
	"promotions", "castles", "en_passant", "checkmates", "kings_slain", "bosses", "levels_legion", "levels_undead", "stars", "hidden",
	"perfect_levels", "gold_earned", "gold_spent", "xp_earned", "skills", "equipment", "cosmetics", "ransoms", "hardcore_levels", "tutorials",
	"chapters", "campaigns"]

static var tables: Dictionary = {}

# Data

## Contents of data/<name>.json, read once.
static func table(name: String) -> Dictionary:
	if not tables.has(name):
		var data = JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % name))
		if not data is Dictionary:
			push_error("Progress: data/%s.json is missing or damaged" % name)
			data = {}
		tables[name] = _whole(data)
	return tables[name]

static func _whole(value):
	if value is float:
		return int(value) if value == floorf(value) else value
	if value is Array:
		return value.map(_whole)
	if value is Dictionary:
		var out = {}
		for key in value:
			out[key] = _whole(value[key])
		return out
	return value

static func _index(name: String, list: String) -> Dictionary:
	var key = "%s#%s" % [name, list]
	if not tables.has(key):
		var out = {}
		for entry in table(name).get(list, []):
			out[entry.id] = entry
		tables[key] = out
	return tables[key]

static func levels(army: String = "") -> Array:
	return table("campaign").get("levels", []).filter(func(l): return army == "" or l.army == army)

static func level(id: String) -> Dictionary:
	return _index("campaign", "levels").get(id, {})

static func item(id: String) -> Dictionary:
	return _index("equipment", "items").get(id, {})

static func skill(id: String) -> Dictionary:
	return _index("skills", "skills").get(id, {})

static func cosmetic(id: String) -> Dictionary:
	return _index("cosmetics", "items").get(id, {})

static func skills_for(army: String, unit_class: String) -> Array:
	return table("skills").get("skills", []).filter(func(s): return s.army == army and s["class"] == unit_class)

# Slot

static func new_slot(title: String = "", hardcore: bool = false) -> Dictionary:
	var slot = {"name": title, "hardcore": hardcore, "created": 0, "updated": 0, "gold": START_GOLD, "xp": START_XP,
		"levels": {}, "items": {}, "armies": {}, "cosmetics": [], "board": "", "achievements": {}, "tutorials": [], "stats": {}}
	for army in ARMIES:
		slot.armies[army] = {"skills": {}, "equipment": {}, "look": {}, "fallen": {}}
	for name in STATS:
		slot.stats[name] = 0
	slot.stats.gold_earned = START_GOLD
	slot.stats.xp_earned = START_XP
	for id in _index("cosmetics", "items"):
		if cosmetic(id).get("free", false):
			slot.cosmetics.append(id)
	return slot

static func _number(value, low: int = 0, high: int = 1000000000) -> int:
	return clampi(int(clampf(value, low, high)), low, high) if (value is int or value is float) and not is_nan(value) else low

## Returns a complete, valid slot from anything a file may contain.
static func sanitize(raw: Dictionary) -> Dictionary:
	var out = new_slot(str(raw.get("name", "")).left(24), raw.get("hardcore") is bool and raw.hardcore)
	for key in ["created", "updated"]:
		out[key] = _number(raw.get(key), 0, 1 << 40)
	out.gold = _number(raw.get("gold", START_GOLD))
	out.xp = _number(raw.get("xp", START_XP))
	var saved = raw.get("levels")
	if saved is Dictionary:
		for id in saved:
			if level(str(id)) and saved[id] is Dictionary:
				var entry = _blank_level()
				for key in ["won", "hidden"]:
					entry[key] = saved[id].get(key) is bool and saved[id][key]
				for key in ["wins", "tries", "best_turns"]:
					entry[key] = _number(saved[id].get(key))
				if saved[id].get("stars") is Array:
					for i in range(mini(3, saved[id].stars.size())):
						entry.stars[i] = saved[id].stars[i] is bool and saved[id].stars[i]
				out.levels[str(id)] = entry
	if raw.get("items") is Dictionary:
		for id in raw.items:
			var count = _number(raw.items[id], 0, 99)
			if item(str(id)) and count:
				out.items[str(id)] = count
	if raw.get("cosmetics") is Array:
		for id in raw.cosmetics:
			if id is String and cosmetic(id) and not id in out.cosmetics:
				out.cosmetics.append(id)
	if raw.get("board") is String:
		choose_cosmetic(out, "", raw.board)
	if raw.get("tutorials") is Array:
		for id in raw.tutorials:
			if id is String and not id in out.tutorials:
				out.tutorials.append(id)
	if raw.get("stats") is Dictionary:
		for name in STATS:
			out.stats[name] = _number(raw.stats.get(name, 0))
	if raw.get("achievements") is Dictionary:
		for id in raw.achievements:
			if _index("achievements", "achievements").has(id):
				out.achievements[id] = _number(raw.achievements[id], 0, 1 << 40)
	for army in ARMIES:
		var from = raw.armies.get(army) if raw.get("armies") is Dictionary else null
		if not from is Dictionary:
			continue
		var to = out.armies[army]
		if from.get("skills") is Dictionary:
			for unit_class in CLASSES:
				var wanted = from.skills.get(unit_class)
				if not wanted is Array:
					continue
				# Keep only skills whose requirements are kept too.
				var changed = true
				while changed:
					changed = false
					for id in wanted:
						if id is String and not has_skill(out, id) and skill(id).get("army") == army and skill(id)["class"] == unit_class \
								and skill(id).requires.all(func(r): return has_skill(out, r)):
							to.skills.get_or_add(unit_class, []).append(id)
							changed = true
		if from.get("equipment") is Dictionary:
			for unit_class in CLASSES:
				if from.equipment.get(unit_class) is Dictionary:
					for part in SLOT_TYPES:
						var id = from.equipment[unit_class].get(part)
						if id is String and id != "":
							equip(out, army, unit_class, id)
		if from.get("look") is Dictionary:
			for type in from.look:
				if from.look[type] is String:
					choose_cosmetic(out, army, from.look[type])
		if out.hardcore and from.get("fallen") is Dictionary:
			for unit_class in ROSTER:
				var lost = _number(from.fallen.get(unit_class), 0, ROSTER[unit_class])
				if lost:
					to.fallen[unit_class] = lost
	return out

static func summary(slot: Dictionary) -> Dictionary:
	var out = {"name": slot.name, "hardcore": slot.hardcore, "updated": slot.updated, "gold": slot.gold, "stars": stars(slot), "won": 0}
	for id in slot.levels:
		if slot.levels[id].won:
			out.won += 1
	return out

static func _earn(slot: Dictionary, gold: int, xp: int = 0) -> void:
	slot.gold += gold
	slot.xp += xp
	slot.stats.gold_earned += gold
	slot.stats.xp_earned += xp

static func _spend(slot: Dictionary, gold: int) -> void:
	slot.gold -= gold
	slot.stats.gold_spent += gold

# Levels

static func _blank_level() -> Dictionary:
	return {"won": false, "stars": [false, false, false], "hidden": false, "wins": 0, "tries": 0, "best_turns": 0}

static func level_state(slot: Dictionary, id: String) -> Dictionary:
	return slot.levels.get(id, _blank_level())

static func won(slot: Dictionary, id: String) -> bool:
	return level_state(slot, id).won

## One hard level never blocks the road: a level opens when either of the two before it is won.
## A boss needs three of the four levels of its chapter, and a new chapter needs the boss.
static func unlocked(slot: Dictionary, id: String) -> bool:
	var l = level(id)
	if l.is_empty():
		return false
	var road = levels(l.army)
	var at = road.find(l)
	if at == 0 or won(slot, id):
		return true
	if l.boss:
		return road.filter(func(o): return o.chapter == l.chapter and not o.boss and won(slot, o.id)).size() >= 3
	if road[at - 1].boss:
		return won(slot, road[at - 1].id)
	return won(slot, road[at - 1].id) or (at > 1 and won(slot, road[at - 2].id))

## The level to highlight on the map: the first unlocked one not yet won, "" when all are done.
static func next_level(slot: Dictionary, army: String) -> String:
	for l in levels(army):
		if not won(slot, l.id) and unlocked(slot, l.id):
			return l.id
	return ""

static func both_finished(slot: Dictionary) -> bool:
	return not slot.is_empty() and levels().all(func(l): return won(slot, l.id))

static func stars(slot: Dictionary, army: String = "") -> int:
	var total = 0
	for id in slot.levels:
		if army == "" or level(id).get("army") == army:
			total += slot.levels[id].stars.count(true)
	return total

## The configuration to start a level with: the player's own skills, equipment and, in hardcore
## mode, recruits (pawns) in place of the officers who have not been ransomed.
static func battle_config(slot: Dictionary, id: String) -> Dictionary:
	var l = level(id)
	if l.is_empty():
		return {}
	var config = l.config.duplicate(true)
	if not l.fantasy:
		return config
	var color = COLOR[l.army]
	config.get_or_add("loadouts", {})[str(color)] = loadout(slot, l.army)
	if slot.hardcore and config.has("board"):
		var marked = config.get("specials", []).map(func(s): return s.at)
		for unit_class in ROSTER:
			var left = officers(slot, l.army, unit_class)
			var piece = (CLASSES.find(unit_class) + 1) * color
			for square in range(64):
				if config.board[square] == piece and not square in marked:
					left -= 1
					if left < 0:
						config.board[square] = color
	return config

## A new ChessMatch or FantasyMatch for the level.
static func create_match(slot: Dictionary, id: String):
	var l = level(id)
	if l.is_empty():
		return null
	var config = battle_config(slot, id)
	return load("res://scripts/fantasy/fantasy_match.gd").create(config) if l.fantasy else ChessMatch.from_fen(config.fen)

## Books the end of any battle. `report` comes from Objectives.report(). Outside the campaign pass
## level id "". `info`: {"fantasy": bool, "difficulty": int}; two people on one device pass "shared": true.
## Returns what to celebrate: {"first","gold","xp","item","stars": [new], "hidden": new, "achievements": [ids], "fallen": {class: n}}.
static func finish(slot: Dictionary, id: String, report: Dictionary, info: Dictionary = {}) -> Dictionary:
	var out = {"first": false, "gold": 0, "xp": 0, "item": "", "stars": [false, false, false], "hidden": false, "achievements": [], "fallen": {}}
	var l = level(id)
	var facts = report.get("facts", {})
	var win = report.get("outcome") == "win"
	var stats = slot.stats
	if not info.get("shared", false):
		var fantasy = l.fantasy if l else info.get("fantasy", false)
		stats.battles += 1
		stats.captures += facts.get("killed_total", 0)
		for name in ["abilities", "ultimates", "promotions", "castles", "en_passant"]:
			stats[name] += facts.get(name, 0)
		if win:
			stats.wins += 1
			stats["wins_fantasy" if fantasy else "wins_classic"] += 1
			if (l.difficulty if l else info.get("difficulty", 0)) == 2:
				stats.wins_hard += 1
			if facts.get("lost_total", 0) == 0:
				stats.wins_flawless += 1
			if facts.get("checkmate", false):
				stats.checkmates += 1
			if facts.get("killed", {}).get(6, 0):
				stats.kings_slain += 1
	if l:
		var entry = slot.levels.get_or_add(id, _blank_level())
		entry.tries += 1
		if win:
			out.first = not entry.won
			entry.won = true
			entry.wins += 1
			var turns = facts.get("turns", 0)
			if turns and (entry.best_turns == 0 or turns < entry.best_turns):
				entry.best_turns = turns
			out.gold = l.rewards.gold if out.first else l.rewards.gold / REPEAT_SHARE
			out.xp = l.rewards.xp if out.first else l.rewards.xp / REPEAT_SHARE
			var was_perfect = entry.hidden and not false in entry.stars
			for i in range(3):
				if report.stars[i] and not entry.stars[i]:
					entry.stars[i] = true
					out.stars[i] = true
					out.gold += STAR_GOLD
			if report.hidden and not entry.hidden:
				entry.hidden = true
				out.hidden = true
				out.gold += HIDDEN_GOLD
				out.xp += HIDDEN_XP
				stats.hidden += 1
			if not was_perfect and entry.hidden and not false in entry.stars:
				stats.perfect_levels += 1
			stats.stars = stars(slot)
			if out.first:
				if l.rewards.item:
					out.item = l.rewards.item
					slot.items[out.item] = slot.items.get(out.item, 0) + 1
				stats["levels_" + l.army] += 1
				if l.boss:
					stats.bosses += 1
					stats.chapters += 1
				if stats["levels_" + l.army] == levels(l.army).size():
					stats.campaigns += 1
				if slot.hardcore:
					stats.hardcore_levels += 1
			_earn(slot, out.gold, out.xp)
		if slot.hardcore and l.fantasy:
			var fallen = slot.armies[l.army].fallen
			for unit_class in ROSTER:
				var lost = mini(facts.get("lost_officers", {}).get(unit_class, 0), officers(slot, l.army, unit_class))
				if lost > 0:
					fallen[unit_class] = fallen.get(unit_class, 0) + lost
					out.fallen[unit_class] = lost
	out.achievements = check_achievements(slot)
	return out

static func finish_tutorial(slot: Dictionary, id: String) -> Array:
	if not id in slot.tutorials:
		slot.tutorials.append(id)
		slot.stats.tutorials = slot.tutorials.size()
	return check_achievements(slot)

# Skills and equipment

static func loadout(slot: Dictionary, army: String) -> Dictionary:
	return {"army": army, "skills": slot.armies[army].skills.duplicate(true), "equipment": slot.armies[army].equipment.duplicate(true)}

static func has_skill(slot: Dictionary, id: String) -> bool:
	var s = skill(id)
	return not s.is_empty() and id in slot.armies[s.army].skills.get(s["class"], [])

static func buy_skill(slot: Dictionary, id: String) -> String:
	var s = skill(id)
	if s.is_empty():
		return "shop.unknown"
	if has_skill(slot, id):
		return "shop.owned"
	if not s.requires.all(func(r): return has_skill(slot, r)):
		return "shop.requires_skill"
	if slot.xp < s.xp:
		return "shop.no_xp"
	slot.xp -= s.xp
	slot.armies[s.army].skills.get_or_add(s["class"], []).append(id)
	slot.stats.skills += 1
	return ""

## Gives all the experience back. Skills that build on this one have to be refunded first.
static func refund_skill(slot: Dictionary, id: String) -> String:
	if not has_skill(slot, id):
		return "shop.not_owned"
	var s = skill(id)
	var owned = slot.armies[s.army].skills[s["class"]]
	if owned.any(func(other): return id in skill(other).requires):
		return "shop.needed_by_skill"
	owned.erase(id)
	slot.xp += s.xp
	slot.stats.skills -= 1
	return ""

static func refund_class(slot: Dictionary, army: String, unit_class: String) -> int:
	var owned = slot.armies[army].skills.get(unit_class, [])
	var before = slot.xp
	while not owned.is_empty():
		for id in owned.duplicate():
			refund_skill(slot, id)
	return slot.xp - before

static func fits(id: String, army: String, unit_class: String) -> bool:
	var i = item(id)
	return not i.is_empty() and i.army in ["", army] and (i.classes.is_empty() or unit_class in i.classes)

static func buy_item(slot: Dictionary, id: String) -> String:
	var i = item(id)
	if i.is_empty():
		return "shop.unknown"
	if slot.items.get(id, 0) >= 99:
		return "shop.owned"
	if slot.gold < i.gold:
		return "shop.no_gold"
	_spend(slot, i.gold)
	slot.items[id] = slot.items.get(id, 0) + 1
	slot.stats.equipment += 1
	return ""

## Copies of an item that no class of this army is wearing. The two armies share the armoury.
static func free_copies(slot: Dictionary, army: String, id: String) -> int:
	var count = slot.items.get(id, 0)
	for unit_class in slot.armies[army].equipment:
		if id in slot.armies[army].equipment[unit_class].values():
			count -= 1
	return count

static func equip(slot: Dictionary, army: String, unit_class: String, id: String) -> String:
	if not fits(id, army, unit_class) or not unit_class in CLASSES:
		return "shop.wrong_class"
	var worn = slot.armies[army].equipment.get(unit_class, {})
	var part = item(id).slot
	if worn.get(part) == id:
		return ""
	if free_copies(slot, army, id) < 1:
		return "shop.no_copy"
	worn[part] = id
	slot.armies[army].equipment[unit_class] = worn
	return ""

static func unequip(slot: Dictionary, army: String, unit_class: String, part: String) -> void:
	var worn = slot.armies[army].equipment.get(unit_class, {})
	worn.erase(part)
	if worn.is_empty():
		slot.armies[army].equipment.erase(unit_class)

# Looks

static func cosmetics_of(type: String) -> Array:
	return table("cosmetics").get("items", []).filter(func(c): return c.type == type)

## "" when it can be bought or is owned, otherwise the reason. A cosmetic may need a boss victory.
static func cosmetic_lock(slot: Dictionary, id: String) -> String:
	var c = cosmetic(id)
	if c.is_empty():
		return "shop.unknown"
	if c.get("needs", "") and not won(slot, c.needs):
		return "shop.needs_level"
	return ""

static func buy_cosmetic(slot: Dictionary, id: String) -> String:
	if id in slot.cosmetics:
		return "shop.owned"
	var lock = cosmetic_lock(slot, id)
	if lock:
		return lock
	var price = cosmetic(id).gold
	if slot.gold < price:
		return "shop.no_gold"
	_spend(slot, price)
	slot.cosmetics.append(id)
	slot.stats.cosmetics += 1
	return ""

## `army` is ignored for boards.
static func choose_cosmetic(slot: Dictionary, army: String, id: String) -> String:
	if not id in slot.cosmetics:
		return "shop.not_owned"
	var c = cosmetic(id)
	if c.type == "board":
		slot.board = id
	elif army in ARMIES and c.get("army", "") in ["", army]:
		slot.armies[army].look[c.type] = id
	else:
		return "shop.wrong_class"
	return ""

## {"material","weapon_style","armor_trim","effect"} with the free one where nothing was chosen.
static func look(slot: Dictionary, army: String) -> Dictionary:
	var out = {}
	for type in COSMETIC_TYPES:
		if type == "board":
			continue
		out[type] = slot.armies[army].look.get(type, "")
		if out[type] == "":
			for c in cosmetics_of(type):
				if c.get("free", false) and c.get("army", "") in ["", army]:
					out[type] = c.id
					break
	return out

## The chosen board, or "" to use the one of the arena.
static func board(slot: Dictionary) -> String:
	return slot.board.trim_prefix("board_") # the arena names its boards without the shop's prefix

# Hardcore

static func officers(slot: Dictionary, army: String, unit_class: String) -> int:
	return ROSTER.get(unit_class, 0) - slot.armies[army].fallen.get(unit_class, 0)

## Bringing officers home always stays possible: the first level of each army is a classic one,
## needs no officers, and pays gold every time it is won.
static func ransom(slot: Dictionary, army: String, unit_class: String) -> String:
	if slot.armies[army].fallen.get(unit_class, 0) < 1:
		return "shop.unknown"
	if slot.gold < RANSOM[unit_class]:
		return "shop.no_gold"
	_spend(slot, RANSOM[unit_class])
	slot.armies[army].fallen[unit_class] -= 1
	if slot.armies[army].fallen[unit_class] == 0:
		slot.armies[army].fallen.erase(unit_class)
	slot.stats.ransoms += 1
	return ""

static func undo_allowed(slot: Dictionary) -> bool:
	return not slot.hardcore

# Achievements

static func achievements() -> Array:
	return table("achievements").get("achievements", [])

static func achievement_progress(slot: Dictionary, id: String) -> Dictionary:
	var a = _index("achievements", "achievements").get(id, {})
	if a.is_empty():
		return {}
	var value = slot.stats.get(a.stat, 0)
	return {"value": a.goal if slot.achievements.has(id) else mini(value, a.goal), "goal": a.goal, "done": slot.achievements.has(id)}

## Unlocks and pays everything that was reached; returns the new ids.
static func check_achievements(slot: Dictionary) -> Array:
	var out = []
	for a in achievements():
		if not slot.achievements.has(a.id) and slot.stats.get(a.stat, 0) >= a.goal:
			slot.achievements[a.id] = int(Time.get_unix_time_from_system())
			_earn(slot, a.gold)
			out.append(a.id)
	return out
