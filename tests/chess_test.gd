extends SceneTree

var failures = 0

func expect(actual, expected, label: String):
	if actual != expected:
		failures += 1
		push_error("%s: expected %s got %s" % [label,expected,actual])

func perft(p: ChessPosition, depth: int) -> int:
	var count = 0
	for scored in p.generate():
		var m = scored & ChessPosition.MOVE_MASK
		p.make(m)
		if not p.exposed():
			count += 1 if depth == 1 else perft(p, depth-1)
		p.unmake(m)
	return count

## The dictionary API must agree with make/unmake.
func slow_perft(p: ChessPosition, depth: int) -> int:
	if depth == 0:
		return 1
	var count = 0
	for m in p.legal_moves():
		count += slow_perft(p.after(m), depth-1)
	return count

func move(game: ChessMatch, text: String) -> Array:
	for m in game.position.legal_moves():
		if game.position.san(m) == text:
			var events = game.play_events(m)
			expect(events.is_empty(), false, "play "+text)
			return events
	expect(text, "a legal move", "move exists")
	return []

func types(events: Array) -> Array:
	return events.map(func(e): return e.t)

func _initialize():
	for c in [
		[ChessPosition.START, 4, 197281, "start"],
		["r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1", 3, 97862, "kiwipete (castling)"],
		["8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1", 4, 43238, "en passant pins"],
		["r3k2r/Pppp1ppp/1b3nbN/nP6/BBP1P3/q4N2/Pp1P2PP/R2Q1RK1 w kq - 0 1", 3, 9467, "promotions"],
		["rnbq1k1r/pp1Pbppp/2p5/8/2B5/8/PPP1NnPP/RNBQK2R w KQ - 1 8", 3, 62379, "promotion captures"]]:
		var p = ChessPosition.from_fen(c[0])
		p.sync()
		var before = [p.key, p.pawn_key, p.score, p.to_fen()]
		expect(perft(p, c[1]), c[2], "perft "+c[3])
		expect([p.key, p.pawn_key, p.score, p.to_fen()], before, "unmake restores "+c[3])
		expect(slow_perft(p, 2), perft(ChessPosition.from_fen(c[0]).copy_synced(), 2), "both move interfaces agree "+c[3])
	# Incremental keys and scores equal a full recomputation.
	var random = RandomNumberGenerator.new()
	random.seed = 4
	for g in range(10):
		var p = ChessPosition.new()
		for i in range(80):
			var list = p.legal_ints()
			if list.is_empty():
				break
			p.make(list[random.randi() % list.size()])
			var kept = [p.key, p.pawn_key, p.score, p.white_king, p.black_king]
			p.sync()
			if kept != [p.key, p.pawn_key, p.score, p.white_king, p.black_king]:
				expect(kept, "recomputed values", "incremental state")
				break
			expect(ChessPosition.from_fen(p.to_fen()).to_fen(), p.to_fen(), "FEN round trip")

	var game = ChessMatch.new()
	for text in ["f3","e5","g4"]:
		move(game, text)
	expect(types(move(game, "Qh4#")), ["move","end"], "mate events")
	expect(game.status(), "checkmate", "fool's mate")
	expect(game.result(), "black", "winner")
	expect(game.play({"from":52,"to":36,"promotion":0,"flag":""}), false, "no move after mate")
	expect(game.undo(), true, "undo")
	expect(game.status(), "", "undo restores play")
	expect(game.san_history(), PackedStringArray(["f3","e5","g4"]), "SAN history")
	expect(ChessMatch.new().undo(), false, "nothing to undo")

	game = ChessMatch.new()
	for bad in [{}, {"from":52}, {"from":52,"to":20,"promotion":0,"flag":""}, {"from":-5,"to":99}, {"from":12,"to":28}, {"from":52,"to":36,"flag":"ep"}]:
		expect(game.play(bad), false, "illegal input %s" % bad)
	expect(game.history.size(), 1, "illegal input changes nothing")
	for i in range(2):
		for text in ["Nf3","Nf6","Ng1","Ng8"]:
			move(game, text)
	expect(game.repetitions(), 3, "threefold")
	expect(game.can_claim_draw(), true, "can claim")
	expect(game.claim_draw(), true, "claim repetition")
	expect(game.result(), "draw", "claimed draw")
	var again = ChessMatch.restore(JSON.parse_string(JSON.stringify(game.snapshot())))
	expect(again.status(), "draw_claimed", "claimed draw survives saving")

	game = ChessMatch.from_fen("r3k2r/8/8/3pP3/8/8/8/R3K2R w KQkq d6 0 1")
	expect(move(game, "exd6"), [{"t":"attack","from":28,"to":27,"style":"pawn"},{"t":"death","at":27,"kind":1,"color":-1,"by":"pawn"},{"t":"move","from":28,"to":19}], "en passant events")
	expect(move(game, "O-O-O"), [{"t":"move","from":4,"to":2},{"t":"castle","from":0,"to":3}], "castling events")
	var saved = JSON.parse_string(JSON.stringify(game.snapshot()))
	again = ChessMatch.restore(saved)
	expect(again.position.to_fen(), game.position.to_fen(), "restore position")
	expect(again.undo() and again.undo() and not again.undo(), true, "restore undo history")
	expect(ChessMatch.restore({"start":"nonsense","moves":[]}), null, "damaged save")
	expect(ChessMatch.restore({"start":ChessPosition.START,"moves":[1]}), null, "damaged moves")
	expect(ChessMatch.restore({}), null, "empty save")

	game = ChessMatch.from_fen("1r5k/P7/8/8/8/8/8/K7 w - - 0 1")
	expect(move(game, "axb8=N"), [{"t":"attack","from":8,"to":1,"style":"pawn"},{"t":"death","at":1,"kind":4,"color":-1,"by":"pawn"},{"t":"move","from":8,"to":1},{"t":"promote","at":1,"kind":2,"color":1},{"t":"end","result":"draw","reason":"draw_insufficient"}], "promotion events")
	var p = ChessPosition.from_fen("3k4/8/8/R6R/8/8/8/R3K3 w - - 0 1")
	expect(p.san({"from":24,"to":27,"promotion":0,"flag":""}), "Rad5+", "SAN file") # two rooks reach d5
	expect(p.san({"from":24,"to":32,"promotion":0,"flag":""}), "R5a4", "SAN rank")
	expect(p.san({"from":24,"to":27,"promotion":0,"flag":""}, "CATDR"), "Tad5+", "SAN in Spanish")
	expect(ChessMatch.from_fen("7k/5Q2/6K1/8/8/8/8/8 b - - 0 1").status(), "stalemate", "stalemate")
	expect(ChessMatch.from_fen("7k/8/8/8/8/8/R7/K7 w - - 150 90").status(), "draw_75_move", "75 moves")
	expect(ChessMatch.from_fen("7k/8/8/8/8/8/R7/K7 w - - 100 90").can_claim_draw(), true, "50 moves claim")
	expect(ChessMatch.from_fen("7k/8/8/8/8/8/N7/K7 w - - 0 1").status(), "draw_insufficient", "insufficient")
	for fen in ["", "8/8/8/8/8/8/8/8 w - - 0 1", "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR x KQkq - 0 1", "rnbqkbnr/ppppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w - - 0 1", "k7/8/8/8/8/8/8/K6r b - - 0 1"]:
		expect(ChessPosition.from_fen(fen), null, "bad FEN "+fen)
	print("Chess test failures: ",failures)
	quit(1 if failures else 0)
