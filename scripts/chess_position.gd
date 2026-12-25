class_name ChessPosition
extends RefCounted

const KNIGHT = [Vector2i(1,2),Vector2i(2,1),Vector2i(-1,2),Vector2i(-2,1),Vector2i(1,-2),Vector2i(2,-1),Vector2i(-1,-2),Vector2i(-2,-1)]
const DIAGONAL = [Vector2i(1,1),Vector2i(-1,1),Vector2i(1,-1),Vector2i(-1,-1)]
const ORTHOGONAL = [Vector2i(1,0),Vector2i(-1,0),Vector2i(0,1),Vector2i(0,-1)]
var board: Array[int] = []
var turn: int = 1
var rights: int = 15
var ep: int = -1
var halfmove: int = 0
var fullmove: int = 1

func _init() -> void:
	board.resize(64)
	board.fill(0)
	var back = [4,2,3,5,6,3,2,4]
	for x in range(8):
		board[x] = -back[x]
		board[x+8] = -1
		board[x+48] = 1
		board[x+56] = back[x]

func inside(p: Vector2i) -> bool:
	return p.x >= 0 and p.x < 8 and p.y >= 0 and p.y < 8

func coord(i: int) -> Vector2i:
	return Vector2i(i % 8, i / 8)

func idx(p: Vector2i) -> int:
	return p.y * 8 + p.x

func attacked(target: int, by: int) -> bool:
	if target < 0:
		return true
	for f in range(64):
		var piece = board[f]
		if piece * by <= 0:
			continue
		var p = coord(f)
		var kind = absi(piece)
		if kind == 1:
			for dx in [-1,1]:
				if p + Vector2i(dx,-by) == coord(target):
					return true
			continue
		var directions = KNIGHT if kind == 2 else DIAGONAL if kind == 3 else ORTHOGONAL if kind == 4 else DIAGONAL + ORTHOGONAL
		for d in directions:
			var q = p + d
			while inside(q):
				var t = idx(q)
				if t == target:
					return true
				if board[t] != 0 or kind == 2 or kind == 6:
					break
				q += d
	return false

func in_check(color: int) -> bool:
	return attacked(board.find(color * 6), -color)

func add_move(out: Array, f: int, t: int, flag: String = "") -> void:
	if absi(board[t]) == 6:
		return
	if absi(board[f]) == 1 and coord(t).y in [0,7]:
		for promotion in [2,3,4,5]:
			out.append({"from":f,"to":t,"promotion":promotion,"flag":flag})
	else:
		out.append({"from":f,"to":t,"promotion":0,"flag":flag})

func pseudo_moves() -> Array:
	var out: Array = []
	for f in range(64):
		if board[f] * turn <= 0:
			continue
		var p = coord(f)
		var kind = absi(board[f])
		if kind == 1:
			var q = p + Vector2i(0,-turn)
			if inside(q) and board[idx(q)] == 0:
				add_move(out,f,idx(q))
				var r = q + Vector2i(0,-turn)
				if p.y == (6 if turn == 1 else 1) and board[idx(r)] == 0:
					add_move(out,f,idx(r))
			for dx in [-1,1]:
				q = p + Vector2i(dx,-turn)
				if not inside(q):
					continue
				var t = idx(q)
				if board[t] * turn < 0:
					add_move(out,f,t)
				elif t == ep and board[t] == 0 and board[t+8*turn] == -turn:
					add_move(out,f,t,"ep")
			continue
		var directions = KNIGHT if kind == 2 else DIAGONAL if kind == 3 else ORTHOGONAL if kind == 4 else DIAGONAL + ORTHOGONAL
		for d in directions:
			var q = p + d
			while inside(q):
				var t = idx(q)
				if board[t] * turn > 0:
					break
				add_move(out,f,t)
				if board[t] != 0 or kind == 2 or kind == 6:
					break
				q += d
		if kind == 6 and f == (60 if turn == 1 else 4) and not in_check(turn):
			var bit = 1 if turn == 1 else 4
			if rights & bit and board[f+3] == 4*turn and board[f+1] == 0 and board[f+2] == 0 and not attacked(f+1,-turn) and not attacked(f+2,-turn):
				add_move(out,f,f+2,"castle")
			if rights & (bit*2) and board[f-4] == 4*turn and board[f-1] == 0 and board[f-2] == 0 and board[f-3] == 0 and not attacked(f-1,-turn) and not attacked(f-2,-turn):
				add_move(out,f,f-2,"castle")
	return out

func after(m: Dictionary) -> ChessPosition:
	var n = ChessPosition.new()
	n.board = board.duplicate()
	n.rights = rights
	var f: int = m.from
	var t: int = m.to
	var piece = board[f]
	var captured = board[t]
	n.board[f] = 0
	n.board[t] = m.promotion * turn if m.promotion else piece
	if m.flag == "ep":
		n.board[t+8*turn] = 0
	if m.flag == "castle":
		var rf = f+3 if t > f else f-4
		var rt = f+1 if t > f else f-1
		n.board[rt] = n.board[rf]
		n.board[rf] = 0
	if absi(piece) == 6:
		n.rights &= ~(3 if turn == 1 else 12)
	var bits = {63:1,56:2,7:4,0:8}
	if absi(piece) == 4:
		n.rights &= ~int(bits.get(f,0))
	if absi(captured) == 4:
		n.rights &= ~int(bits.get(t,0))
	n.ep = (f+t)/2 if absi(piece) == 1 and absi(t-f) == 16 else -1
	n.halfmove = 0 if absi(piece) == 1 or captured != 0 else halfmove+1
	n.fullmove = fullmove + (1 if turn == -1 else 0)
	n.turn = -turn
	return n

func legal_moves() -> Array:
	var out: Array = []
	for m in pseudo_moves():
		if not after(m).in_check(turn):
			out.append(m)
	return out

func terminal() -> String:
	if legal_moves().is_empty():
		return "checkmate" if in_check(turn) else "stalemate"
	if halfmove >= 150:
		return "draw_75_move"
	return ""
