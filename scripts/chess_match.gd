class_name ChessMatch
extends RefCounted
## A classic chess game: position, history, draws, events for the view, and saving.

const CLASS_IDS = ["", "pawn", "knight", "bishop", "rook", "queen", "king"]

var position = ChessPosition.new()
var history: Array[ChessPosition] = []
var moves: Array[Dictionary] = []
var keys = PackedStringArray()
var claimed_draw = false
var cached_status = ""
var status_of: ChessPosition = null

func _init(start: ChessPosition = null):
	if start:
		position = start
	history.append(position)
	keys.append(position_key(position))

## Null when the FEN text is not a playable position.
static func from_fen(fen: String) -> ChessMatch:
	var start = ChessPosition.from_fen(fen)
	return ChessMatch.new(start) if start else null

func play(move: Dictionary) -> bool:
	return not play_events(move).is_empty()

## Plays a move and returns what happened, in order, for the view to animate. Empty if illegal.
func play_events(move: Dictionary) -> Array:
	if not (move.has("from") and move.has("to")) or status() != "":
		return []
	var before = position
	var legal = {}
	for m in before.legal_moves():
		if m.from == int(move.from) and m.to == int(move.to) and m.promotion == int(move.get("promotion", 0)):
			legal = m
			break
	if legal.is_empty() or (move.has("flag") and move.flag != legal.flag):
		return []
	keys[-1] = position_key(before)
	position = before.after(legal)
	history.append(position)
	moves.append(legal)
	keys.append(position_key(position))
	status_of = null
	var f: int = legal.from
	var t: int = legal.to
	var style = CLASS_IDS[absi(before.board[f])]
	var events = []
	var victim = t + 8 * before.turn if legal.flag == "ep" else t
	if before.board[victim] != 0:
		events.append({"t": "attack", "from": f, "to": victim, "style": style})
		events.append({"t": "death", "at": victim, "kind": absi(before.board[victim]), "color": -before.turn, "by": style})
	events.append({"t": "move", "from": f, "to": t})
	if legal.flag == "castle":
		events.append({"t": "castle", "from": f + 3 if t > f else f - 4, "to": f + 1 if t > f else f - 1})
	if legal.promotion:
		events.append({"t": "promote", "at": t, "kind": legal.promotion, "color": before.turn})
	if status() != "":
		events.append({"t": "end", "result": result(), "reason": status()})
	return events

func position_key(p: ChessPosition) -> String:
	var effective_ep = -1
	if p.ep >= 0:
		for m in p.legal_ints():
			if (m >> 15) & 3 == 1:
				effective_ep = p.ep
				break
	return "%s:%d:%d:%d" % [p.board, p.turn, p.rights, effective_ep]

func repetitions() -> int:
	return keys.count(position_key(position))

func insufficient() -> bool:
	var minor = []
	var colors = []
	for i in range(64):
		var kind = absi(position.board[i])
		if kind == 0 or kind == 6:
			continue
		if kind not in [2,3]:
			return false
		minor.append(kind)
		colors.append((i % 8 + i / 8) % 2)
	if minor.size() <= 1:
		return true
	for i in range(minor.size()):
		if minor[i] != 3 or colors[i] != colors[0]:
			return false
	return true

func can_claim_draw() -> bool:
	return status() == "" and (position.halfmove >= 100 or repetitions() >= 3)

func claim_draw() -> bool:
	if not can_claim_draw():
		return false
	claimed_draw = true
	return true

## "" while playing, otherwise checkmate, stalemate, draw_75_move, draw_insufficient, draw_repetition or draw_claimed.
func status() -> String:
	if status_of != position:
		cached_status = position.terminal()
		if cached_status == "" and insufficient():
			cached_status = "draw_insufficient"
		if cached_status == "" and repetitions() >= 5:
			cached_status = "draw_repetition"
		status_of = position
	if cached_status == "" and claimed_draw:
		return "draw_claimed"
	return cached_status

## "", "white", "black" or "draw".
func result() -> String:
	match status():
		"":
			return ""
		"checkmate":
			return "black" if position.turn == 1 else "white"
	return "draw"

func undo() -> bool:
	if history.size() <= 1:
		return false
	history.pop_back()
	moves.pop_back()
	keys.resize(keys.size() - 1)
	position = history.back()
	claimed_draw = false
	status_of = null
	return true

## The game so far in algebraic notation.
func san_history(letters: String = "NBRQK") -> PackedStringArray:
	var out = PackedStringArray()
	for i in range(moves.size()):
		out.append(history[i].san(moves[i], letters))
	return out

func copy() -> ChessMatch:
	var n = ChessMatch.new(position.copy())
	n.history.clear()
	for i in range(history.size() - 1):
		n.history.append(history[i].copy())
	n.history.append(n.position)
	n.moves = moves.duplicate()
	n.keys = keys.duplicate()
	n.claimed_draw = claimed_draw
	return n

func snapshot() -> Dictionary:
	var list = []
	for m in moves:
		list.append(ChessPosition.to_int(m))
	return {"v": 1, "start": history[0].to_fen(), "moves": list, "claimed_draw": claimed_draw}

## Rebuilds a game, including undo history. Null when the data is damaged.
static func restore(d: Dictionary) -> ChessMatch:
	if typeof(d.get("start")) != TYPE_STRING or typeof(d.get("moves")) != TYPE_ARRAY:
		return null
	var n = from_fen(d.start)
	if n == null:
		return null
	for m in d.moves:
		if typeof(m) not in [TYPE_INT, TYPE_FLOAT] or not n.play(ChessPosition.to_move(int(m))):
			return null
	if d.get("claimed_draw", false):
		n.claim_draw()
	return n
