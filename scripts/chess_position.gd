class_name ChessPosition
extends RefCounted
## Complete chess rules. `board` holds 64 signed kinds (0 = a8, 63 = h1).
## Views use the dictionary API (legal_moves, after). The AI and perft use the integer API
## (sync once, then generate / make / unmake), which changes the position in place.
##
## Integer move: from | to << 6 | promotion << 12 | flag << 15 (1 en passant, 2 castling).
## generate() adds a sort key above bit 20, so a native sort puts the best captures last.

const FLAGS = ["", "ep", "castle"]
const MOVE_MASK = 0xFFFFF
const START = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"
const LETTERS = ".PNBRQK"
const VALUE_MG = [0, 88, 325, 340, 480, 980, 0]
const VALUE_EG = [0, 112, 300, 320, 530, 960, 0]
const PHASE = [0, 0, 1, 1, 2, 4, 0]

# Shared lookup tables, built once.
static var rays: Array = []       # [square * 8 + direction] squares outward; 0-3 straight, 4-7 diagonal
static var knight_to: Array = []
static var king_to: Array = []
static var pawn_from: Array = []  # [square + 64 if white attacks] squares a pawn attacks this square from
static var aligned = PackedByteArray()   # [a * 64 + b] 1 when a queen could go from a to b
static var zobrist = PackedInt64Array()  # [(piece + 6) * 64 + square]
static var zobrist_rights = PackedInt64Array()
static var zobrist_ep = PackedInt64Array()
static var zobrist_turn = 0
static var piece_square = PackedInt64Array() # middlegame + endgame << 16 + phase << 32
static var rights_mask = PackedInt32Array()
static var start_board = PackedInt32Array()
static var built = _build()

var board: PackedInt32Array
var turn: int = 1
var rights: int = 15   # 1 K, 2 Q, 4 k, 8 q
var ep: int = -1
var halfmove: int = 0
var fullmove: int = 1

# Kept up to date by make/unmake after sync().
var key: int = 0
var pawn_key: int = 0
var score: int = 0
var white_king: int = 60
var black_king: int = 4
var ply: int = 0
var keys: PackedInt64Array
var old_pawn_keys: PackedInt64Array
var old_scores: PackedInt64Array
var old_state: PackedInt32Array

static func _build() -> bool:
	var directions = [Vector2i(1,0),Vector2i(-1,0),Vector2i(0,1),Vector2i(0,-1),Vector2i(1,1),Vector2i(-1,1),Vector2i(1,-1),Vector2i(-1,-1)]
	var jumps = [Vector2i(1,2),Vector2i(2,1),Vector2i(-1,2),Vector2i(-2,1),Vector2i(1,-2),Vector2i(2,-1),Vector2i(-1,-2),Vector2i(-2,-1)]
	aligned.resize(4096)
	pawn_from.resize(128)
	rights_mask.resize(64)
	rights_mask.fill(15)
	for pair in [[63,14],[56,13],[60,12],[7,11],[0,7],[4,3]]:
		rights_mask[pair[0]] = pair[1]
	for i in range(64):
		var p = Vector2i(i % 8, i / 8)
		var near = PackedInt32Array()
		for d in directions:
			var ray = PackedInt32Array()
			var q = p + d
			while on_board(q):
				ray.append(q.y * 8 + q.x)
				aligned[i * 64 + q.y * 8 + q.x] = 1
				q += d
			rays.append(ray)
			if not ray.is_empty():
				near.append(ray[0])
		king_to.append(near)
		var leaps = PackedInt32Array()
		for d in jumps:
			if on_board(p + d):
				leaps.append((p.y + d.y) * 8 + p.x + d.x)
		knight_to.append(leaps)
		for by in [-1, 1]:
			var from = PackedInt32Array()
			for dx in [-1, 1]:
				if on_board(p + Vector2i(dx, by)):
					from.append((p.y + by) * 8 + p.x + dx)
			pawn_from[i + (64 if by == 1 else 0)] = from
	var random = RandomNumberGenerator.new()
	random.seed = 20240607
	for i in range(13 * 64):
		zobrist.append(random.randi() << 32 | random.randi())
	for i in range(16):
		zobrist_rights.append(random.randi() << 32 | random.randi())
	for i in range(64):
		zobrist_ep.append(random.randi() << 32 | random.randi())
	zobrist_turn = random.randi() << 32 | random.randi()
	piece_square.resize(13 * 64)
	for kind in range(1, 7):
		for i in range(64):
			var v = _placement(kind, i % 8, 7 - i / 8)
			var mg = VALUE_MG[kind] + v.x
			var eg = VALUE_EG[kind] + v.y
			piece_square[(kind + 6) * 64 + i] = mg + (eg << 16) + (PHASE[kind] << 32)
			piece_square[(6 - kind) * 64 + (i ^ 56)] = -mg - (eg << 16) + (PHASE[kind] << 32)
	var back = [4,2,3,5,6,3,2,4]
	start_board.resize(64)
	for x in range(8):
		start_board[x] = -back[x]
		start_board[x + 8] = -1
		start_board[x + 48] = 1
		start_board[x + 56] = back[x]
	return true

## Positional bonus in centipawns (middlegame, endgame) for a white piece; rank 0 is its own first rank.
static func _placement(kind: int, file: int, rank: int) -> Vector2i:
	var cf = mini(file, 7 - file)            # 0 edge … 3 centre
	var cr = mini(rank, 7 - rank)
	var centre = cf + cr                     # 0 corner … 6 centre
	match kind:
		1:
			var mg = [0, 0, 2, 8, 16, 34, 70, 0][rank]
			if cf == 3:
				mg += [0, -14, 6, 22, 22, 16, 10, 0][rank]
			elif cf == 2:
				mg += [0, 0, 0, 10, 10, 8, 5, 0][rank]
			elif rank == 1:
				mg += 6
			return Vector2i(mg, [0, 0, 4, 12, 30, 60, 110, 0][rank])
		2:
			return Vector2i(-42 + centre * 11 + (8 if rank in [4, 5] else 0) - (8 if rank == 0 else 0), -36 + centre * 9)
		3:
			var fianchetto = 8 if rank == 1 and cf == 1 else 0
			return Vector2i(-16 + centre * 6 + fianchetto - (10 if rank == 0 else 0), -12 + centre * 4)
		4:
			return Vector2i((20 if rank == 6 else 0) + (cf * 4 if rank == 0 else 0), 12 if rank == 6 else 0)
		5:
			return Vector2i(-6 + centre * 2 - (4 if rank in [2, 3] else 0), -18 + centre * 7)
		_:
			var shelter = [26, 34, 4, -6][cf] if rank == 0 else [4, 2, -20, -30][cf] if rank == 1 else -40 - rank * 6
			return Vector2i(shelter, -40 + centre * 13)

static func on_board(p: Vector2i) -> bool:
	return p.x >= 0 and p.x < 8 and p.y >= 0 and p.y < 8

func _init() -> void:
	board = start_board.duplicate()

func inside(p: Vector2i) -> bool:
	return on_board(p)

func coord(i: int) -> Vector2i:
	return Vector2i(i % 8, i / 8)

func idx(p: Vector2i) -> int:
	return p.y * 8 + p.x

func copy() -> ChessPosition:
	var n = ChessPosition.new()
	n.board = board.duplicate()
	n.turn = turn
	n.rights = rights
	n.ep = ep
	n.halfmove = halfmove
	n.fullmove = fullmove
	return n

func copy_synced() -> ChessPosition:
	var n = copy()
	n.sync()
	return n

# --- integer API -----------------------------------------------------------------------------

## Recomputes everything derived from the public fields. Call before generate/make/unmake.
func sync() -> void:
	white_king = board.find(6)
	black_king = board.find(-6)
	ply = 0
	if keys.is_empty():
		keys.resize(512)
		old_pawn_keys.resize(512)
		old_scores.resize(512)
		old_state.resize(512)
	key = zobrist_rights[rights]
	pawn_key = 0
	score = 0
	for i in range(64):
		var piece = board[i]
		if piece == 0:
			continue
		key ^= zobrist[(piece + 6) * 64 + i]
		score += piece_square[(piece + 6) * 64 + i]
		if piece == 1 or piece == -1:
			pawn_key ^= zobrist[(piece + 6) * 64 + i]
	if turn < 0:
		key ^= zobrist_turn
	if ep >= 0:
		key ^= zobrist_ep[ep]

func attacked(target: int, by: int) -> bool:
	if target < 0:
		return true
	var b = board
	for t in knight_to[target]:
		if b[t] == 2 * by:
			return true
	for t in pawn_from[target + (64 if by == 1 else 0)]:
		if b[t] == by:
			return true
	var r = rays
	var base = target * 8
	for d in range(8):
		for t in r[base + d]:
			var piece = b[t] * by
			if piece == 0:
				continue
			if piece == 5 or piece == (4 if d < 4 else 3):
				return true
			break
	for t in king_to[target]:
		if b[t] == 6 * by:
			return true
	return false

func in_check(color: int) -> bool:
	return attacked(board.find(color * 6), -color)

func checked() -> bool:
	return attacked(white_king if turn > 0 else black_king, -turn)

## Pseudo-legal moves. With `noisy`, only captures and queen promotions.
func generate(noisy: bool = false) -> PackedInt64Array:
	var out = PackedInt64Array()
	var b = board
	var r = rays
	var us = turn
	var up = -8 * us
	for f in range(64):
		var kind = b[f] * us
		if kind <= 0:
			continue
		if kind == 1:
			var row = f >> 3
			var last = row == (1 if us > 0 else 6)
			var t = f + up
			if b[t] == 0:
				if last:
					out.append(f | t << 6 | 5 << 12 | 90 << 20)
					if not noisy:
						for promotion in [2, 3, 4]:
							out.append(f | t << 6 | promotion << 12)
				elif not noisy:
					out.append(f | t << 6)
					if row == (6 if us > 0 else 1) and b[t + up] == 0:
						out.append(f | (t + up) << 6)
			var file = f & 7
			for dx in [-1, 1]:
				if file + dx < 0 or file + dx > 7:
					continue
				var c = t + dx
				var target = b[c] * us
				if target < 0:
					if target == -6:
						continue
					if last:
						for promotion in [2, 3, 4, 5]:
							out.append(f | c << 6 | promotion << 12 | (promotion * 16 - target * 16) << 20)
					else:
						out.append(f | c << 6 | (15 - target * 16) << 20)
				elif c == ep and target == 0 and b[c - up] == -us:
					out.append(f | c << 6 | 1 << 15 | 31 << 20)
			continue
		if kind == 2 or kind == 6:
			for t in (knight_to[f] if kind == 2 else king_to[f]):
				var target = b[t] * us
				if target == 0:
					if not noisy:
						out.append(f | t << 6)
				elif target < 0 and target != -6:
					out.append(f | t << 6 | (16 - kind - target * 16) << 20)
			if kind == 6 and not noisy and rights and f == (60 if us > 0 else 4):
				_castling(out, f)
			continue
		for d in range(4 if kind == 3 else 0, 4 if kind == 4 else 8):
			for t in r[f * 8 + d]:
				var target = b[t] * us
				if target == 0:
					if not noisy:
						out.append(f | t << 6)
					continue
				if target < 0 and target != -6:
					out.append(f | t << 6 | (16 - kind - target * 16) << 20)
				break
	return out

func _castling(out: PackedInt64Array, f: int) -> void:
	var bit = 1 if turn > 0 else 4
	var short = rights & bit and board[f + 3] == 4 * turn and board[f + 1] == 0 and board[f + 2] == 0
	var long = rights & (bit * 2) and board[f - 4] == 4 * turn and board[f - 1] == 0 and board[f - 2] == 0 and board[f - 3] == 0
	if not (short or long) or attacked(f, -turn):
		return
	if short and not attacked(f + 1, -turn) and not attacked(f + 2, -turn):
		out.append(f | (f + 2) << 6 | 2 << 15)
	if long and not attacked(f - 1, -turn) and not attacked(f - 2, -turn):
		out.append(f | (f - 2) << 6 | 2 << 15)

func make(m: int) -> void:
	var f = m & 63
	var t = (m >> 6) & 63
	var promotion = (m >> 12) & 7
	var flag = (m >> 15) & 3
	var us = turn
	var piece = board[f]
	var captured = board[t]
	keys[ply] = key
	old_scores[ply] = score
	old_pawn_keys[ply] = pawn_key
	old_state[ply] = (captured + 6) | rights << 4 | (ep + 1) << 8 | halfmove << 16
	ply += 1
	var z = zobrist
	var values = piece_square
	var from_index = (piece + 6) * 64 + f
	var placed = promotion * us if promotion else piece
	var to_index = (placed + 6) * 64 + t
	var k = key ^ z[from_index] ^ z[to_index] ^ zobrist_turn
	var s = score - values[from_index] + values[to_index]
	board[f] = 0
	board[t] = placed
	halfmove += 1
	if ep >= 0:
		k ^= zobrist_ep[ep]
		ep = -1
	if captured:
		var i = (captured + 6) * 64 + t
		k ^= z[i]
		s -= values[i]
		halfmove = 0
		if captured == -us:
			pawn_key ^= z[i]
	if piece == us:
		halfmove = 0
		pawn_key ^= z[from_index]
		if not promotion:
			pawn_key ^= z[to_index]
		if flag == 1:
			var c = t + 8 * us
			var i = (6 - us) * 64 + c
			board[c] = 0
			k ^= z[i]
			pawn_key ^= z[i]
			s -= values[i]
		elif t - f == -16 * us:
			var file = t & 7
			if (file > 0 and board[t - 1] == -us) or (file < 7 and board[t + 1] == -us):
				ep = (f + t) >> 1
				k ^= zobrist_ep[ep]
	elif piece == 6 * us:
		if us > 0:
			white_king = t
		else:
			black_king = t
		if flag == 2:
			var a = f + 3 if t > f else f - 4
			var c = f + 1 if t > f else f - 1
			var rook = (4 * us + 6) * 64
			board[a] = 0
			board[c] = 4 * us
			k ^= z[rook + a] ^ z[rook + c]
			s += values[rook + c] - values[rook + a]
	if rights:
		var left = rights & rights_mask[f] & rights_mask[t]
		if left != rights:
			k ^= zobrist_rights[rights] ^ zobrist_rights[left]
			rights = left
	key = k
	score = s
	turn = -us
	if us < 0:
		fullmove += 1

func unmake(m: int) -> void:
	var f = m & 63
	var t = (m >> 6) & 63
	turn = -turn
	var us = turn
	ply -= 1
	key = keys[ply]
	score = old_scores[ply]
	pawn_key = old_pawn_keys[ply]
	var state = old_state[ply]
	rights = (state >> 4) & 15
	ep = ((state >> 8) & 127) - 1
	halfmove = state >> 16
	var piece = us if (m >> 12) & 7 else board[t]
	board[f] = piece
	board[t] = (state & 15) - 6
	var flag = (m >> 15) & 3
	if flag == 1:
		board[t + 8 * us] = -us
	if piece == 6 * us:
		if us > 0:
			white_king = f
		else:
			black_king = f
		if flag == 2:
			board[f + 1 if t > f else f - 1] = 0
			board[f + 3 if t > f else f - 4] = 4 * us
	if us < 0:
		fullmove -= 1

## True when the side that just moved left its own king attacked.
func exposed() -> bool:
	return attacked(white_king if turn < 0 else black_king, turn)

func make_null() -> void:
	keys[ply] = key
	old_scores[ply] = score
	old_pawn_keys[ply] = pawn_key
	old_state[ply] = 6 | rights << 4 | (ep + 1) << 8 | halfmove << 16
	ply += 1
	key ^= zobrist_turn
	if ep >= 0:
		key ^= zobrist_ep[ep]
		ep = -1
	halfmove += 1
	turn = -turn

func unmake_null() -> void:
	ply -= 1
	turn = -turn
	key = keys[ply]
	var state = old_state[ply]
	ep = ((state >> 8) & 127) - 1
	halfmove = state >> 16

func legal_ints() -> PackedInt32Array:
	sync()
	var out = PackedInt32Array()
	if white_king < 0 or black_king < 0:
		return out
	var king = white_king if turn > 0 else black_king
	var check = attacked(king, -turn)
	for scored in generate():
		var m = scored & MOVE_MASK
		var f = m & 63
		if check or f == king or (m >> 15) & 3 or aligned[king * 64 + f]:
			make(m)
			var bad = exposed()
			unmake(m)
			if bad:
				continue
		out.append(m)
	return out

# --- dictionary API --------------------------------------------------------------------------

static func to_move(m: int) -> Dictionary:
	return {"from": m & 63, "to": (m >> 6) & 63, "promotion": (m >> 12) & 7, "flag": FLAGS[(m >> 15) & 3]}

static func to_int(m: Dictionary) -> int:
	return int(m.from) | int(m.to) << 6 | int(m.get("promotion", 0)) << 12 | FLAGS.find(m.get("flag", "")) << 15

func legal_moves() -> Array:
	var out: Array = []
	for m in legal_ints():
		out.append(to_move(m))
	return out

func after(m: Dictionary) -> ChessPosition:
	var n = copy()
	n.sync()
	n.make(to_int(m))
	n.ply = 0
	return n

func terminal() -> String:
	if legal_ints().is_empty():
		return "checkmate" if in_check(turn) else "stalemate"
	if halfmove >= 150:
		return "draw_75_move"
	return ""

# --- text ------------------------------------------------------------------------------------

static func square_name(i: int) -> String:
	return "abcdefgh"[i % 8] + str(8 - i / 8)

func to_fen() -> String:
	var rows = PackedStringArray()
	for y in range(8):
		var row = ""
		var empty = 0
		for x in range(8):
			var piece = board[y * 8 + x]
			if piece == 0:
				empty += 1
				continue
			if empty:
				row += str(empty)
				empty = 0
			row += LETTERS[piece] if piece > 0 else LETTERS[-piece].to_lower()
		rows.append(row + (str(empty) if empty else ""))
	var castle = ""
	for i in range(4):
		if rights & (1 << i):
			castle += "KQkq"[i]
	return "%s %s %s %s %d %d" % ["/".join(rows), "w" if turn > 0 else "b", castle if castle else "-", square_name(ep) if ep >= 0 else "-", halfmove, fullmove]

## Returns null when the text is not a playable position.
static func from_fen(fen: String) -> ChessPosition:
	var parts = fen.strip_edges().split(" ", false)
	if parts.size() < 2 or parts[1] not in ["w", "b"]:
		return null
	var rows = parts[0].split("/")
	if rows.size() != 8:
		return null
	var n = ChessPosition.new()
	n.board.fill(0)
	for y in range(8):
		var x = 0
		for c in rows[y]:
			if c >= "1" and c <= "8":
				x += int(c)
				continue
			var kind = LETTERS.find(c.to_upper())
			if kind < 1 or x > 7 or (kind == 1 and y in [0, 7]):
				return null
			n.board[y * 8 + x] = kind if c == c.to_upper() else -kind
			x += 1
		if x != 8:
			return null
	if n.board.count(6) != 1 or n.board.count(-6) != 1:
		return null
	n.turn = 1 if parts[1] == "w" else -1
	n.rights = 0
	if parts.size() > 2:
		for i in range(4):
			var home = 60 if i < 2 else 4
			var side = 1 if i < 2 else -1
			var rook = home + (3 if i % 2 == 0 else -4)
			if "KQkq"[i] in parts[2] and n.board[home] == 6 * side and n.board[rook] == 4 * side:
				n.rights |= 1 << i
	if parts.size() > 3 and parts[3].length() == 2:
		var x = "abcdefgh".find(parts[3][0])
		var y = 8 - int(parts[3][1])
		if x >= 0 and y == (2 if n.turn > 0 else 5) and n.board[y * 8 + x] == 0 and n.board[(y + n.turn) * 8 + x] == -n.turn:
			n.ep = y * 8 + x
	if parts.size() > 4:
		n.halfmove = clampi(int(parts[4]), 0, 9999)
	if parts.size() > 5:
		n.fullmove = maxi(int(parts[5]), 1)
	if n.in_check(-n.turn):
		return null
	return n

## Standard algebraic notation of a legal move. `letters` are knight, bishop, rook, queen, king ("CATDR" in Spanish).
func san(m: Dictionary, letters: String = "NBRQK") -> String:
	var f = int(m.from)
	var t = int(m.to)
	var kind = absi(board[f])
	var text = ""
	if m.get("flag", "") == "castle":
		text = "O-O" if t > f else "O-O-O"
	else:
		var capture = board[t] != 0 or m.get("flag", "") == "ep"
		if kind == 1:
			text = square_name(f)[0] if capture else ""
		else:
			text = letters[kind - 2]
			var same_file = false
			var same_rank = false
			var other = false
			for o in legal_ints():
				var g = o & 63
				if (o >> 6) & 63 == t and g != f and board[g] == board[f]:
					other = true
					same_file = same_file or g % 8 == f % 8
					same_rank = same_rank or g / 8 == f / 8
			if other:
				if not same_file:
					text += square_name(f)[0]
				elif not same_rank:
					text += square_name(f)[1]
				else:
					text += square_name(f)
		text += ("x" if capture else "") + square_name(t)
		if int(m.get("promotion", 0)):
			text += "=" + letters[int(m.promotion) - 2]
	var next = after(m)
	if next.in_check(next.turn):
		text += "#" if next.legal_ints().is_empty() else "+"
	return text
