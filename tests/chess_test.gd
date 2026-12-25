extends SceneTree

var failures = 0

func expect(actual, expected, label: String):
	if actual != expected:
		failures += 1
		push_error("%s: expected %s got %s" % [label,expected,actual])

func perft(p: ChessPosition, depth: int) -> int:
	if depth == 0:
		return 1
	var count = 0
	for m in p.legal_moves():
		count += perft(p.after(m),depth-1)
	return count

func move(match_state: ChessMatch, f: int, t: int):
	for m in match_state.position.legal_moves():
		if m.from == f and m.to == t:
			expect(match_state.play(m),true,"play legal move")
			return
	expect(false,true,"move exists")

func _initialize():
	var p = ChessPosition.new()
	expect(perft(p,1),20,"initial perft 1")
	expect(perft(p,2),400,"initial perft 2")
	expect(perft(p,3),8902,"initial perft 3")
	var game = ChessMatch.new()
	move(game,53,45)
	move(game,12,28)
	move(game,54,38)
	move(game,3,39)
	expect(game.status(),"checkmate","fool's mate")
	expect(game.undo(),true,"undo")
	expect(game.status(),"","undo restores play")
	var ai = ChessAI.new()
	expect(p.legal_moves().has(ai.choose(p,0)),true,"AI legal move")
	game = ChessMatch.new()
	for i in range(2):
		move(game,62,45)
		move(game,6,21)
		move(game,45,62)
		move(game,21,6)
	expect(game.repetitions(),3,"threefold")
	expect(game.claim_draw(),true,"claim repetition")
	print("Chess test failures: ",failures)
	quit(1 if failures else 0)
