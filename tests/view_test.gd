extends Node
## Plays whole games through the real 3D view and checks that the picture always equals the rules.
var failures = 0

func expect(ok: bool, what: String):
	if not ok:
		failures += 1
		push_error("FAILED: " + what)

func same(v: BattleView, units: Array, what: String):
	expect(v.actors.size() == units.size(), "%s: %d statues for %d units" % [what, v.actors.size(), units.size()])
	for u in units:
		var a = v.actors.get(u.square)
		expect(a != null and a.kind == u.kind and a.color == u.color, "%s: square %d" % [what, u.square])
		if a:
			expect(a.position.distance_to(v.square_pos(u.square)) < 0.01 and a.visible, "%s: square %d drifted" % [what, u.square])

func units_of(g) -> Array:
	var out = []
	for i in 64:
		var u = {"kind": absi(g.position.board[i]), "color": signi(g.position.board[i])} if g is ChessMatch else g.unit_at(i)
		if u and u.kind:
			out.append({"square": i, "kind": u.kind, "color": u.color, "special": u.get("special", "")})
	return out

var root: Window

func _ready():
	root = get_tree().root
	await get_tree().process_frame
	var seen = {}
	var random = RandomNumberGenerator.new()
	random.seed = 11
	for round_ in 10:
		var fantasy = round_ >= 2
		var arena = ["royal", "crypt", "forest", "volcano", "temple", "citadel"][round_ % 6]
		var g
		if fantasy:
			g = FantasyMatch.create({"arena": arena, "seed": round_, "hazards": FantasyData.arena_hazards(arena), "mana": {"1": 5, "-1": 5}})
		else:
			g = ChessMatch.new()
		if round_ == 1:
			g = ChessMatch.from_fen("r3k2r/pPp2ppp/8/3pP3/8/8/P1P2PpP/R3K2R w KQkq d6 0 1")
		var v = BattleView.new()
		root.add_child(v)
		v.setup(arena, "", {}, {"quality": 0, "cinematic": round_ % 2 == 0, "reduced": round_ == 3})
		v.populate(units_of(g))
		same(v, units_of(g), "start")
		for n in 60:
			var list = g.legal_actions() if fantasy else g.position.legal_moves()
			if list.is_empty() or g.status() != "":
				break
			# prefer eventful actions so every kind of event is performed
			var spicy = list.filter(func(a): return a.get("type") == "ability" and not FantasyData.ability(a.id).get("ultimate", false)) if fantasy and n % 2 == 0 else list.filter(func(a): return v.actors.has(a.get("to", -1)) or a.get("flag", "") != "" or a.get("promotion", 0))
			var pick = (spicy if spicy.size() else list)
			var a = pick[random.randi() % pick.size()]
			v.turn_color = g.s[FantasyMatch.TURN] if fantasy else g.position.turn
			var events = g.play(a) if fantasy else g.play_events(a)
			for e in events:
				seen[e.t] = seen.get(e.t, 0) + 1
			if n % 7 == 3:
				v.speed = 4.0
			Engine.time_scale = 25.0
			var started = Time.get_ticks_msec()
			await v.perform(events)
			v.speed = 1.0
			expect(Time.get_ticks_msec() - started < 20000, "performance finished")
			same(v, units_of(g), "%s move %d %s" % [arena, n, a])
			if fantasy:
				v.show_hazards(g.hazards())
			v.show_marks({"selected": 0, "moves": [1], "captures": [2], "targets": [3], "last": [4, 5], "check": 6})
		v.queue_free()
		await get_tree().process_frame
	Engine.time_scale = 1.0
	for t in ["move", "attack", "death", "castle", "promote", "ability", "damage", "status", "hazard"]:
		expect(seen.get(t, 0) > 0, "event performed: " + t)
	print("events ", seen)
	# every pairing has its clips
	for army in ["legion", "undead"]:
		for cls in ["pawn", "knight", "bishop", "rook", "queen", "king"]:
			var info = PieceActor.clip_info(army + "_" + cls)
			for c in ["idle", "walk", "attack1", "attack2", "hit", "death", "block", "cast", "cheer"]:
				expect(info.has(c) and info[c].length > 0.2, "%s %s %s" % [army, cls, c])
			for c in ["attack1", "attack2"]:
				expect(info[c].contact < info[c].length and info[c].length <= 1.85, "%s %s length" % [cls, c])
	print("view failures: ", failures)
	get_tree().quit(1 if failures else 0)
