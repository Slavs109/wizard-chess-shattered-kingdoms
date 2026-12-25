class_name ChessAI
extends RefCounted
## Classic chess opponent: iterative deepening principal variation search with a transposition
## table, quiescence, null move, late move reductions, killer and history ordering.

const MATE = 30000
const INFINITE = 32000
const MASK = 0xFFFFF
const VICTIM = [0, 100, 310, 330, 500, 950, 0]
const TABLE_LIMIT = 150000

## Search statistics of the last call.
var nodes = 0
var depth_reached = 0
var last_score = 0
## Optional node limit; makes a search repeatable in tests.
var max_nodes = 0
## Changes the choices of the easy and medium levels.
var seed_value = 0

var p: ChessPosition
var table: Dictionary = {}
var pawn_table: Dictionary = {}
var history: PackedInt32Array
var killers: PackedInt32Array
var played: Dictionary = {}
var deadline = 0
var stopped = false
var cancel = false # set from the main thread when nobody waits for the answer any more

## Accepts a ChessMatch or a ChessPosition and returns one of its legal moves ({} if there is none).
func choose(game, difficulty: int, budget_ms: int = 1500) -> Dictionary:
	var started = Time.get_ticks_usec()
	difficulty = clampi(difficulty, 0, 2)
	played.clear()
	if game is ChessMatch:
		if game.status() != "":
			return {}
		p = game.position.copy()
		for old in game.history:
			old.sync()
			played[old.key] = played.get(old.key, 0) + 1
	else:
		p = game.copy()
	var roots = p.legal_ints()
	if roots.is_empty():
		return {}
	nodes = 0
	depth_reached = 0
	last_score = 0
	stopped = false
	deadline = started + maxi(budget_ms, 20) * 850
	table.clear()
	history.resize(8192)
	history.fill(0)
	killers.resize(256)
	killers.fill(0)
	var random = RandomNumberGenerator.new()
	random.seed = hash([seed_value, p.key, difficulty])
	if roots.size() == 1:
		return ChessPosition.to_move(roots[0])
	if difficulty < 2:
		return ChessPosition.to_move(_human(roots, difficulty, random))
	if p.fullmove == 1 and p.board == ChessPosition.start_board:
		return ChessPosition.to_move([52 | 36 << 6, 51 | 35 << 6, 62 | 45 << 6, 50 | 34 << 6][random.randi() % 4])
	return ChessPosition.to_move(_deepen(roots, started, budget_ms))

## Scores every move with a shallow search, then picks like a person: small misjudgements, and on
## easy sometimes a clearly weaker move, though never one that walks straight past a mate.
func _human(roots: PackedInt32Array, difficulty: int, random: RandomNumberGenerator) -> int:
	var depth = 1 if difficulty == 0 else 3
	var scores = {}
	var order = Array(roots)
	for d in range(1, depth + 1):
		var found = {}
		for m in order:
			p.make(m)
			found[m] = -_search(d - 1, -INFINITE, INFINITE, 1, true)
			p.unmake(m)
			if stopped:
				break
		if stopped and d > 1:
			break
		scores = found
		depth_reached = d
		order.sort_custom(func(a, b): return scores.get(a, -INFINITE) > scores.get(b, -INFINITE))
	if scores.is_empty():
		return roots[random.randi() % roots.size()]
	var best = -INFINITE
	for m in scores:
		best = maxi(best, scores[m])
	var noise = 70 if difficulty == 0 else 14
	var slack = 80 if difficulty == 0 else 25
	if difficulty == 0 and random.randf() < 0.28:
		slack = 260
		noise = 320
	var chosen = order[0]
	var top = -INFINITE * 2
	for m in order:
		if not scores.has(m) or scores[m] < best - slack or (best > MATE - 100 and scores[m] < best):
			continue
		var value = scores[m] + random.randi_range(-noise, noise)
		if value > top:
			top = value
			chosen = m
	last_score = scores.get(chosen, 0)
	return chosen

func _deepen(roots: PackedInt32Array, started: int, budget_ms: int) -> int:
	var order = Array(roots)
	# First guess: quiet static order, so that even a tiny budget returns something sensible.
	var guess = {}
	for m in order:
		p.make(m)
		guess[m] = -_quiet(-INFINITE, INFINITE, 1, 0)
		p.unmake(m)
		if stopped:
			break
	order.sort_custom(func(a, b): return guess.get(a, -INFINITE) > guess.get(b, -INFINITE))
	var best = order[0]
	for depth in range(1, 40):
		var alpha = -INFINITE
		var leader = 0
		for i in range(order.size()):
			var m = order[i]
			p.make(m)
			var value: int
			if i == 0:
				value = -_search(depth - 1, -INFINITE, -alpha, 1, true)
			else:
				value = -_search(depth - 1, -alpha - 1, -alpha, 1, true)
				if value > alpha and not stopped:
					value = -_search(depth - 1, -INFINITE, -alpha, 1, true)
			p.unmake(m)
			if stopped:
				break
			if value > alpha:
				alpha = value
				leader = m
				best = m
				last_score = value
		if leader:
			order.erase(leader)
			order.push_front(leader)
		if stopped:
			break
		depth_reached = depth
		if absi(alpha) > MATE - 100 and MATE - absi(alpha) <= depth:
			break
		if Time.get_ticks_usec() - started > budget_ms * 500:
			break
	return best

func _tick() -> void:
	if cancel or Time.get_ticks_usec() > deadline or (max_nodes and nodes > max_nodes):
		stopped = true

func _search(depth: int, alpha: int, beta: int, ply: int, may_null: bool) -> int:
	nodes += 1
	if nodes & 15 == 0:
		_tick()
	if stopped:
		return 0
	var pos = p
	var key = pos.key
	if pos.halfmove >= 100:
		return 0
	if pos.halfmove >= 4 or not played.is_empty():
		if played.has(key):
			return 0
		var i = pos.ply - 4
		var floor_ply = maxi(0, pos.ply - pos.halfmove)
		while i >= floor_ply:
			if pos.keys[i] == key:
				return 0
			i -= 2
	var check = pos.checked()
	if check and ply < 24:
		depth += 1
	if depth <= 0:
		return _quiet(alpha, beta, ply, 0)
	var known = 0
	var entry = table.get(key, 0)
	if entry:
		known = entry & 0x1FFFF
		if (entry >> 17) & 63 >= depth:
			var value = (entry >> 25) - 40000
			if value > MATE - 200:
				value -= ply
			elif value < -MATE + 200:
				value += ply
			var bound = (entry >> 23) & 3
			if bound == 0 or (bound == 1 and value >= beta) or (bound == 2 and value <= alpha):
				return value
	var narrow = beta - alpha == 1
	var static_value = 0
	if not check:
		static_value = _evaluate()
		if narrow and depth <= 3 and static_value - 110 * depth >= beta and absi(beta) < MATE - 200:
			return static_value
		if may_null and narrow and depth >= 3 and static_value >= beta and (pos.score + (1 << 31)) >> 32 >= 3:
			pos.make_null()
			var value = -_search(depth - 3 - depth / 4, -beta, -beta + 1, ply + 1, false)
			pos.unmake_null()
			if stopped:
				return 0
			if value >= beta:
				return beta
	var list = pos.generate()
	var h = history
	var side = 4096 if pos.turn > 0 else 0
	var killer_a = killers[ply * 2]
	var killer_b = killers[ply * 2 + 1]
	for i in range(list.size()):
		var scored = list[i]
		var m = scored & MASK
		if m == known:
			list[i] = m | 9000000 << 20
		elif scored > MASK:
			list[i] = scored + (6000000 << 20)
		elif m == killer_a:
			list[i] = m | 5000001 << 20
		elif m == killer_b:
			list[i] = m | 5000000 << 20
		else:
			list[i] = m | (h[side + (m & 4095)] + 2000000) << 20
	list.sort()
	var best = -INFINITE
	var best_move = 0
	var original = alpha
	var count = 0
	var hopeless = not check and depth <= 2 and static_value + 130 * depth <= alpha
	for i in range(list.size() - 1, -1, -1):
		var m = list[i] & MASK
		var quiet = list[i] < 6000000 << 20
		if quiet and hopeless and count > 0:
			continue
		pos.make(m)
		if pos.exposed():
			pos.unmake(m)
			continue
		count += 1
		var value: int
		if count == 1:
			value = -_search(depth - 1, -beta, -alpha, ply + 1, true)
		else:
			var less = 0
			if quiet and depth >= 3 and count > 4 and not check:
				less = 1 if count < 14 else 2
			value = -_search(depth - 1 - less, -alpha - 1, -alpha, ply + 1, true)
			if less and value > alpha and not stopped:
				value = -_search(depth - 1, -alpha - 1, -alpha, ply + 1, true)
			if value > alpha and value < beta and not stopped:
				value = -_search(depth - 1, -beta, -alpha, ply + 1, true)
		pos.unmake(m)
		if stopped:
			return 0
		if value > best:
			best = value
			best_move = m
			if value > alpha:
				alpha = value
				if alpha >= beta:
					if quiet:
						if killer_a != m:
							killers[ply * 2 + 1] = killer_a
							killers[ply * 2] = m
						h[side + (m & 4095)] = mini(h[side + (m & 4095)] + depth * depth, 900000)
					break
	if count == 0:
		return -MATE + ply if check else 0
	var stored = best
	if stored > MATE - 200:
		stored += ply
	elif stored < -MATE + 200:
		stored -= ply
	if table.size() > TABLE_LIMIT:
		table.clear()
	table[key] = best_move | mini(depth, 63) << 17 | (1 if best >= beta else 2 if best <= original else 0) << 23 | (stored + 40000) << 25
	return best

## Follows captures until the position is calm, so exchanges are never misjudged half way.
func _quiet(alpha: int, beta: int, ply: int, depth: int) -> int:
	nodes += 1
	if nodes & 15 == 0:
		_tick()
	if stopped:
		return 0
	var value = _evaluate()
	if value >= beta or depth > 12:
		return value
	alpha = maxi(alpha, value)
	var pos = p
	var list = pos.generate(true)
	list.sort()
	for i in range(list.size() - 1, -1, -1):
		var m = list[i] & MASK
		var victim = VICTIM[absi(pos.board[(m >> 6) & 63])]
		if value + victim + 180 < alpha and m < 4096:
			continue
		# A heavy piece taking a guarded lighter one loses material: skip it.
		if m < 4096 and depth > 0:
			var attacker = VICTIM[absi(pos.board[m & 63])]
			if attacker > victim + 50 and pos.attacked((m >> 6) & 63, -pos.turn):
				continue
		pos.make(m)
		if pos.exposed():
			pos.unmake(m)
			continue
		var reply = -_quiet(-beta, -alpha, ply + 1, depth + 1)
		pos.unmake(m)
		if stopped:
			return 0
		if reply > value:
			value = reply
			if value > alpha:
				alpha = value
				if alpha >= beta:
					break
	return value

func _evaluate() -> int:
	var pos = p
	var packed = pos.score
	var mg = ((packed + 0x8000) & 0xFFFF) - 0x8000
	packed = (packed - mg) >> 16
	var eg = ((packed + 0x8000) & 0xFFFF) - 0x8000
	var phase = mini((packed - eg) >> 16, 24)
	var pawns = pawn_table.get(pos.pawn_key, INFINITE)
	if pawns == INFINITE:
		pawns = _pawns()
		if pawn_table.size() > 40000:
			pawn_table.clear()
		pawn_table[pos.pawn_key] = pawns
	var value = (mg * phase + eg * (24 - phase)) / 24 + pawns
	if phase <= 6 and absi(eg) > 250:
		value += _mop_up(1 if eg > 0 else -1)
	return value * pos.turn + 10

## Passed, doubled and isolated pawns.
func _pawns() -> int:
	var b = p.board
	var white = PackedInt32Array([-1,-1,-1,-1,-1,-1,-1,-1,-1,-1]) # rearmost row per file
	var black = PackedInt32Array([9,9,9,9,9,9,9,9,9,9])
	var white_front = PackedInt32Array([9,9,9,9,9,9,9,9,9,9])
	var black_front = PackedInt32Array([-1,-1,-1,-1,-1,-1,-1,-1,-1,-1])
	var value = 0
	for i in range(8, 56):
		var file = (i & 7) + 1
		if b[i] == 1:
			if white[file] >= 0:
				value -= 14
			white[file] = maxi(white[file], i >> 3)
			white_front[file] = mini(white_front[file], i >> 3)
		elif b[i] == -1:
			if black[file] < 9:
				value += 14
			black[file] = mini(black[file], i >> 3)
			black_front[file] = maxi(black_front[file], i >> 3)
	for file in range(1, 9):
		var row = white_front[file]
		if row < 9:
			if white[file - 1] < 0 and white[file + 1] < 0:
				value -= 12
			if black[file - 1] >= row and black[file] >= row and black[file + 1] >= row:
				value += [0, 110, 65, 38, 22, 12, 10, 0][row]
		row = black_front[file]
		if row >= 0:
			if black[file - 1] > 8 and black[file + 1] > 8:
				value += 12
			if white[file - 1] <= row and white[file] <= row and white[file + 1] <= row:
				value -= [0, 10, 12, 22, 38, 65, 110, 0][row]
	return value

## Drives a bare king to the edge when winning, otherwise simple mates are never found.
func _mop_up(winner: int) -> int:
	var strong = p.white_king if winner > 0 else p.black_king
	var weak = p.black_king if winner > 0 else p.white_king
	var file = weak & 7
	var row = weak >> 3
	var edge = maxi(3 - file, file - 4) + maxi(3 - row, row - 4)
	var distance = absi((strong & 7) - file) + absi((strong >> 3) - row)
	return winner * (edge * 12 + (14 - distance) * 5)
