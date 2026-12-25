class_name ChessMatch
extends RefCounted

var position = ChessPosition.new()
var history: Array[ChessPosition] = []
var claimed_draw = false

func _init():
	history.append(position)

func play(move: Dictionary) -> bool:
	if status() != "":
		return false
	if not position.legal_moves().has(move):
		return false
	position = position.after(move)
	history.append(position)
	return true

func position_key(p: ChessPosition) -> String:
	var effective_ep = -1
	if p.ep >= 0:
		for m in p.legal_moves():
			if m.flag == "ep":
				effective_ep = p.ep
				break
	return str(p.board) + ":" + str(p.turn) + ":" + str(p.rights) + ":" + str(effective_ep)

func repetitions() -> int:
	var key = position_key(position)
	var count = 0
	for p in history:
		if position_key(p) == key:
			count += 1
	return count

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
		var c = position.coord(i)
		colors.append((c.x+c.y)%2)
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

func status() -> String:
	var terminal = position.terminal()
	if terminal != "":
		return terminal
	if insufficient():
		return "draw_insufficient"
	if repetitions() >= 5:
		return "draw_repetition"
	return "draw_claimed" if claimed_draw else ""

func undo() -> bool:
	if history.size() <= 1:
		return false
	history.pop_back()
	position = history.back()
	claimed_draw = false
	return true
