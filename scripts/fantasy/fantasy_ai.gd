class_name FantasyAI
extends RefCounted
## Fantasy opponent: alpha-beta over the real rules, so abilities, statuses, terrain and objectives
## are judged by what they actually do.

const WIN = 1000000
const INFINITE = 2000000
const MASK = 0xFFFFF
const VALUE = [0, 100, 320, 330, 520, 900, 1300]
const CENTRE = [0, 1, 2, 3, 3, 2, 1, 0]
const Match = preload("res://scripts/fantasy/fantasy_match.gd")

var nodes = 0
var depth_reached = 0
var last_score = 0
## Optional node limit; makes a search repeatable in tests and simulations.
var max_nodes = 0
var seed_value = 0

var m: FantasyMatch
var worth: PackedInt32Array      # per profile
var table: Dictionary = {}
var root_turn = 1
var deadline = 0
var stopped = false
var cancel = false # set from the main thread when nobody waits for the answer any more

## Returns one of game.legal_actions() ({} when the match is over). Works on its own copy.
func choose(game: FantasyMatch, difficulty: int, budget_ms: int = 1500) -> Dictionary:
	var started = Time.get_ticks_usec()
	if game.s[Match.RESULT]:
		return {}
	m = game.copy()
	m.recording = false
	root_turn = m.s[Match.TURN]
	difficulty = clampi(difficulty, 0, 2)
	deadline = started + maxi(budget_ms, 20) * 850
	nodes = 0
	depth_reached = 0
	last_score = 0
	stopped = false
	table.clear()
	worth.resize(m.unit_kind.size())
	for pf in range(worth.size()):
		worth[pf] = FantasyData.specials[pf - 14].value if pf >= 14 else VALUE[m.unit_kind[pf]]
	var random = RandomNumberGenerator.new()
	random.seed = hash([seed_value, difficulty, m.s[Match.PLY], m.s[Match.RNG]])
	var order = _ordered(m.generate(), 0)
	if order.size() == 1:
		return m.describe(order[0])
	var choice = _human(order, difficulty, random) if difficulty < 2 else _deepen(order, started, budget_ms)
	return m.describe(choice)

func _human(order: Array, difficulty: int, random: RandomNumberGenerator) -> int:
	var root = m.s
	var scores = {}
	for depth in range(1, 2 + difficulty):
		var found = {}
		for a in order:
			m.s = root.duplicate()
			m.judge_mates = true
			m.apply(a)
			found[a] = -_search(depth - 1, -INFINITE, INFINITE, 1)
			if stopped:
				break
		if stopped and depth > 1:
			break
		scores = found
		depth_reached = depth
		order.sort_custom(func(x, y): return scores.get(x, -INFINITE) > scores.get(y, -INFINITE))
	m.s = root
	var best = -INFINITE
	for a in scores:
		best = maxi(best, scores[a])
	var noise = 90 if difficulty == 0 else 12
	var slack = 100 if difficulty == 0 else 25
	if difficulty == 0 and random.randf() < 0.3:
		slack = 320
		noise = 400
	var chosen = order[0]
	var top = -INFINITE * 2
	for a in order:
		if not scores.has(a) or scores[a] < best - slack or (best > WIN - 100 and scores[a] < best):
			continue
		var value = scores[a] + random.randi_range(-noise, noise)
		if value > top:
			top = value
			chosen = a
	last_score = scores.get(chosen, 0)
	return chosen

func _deepen(order: Array, started: int, budget_ms: int) -> int:
	var root = m.s
	var best = order[0]
	for depth in range(1, 12):
		var alpha = -INFINITE
		var leader = -1
		for i in range(order.size()):
			m.s = root.duplicate()
			m.judge_mates = true
			m.apply(order[i])
			var after = m.s
			var value: int
			if i == 0:
				value = -_search(depth - 1, -INFINITE, -alpha, 1)
			else:
				value = -_search(depth - 1, -alpha - 1, -alpha, 1)
				if value > alpha and not stopped:
					m.s = after
					value = -_search(depth - 1, -INFINITE, -alpha, 1)
			if stopped:
				break
			if value > alpha:
				alpha = value
				leader = order[i]
				best = leader
				last_score = value
		if leader >= 0:
			order.erase(leader)
			order.push_front(leader)
		if stopped:
			break
		depth_reached = depth
		if absi(alpha) > WIN - 100 or Time.get_ticks_usec() - started > budget_ms * 450:
			break
	m.s = root
	return best

func _tick() -> void:
	nodes += 1
	if cancel or Time.get_ticks_usec() > deadline or (max_nodes and nodes > max_nodes):
		stopped = true

## Side to move at a ply. The TURN field cannot be used once a match is over: an action that wins
## outright ends the match before the turn passes, while a checkmate ends it afterwards.
func _side(ply: int) -> int:
	return root_turn if ply % 2 == 0 else -root_turn

## Rough guess of how good each action is, best first. Strikes use the real damage numbers.
func _ordered(list: PackedInt32Array, hint: int) -> Array:
	var s = m.s
	var scored = PackedInt64Array()
	for a in list:
		var f = a & 63
		var guess = 1000
		var type = a >> 18
		if type == 0:
			var t = (a >> 6) & 63
			if s[t]:
				var value = worth[s[Match.PF + t]]
				if m.lethal(f, t):
					guess = 6000 + value - worth[s[Match.PF + f]] / 20
				else:
					guess = 2000 + value / 2
			elif (a >> 12) & 7:
				guess = 6000 if (a >> 12) & 7 == 5 else 0
			else:
				guess += (CENTRE[t & 7] + CENTRE[t >> 3] - CENTRE[f & 7] - CENTRE[f >> 3]) * 10
		elif type < 3:
			guess = 2600 if type == 2 else 1500
		if a == hint:
			guess = 100000
		scored.append(guess << 20 | a)
	scored.sort()
	scored.reverse()
	var out = []
	for v in scored:
		out.append(v & MASK)
	return out

## Value for the side to move of the state in m.s.
func _search(depth: int, alpha: int, beta: int, ply: int) -> int:
	_tick()
	if stopped:
		return 0
	var s = m.s
	var result = s[Match.RESULT]
	if result:
		return 0 if result == 2 else (WIN - ply) * result * _side(ply)
	if depth <= 0:
		return _quiet(alpha, beta, ply, 0)
	var key = hash(s)
	var known = table.get(key, null)
	var hint = -1
	if known:
		hint = known[0]
		if known[1] >= depth and (known[2] == 0 or (known[2] == 1 and known[3] >= beta) or (known[2] == 2 and known[3] <= alpha)):
			return known[3]
	var original = alpha
	var best = -INFINITE
	var best_action = -1
	var order = _ordered(m.generate(), hint)
	var still = 0
	if depth == 1:
		still = _evaluate()
	for i in range(order.size()):
		var a = order[i]
		var calm = (a >> 18) == 0 and s[(a >> 6) & 63] == 0 and not (a >> 12) & 7
		# At the last ply, quiet steps cannot rescue a position that is far behind.
		if depth == 1 and calm and i > 0 and still + 160 < alpha and absi(alpha) < WIN - 100:
			continue
		m.s = s.duplicate()
		m.judge_mates = depth > 1
		m.apply(a)
		var after = m.s
		var value: int
		if i == 0:
			value = -_search(depth - 1, -beta, -alpha, ply + 1)
		else:
			var less = 1 if depth >= 3 and calm and i > 5 else 0
			value = -_search(depth - 1 - less, -alpha - 1, -alpha, ply + 1)
			if value > alpha and (less or value < beta) and not stopped:
				m.s = after
				value = -_search(depth - 1, -beta, -alpha, ply + 1)
		if stopped:
			return 0
		if value > best:
			best = value
			best_action = a
			alpha = maxi(alpha, value)
			if alpha >= beta:
				break
	if table.size() > 40000:
		table.clear()
	table[key] = [best_action, depth, 1 if best >= beta else 2 if best <= original else 0, best]
	return best

## Plays out strikes that destroy something or wound a king.
func _quiet(alpha: int, beta: int, ply: int, depth: int) -> int:
	var s = m.s
	var value = _evaluate()
	if value >= beta or depth >= 4:
		return value
	alpha = maxi(alpha, value)
	var scored = PackedInt64Array()
	for a in m.generate():
		if a >> 18:
			continue
		var t = (a >> 6) & 63
		if s[t] == 0:
			continue
		var target = worth[s[Match.PF + t]]
		var gain = target if m.lethal(a & 63, t) else target / 2 if absi(s[t]) == 6 else 0
		if gain and value + gain + 120 > alpha:
			scored.append(gain << 20 | a)
	scored.sort()
	for i in range(scored.size() - 1, -1, -1):
		_tick()
		if stopped:
			return 0
		m.s = s.duplicate()
		m.judge_mates = false
		m.apply(scored[i] & MASK)
		var result = m.s[Match.RESULT]
		var reply: int
		if result:
			reply = 0 if result == 2 else (WIN - ply) * result * _side(ply)
		else:
			reply = -_quiet(-beta, -alpha, ply + 1, depth + 1)
		if stopped:
			return 0
		if reply > value:
			value = reply
			alpha = maxi(alpha, value)
			if alpha >= beta:
				break
	return value

func _evaluate() -> int:
	var s = m.s
	var total = 0
	for i in range(64):
		var piece = s[i]
		if piece == 0:
			continue
		var pf = s[Match.PF + i]
		var v = worth[pf]
		var kind = absi(piece)
		var most = s[Match.MAX + i]
		var score = v * (40 * most + 60 * s[Match.HP + i]) / (100 * most)
		if s[Match.SH + i]:
			score += v * mini(s[Match.SH + i], most) / (4 * most) + 2
		if kind == 1:
			var advance = (6 - (i >> 3)) if piece > 0 else ((i >> 3) - 1)
			score += advance * advance * 3 + CENTRE[i & 7] * 3
		elif kind == 6:
			score -= (CENTRE[i & 7] + CENTRE[i >> 3]) * 6
		else:
			score += (CENTRE[i & 7] + CENTRE[i >> 3]) * (8 if kind < 4 else 3)
		score -= s[Match.CD + i] * 3
		var mask = s[Match.MASK + i]
		if mask:
			if mask & 3:
				score -= v / 8
			if mask & 4:
				score -= v / 14
			if mask & 8:
				score -= 10
			if mask & 48:
				score -= mini(v / 5, 90)
			if mask & 192:
				score -= v / 20
			if mask & 256:
				score += v / 20 + 6
			if mask & 512:
				score += v / 6 + 10
			if mask & 3072:
				score += v / 20
		total += score if piece > 0 else -score
	total += (s[Match.MANA] - s[Match.MANA + 1]) * 9
	for side in range(2):
		var cond = m.conditions[side]
		if cond.type > 0:
			total += _goal(cond, side) * (1 - side * 2)
	return total * s[Match.TURN] + 8

## How close a side is to its objective.
func _goal(cond: Dictionary, side: int) -> int:
	var s = m.s
	var color = 1 - side * 2
	if cond.type == 2 or cond.type == 3:
		var score = 0
		for i in range(64):
			if s[i] * color < 0 and (absi(s[i]) == cond.kind if cond.type == 2 else s[Match.PF + i] == cond.profile):
				score -= 300 + 400 * s[Match.HP + i] / s[Match.MAX + i]
		return score
	if cond.type not in [4, 5, 7]:
		return 0
	var total = s[Match.HOLD + side] * 60
	for q in cond.squares:
		var best = 0
		for i in range(64):
			if s[i] * color <= 0 or (cond.type == 7 and s[Match.PF + i] != cond.profile) or (cond.kind and absi(s[i]) != cond.kind):
				continue
			best = maxi(best, 8 - maxi(absi((i & 7) - (q & 7)), absi((i >> 3) - (q >> 3))))
		if cond.type == 5:
			total += best * 12
		else:
			total = maxi(total, best * 45)
	return total
