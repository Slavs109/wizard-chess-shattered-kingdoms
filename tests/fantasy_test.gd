extends SceneTree
## Every ability, status, hazard, equipment item, skill node, special and victory type is checked by
## what it does to a match, not by reading its data.

const Match = preload("res://scripts/fantasy/fantasy_match.gd")
const HP = 64
const MAX = 128
const SH = 192
var failures = 0
var checks = 0

func expect(actual, expected, label: String):
	checks += 1
	if actual != expected:
		failures += 1
		push_error("%s: expected %s got %s" % [label,expected,actual])

func scene(units: Dictionary, extra: Dictionary = {}) -> FantasyMatch:
	var board = []
	board.resize(64)
	board.fill(0)
	for at in units:
		board[at] = units[at]
	var config = {"board": board, "mana": 10}
	config.merge(extra, true)
	return FantasyMatch.create(config)

func tough(m: FantasyMatch, squares: Array, hp: int = 500):
	for at in squares:
		m.s[HP + at] = hp
		m.s[MAX + at] = maxi(hp, 500)

func cast(m: FantasyMatch, id: String, from: int, target: int) -> Array:
	var events = m.play({"type":"ability","id":id,"from":from,"target":target})
	expect(events.is_empty(), false, "cast "+id)
	return events

func go(m: FantasyMatch, from: int, to: int) -> Array:
	var events = m.play({"type":"move","from":from,"to":to})
	expect(events.is_empty(), false, "move %d-%d" % [from,to])
	return events

func hp(m: FantasyMatch, at: int) -> int:
	return m.unit_at(at).get("hp", 0)

func has_status(m: FantasyMatch, at: int, id: String) -> int:
	return m.unit_at(at).get("statuses", {}).get(id, 0)

func times(events: Array, type: String) -> int:
	return events.filter(func(e): return e.t == type).size()

const UNDEAD = {"loadouts": {"1": {"army":"undead"}, "-1": {"army":"legion"}}}

func combat():
	var m = scene({0:-6, 63:6, 27:4, 24:-1, 3:-4}, UNDEAD.merged({"mana":5}))
	expect(go(m, 27, 24).map(func(e): return e.t), ["attack","damage","death","mana","move","mana"], "a lethal strike captures")
	expect(m.unit_at(24).kind, 4, "attacker takes the square")
	m = scene({0:-6, 63:6, 35:1, 26:-4})
	expect(m.preview(35, 26), {"damage":30,"lethal":false,"blocked":false}, "preview")
	expect(times(go(m, 35, 26), "move"), 0, "a surviving victim holds its square")
	expect([hp(m, 26), m.unit_at(35).kind], [15, 1], "rook wounded, pawn stays")
	m = scene({0:-6, 63:6, 35:3, 26:-1})
	m.s[SH + 26] = 40
	go(m, 35, 26)
	expect([hp(m, 26), m.unit_at(26).shield], [20, 0], "shield absorbs first")
	# Formation, devotion, soul harvest, dead flesh.
	m = scene({0:-6, 63:6, 36:1, 35:4, 3:-4}, {"turn":-1})
	go(m, 3, 35)
	expect(m.unit_at(35).kind == 4 and hp(m, 35) == 0, false, "rook next to a pawn")
	m = scene({0:-6, 63:6, 36:1, 35:5, 3:-4}, {"turn":-1})
	go(m, 3, 35)
	expect(hp(m, 35), 5, "formation takes 5 off a rook strike on the queen")
	m = scene({0:-6, 63:6, 7:-1}, {"turn":-1})
	m.s[HP + 63] = 20
	go(m, 0, 1)
	expect(hp(m, 63), 25, "devotion heals the king")
	m = scene({0:-6, 63:6, 3:-4, 35:1}, {"turn":-1,"mana":0})
	m.s[HP + 3] = 20
	go(m, 3, 35)
	expect([m.mana(-1), hp(m, 35)], [1, 25], "soul harvest")
	m = scene({0:-6, 63:6, 7:-4})
	m._afflict(7, Match.POISON, 3)
	expect(has_status(m, 7, "poison"), 0, "dead flesh")
	# Chess movement details.
	m = scene({4:-6, 60:6, 63:4, 56:4})
	expect(m.legal_actions().filter(func(a): return a.get("flag") == "castle").size(), 2, "castling")
	expect(go(m, 60, 62).map(func(e): return e.t).slice(0, 2), ["move","castle"], "castling events")
	m = scene({4:-6, 60:6, 63:4, 56:4, 21:-4})
	expect(m.legal_actions().filter(func(a): return a.get("flag") == "castle").map(func(a): return a.to), [58], "cannot castle through an attack")
	m = scene({0:-6, 63:6, 28:1, 11:-1}, {"turn":-1})
	go(m, 11, 27)
	expect(m.play({"type":"move","from":28,"to":19})[0], {"t":"attack","from":28,"to":27,"style":"pawn"}, "en passant strikes the pawn")
	expect([m.s[27], m.s[19]], [0, 1], "en passant result")
	m = scene({7:-6, 63:6, 8:1})
	expect(m.play({"type":"move","from":8,"to":0,"promotion":2}).filter(func(e): return e.t == "promote"), [{"t":"promote","at":0,"kind":2,"color":1}], "promotion event")
	expect(m.unit_at(0).max_hp, 30, "promoted unit has its new body")
	m = scene({7:-6, 63:6, 8:1, 1:-4})
	expect(m.legal_actions().filter(func(a): return a.get("to") == 1).size(), 1, "no promotion on a strike that does not kill")
	# Check and mate.
	m = scene({0:-6, 63:6, 3:-4, 59:4, 60:4}, {"turn":-1})
	go(m, 3, 7)
	expect([m.in_check(1), m.status()], [true, ""], "check is announced")
	expect(m.legal_actions().any(func(a): return a.get("from") == 59), true, "check may be ignored")
	go(m, 59, 58)
	go(m, 7, 63)
	expect([m.status(), hp(m, 63)], ["", 15], "a king survives one strike and recovers a little")
	m = scene({0:-6, 8:-1, 9:-1, 63:6, 59:4}, {"mana":0})
	expect(go(m, 59, 3)[-1], {"t":"end","result":"white","reason":"checkmate"}, "checkmate")
	expect([m.play({"type":"pass"}), m.legal_actions()], [[], []], "nothing after the end")
	expect(m.undo() and m.status() == "", true, "undo a mate")
	m = scene({0:-6, 8:-1, 9:-1, 63:6, 59:4}, {"specials":[{"at":0,"id":"lich_sovereign"}]})
	go(m, 59, 3)
	expect(m.status(), "", "boss kings cannot be mated")
	# An ethereal unit neither checks nor strikes: no smothered mate by Phantom Ride.
	m = scene({4:-6, 3:-5, 5:-3, 11:-1, 12:-1, 13:-1, 44:2, 60:6}, UNDEAD.merged({"mana":3}))
	m._relocate(44, 29)
	cast(m, "phantom_ride", 29, 19)
	expect([m.status(), m.in_check(-1), has_status(m, 19, "ethereal") > 0], ["", false, true], "phantom ride gives no check")
	expect(m.play({"type":"move","from":12,"to":19}), [], "ethereal units cannot be struck")
	go(m, 3, 10)
	expect(m.play({"type":"move","from":19,"to":4}), [], "ethereal units cannot strike")
	expect(m.play({"type":"move","from":19,"to":34}).is_empty(), false, "ethereal units can move")
	# No opening ability can end the game on the first two turns.
	for actor in [1, -1]:
		var start = FantasyMatch.create({"turn": actor, "mana": 3})
		for action in start.legal_actions():
			if action.type == "ability":
				start.play(action)
				expect(start.status(), "", "no mate on turn one")
				start.undo()

func abilities():
	var m = scene({0:-6, 63:6, 35:1, 36:1, 28:4, 20:4})
	cast(m, "shield_wall", 35, 35)
	expect([m.unit_at(35).shield, m.unit_at(36).shield, m.unit_at(28).shield, m.unit_at(20).shield, m.mana(1)], [10,10,10,0,8], "shield_wall")
	expect(m.abilities_for(35)[0].cooldown_left, 4, "cooldown starts")
	m = scene({0:-6, 63:6, 35:2, 19:-4, 3:-4})
	var events = cast(m, "lance_charge", 35, 19)
	expect([m.unit_at(27).kind, hp(m, 11), m.s[19]], [2, 15, 0], "lance_charge")
	expect([times(events, "push"), times(events, "move")], [1, 1], "lance_charge events")
	m = scene({0:-6, 63:6, 35:2, 19:-4, 11:-4})
	cast(m, "lance_charge", 35, 19)
	expect(hp(m, 19), 5, "a blocked push hurts 10 more")
	m = scene({0:-6, 63:6, 35:3, 33:4})
	m.s[HP + 33] = 5
	m._afflict(33, Match.CURSE, 3)
	cast(m, "holy_light", 35, 33)
	expect([hp(m, 33), has_status(m, 33, "curse")], [35, 0], "holy_light")
	m = scene({0:-6, 63:6, 35:4, 27:-4, 28:-5, 19:-4})
	cast(m, "hammer_quake", 35, 35)
	expect([hp(m, 27), hp(m, 28), hp(m, 19), has_status(m, 27, "stun")], [25,30,45,1], "hammer_quake")
	expect(m.legal_actions().any(func(a): return a.get("from") in [27, 28]), false, "stunned units cannot act")
	go(m, 0, 1)
	expect(has_status(m, 27, "stun"), 0, "stun ends")
	m = scene({0:-6, 63:6, 35:5, 3:-5})
	cast(m, "arcane_bolt", 35, 3)
	expect([hp(m, 3), has_status(m, 3, "burn")], [15, 2], "arcane_bolt (25 and the first burn)")
	m = scene({0:-6, 63:6, 47:3, 45:3, 44:3})
	for at in [47, 44]:
		m.s[HP + at] = 10
	cast(m, "rally", 63, 63)
	expect([hp(m, 47), hp(m, 44), has_status(m, 45, "empower"), has_status(m, 44, "empower")], [20,10,2,0], "rally")
	m = scene({0:-6, 63:6, 59:5, 27:-4, 28:4, 36:-5, 11:-4})
	m.s[HP + 28] = 10
	cast(m, "dawn_judgment", 59, 27)
	expect([hp(m, 27), hp(m, 36), hp(m, 28), hp(m, 11), m.mana(1)], [15,20,30,45,2], "dawn_judgment")
	m.s[Match.MANA] = 10
	go(m, 0, 1)
	expect(m.abilities_for(59)[1].uses_left, 0, "ultimate only once")
	expect(m.play({"type":"ability","id":"dawn_judgment","from":59,"target":27}), [], "second ultimate refused")

	m = scene({0:-6, 63:6, 35:1, 19:-4}, UNDEAD)
	cast(m, "grave_grasp", 35, 19)
	expect([hp(m, 19), has_status(m, 19, "root")], [40, 2], "grave_grasp")
	expect(m.legal_actions().any(func(a): return a.type == "move" and a.from == 19), false, "rooted units cannot move")
	m = scene({0:-6, 63:6, 35:2, 19:-4, 34:-1, 36:-1}, UNDEAD)
	cast(m, "phantom_ride", 35, 27)
	expect([m.unit_at(27).kind, hp(m, 19), has_status(m, 19, "weaken")], [2, 35, 1], "phantom_ride")
	m = scene({0:-6, 63:6, 35:3, 17:-4}, UNDEAD)
	m.s[HP + 35] = 5
	cast(m, "life_drain", 35, 17)
	expect([hp(m, 17), hp(m, 35), has_status(m, 17, "curse")], [25, 25, 2], "life_drain")
	m = scene({0:-6, 63:6, 59:4, 27:-5}, UNDEAD)
	cast(m, "grave_chain", 59, 27)
	expect([m.s[27], hp(m, 51), has_status(m, 51, "weaken")], [0, 35, 2], "grave_chain")
	m = scene({0:-6, 63:6, 59:5, 27:-4, 20:-5, 30:-4}, UNDEAD)
	cast(m, "plague_cloud", 59, 27)
	expect([hp(m, 27), hp(m, 20), hp(m, 30), has_status(m, 20, "poison")], [25, 30, 45, 2], "plague_cloud (10 and the first poison)")
	m = scene({0:-6, 63:6}, UNDEAD)
	events = cast(m, "raise_dead", 63, 55)
	expect(events.filter(func(e): return e.t == "summon"), [{"t":"summon","at":55,"kind":1,"color":1,"special":""}], "raise_dead")
	m = scene({0:-6, 63:6, 46:-4}, UNDEAD)
	events = cast(m, "army_of_dead", 63, 63)
	expect([times(events, "summon"), hp(m, 46)], [2, 25], "army_of_dead")
	var full = {0:-6, 63:6}
	for i in range(15):
		full[32 + i] = 1
	m = scene(full, UNDEAD)
	expect(m.abilities_for(63)[0].targets, [], "unit cap stops summoning")

	# Abilities that only bosses and special units have.
	m = special_scene("gravewarden", 35, {})
	expect(times(cast(m, "bone_ring", 35, 35), "summon"), 2, "bone_ring")
	m = special_scene("bone_colossus", 35, {27:-4})
	cast(m, "colossus_slam", 35, 35)
	expect([hp(m, 19), m.s[27]], [20, 0], "colossus_slam")
	m = special_scene("lich_sovereign", 63, {42:-4, 39:-4})
	cast(m, "soul_storm", 63, 63)
	expect([hp(m, 42), hp(m, 39), has_status(m, 39, "silence")], [45, 30, 2], "soul_storm")
	expect(m.legal_actions().any(func(a): return a.type == "ability" and a.from == 39), false, "silenced units cannot cast")
	m = special_scene("banshee", 35, {19:-4})
	cast(m, "banshee_wail", 35, 35)
	expect([hp(m, 19), has_status(m, 19, "weaken")], [35, 2], "banshee_wail")
	m = special_scene("iron_castellan", 35, {27:1, 19:1}, {0:-6, 8:-4})
	cast(m, "iron_bastion", 35, 35)
	expect([m.unit_at(27).shield, has_status(m, 35, "ward")], [20, 2], "iron_bastion")
	m = special_scene("griffon_marshal", 35, {12:-4})
	cast(m, "griffon_dive", 35, 11)
	expect([hp(m, 12), m.unit_at(11).special], [25, "griffon_marshal"], "griffon_dive")
	m = special_scene("sun_sovereign", 63, {1:-4})
	cast(m, "sunfire", 63, 1)
	expect([hp(m, 1), has_status(m, 1, "burn")], [10, 2], "sunfire")
	m = special_scene("frost_sentinel", 35, {19:-4})
	cast(m, "frost_lock", 35, 19)
	expect([hp(m, 19), has_status(m, 19, "freeze")], [40, 1], "frost_lock")
	for a in FantasyData.abilities:
		var probe = scene({0:-6, 63:6, 35:1}, {"mana":0, "loadouts":{"1":{"army":a.army}}})
		expect(probe.legal_actions().any(func(x): return x.type == "ability"), false, "no mana, no abilities")

func special_scene(id: String, at: int, others: Dictionary, base: Dictionary = {0:-6}) -> FantasyMatch:
	var units = base.duplicate()
	units.merge(others)
	if at != 63:
		units[63] = 6
	units[at] = 6 if at == 63 else 4
	return scene(units, {"specials":[{"at":at,"id":id}], "loadouts":{"1":{"army":FantasyData.special(id).army}}})

func statuses():
	var m = scene({0:-6, 63:6, 7:-4})
	m._afflict(0, Match.STUN, 2)
	expect(has_status(m, 0, "stun"), 0, "kings resist control")
	for id in [["poison", 5, 35], ["burn", 15, 45]]:
		m = scene({0:-6, 62:6, 60:4}, {"turn":-1})
		m.s[SH + 60] = 10
		m.acting = -1
		m._afflict(60, FantasyData.STATUSES.find(id[0]), 1)
		m.s[HP + 60] = 15 if id[0] == "poison" else 15
		go(m, 0, 1)
		expect([hp(m, 60), m.unit_at(60).shield], [5, 10] if id[0] == "poison" else [15, 0], id[0]+" tick")
		go(m, 60, 59)
		expect(has_status(m, 59, id[0]), 0, id[0]+" ends")
	for id in [["weaken", 25], ["empower", 0], ["curse", 0], ["ward", 45], ["regen", 15]]:
		m = scene({0:-6, 63:6, 35:3, 26:-4})
		var on = 26 if id[0] in ["curse", "ward", "regen"] else 35
		m.s[HP + 26] = 45 if id[0] == "ward" else 50
		m.s[MAX + 26] = 60
		m._afflict(on, FantasyData.STATUSES.find(id[0]), 2)
		var events = go(m, 35, 26)
		match id[0]:
			"weaken": expect(hp(m, 26), 25, "weaken")
			"empower", "curse": expect(m.unit_at(26).get("kind"), 3 if id[0] == "empower" or id[0] == "curse" else 4, id[0]+" makes the strike lethal")
			"ward":
				expect([hp(m, 26), times(events, "block"), has_status(m, 26, "ward")], [45, 1, 0], "ward blocks once")
			"regen": expect(hp(m, 26), 20, "regen after a strike")
	m = scene({0:-6, 63:6, 35:3, 26:-4})
	m._afflict(26, Match.FREEZE, 3)
	expect(m.attacked(24, -1), false, "frozen units threaten nothing")
	m.s[HP + 26] = 45
	go(m, 35, 26)
	expect([hp(m, 26), has_status(m, 26, "freeze")], [5, 0], "a hit breaks the ice")
	m = scene({0:-6, 63:6, 35:3})
	m._afflict(35, Match.SILENCE, 2)
	expect([m.abilities_for(35)[0].ready, m.legal_actions().any(func(a): return a.get("from") == 35)], [false, true], "silence stops abilities only")
	m = scene({0:-6, 63:6, 35:3, 33:4})
	m.s[HP + 33] = 5
	m._afflict(35, Match.ROOT, 2)
	expect([m.legal_actions().any(func(a): return a.type == "move" and a.from == 35), m.abilities_for(35)[0].ready], [false, true], "root stops moves only")
	m = scene({0:-6, 63:6})
	m.s[Match.MASK + 63] = 1
	m.s[Match.ST + 63] = 1
	m.s[Match.MANA] = 0
	expect(m.legal_actions(), [{"type":"pass"}], "pass only when nothing else is possible")
	expect(m.play({"type":"pass"}).is_empty(), false, "pass plays")
	expect(m.turn, -1, "pass ends the turn")

func rounds(m: FantasyMatch, plies: int) -> Array:
	var all = []
	for i in range(plies):
		var king = m.s[Match.KING_AT + (0 if m.turn > 0 else 1)]
		all.append_array(go(m, king, king ^ 1))
	return all

func hazards():
	var base = {0:-6, 63:6, 35:4, 28:-4}
	var m = scene(base, {"hazards":[{"id":"falling_masonry","squares":[35,28]}]})
	expect(m.hazards(), [{"id":"falling_masonry","squares":[28,35],"turns":-1,"next":3}], "hazards list")
	rounds(m, 5)
	expect(hp(m, 35), 45, "masonry waits")
	var events = rounds(m, 1)
	expect([hp(m, 35), hp(m, 28), times(events, "hazard")], [30, 30, 1], "falling_masonry")
	m = scene(base, {"hazards":[{"id":"spike_trap","squares":[35]}]})
	rounds(m, 4)
	expect(hp(m, 35), 25, "spike_trap")
	m = scene(base, {"hazards":[{"id":"grave_mist","squares":[35,28]}]})
	rounds(m, 1)
	expect([has_status(m, 28, "poison"), has_status(m, 28, "weaken")], [0, 1], "mist does not poison the undead")
	rounds(m, 1)
	expect([hp(m, 35), has_status(m, 35, "poison") > 0], [45, true], "grave_mist")
	rounds(m, 2)
	expect(hp(m, 35), 35, "mist poison bites next turn")
	m = scene({0:-6, 63:6, 51:4}, {"hazards":[{"id":"strangling_vines","squares":[35]}]})
	go(m, 51, 35)
	go(m, 0, 1)
	expect(m.legal_actions().any(func(a): return a.type == "move" and a.from == 35), false, "strangling_vines")
	go(m, 63, 62)
	go(m, 1, 0)
	expect(m.legal_actions().any(func(a): return a.type == "move" and a.from == 35), true, "vines let go")
	m = scene({0:-6, 63:6, 51:4}, {"hazards":[{"id":"lava","squares":[35]}]})
	go(m, 51, 35)
	expect(hp(m, 35), 35, "lava on entry")
	go(m, 0, 1)
	expect(hp(m, 35), 15, "lava burns and scalds")
	m = scene({0:-6, 63:6}, {"seed":9, "hazards":[{"id":"lava","squares":[27]}]})
	events = rounds(m, 8).filter(func(e): return e.t == "hazard")
	expect([events.size(), m.hazards().size()], [1, 2], "lava spreads")
	expect(ChessPosition.aligned[27 * 64 + events[0].squares[0]], 1, "to a neighbour")
	events = rounds(m, 4).filter(func(e): return e.t == "hazard_end")
	expect(events.size(), 1, "and cools down")
	m = scene({0:-6, 63:6, 51:4}, {"hazards":[{"id":"ancient_rune","squares":[35]}]})
	events = go(m, 51, 35)
	expect([hp(m, 35), has_status(m, 35, "silence") > 0, times(events, "hazard_end"), m.hazards()], [35, true, 1, []], "ancient_rune")
	m = scene({0:-6, 63:6, 51:4}, {"hazards":[{"id":"black_ice","squares":[35,27]}]})
	events = go(m, 51, 35)
	expect([m.s[19], times(events, "push")], [4, 2], "black_ice")
	m = scene({0:-6, 63:6, 52:2}, {"hazards":[{"id":"black_ice","squares":[35]}]})
	go(m, 52, 35)
	expect(m.s[35], 2, "knights do not slide")
	m = scene({0:-6, 63:6, 51:4}, {"hazards":[{"id":"rubble","squares":[35],"turns":1}]})
	expect(m.play({"type":"move","from":51,"to":35}), [], "rubble blocks")
	expect([m.play({"type":"move","from":51,"to":27}), m.attacked(27, 1)], [[], false], "rubble blocks lines")
	rounds(m, 2)
	expect(m.hazards(), [], "temporary hazards end")
	m = scene({0:-6, 63:6, 51:4}, {"hazards":[{"id":"sanctuary","squares":[51]},{"id":"mana_well","squares":[63]}], "mana":0})
	m.s[HP + 51] = 10
	go(m, 51, 50)
	go(m, 0, 1)
	expect(m.mana(1), 2, "mana_well")
	go(m, 50, 51)
	go(m, 1, 0)
	expect(hp(m, 51), 20, "sanctuary")
	for arena in ["royal","crypt","forest","volcano","temple","citadel"]:
		expect(FantasyMatch.create({"arena":arena}).hazards().size(), 1, "signature hazard "+arena)

# --- modifiers: the same scene with and without an item or skill -------------------------------

const TARGET = {"pawn":26, "knight":20, "bishop":26, "rook":27, "queen":27, "king":27}

func loadout(army: String, kind: String, skills: Array, item: Dictionary) -> Dictionary:
	var worn = {}
	if not item.is_empty():
		worn[item.slot] = item.id
	return {"1":{"army":army,"skills":{kind:skills},"equipment":{kind:worn}}, "-1":{"army":"legion" if army == "undead" else "undead"}}

func stage(others: Dictionary, kind: String, gear: Dictionary, extra: Dictionary = {}, at: int = 35) -> FantasyMatch:
	var units = {7:-6}
	if kind != "king":
		units[63] = 6
	units[at] = FantasyData.KINDS.find(kind)
	units.merge(others)
	return scene(units, {"loadouts":gear}.merged(extra))

## Measures one modifier's real effect; the difference between two loadouts must equal its value.
func measure(mod: String, army: String, kind: String, gear: Dictionary, value: int):
	var v = TARGET[kind]
	var m: FantasyMatch
	match mod:
		"atk", "vs_light", "vs_heavy", "pierce", "cleave", "hit_weaken", "hit_burn", "hit_poison", "hit_curse", "hit_silence", "hit_root", "lifesteal":
			var near = v + 1 if v != 27 else 26
			m = stage({v: -4 if mod == "vs_heavy" else -2, near:-2}, kind, gear)
			tough(m, [v, near])
			if mod == "pierce":
				m.s[SH + v] = 20
			if mod == "lifesteal":
				m.s[HP + 35] = 5
			go(m, 35, v)
			if mod == "lifesteal":
				return hp(m, 35)
			if mod == "cleave":
				return 500 - hp(m, near)
			if mod.begins_with("hit_"):
				return m.s[Match.ST + FantasyData.STATUSES.find(mod.substr(4)) * 64 + v]
			return 500 - hp(m, v)
		"charge":
			v = 8 if kind == "bishop" else 11
			m = stage({v:-2}, kind, gear)
			tough(m, [v])
			go(m, 35, v)
			return 500 - hp(m, v)
		"kill_mana", "kill_shield", "kill_empower":
			m = stage({v:-2}, kind, gear, {"mana":2})
			m.s[HP + v] = 5
			go(m, 35, v)
			if mod == "kill_mana":
				return m.mana(1)
			return m.unit_at(v).shield if mod == "kill_shield" else has_status(m, v, "empower")
		"thorns", "armor", "death_burst", "ward":
			m = stage({19:-4, 28:-2}, kind, gear, {"turn":-1})
			tough(m, [35, 19, 28])
			if mod == "death_burst":
				m.s[HP + 35] = 1
				m.s[SH + 35] = 0
			var events = go(m, 19, 35)
			if mod == "thorns":
				return 500 - hp(m, 19)
			if mod == "death_burst":
				return 500 - hp(m, 28)
			if mod == "ward":
				return times(events, "block")
			var damage = events.filter(func(e): return e.t == "damage" and e.at == 35)
			return 0 if damage.is_empty() else -(damage[0].amount + damage[0].absorbed)
		"hp":
			return stage({}, kind, gear).unit_at(35).max_hp
		"shield":
			return stage({}, kind, gear).unit_at(35).shield
		"regen":
			m = stage({}, kind, gear, {"turn":-1})
			m.s[HP + 35] = 5
			go(m, 7, 6)
			return hp(m, 35)
		"hazard_res":
			m = stage({}, kind, gear, {"hazards":[{"id":"spike_trap","squares":[35]}]})
			tough(m, [35])
			m.s[SH + 35] = 0
			m.s[Match.PLY] = 2
			m._pulse(FantasyData.hazard_index.spike_trap, 2)
			return hp(m, 35)
		"status_res":
			m = stage({}, kind, gear)
			m._afflict(35, Match.SILENCE, 3)
			return -has_status(m, 35, "silence")
		"step":
			m = stage({}, kind, gear)
			return m.legal_actions().filter(func(a): return a.type == "move" and a.from == 35).size()
		"start_mana":
			return stage({}, kind, gear, {"mana":2}).mana(1)
		"max_mana":
			return stage({}, kind, gear).max_mana(1)
		"ult_cost":
			return -stage({19:-2}, kind, gear).abilities_for(35)[1].cost
		"ability_cost":
			m = stage({}, kind, gear)
			return -m.abilities_for(35)[0].cost
		"ult_power":
			m = stage({19:-2}, kind, gear)
			tough(m, [19])
			cast(m, FantasyData.class_abilities(army, kind)[1], 35, 19 if kind == "queen" else 35)
			return 500 - hp(m, 19)
		"ability_range":
			var id = FantasyData.class_abilities(army, kind)[0]
			var a = FantasyData.ability(id)
			var at = 56
			var reach = value # total range with the modifier
			var goal = at - reach * (7 if a.target == "enemy_diagonal" else 8)
			var units = {goal: 4 if a.target == "ally" else -4} if a.target != "empty" else {}
			m = stage(units, kind, gear, {}, at)
			if a.target == "ally":
				m.s[HP + goal] = 5
			return 1 if goal in m.abilities_for(at)[0].targets else 0
		"ability_power", "ability_turns", "ability_shield", "ability_cooldown":
			var id = FantasyData.class_abilities(army, kind)[0]
			var foe = 27 if id == "hammer_quake" else 17 if id == "life_drain" else 19
			var target = 35
			if id in ["lance_charge", "arcane_bolt", "grave_grasp", "life_drain", "grave_chain", "plague_cloud"]:
				target = foe
			elif id in ["phantom_ride", "raise_dead"]:
				target = 28
			elif id == "holy_light":
				target = 36
			m = stage({foe:-2, 36:2}, kind, gear)
			tough(m, [foe, 36])
			m.s[HP + 36] = 100
			cast(m, id, 35, target)
			var me = 35
			var worst = 500
			var effect = has_status(m, 36, "empower")
			for q in range(64):
				if m.s[q] * 1 == FantasyData.KINDS.find(kind) and q != 36 and (kind != "knight" or q in [27, 28]):
					me = q
				if m.s[q] == -2:
					worst = hp(m, q)
					for name in ["root", "curse", "weaken", "poison", "burn"]:
						effect = maxi(effect, has_status(m, q, name))
			if mod == "ability_turns":
				return effect
			if mod == "ability_shield":
				return m.unit_at(me).shield
			if mod == "ability_cooldown":
				return -m.abilities_for(me)[0].cooldown_left
			return m.unit_at(36).shield if id == "shield_wall" else 500 - worst + hp(m, 36)
	push_error("no probe for "+mod)
	failures += 1
	return 0

func probe(label: String, army: String, kind: String, mods: Dictionary, before: Dictionary, after: Dictionary):
	for mod in mods:
		var value: int = mods[mod]
		if mod == "charge" and kind in ["pawn", "knight", "king"]:
			continue # these never strike from three squares away
		if mod == "ability_range":
			var a = FantasyData.ability(FantasyData.class_abilities(army, kind)[0])
			var total = a.range + value
			expect([measure(mod, army, kind, before, total), measure(mod, army, kind, after, total)], [0, 1], label+" "+mod)
			continue
		if mod.begins_with("vs_"):
			value += mods.get("atk", 0)
		var gained = measure(mod, army, kind, after, value) - measure(mod, army, kind, before, value)
		if mod == "step":
			expect(gained > 0 or kind in ["queen", "king"], true, label+" step")
		else:
			expect(gained, value, label+" "+mod)

func gear():
	var trees = {}
	for node in FantasyData.skills:
		var kind = node["class"]
		trees[node.army+kind] = trees.get(node.army+kind, 0) + 1
		var earlier = []
		var next = node
		while not next.requires.is_empty():
			next = FantasyData.skill(next.requires[0])
			earlier.append(next.id)
		probe("skill "+node.id, node.army, kind, node.mods, loadout(node.army, kind, earlier, {}), loadout(node.army, kind, earlier + [node.id], {}))
		if not node.requires.is_empty():
			expect(FantasyData.valid_skills(node.army, kind, [node.id]), [], "prerequisite of "+node.id)
	expect([trees.size(), trees.values().all(func(n): return n == 6)], [12, true], "twelve trees of six")
	for item in FantasyData.items:
		expect(item.gold > 0, true, "price")
		for army in ["legion", "undead"]:
			for kind in FantasyData.KINDS.slice(1):
				if FantasyData.can_equip(item.id, item.slot, army, kind):
					probe("item %s on %s %s" % [item.id, army, kind], army, kind, item.mods, loadout(army, kind, [], {}), loadout(army, kind, [], item))
				else:
					var m = stage({}, kind, loadout(army, kind, [], item))
					expect(m.mods, stage({}, kind, loadout(army, kind, [], {})).mods, "unsuitable item ignored")
	expect(FantasyData.can_equip("siege_maul", "armor", "legion", "rook"), false, "wrong slot")
	# Two modifiers that only special units carry.
	var m = special_scene("plague_bearer", 35, {26:-4}, {0:-6})
	m = scene({0:-6, 63:6, 35:1, 26:-4}, {"specials":[{"at":35,"id":"plague_bearer"}], "loadouts":UNDEAD.loadouts})
	go(m, 35, 26)
	expect(m.s[Match.ST + Match.POISON * 64 + 26], 2, "plague_bearer poisons")

func specials():
	var roles = {}
	for special in FantasyData.specials:
		var kind = FantasyData.KINDS.find(special.kind)
		roles[special.army+special.role] = roles.get(special.army+special.role, 0) + 1
		var units = {0:-6, 63:6, 35:4}
		var at = 35
		if kind == 6:
			units = {0:-6, 35:6}
		var m = scene(units, {"specials":[{"at":at,"id":special.id}], "loadouts":{"1":{"army":special.army}}})
		var unit = m.unit_at(at)
		expect([unit.special, unit.hp, unit.atk, unit.kind, unit.shield], [special.id, special.hp, special.atk, kind, special.shield + special.mods.get("shield", 0)], "special "+special.id)
		var reach = m.legal_actions().filter(func(a): return a.type == "move" and a.from == at).map(func(a): return a.to)
		var plain = {"pawn":[27], "knight":[18], "bishop":[8], "rook":[3], "queen":[3, 8], "king":[27, 26]}[special.move]
		expect(plain.all(func(q): return q in reach), true, special.id+" movement")
		if special.move == "king":
			expect(19 in reach, false, special.id+" moves one square")
		for id in special.immune:
			m._afflict(at, FantasyData.STATUSES.find(id), 2)
			expect(has_status(m, at, id), 0, special.id+" immune to "+id)
		if special.immune.has("root") and special.role == "boss":
			var place = m.s.duplicate()
			m._push(at, 0, -1, 0, "test")
			expect(m.s[at], place[at], special.id+" cannot be pushed")
	expect(roles, {"undeadboss":3,"legionboss":3,"undeadunit":3,"legionunit":3,"legionescort":1,"undeadescort":1}, "roster")

func victories():
	var m = scene({0:-6, 63:6, 24:4})
	m.s[HP] = 10
	expect(go(m, 24, 0)[-1], {"t":"end","result":"white","reason":"king_slain"}, "king")
	m = scene({0:-6, 63:6, 24:4, 20:-1}, {"victory":{"1":{"type":"capture_kind","kind":"pawn","king_wins":false}}})
	m.s[HP] = 10
	go(m, 24, 0)
	expect(m.status(), "", "king_wins false")
	m = scene({0:-6, 63:6, 28:4, 20:-1}, {"victory":{"1":{"type":"annihilate"}}})
	go(m, 28, 20)
	expect(m.status(), "", "annihilate needs everyone")
	m = scene({12:-2, 63:6, 28:4}, {})
	go(m, 28, 12)
	expect([m.status(), m.reason], ["white","annihilated"], "annihilate")
	m = scene({0:-6, 63:6, 28:4, 20:-1, 23:-1}, {"victory":{"1":{"type":"capture_kind","kind":"pawn","count":2}}})
	go(m, 28, 20)
	expect(m.progress(1), {"type":"capture_kind","done":1,"need":2}, "progress")
	go(m, 0, 8)
	go(m, 20, 23)
	expect(m.reason, "captured", "capture_kind")
	m = scene({0:-6, 63:6, 28:4, 12:-4}, {"specials":[{"at":12,"id":"gravewarden"}],"victory":{"1":{"type":"capture_special"}}})
	m.s[HP + 12] = 20
	go(m, 28, 12)
	expect(m.reason, "captured", "capture_special any boss")
	m = scene({0:-6, 63:6, 28:4}, {"victory":{"1":{"type":"reach","squares":[4],"kind":"rook"}}})
	go(m, 28, 4)
	expect(m.reason, "reached", "reach")
	m = scene({0:-6, 63:6, 28:4}, {"victory":{"1":{"type":"hold","squares":[28],"turns":2}}})
	go(m, 63, 62)
	go(m, 0, 1)
	expect(m.status(), "", "hold needs two turns")
	go(m, 62, 63)
	expect(m.reason, "held", "hold")
	m = scene({0:-6, 63:6, 28:4}, {"victory":{"1":{"type":"hold","squares":[28],"turns":2}}})
	go(m, 28, 27)
	expect(m.progress(1).done, 0, "hold resets")
	m = scene({0:-6, 63:6}, {"victory":{"-1":{"type":"survive","turns":2}}})
	rounds(m, 3)
	expect(m.status(), "", "survive waits")
	rounds(m, 1)
	expect([m.status(), m.reason], ["black","survived"], "survive")
	var escort = {"specials":[{"at":28,"id":"royal_envoy"}],"victory":{"1":{"type":"escort","special":"royal_envoy","squares":[20]}}}
	m = scene({0:-6, 63:6, 28:3}, escort)
	go(m, 28, 20)
	expect(m.reason, "escorted", "escort")
	m = scene({0:-6, 63:6, 28:3, 4:-4}, escort.merged({"turn":-1}))
	m.s[HP + 28] = 10
	m._set_status(28, Match.WARD, 0)
	go(m, 4, 28)
	expect([m.status(), m.reason], ["black","escort_lost"], "escort lost")
	m = scene({0:-6, 63:6}, {"turn_limit":1})
	rounds(m, 2)
	expect([m.status(), m.reason], ["draw","turn_limit"], "turn limit")
	m = scene({0:-6, 63:6}, {"turn_limit":1,"turn_limit_winner":-1})
	rounds(m, 2)
	expect(m.status(), "black", "turn limit winner")
	m = scene({0:-6, 63:6})
	m.s[Match.QUIET] = 99
	rounds(m, 1)
	expect([m.status(), m.reason], ["draw","no_progress"], "no progress")

func robustness():
	for bad in [{"board":[1,2]}, {"board":range(64)}, {"victory":{"1":{"type":"nonsense"}}}, {"victory":{"1":{"type":"reach"}}}, {"specials":[{"at":3,"id":"nobody"}]},
			{"specials":[{"at":70,"id":"wraith"}]}, {"hazards":[{"id":"nothing","squares":[1]}]}, {"hazards":[{"id":"lava","squares":[99]}]}]:
		expect(FantasyMatch.create(bad), null, "bad config %s" % str(bad).left(60))
	var m = FantasyMatch.create()
	var before = m.s.duplicate()
	for bad in [{}, {"type":"move"}, {"type":"move","from":52,"to":20}, {"type":"move","from":"a","to":[]}, {"type":"pass"}, {"type":"ability","id":"rally","from":4,"target":4},
			{"type":"ability","id":"dawn_judgment","from":59,"target":3}, {"type":"ability","id":7,"from":52,"target":52}, {"type":"move","from":12,"to":28}, {"type":"dance"}]:
		expect(m.play(bad), [], "illegal %s" % bad)
	expect([m.s == before, m.undo(), m.unit_at(99), m.unit_at(35), m.abilities_for(-1)], [true, false, {}, {}, []], "illegal input changes nothing")
	for damaged in [{}, {"config":{},"actions":[],"state":[1]}, {"config":[],"actions":[],"state":[]}]:
		expect(FantasyMatch.restore(damaged), null, "damaged save")
	# Random games with everything enabled: undo, invariants, saving, determinism.
	var arenas = ["royal","crypt","forest","volcano","temple","citadel"]
	var random = RandomNumberGenerator.new()
	random.seed = 77
	var seen = {}
	for g in range(12):
		var gear = {}
		for color in [1, -1]:
			var army = "legion" if color == 1 else "undead"
			gear[str(color)] = {"army":army,"skills":{},"equipment":{}}
			for kind in FantasyData.KINDS.slice(1):
				gear[str(color)].skills[kind] = FantasyData.skill_tree(army, kind).map(func(n): return n.id)
				gear[str(color)].equipment[kind] = {"weapon":["ember_blade","venom_fang","kingsbane"][g % 3],"armor":["thorn_plate","rune_shield"][g % 2],"relic":["warding_seal" if color > 0 else "clear_mind_charm","swift_hourglass"][g % 2]}
		var config = {"arena":arenas[g % 6],"seed":g,"mana":8,"loadouts":gear if g % 2 else {},"specials":[{"at":11,"id":"wraith"},{"at":51,"id":"griffon_marshal"}]}
		m = FantasyMatch.create(config)
		var start = m.s.duplicate()
		for ply in range(120):
			if m.status() != "":
				break
			var list = m.legal_actions()
			var casts = list.filter(func(a): return a.type == "ability")
			if not casts.is_empty() and random.randf() < 0.4:
				list = casts
			var action = list[random.randi() % list.size()]
			var state = m.s.duplicate()
			var events = m.play(action)
			var after = m.s.duplicate()
			for e in events:
				seen[e.t] = true
			if events.is_empty() or not m.undo() or m.s != state:
				expect("undo", "previous state", "undo %s" % action)
				break
			m.play(JSON.parse_string(JSON.stringify(action)))
			if m.s != after:
				expect("replay", "same state", "deterministic %s" % action)
				break
			var counts = [0, 0]
			for at in range(64):
				if m.s[at]:
					counts[0 if m.s[at] > 0 else 1] += 1
					if m.s[HP + at] <= 0 or m.s[HP + at] > m.s[MAX + at] or m.s[SH + at] < 0 or m._blocked(at):
						expect(m.unit_at(at), "a valid unit", "invariant")
					if absi(m.s[at]) == 6 and m.s[Match.KING_AT + (0 if m.s[at] > 0 else 1)] != at:
						expect("king square", at, "king tracking")
			if counts != [m.s[Match.COUNT], m.s[Match.COUNT + 1]] or m.mana(1) < 0 or m.mana(1) > m.max_mana(1):
				expect(counts, "counted units and mana in range", "invariant")
		var saved = JSON.parse_string(JSON.stringify(m.snapshot()))
		var again = FantasyMatch.restore(saved)
		expect(again.s, m.s, "snapshot round trip")
		expect(again.actions, m.actions, "history survives")
		while again.undo():
			pass
		expect(again.s, start, "undo to the start after loading")
		saved.actions = saved.actions.slice(0, 2)
		again = FantasyMatch.restore(saved)
		expect([again.s == m.s, again.undo()], [true, false], "falls back to the saved state when the replay differs")
	for type in ["move","attack","death","ability","damage","block","heal","status","summon","push","hazard","mana","shield"]:
		expect(seen.has(type), true, "event seen "+type)

func words():
	var table = {}
	var file = FileAccess.open("res://locale/mechanics.csv", FileAccess.READ)
	file.get_csv_line()
	while not file.eof_reached():
		var row = file.get_csv_line()
		if row.size() == 3:
			expect(row[1] != "" and row[2] != "" and not table.has(row[0]), true, "translation "+row[0])
			table[row[0]] = row
	for list in [FantasyData.abilities, FantasyData.skills, FantasyData.items, FantasyData.specials, FantasyData.hazards, FantasyData.rules.statuses, FantasyData.rules.passives]:
		for entry in list:
			expect(table.has(entry.name) and table.has(entry.desc), true, "text for "+entry.id)
	for reason in Match.REASONS.slice(1):
		expect(table.has("reason."+reason), true, "text for reason "+reason)

func _initialize():
	combat()
	abilities()
	statuses()
	hazards()
	gear()
	specials()
	victories()
	robustness()
	words()
	print("Fantasy checks run: ", checks)
	print("Fantasy test failures: ", failures)
	quit(1 if failures else 0)
