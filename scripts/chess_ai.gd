class_name ChessAI
extends RefCounted

const VALUES = [0,100,320,330,500,900,0]

func evaluate(p: ChessPosition) -> int:
	var score = 0
	for piece in p.board:
		if piece != 0:
			score += VALUES[absi(piece)] * (1 if piece > 0 else -1)
	return score * p.turn

func search(p: ChessPosition, depth: int, alpha: int, beta: int) -> int:
	var moves = p.legal_moves()
	if moves.is_empty():
		return -100000-depth if p.in_check(p.turn) else 0
	if depth <= 0:
		return evaluate(p)
	var best = -1000000
	for m in moves:
		var score = -search(p.after(m),depth-1,-beta,-alpha)
		best = maxi(best,score)
		alpha = maxi(alpha,score)
		if alpha >= beta:
			break
	return best

func choose(p: ChessPosition, difficulty: int) -> Dictionary:
	var moves = p.legal_moves()
	if moves.is_empty():
		return {}
	var depth = clampi(difficulty+1,1,3)
	var best = -1000000
	var chosen: Dictionary = moves[0]
	for m in moves:
		var score = -search(p.after(m),depth-1,-1000000,1000000)
		if score > best:
			best = score
			chosen = m
	return chosen
