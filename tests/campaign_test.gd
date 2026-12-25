extends SceneTree
## Campaign, objectives, tutorial, texts and progress.
## godot --headless --path . -s res://tests/campaign_test.gd -- [quick] [level ids…] [tries=N] [nodes=N] [all]
## Without "quick" a strong AI plays the player's side of every level against the level's own opponent,
## up to `tries` times or until it wins once; "all" plays every try, to see more objectives met,
## and "hidden" also takes any action that completes the hidden objective.

const TYPES = ["win", "turns", "losses", "keep", "kill", "kill_special", "mercy", "abilities", "no_abilities", "ultimate", "promote",
	"castle", "king_still", "king_unhurt", "slayer", "finish", "first_blood", "visit", "no_undo"]
const ARENAS = ["royal", "crypt", "forest", "volcano", "temple", "citadel"]

## A match that ends by the action itself keeps the winner's turn, so a win has to be signed by the
## ply. FantasyAI scored such wins as losses when this was written; the correction does no harm once fixed.
class Fair extends FantasyAI:
	var side_played = 0
	func _search(depth: int, alpha: int, beta: int, ply: int) -> int:
		var result = m.s[Match.RESULT]
		if result:
			var to_move = (1 if side_played == 0 else -1) * (1 if ply % 2 == 0 else -1)
			return 0 if result == 2 else (WIN - ply) * result * to_move
		return super._search(depth, alpha, beta, ply)

## Stands in for a player who reads the goal: the same search, but the goal weighs more.
class Seeker extends Fair:
	func _goal(cond: Dictionary, side: int) -> int:
		var value = super._goal(cond, side)
		if side != side_played:
			return value
		if cond.type == 5:
			var color = 1 - side * 2
			for q in cond.squares:
				if m.s[q] * color > 0:
					value += 90
			return value + m.s[Match.HOLD + side] * 120
		return value * 3

var failures = 0
var texts = {}

func check(ok: bool, label: String) -> bool:
	if not ok:
		failures += 1
		printerr("FAILED: " + label)
	return ok

func same(actual, expected, label: String) -> bool:
	return check(typeof(actual) == typeof(expected) and actual == expected, "%s: expected %s, got %s" % [label, expected, actual])

func _initialize():
	var words = OS.get_cmdline_user_args()
	load_texts()
	test_texts()
	test_levels()
	test_unlocks()
	test_objectives()
	test_tutorial()
	test_shop()
	test_rewards()
	test_hardcore()
	test_achievements()
	if not "quick" in words:
		simulate(words)
	print("Campaign test failures: ", failures)
	quit(1 if failures else 0)

# Texts

func load_texts() -> void:
	for file in DirAccess.get_files_at("res://locale"):
		if not file.ends_with(".csv"):
			continue
		var input = FileAccess.open("res://locale/" + file, FileAccess.READ)
		var head = input.get_csv_line()
		same(Array(head), ["keys", "en", "es"], file + " header")
		while not input.eof_reached():
			var row = input.get_csv_line()
			if row.size() == 1 and row[0] == "":
				continue
			if file == "campaign.csv":
				check(row.size() == 3 and row[0] != "" and row[1].strip_edges() != "" and row[2].strip_edges() != "", "campaign.csv row is complete: " + row[0])
				check(not texts.has(row[0]), "key appears once: " + row[0])
			if row.size() == 3:
				texts[row[0]] = [row[1], row[2]]

func collect(value, out: Dictionary) -> void:
	if value is Dictionary:
		for key in value:
			if key in ["name", "desc", "intro", "outro", "text", "hint"] and value[key] is String:
				out[value[key]] = true
			else:
				collect(value[key], out)
	elif value is Array:
		for v in value:
			collect(v, out)

func count_words(text: String) -> int:
	return text.split(" ", false).size()

func placeholders(text: String) -> Array:
	var found = []
	var regex = RegEx.create_from_string("\\{(\\w+)\\}")
	for m in regex.search_all(text):
		found.append(m.get_string(1))
	found.sort()
	return found

func test_texts() -> void:
	var used = {}
	for name in ["campaign", "achievements", "tutorial", "cosmetics"]:
		collect(Progress.table(name), used)
	for c in Progress.table("campaign").campaigns:
		for key in c.chapters:
			used[key] = true
	for key in used:
		check(texts.has(key), "text exists: " + key)
	for script in ["progress", "objectives", "save_game"]:
		var source = FileAccess.get_file_as_string("res://scripts/core/%s.gd" % script)
		for m in RegEx.create_from_string("\"(shop\\.\\w+)\"").search_all(source):
			check(texts.has(m.get_string(1)), "text exists: " + m.get_string(1))
	for key in texts:
		same(placeholders(texts[key][0]), placeholders(texts[key][1]), "same placeholders in both languages: " + key)
	for l in Progress.levels():
		for language in range(2):
			var intro = count_words(texts[l.intro][language])
			var outro = count_words(texts[l.outro][language])
			check(intro >= 60 and intro <= 110, "%s intro has %d words" % [l.id, intro])
			check(outro >= 40 and outro <= 80, "%s outro has %d words" % [l.id, outro])
		check(texts[l.name][0] != texts[l.name][1] and texts[l.intro][0] != texts[l.intro][1], l.id + " is translated")
	print("Texts: %d keys used by data, %d in all files" % [used.size(), texts.size()])

# Levels

func action_list(game) -> Array:
	return game.position.legal_moves() if game is ChessMatch else game.legal_actions()

func turn_of(game) -> int:
	return game.position.turn if game is ChessMatch else game.turn

func test_levels() -> void:
	var slot = Progress.new_slot()
	var goals = {}
	var arenas = {}
	var bosses = {}
	same(Progress.levels().size(), 30, "level count")
	for army in Progress.ARMIES:
		var road = Progress.levels(army)
		same(road.size(), 15, army + " level count")
		var points = []
		for i in range(road.size()):
			var l = road[i]
			same(l.id, "%s_%02d" % [army, i + 1], "id")
			same(l.index, i + 1, "index")
			same(l.chapter, i / 5 + 1, l.id + " chapter")
			same(l.boss, i % 5 == 4, l.id + " boss at the end of the chapter")
			points.append(Vector2(l.map[0], l.map[1]))
			check(Rect2(0.04, 0.04, 0.92, 0.9).has_point(points[-1]), l.id + " is on the map")
			for j in range(i):
				check(points[j].distance_to(points[i]) > 0.095, "%s is apart from level %d on the map" % [l.id, j + 1])
			for j in range(i - 2):
				check(Geometry2D.segment_intersects_segment(points[i - 1], points[i], points[j], points[j + 1]) == null, "%s: road does not cross itself" % l.id)
			check(l.arena in ARENAS, l.id + " arena")
			arenas[l.arena] = true
			check(l.difficulty in [0, 1, 2], l.id + " difficulty")
			check(l.rewards.gold > 0 and l.rewards.xp > 0, l.id + " rewards")
			check(l.rewards.item == "" or not Progress.item(l.rewards.item).is_empty(), l.id + " reward item exists")
			check(l.rewards.item == "" or Progress.item(l.rewards.item).army in ["", army], l.id + " reward item fits the army")
			same(l.stars.size(), 3, l.id + " stars")
			for o in l.stars + [l.hidden]:
				check_objective(l, o)
			check_illustration(l)
			var game = Progress.create_match(slot, l.id)
			if not check(game != null, l.id + " loads"):
				continue
			var color = Progress.COLOR[army]
			same(turn_of(game), color, l.id + " player moves first")
			check(action_list(game).size() >= 3, l.id + " has actions")
			var tracker = Objectives.create(game, l)
			same(tracker.outcome(game), "", l.id + " is not decided at the start")
			var type = l.config.get("victory", {}).get(str(color), {}).get("type", "") if l.fantasy else "classic_" + l.config.victory.type
			goals[type] = goals.get(type, 0) + 1
			if l.fantasy:
				var kings = 0
				for square in range(64):
					var unit = game.unit_at(square)
					if unit and unit.kind == 6 and unit.color == color:
						kings += 1
				same(kings, 1, l.id + " player has one king")
				for side in l.config.get("loadouts", {}):
					for unit_class in l.config.loadouts[side].skills:
						for id in l.config.loadouts[side].skills[unit_class]:
							check(not Progress.skill(id).is_empty(), "%s enemy skill %s exists" % [l.id, id])
				if l.boss:
					for s in l.config.specials:
						if FantasyData.special(s.id).boss:
							bosses[s.id] = true
	same(bosses.size(), 6, "six different bosses")
	same(arenas.size(), 6, "all arenas used")
	for type in ["king", "survive", "capture_kind", "capture_special", "reach", "hold", "annihilate", "escort", "classic_checkmate", "classic_survive", "classic_promote"]:
		check(goals.has(type), "victory type used: " + type)
	print("Goals: ", goals)

func check_objective(l: Dictionary, o: Dictionary) -> void:
	check(o.type in TYPES, "%s objective type %s" % [l.id, o.type])
	check(texts.has(o.text), "objective text " + o.text)
	for name in placeholders(texts.get(o.text, ["", ""])[0]):
		check(o.has(name), "%s objective has %s" % [l.id, name])
	check(Objectives.describe(l.goal) != "", l.id + " goal text")
	if not l.fantasy:
		check(not o.type in ["abilities", "ultimate", "king_unhurt", "kill_special", "no_abilities"], "%s classic objective %s" % [l.id, o.type])
	if o.type == "visit":
		check(l.fantasy, l.id + " visit is for fantasy")
	if o.type in ["slayer", "finish", "keep"]:
		# The player has to own such a piece.
		var kind = Objectives.CLASSES.find(o.kind)
		var tracker = Objectives.create(Progress.create_match(Progress.new_slot(), l.id), l)
		check(kind > 0 and tracker.start.values().any(func(u): return u.kind == kind and u.color == tracker.color), "%s player has a %s" % [l.id, o.kind])

func check_illustration(l: Dictionary) -> void:
	var scene = l.illustration
	check(scene.arena == l.arena and scene.camera.from.size() == 3 and scene.camera.look.size() == 3, l.id + " illustration camera")
	var squares = []
	for p in scene.pieces:
		check(p.army in Progress.ARMIES and p["class"] in Progress.CLASSES and p.square >= 0 and p.square < 64, l.id + " illustration piece")
		check(p.pose in ["idle", "walk", "attack", "hit"], l.id + " pose " + p.pose)
		check(not p.square in squares, l.id + " illustration squares are free")
		squares.append(p.square)
	check(squares.size() >= 3, l.id + " illustration has a scene")

func test_unlocks() -> void:
	for army in Progress.ARMIES:
		# Winning in the order offered finishes the campaign.
		var slot = Progress.new_slot()
		for i in range(15):
			var id = Progress.next_level(slot, army)
			if check(id != "", "a level is open"):
				slot.levels[id] = {"won": true, "stars": [true, false, false], "hidden": false, "wins": 1, "tries": 1, "best_turns": 9}
		same(Progress.next_level(slot, army), "", army + " campaign can be finished")
		# From any reachable set of victories with one stubborn level per chapter, the end stays reachable.
		for stubborn in range(4):
			slot = Progress.new_slot()
			var moved = true
			while moved:
				moved = false
				for l in Progress.levels(army):
					if (l.index - 1) % 5 != stubborn and not Progress.won(slot, l.id) and Progress.unlocked(slot, l.id):
						slot.levels[l.id] = {"won": true, "stars": [true, false, false], "hidden": false, "wins": 1, "tries": 1, "best_turns": 9}
						moved = true
			var expected = 0 if stubborn == 0 else 12
			same(slot.levels.size(), expected, "%s without level %d of each chapter" % [army, stubborn + 1])
		slot = Progress.new_slot()
		same(Progress.levels(army).filter(func(l): return Progress.unlocked(slot, l.id)).size(), 1, "a new slot opens one level")

# Objectives

func test_objectives() -> void:
	# A scripted classic game: castling, en passant, promotion, capture counts, undo.
	var game = ChessMatch.from_fen("4k3/1P4p1/8/4Pp2/8/8/8/4K2R w K f6 0 1")
	var o = Objectives.create(game, {}, 1)
	for step in [["e5", "f6"], ["g7", "f6"], ["e1", "g1"], ["e8", "d7"], ["b7", "b8"], ["d7", "e7"]]:
		var action = {}
		for m in game.position.legal_moves():
			if ChessPosition.square_name(m.from) == step[0] and ChessPosition.square_name(m.to) == step[1] and m.promotion in [0, 5]:
				action = m
		var by = game.position.turn
		o.record(by, action, game.play_events(action))
	var f = o.facts()
	same([f.turns, f.en_passant, f.castles, f.promotions, f.killed_total, f.lost_total], [3, 1, 1, 1, 1, 1], "classic facts")
	same(f.slayers, {1: 1}, "a pawn made the capture")
	same(f.first_blood, 1, "first capture")
	check(f.king_moved or f.castles == 1, "castling moves the king")
	var copy = Objectives.from_dict(JSON.parse_string(JSON.stringify(o.to_dict())))
	same(var_to_str(copy.facts()), var_to_str(f), "facts survive saving")
	o.undo(2)
	game.undo()
	game.undo()
	same(o.facts().promotions, 0, "undo removes facts")
	same(o.undos, 1, "undo is counted")
	same(Objectives.met({"type": "no_undo"}, o.facts(), o.undos), false, "no_undo")
	for bad in [{}, {"level": "", "start": {}, "log": [1]}, {"level": "x", "start": {}, "log": []}, {"level": "", "start": {"3": 4}, "log": []}, {"level": "", "start": {}, "log": [{"c": 1, "e": [4]}]}]:
		same(Objectives.from_dict(bad), null, "damaged tracker is refused")
	# Fantasy facts against the engine's own counters.
	var slot = Progress.new_slot()
	for id in ["legion_08", "undead_13", "legion_15"]:
		var l = Progress.level(id)
		var m = Progress.create_match(slot, id)
		var t = Objectives.create(m, l)
		var ai = FantasyAI.new()
		ai.max_nodes = 60
		for ply in range(50):
			if m.status() != "":
				break
			ai.seed_value = ply
			var action = ai.choose(m, 0, 2000)
			var by = m.turn
			t.record(by, action, m.play(action))
		var units = replay(t)
		for square in range(64):
			var unit = m.unit_at(square)
			var mine = units.get(square, {})
			if not check(unit.is_empty() == mine.is_empty() and (unit.is_empty() or (unit.kind == mine.kind and unit.color == mine.color and unit.special == mine.special)),
					"%s: tracker agrees with the board on %d: %s / %s" % [id, square, unit, mine]):
				break
		same(t.facts().promotions, t.facts().promoted_at.size(), "promotions")
		var back = Objectives.from_dict(JSON.parse_string(JSON.stringify(t.to_dict())))
		same(var_to_str(back.facts()), var_to_str(t.facts()), id + " facts survive saving")

func replay(t: Objectives) -> Dictionary:
	var units = {}
	for square in t.start:
		units[square] = t.start[square].duplicate()
	for entry in t.log:
		for e in entry.e:
			match e.t:
				"move", "push", "castle":
					units[e.to] = units[e.from]
					units.erase(e.from)
				"promote":
					units[e.at].kind = e.kind
				"summon":
					units[e.at] = {"kind": e.kind, "color": e.color, "special": ""}
				"death":
					units.erase(e.at)
	return units

# Tutorial

func test_tutorial() -> void:
	var lessons = Progress.table("tutorial").lessons
	same(lessons.size(), 17, "lesson count")
	same(Progress._index("achievements", "achievements").graduate.goal, lessons.size(), "graduation needs every lesson")
	for lesson in lessons:
		var game = null
		for step in lesson.steps:
			var label = "%s %s" % [lesson.id, step.text]
			if step.wanted.type == "buy_skill":
				var tree = Progress.skills_for("legion", step.wanted["class"]).filter(func(s): return s.tier == step.wanted.tier)
				var slot = Progress.new_slot()
				check(tree.size() == 2 and Progress.buy_skill(slot, tree[0].id) == "", label + ": a new player can afford it")
				continue
			if step.has("fen"):
				game = ChessMatch.from_fen(step.fen)
			elif step.has("config"):
				game = FantasyMatch.create(step.config)
			if not check(game != null, label + ": position loads"):
				break
			var good = []
			var others = 0
			for action in action_list(game):
				var after = game.copy()
				after.play(action)
				if Objectives.accepts(step.wanted, action, after):
					good.append(action)
				else:
					others += 1
			if not check(good.size() >= 1, label + ": can be done"):
				break
			check(others >= 1, label + ": something else is possible too")
			game.play(good[0])
			if step.has("reply"):
				var answer = action_list(game).filter(func(m): return m.get("from") == step.reply.from and m.get("to") == step.reply.to)
				if check(answer.size() == 1, label + ": reply is legal"):
					game.play(answer[0])

# Shop

func ledger(slot: Dictionary, label: String) -> void:
	same(slot.stats.gold_earned - slot.stats.gold_spent, slot.gold, label + ": gold adds up")
	var spent = 0
	for army in Progress.ARMIES:
		for unit_class in slot.armies[army].skills:
			for id in slot.armies[army].skills[unit_class]:
				spent += Progress.skill(id).xp
	same(slot.stats.xp_earned - spent, slot.xp, label + ": experience adds up")
	check(slot.gold >= 0 and slot.xp >= 0, label + ": nothing below zero")

func test_shop() -> void:
	var slot = Progress.new_slot()
	ledger(slot, "new slot")
	var tree = Progress.skills_for("legion", "pawn").filter(func(s): return s.branch == 0)
	same(tree.size(), 3, "three skills per branch")
	same(Progress.buy_skill(slot, tree[1].id), "shop.requires_skill", "prerequisite")
	same(Progress.buy_skill(slot, tree[0].id), "", "first skill")
	same(Progress.buy_skill(slot, tree[0].id), "shop.owned", "no double purchase")
	same(Progress.buy_skill(slot, tree[1].id), "shop.no_xp", "not enough experience")
	Progress._earn(slot, 5000, 5000)
	same(Progress.buy_skill(slot, tree[1].id), "", "second skill")
	same(Progress.refund_skill(slot, tree[0].id), "shop.needed_by_skill", "refund order")
	ledger(slot, "after skills")
	same(Progress.refund_class(slot, "legion", "pawn"), tree[0].xp + tree[1].xp, "refund gives all back")
	same(slot.xp, 5100, "experience after refund")
	ledger(slot, "after refund")
	same(Progress.equip(slot, "legion", "rook", "siege_maul"), "shop.no_copy", "cannot wear what is not owned")
	same(Progress.buy_item(slot, "siege_maul"), "", "buy")
	same(slot.gold, 5100 - Progress.item("siege_maul").gold, "price is paid")
	same(Progress.equip(slot, "legion", "rook", "siege_maul"), "", "equip")
	same(Progress.equip(slot, "legion", "queen", "siege_maul"), "shop.no_copy", "one copy, one wearer")
	same(Progress.equip(slot, "undead", "queen", "siege_maul"), "", "the other army may borrow it")
	same(Progress.equip(slot, "legion", "pawn", "crown_of_echoes"), "shop.wrong_class", "class limits")
	same(Progress.equip(slot, "undead", "pawn", "sunsteel_lance"), "shop.wrong_class", "army limits")
	same(Progress.battle_config(slot, "legion_03").loadouts["1"].equipment, {"rook": {"weapon": "siege_maul"}}, "loadout reaches the battle")
	Progress.unequip(slot, "legion", "rook", "weapon")
	same(Progress.free_copies(slot, "legion", "siege_maul"), 1, "unequip frees the copy")
	var free = 0
	for c in Progress.table("cosmetics").items:
		check(c.type in Progress.COSMETIC_TYPES, c.id + " type")
		check(c.get("needs", "") == "" or not Progress.level(c.needs).is_empty(), c.id + " needs a real level")
		if c.get("free", false):
			free += 1
			check(c.id in slot.cosmetics, c.id + " is free")
	same(Progress.buy_cosmetic(slot, "crystal"), "shop.needs_level", "locked cosmetic")
	same(Progress.choose_cosmetic(slot, "legion", "weapon_gilded"), "shop.not_owned", "choose needs buying")
	same(Progress.buy_cosmetic(slot, "weapon_gilded"), "", "buy cosmetic")
	same(Progress.choose_cosmetic(slot, "legion", "weapon_gilded"), "", "choose cosmetic")
	same(Progress.look(slot, "legion").weapon_style, "weapon_gilded", "look")
	same(Progress.look(slot, "undead").effect, "effect_ghost", "default look")
	same(Progress.choose_cosmetic(slot, "undead", "effect_dawn"), "shop.wrong_class", "army cosmetic")
	ledger(slot, "after shopping")
	# Random shopping never creates or loses money.
	var random = RandomNumberGenerator.new()
	random.seed = 4
	var skills = Progress.table("skills").skills
	var items = Progress.table("equipment").items
	for i in range(600):
		match random.randi() % 5:
			0: Progress.buy_skill(slot, skills[random.randi() % skills.size()].id)
			1: Progress.refund_skill(slot, skills[random.randi() % skills.size()].id)
			2: Progress.buy_item(slot, items[random.randi() % items.size()].id)
			3: Progress.equip(slot, Progress.ARMIES[random.randi() % 2], Progress.CLASSES[random.randi() % 6], items[random.randi() % items.size()].id)
			4: Progress._earn(slot, random.randi() % 40, random.randi() % 60)
	ledger(slot, "after 600 random actions")
	same(var_to_str(Progress.sanitize(slot).armies), var_to_str(slot.armies), "a valid slot passes unchanged")
	same(Progress.sanitize(slot).gold, slot.gold, "gold passes unchanged")

func won_report(stars: Array, hidden: bool, extra: Dictionary = {}) -> Dictionary:
	var f = {"turns": 9, "killed_total": 3, "lost_total": 0, "lost_officers": {}, "killed": {6: 1}, "checkmate": true}
	f.merge(extra, true)
	return {"outcome": "win", "stars": stars, "hidden": hidden, "facts": f}

func test_rewards() -> void:
	var slot = Progress.new_slot()
	var l = Progress.level("legion_01")
	var got = Progress.finish(slot, l.id, won_report([true, false, true], false))
	same([got.first, got.gold, got.xp], [true, l.rewards.gold + 2 * Progress.STAR_GOLD, l.rewards.xp], "first victory")
	check("first_victory" in got.achievements and "not_a_scratch" in got.achievements, "achievements after a flawless victory")
	ledger(slot, "after a victory")
	got = Progress.finish(slot, l.id, won_report([true, true, false], true))
	same([got.first, got.stars, got.hidden], [false, [false, true, false], true], "only new stars are paid")
	same(got.gold, l.rewards.gold / 5 + Progress.STAR_GOLD + Progress.HIDDEN_GOLD, "repeat reward")
	same(Progress.level_state(slot, l.id).stars, [true, true, true], "stars add up over attempts")
	same(slot.stats.perfect_levels, 1, "perfect level")
	var gold = slot.gold
	got = Progress.finish(slot, l.id, {"outcome": "loss", "stars": [false, false, false], "hidden": false, "facts": {"turns": 4}})
	same(slot.gold, gold, "a defeat pays nothing")
	check(Progress.level_state(slot, l.id).won, "a defeat takes nothing away")
	got = Progress.finish(slot, "legion_02", won_report([true, false, false], false))
	same([got.item, slot.items.get("padded_mail")], ["padded_mail", 1], "reward item")
	got = Progress.finish(slot, "", won_report([], false), {"fantasy": true, "difficulty": 2})
	same([slot.stats.wins_hard, slot.stats.wins_fantasy, got.gold], [1, 1, 0], "quick play counts for achievements")
	Progress.finish(slot, "", won_report([], false), {"shared": true})
	same(slot.stats.battles, 5, "two people on one device do not count")
	ledger(slot, "after rewards")

func test_hardcore() -> void:
	for army in Progress.ARMIES:
		var color = Progress.COLOR[army]
		same(Progress.level(army + "_01").fantasy, false, army + " first level is classic, so it needs no officers")
		var slot = Progress.new_slot("", true)
		same(Progress.undo_allowed(slot), false, "no undo in hardcore")
		var id = army + "_03"
		var lost = {"knight": 2, "bishop": 2, "rook": 2, "queen": 1}
		var got = Progress.finish(slot, id, {"outcome": "loss", "stars": [false, false, false], "hidden": false, "facts": {"lost_officers": lost}})
		same(got.fallen, lost, "officers fall")
		got = Progress.finish(slot, id, {"outcome": "loss", "stars": [false, false, false], "hidden": false, "facts": {"lost_officers": lost}})
		same(got.fallen, {}, "nobody falls twice")
		# With every officer gone, all levels still start and the player still has a full number of units.
		for l in Progress.levels(army):
			var normal = Progress.create_match(Progress.new_slot(), l.id)
			var weak = Progress.create_match(slot, l.id)
			if not check(weak != null and action_list(weak).size() > 0, l.id + " starts without officers"):
				continue
			same(Objectives.create(weak, l).outcome(weak), "", l.id + " is not lost without officers")
			if l.fantasy:
				var count = func(m): return range(64).filter(func(q): return m.unit_at(q).get("color", 0) == color).size()
				same(count.call(weak), count.call(normal), l.id + " recruits fill the ranks")
			else:
				same(weak.position.to_fen(), normal.position.to_fen(), l.id + " classic levels are not affected")
		# Money for the ransom can always be earned: replay the first level until everybody is home.
		slot.gold = 0
		slot.stats.gold_spent = slot.stats.gold_earned
		same(Progress.ransom(slot, army, "queen"), "shop.no_gold", "ransom costs gold")
		var games = 0
		while not slot.armies[army].fallen.is_empty() and games < 200:
			games += 1
			Progress.finish(slot, army + "_01", won_report([true, false, false], false))
			for unit_class in slot.armies[army].fallen.keys():
				Progress.ransom(slot, army, unit_class)
		check(slot.armies[army].fallen.is_empty(), army + ": everybody can be ransomed by replaying level 1")
		print("Hardcore %s: %d easy victories pay for a complete army" % [army, games])
		ledger(slot, "after ransoms")
	var soft = Progress.new_slot()
	Progress.finish(soft, "legion_03", {"outcome": "loss", "stars": [false, false, false], "hidden": false, "facts": {"lost_officers": {"queen": 1}}})
	same(soft.armies.legion.fallen, {}, "normal mode has no lasting losses")

func test_achievements() -> void:
	var list = Progress.achievements()
	check(list.size() >= 24, "at least 24 achievements")
	var reach = {"levels_legion": 15, "levels_undead": 15, "stars": 90, "hidden": 30, "bosses": 6, "chapters": 6, "campaigns": 2, "perfect_levels": 30, "hardcore_levels": 30,
		"tutorials": 17, "skills": Progress.table("skills").skills.size()}
	var paid = Progress.table("cosmetics").items.filter(func(c): return not c.get("free", false)).size()
	reach.cosmetics = paid
	var slot = Progress.new_slot()
	for a in list:
		check(a.stat in Progress.STATS, a.id + " stat exists")
		check(a.goal > 0 and a.goal <= reach.get(a.stat, 1000000), a.id + " can be reached")
		slot.stats[a.stat] = maxi(slot.stats[a.stat], a.goal - 1)
	same(Progress.check_achievements(slot).filter(func(id): return Progress._index("achievements", "achievements")[id].goal - 1 == slot.stats[Progress._index("achievements", "achievements")[id].stat]), [], "nothing unlocks one short")
	for a in list:
		slot.stats[a.stat] = maxi(slot.stats[a.stat], a.goal)
	Progress.check_achievements(slot)
	same(slot.achievements.size(), list.size(), "everything unlocks at its goal")
	same(Progress.check_achievements(slot), [], "only once")
	# Winning every level perfectly gives the campaign achievements through the normal path.
	slot = Progress.new_slot()
	for l in Progress.levels():
		Progress.finish(slot, l.id, won_report([true, true, true], true))
	for id in ["boss_all", "oath_kept", "name_remembered", "both_verses", "constellation", "nothing_hidden", "perfectionist"]:
		check(slot.achievements.has(id), id + " by playing")
	ledger(slot, "after both campaigns")
	print("Perfect run of both campaigns: %d gold, %d experience, %d items" % [slot.gold, slot.xp, slot.items.size()])

# Playthrough

func simulate(words: Array) -> void:
	var tries = 4
	var nodes = 700
	var every = "all" in words
	var curious = "hidden" in words
	var only = []
	for word in words:
		if word.begins_with("tries="):
			tries = int(word.get_slice("=", 1))
		elif word in ["all", "hidden"]:
			continue
		elif word.begins_with("nodes="):
			nodes = int(word.get_slice("=", 1))
		else:
			only.append(word)
	var beaten = 0
	var seen_stars = 0
	var count = 0
	var seen_hidden = 0
	for l in Progress.levels():
		if only and not l.id in only:
			continue
		count += 1
		var started = Time.get_ticks_msec()
		var results = []
		var stars = [false, false, false]
		var hidden = false
		for attempt in range(tries):
			var r = play_level(l, attempt, nodes, curious)
			results.append("%s/%d %s" % [r.outcome, r.facts.turns, r.reason])
			if r.outcome == "win":
				hidden = hidden or r.hidden
				for i in range(3):
					stars[i] = stars[i] or r.stars[i]
				if not every and (hidden or not curious):
					break
		var won = results.any(func(r): return r.begins_with("win"))
		if check(won, l.id + " was beaten by the AI"):
			beaten += 1
		seen_stars += stars.count(true)
		seen_hidden += int(hidden)
		print("%s d%d %s stars %s hidden %s %.0fs" % [l.id, l.difficulty, results, stars.map(func(s): return int(s)), int(hidden), (Time.get_ticks_msec() - started) / 1000.0])
	print("Playthrough: %d of %d levels won, %d of %d stars and %d of %d hidden objectives met without aiming for them" % [beaten, count, seen_stars, count * 3, seen_hidden, count])

func play_level(l: Dictionary, attempt: int, nodes: int, curious: bool) -> Dictionary:
	var game = Progress.create_match(Progress.new_slot(), l.id)
	var tracker = Objectives.create(game, l)
	var player = Seeker.new() if l.fantasy else ChessAI.new()
	var enemy = Fair.new() if l.fantasy else ChessAI.new()
	if l.fantasy:
		player.side_played = 0 if tracker.color == 1 else 1
		enemy.side_played = 1 - player.side_played
	player.max_nodes = nodes + nodes * attempt / 3 if l.fantasy else 60000
	enemy.max_nodes = nodes / 3 if l.fantasy else nodes
	for ply in range(180):
		if tracker.outcome(game) != "":
			break
		var mine = turn_of(game) == tracker.color
		var ai = player if mine else enemy
		ai.seed_value = attempt * 1000 + ply
		var by = turn_of(game)
		var action = ai.choose(game, 2 if mine else l.difficulty, 20000)
		if mine and curious:
			var done = Objectives.met(l.hidden, tracker.facts())
			if action.get("type") == "ability" and (l.hidden.type == "no_abilities" or (l.hidden.type == "ultimate" and not done)):
				# Saves the mana.
				var poor = game.copy()
				poor.s[FantasyMatch.MANA + player.side_played] = 0
				action = player.choose(poor, 2, 20000)
			action = tempting(game, tracker, l.hidden, action)
		var events = game.play_events(action) if game is ChessMatch else game.play(action)
		if not check(not events.is_empty(), l.id + " AI action is legal"):
			break
		tracker.record(by, action, events)
	var r = tracker.report(game)
	r.reason = game.status() if game is ChessMatch else game.reason
	return r

## An action that completes the hidden objective right now, or else the one the AI chose.
func tempting(game, tracker: Objectives, wish: Dictionary, chosen: Dictionary) -> Dictionary:
	if not wish.type in ["visit", "ultimate", "castle", "promote", "slayer", "finish"] or (wish.type != "finish" and Objectives.met(wish, tracker.facts())):
		return chosen
	for a in action_list(game):
		var after = game.copy()
		var events = after.play_events(a) if game is ChessMatch else after.play(a)
		tracker.record(tracker.color, a, events)
		var good = Objectives.met(wish, tracker.facts()) and (wish.type != "finish" or tracker.outcome(after) == "win") and tracker.outcome(after) != "loss"
		tracker.log.pop_back()
		if good:
			return a
	if wish.type == "promote" and game is ChessMatch:
		for a in action_list(game):
			var after = game.copy()
			after.play(a)
			if absi(game.position.board[a.from]) == 1 and not after.position.attacked(a.to, -tracker.color):
				return a
	return chosen
