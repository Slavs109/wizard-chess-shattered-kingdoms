extends SceneTree

var failures = 0
const Match = preload("res://scripts/fantasy/fantasy_match.gd")

func expect(actual, expected, label: String):
	if actual != expected:
		failures += 1
		push_error("%s: expected %s got %s" % [label,expected,actual])

func chess():
	var ai = ChessAI.new()
	for c in [["6k1/5ppp/8/8/8/8/5PPP/3R2K1 w - - 0 1","Rd8#"],["2rr3k/pp3pp1/1nnqbN1p/3pN3/2pP4/2P3Q1/PPB4P/R4RK1 w - - 0 1","Qg6"],
			["k7/8/8/3q4/4P3/8/8/K7 w - - 0 1","exd5"],["7k/P7/8/8/8/8/8/K7 w - - 0 1","a8=Q+"]]:
		var p = ChessPosition.from_fen(c[0])
		ai.max_nodes = 150000
		expect(p.san(ai.choose(p, 2, 30000)), c[1], "hard finds "+c[1])
	ai.max_nodes = 0
	for level in range(3):
		var p = ChessPosition.new()
		var before = p.to_fen()
		var started = Time.get_ticks_msec()
		expect(p.legal_moves().has(ai.choose(p, level, 200)), true, "legal move")
		expect(p.to_fen(), before, "position unchanged")
		p = ChessPosition.from_fen("r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1")
		started = Time.get_ticks_msec()
		expect(p.legal_moves().has(ai.choose(p, level, 200)), true, "legal in a sharp position")
		expect(Time.get_ticks_msec() - started < 600, true, "time budget level %d" % level)
	expect(ai.choose(ChessPosition.from_fen("7k/5Q2/6K1/8/8/8/8/8 b - - 0 1"), 2), {}, "no move in stalemate")
	# Easy varies with the seed but repeats with the same seed.
	var picks = {}
	for i in range(12):
		ai.seed_value = i
		var a = ai.choose(ChessPosition.new(), 0, 5000)
		expect(ai.choose(ChessPosition.new(), 0, 5000), a, "seeded choice repeats")
		picks[a] = true
	expect(picks.size() > 2, true, "easy varies")
	var score = {"hard/easy": 0.0, "medium/easy": 0.0}
	for g in range(4):
		score["hard/easy"] += duel(2, 0, g, 3000)
		score["medium/easy"] += duel(1, 0, g, 6000)
	print("Chess points out of 4: ", score)
	expect(score["hard/easy"] >= 3.5, true, "hard beats easy")
	expect(score["medium/easy"] >= 3.0, true, "medium beats easy")

func duel(strong: int, weak: int, g: int, limit: int) -> float:
	var game = ChessMatch.new()
	var brains = [ChessAI.new(), ChessAI.new()]
	brains[1].seed_value = g
	for brain in brains:
		brain.max_nodes = limit
	var color = 1 if g % 2 == 0 else -1
	for i in range(160):
		if game.status() != "":
			break
		var me = game.position.turn == color
		game.play(brains[0].choose(game, strong, 60000) if me else brains[1].choose(game, weak, 60000))
	if game.result() == "":
		var p = game.position.copy_synced()
		var white = (p.score + 0x8000 & 0xFFFF) - 0x8000
		return 1.0 if white * color > 400 else 0.5
	return 0.5 if game.result() == "draw" else 1.0 if game.result() == ("white" if color == 1 else "black") else 0.0

func scene(units: Dictionary, extra: Dictionary = {}) -> FantasyMatch:
	var board = []
	board.resize(64)
	board.fill(0)
	for at in units:
		board[at] = units[at]
	var config = {"board": board, "mana": 0}
	config.merge(extra, true)
	return FantasyMatch.create(config)

func fantasy():
	var ai = FantasyAI.new()
	# A win in one must be taken for every kind of victory, by both colours, at every level.
	var cases = {
		"king_slain": [{0:-6, 8:-5, 27:4, 63:6}, {}, func(m): m.s[Match.HP] = 10; m.s[8] = 0; m.s[Match.COUNT + 1] -= 1; m._place(1, 1, -1); m._relocate(27, 24)],
		"checkmate": [{0:-6, 8:-1, 9:-1, 63:6, 59:4, 10:-1}, {}, null],
		"annihilated": [{20:-1, 60:4, 63:6}, {"victory":{"1":{"type":"annihilate"}}}, null],
		"captured": [{0:-6, 20:-2, 60:4, 63:6}, {"victory":{"1":{"type":"capture_kind","kind":"knight"}}}, null],
		"special": [{0:-6, 20:-4, 60:4, 63:6}, {"specials":[{"at":20,"id":"gravewarden"}],"victory":{"1":{"type":"capture_special","id":"gravewarden"}}}, func(m): m.s[Match.HP + 20] = 10],
		"reached": [{0:-6, 60:4, 63:6}, {"victory":{"1":{"type":"reach","squares":[20]}}}, null],
		"held": [{0:-6, 60:4, 63:6}, {"victory":{"1":{"type":"hold","squares":[20],"turns":1}}}, null],
		"escorted": [{0:-6, 28:3, 63:6}, {"specials":[{"at":28,"id":"royal_envoy"}],"victory":{"1":{"type":"escort","special":"royal_envoy","squares":[20]}}}, null],
		"survived": [{0:-6, 60:4, 63:6}, {"turn":-1,"victory":{"-1":{"type":"king"},"1":{"type":"survive","turns":1}}}, null]}
	for name in cases:
		for color in [1, -1]:
			for level in range(3):
				var c = cases[name]
				var m = scene(c[0], c[1])
				if c[2]:
					c[2].call(m)
				if color < 0:
					m = mirror(c, m)
				if name == "survived":
					# Played by the opponent of the survivor: any move ends it, so only legality matters.
					m.play(m.legal_actions()[0])
					m.play(m.legal_actions()[0])
				else:
					var action = ai.choose(m, level, 3000)
					expect(m.play(action).is_empty(), false, "legal action for "+name)
				expect(m.status(), "white" if color > 0 else "black", "win in one: %s, colour %d, level %d" % [name, color, level])
	expect(ai.choose(scene({0:-6, 63:6}, {"victory":{"1":{"type":"reach","squares":[62]}}}), 0, 100).get("type"), "move", "bare kings")
	# Every level stays legal and on time through real games with full abilities.
	for level in range(3):
		var m = FantasyMatch.create({"arena": "volcano", "seed": level, "mana": 6})
		var worst = 0
		var abilities = 0
		for i in range(24):
			if m.status() != "":
				break
			var state = m.s.duplicate()
			var started = Time.get_ticks_msec()
			var action = ai.choose(m, level, 150)
			worst = maxi(worst, Time.get_ticks_msec() - started)
			expect(m.s, state, "AI leaves the match untouched")
			expect(m.legal_actions().has(action), true, "legal fantasy action")
			abilities += 1 if action.type == "ability" else 0
			m.play(action)
		expect(worst < 550, true, "fantasy time budget level %d (%d ms)" % [level, worst])
		if level:
			expect(abilities > 0, true, "uses abilities at level %d" % level)
	# Healing is chosen over idling when a queen is nearly dead and nothing can be captured.
	var m = scene({0:-6, 8:-1, 9:-1, 63:6, 61:5, 60:3, 55:1, 54:1}, {"mana": 6})
	m.s[Match.HP + 61] = 5
	expect(ai.choose(m, 2, 800).get("id", ""), "holy_light", "heals a dying queen")
	var points = 0.0
	for g in range(4):
		var game = FantasyMatch.create({"seed": g, "turn": 1 if g < 2 else -1})
		var color = 1 if g % 2 == 0 else -1
		var easy = FantasyAI.new()
		easy.seed_value = g
		ai.max_nodes = 200
		for i in range(140):
			if game.status() != "":
				break
			game.play(ai.choose(game, 2, 60000) if game.turn == color else easy.choose(game, 0, 60000))
		points += 1.0 if game.status() == ("white" if color == 1 else "black") else 0.5 if game.status() in ["", "draw"] else 0.0
	print("Fantasy hard against easy, points out of 4: ", points)
	expect(points >= 3.0, true, "hard beats easy in fantasy")

## The same scene with colours swapped and the board turned upside down.
func mirror(c: Array, original: FantasyMatch) -> FantasyMatch:
	var units = {}
	for at in range(64):
		if original.s[at]:
			units[at ^ 56] = -original.s[at]
	var extra = c[1].duplicate(true)
	extra["loadouts"] = {"1": {"army": "undead"}, "-1": {"army": "legion"}}
	extra["turn"] = -original.turn
	for special in extra.get("specials", []):
		special.at = special.at ^ 56
	if extra.has("victory"):
		var turned = {}
		for key in extra.victory:
			var cond = extra.victory[key]
			if cond.has("squares"):
				cond.squares = cond.squares.map(func(q): return q ^ 56)
			turned[str(-int(key))] = cond
		extra.victory = turned
	var m = scene(units, extra)
	for at in range(64):
		m.s[Match.HP + (at ^ 56)] = original.s[Match.HP + at]
	return m

func _initialize():
	chess()
	fantasy()
	print("AI test failures: ", failures)
	quit(1 if failures else 0)
