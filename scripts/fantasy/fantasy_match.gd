class_name FantasyMatch
extends RefCounted
## Fantasy rules: chess movement with health, abilities, statuses, terrain and objectives.
## See docs/MECHANICS.md. The whole state is one packed array, so undo, saving and AI search copy
## a few kilobytes. Fields are laid out one after another, 64 squares each: s[HP + square].

const HP = 64
const MAX = 128
const SH = 192
const ATK = 256
const CD = 320
const PF = 384      # profile: index into the compiled class/special tables
const MV = 448      # movement kind (usually the piece kind)
const MASK = 512    # one bit per active status
const ST = 576      # 12 statuses, 64 squares each: turns left
const HZ = 1344     # hazard index + 1
const HT = 1408     # half turns left, -1 for permanent
const G = 1472
const TURN = G
const PLY = G + 1
const MANA = G + 2      # + side (0 white, 1 black)
const RIGHTS = G + 4
const EP = G + 5
const QUIET = G + 6
const RNG = G + 7
const RESULT = G + 8    # 1 white, -1 black, 2 draw
const REASON = G + 9
const KING_DEAD = G + 10
const HOLD = G + 12
const KING_AT = G + 14
const ULTS = G + 16
const COUNT = G + 18
const LOST_KIND = G + 20    # + side * 7 + kind: units lost
const LOST_SPECIAL = G + 34 # + side * 40 + special index
const SIZE = G + 114

const STUN = 0
const FREEZE = 1
const ROOT = 2
const SILENCE = 3
const POISON = 4
const BURN = 5
const WEAKEN = 6
const CURSE = 7
const EMPOWER = 8
const WARD = 9
const REGEN = 10
const ETHEREAL = 11
const HELPLESS = 3          # stun, freeze
const IMMOBILE = 7          # stun, freeze, root
const HARMLESS = 2055       # those and ethereal: cannot strike
const HARMFUL = 0xFF
const FOREVER = 99

const M_ATK = 0
const M_HP = 1
const M_SHIELD = 2
const M_ARMOR = 3
const M_PIERCE = 4
const M_REGEN = 5
const M_LIFESTEAL = 6
const M_KILL_MANA = 7
const M_KILL_SHIELD = 8
const M_KILL_EMPOWER = 9
const M_THORNS = 10
const M_CLEAVE = 11
const M_BURST = 12
const M_HAZARD_RES = 13
const M_STATUS_RES = 14
const M_HIT = 15            # poison, burn, weaken, curse, silence, root
const M_VS_HEAVY = 21
const M_VS_LIGHT = 22
const M_CHARGE = 23
const M_WARD = 24
const M_STEP = 25
const M_COST = 26
const M_COOLDOWN = 27
const M_POWER = 28
const M_RANGE = 29
const M_TURNS = 30
const M_SELF_SHIELD = 31
const M_ULT_COST = 32
const M_ULT_POWER = 33
const M_START_MANA = 34
const M_MAX_MANA = 35
const MODS = 36
const HIT_STATUS = [POISON, BURN, WEAKEN, CURSE, SILENCE, ROOT]

const STRIKE = 0
const SPELL = 1
const TERRAIN = 2
const TOXIN = 3
const FIRE = 4
const BACKLASH = 5

const T_MOVE = 0
const T_ABILITY = 1
const T_ULTIMATE = 2
const T_PASS = 3
const REASONS = ["", "king_slain", "checkmate", "annihilated", "survived", "captured", "reached", "held", "escorted", "escort_lost", "turn_limit", "no_progress"]
const CONDITIONS = ["king", "survive", "capture_kind", "capture_special", "reach", "hold", "annihilate", "escort"]
const QUIET_LIMIT = 100

# Compiled once per match, shared by copies, never changed afterwards.
var config: Dictionary = {}
var armies = ["legion", "undead"]
var mods = PackedInt32Array()       # profile * MODS + modifier
var base_hp = PackedInt32Array()
var base_atk = PackedInt32Array()
var base_shield = PackedInt32Array()
var move_kind = PackedInt32Array()
var unit_kind = PackedInt32Array()
var ability_of = PackedInt32Array() # profile -> ability index or -1
var ultimate_of = PackedInt32Array()
var immune = PackedInt32Array()     # status bits
var mate_immune = PackedByteArray()
var formation = PackedInt32Array([0, 0])
var devotion = PackedInt32Array([0, 0])
var harvest_mana = PackedInt32Array([0, 0])
var harvest_heal = PackedInt32Array([0, 0])
var mana_cap = PackedInt32Array([10, 10])
var mana_gain = PackedInt32Array([1, 1])
var walls = false
var pulses: Array = []              # hazard indexes that act on a timer
var conditions: Array = [{}, {}]
var turn_limit = 0
var limit_winner = 0

var s = PackedInt32Array()
var past: Array = []                # earlier states
var actions = PackedInt32Array()
var judge_mates = true              # AI search skips the mate test in its shallowest nodes
var recording = true                # events are skipped during AI search
var events: Array = []
var acting = 0                      # colour whose action is being resolved, 0 during upkeep
var cached: Array = []
var cached_for = -1

var reason: String:
	get: return REASONS[s[REASON]]
var turn: int:
	get: return s[TURN]
var round_number: int:
	get: return s[PLY] / 2 + 1

# --- setup -----------------------------------------------------------------------------------

## Returns null when the configuration cannot be played.
static func create(setup: Dictionary = {}) -> FantasyMatch:
	var m = FantasyMatch.new()
	return m if m._setup(FantasyData.whole(JSON.parse_string(JSON.stringify(setup)))) else null

func _setup(c: Dictionary) -> bool:
	config = c
	var board = c.get("board", [])
	if board.is_empty():
		board = Array(ChessPosition.start_board)
	if board.size() != 64 or board.any(func(v): return typeof(v) != TYPE_INT or absi(v) > 6):
		return false
	_compile(c.get("loadouts", {}))
	s.resize(SIZE)
	s.fill(0)
	s[TURN] = -1 if int(c.get("turn", 1)) < 0 else 1
	s[EP] = -1
	s[RNG] = (int(c.get("seed", 1)) * 7919 + 17) & 0x7FFFFFFF
	s[KING_AT] = -1
	s[KING_AT + 1] = -1
	for i in range(64):
		if board[i]:
			_place(i, absi(board[i]), signi(board[i]))
	for entry in c.get("specials", []):
		var index = FantasyData.special_index.get(entry.get("id", ""), -1)
		var at = int(entry.get("at", -1))
		if index < 0 or at < 0 or at > 63:
			return false
		var color = signi(s[at])
		if color == 0:
			color = int(entry.get("color", 1 if armies[0] == FantasyData.specials[index].army else -1))
		_erase(at)
		_place(at, unit_kind[FantasyData.SPECIAL_PROFILE + index], color, FantasyData.SPECIAL_PROFILE + index)
	for pair in [[60, 63, 1, 1], [60, 56, 1, 2], [4, 7, -1, 4], [4, 0, -1, 8]]:
		if s[pair[0]] == 6 * pair[2] and s[pair[1]] == 4 * pair[2]:
			s[RIGHTS] |= pair[3]
	if c.has("rights"):
		s[RIGHTS] &= int(c.rights)
	var hazard_list = c.get("hazards", FantasyData.arena_hazards(c.get("arena", "")))
	for entry in hazard_list:
		var index = FantasyData.hazard_index.get(entry.get("id", ""), -1)
		if index < 0:
			return false
		var squares = entry.get("squares", [])
		if squares.is_empty():
			squares = FantasyData.hazards[index]["default"]
		var lasting = int(entry.get("turns", -1))
		for q in squares:
			if int(q) < 0 or int(q) > 63:
				return false
			s[HZ + int(q)] = index + 1
			s[HT + int(q)] = lasting * 2 if lasting > 0 else -1
		walls = walls or "wall" in FantasyData.hazards[index].on
		if ("pulse" in FantasyData.hazards[index].on or FantasyData.hazards[index].has("spread")) and index not in pulses:
			pulses.append(index)
	var given = c.get("mana", {})
	for side in range(2):
		var rule: Dictionary = FantasyData.rules.mana.duplicate()
		var own = given.get(str(1 - side * 2), {}) if typeof(given) == TYPE_DICTIONARY else given
		if typeof(own) == TYPE_DICTIONARY:
			rule.merge(own, true)
		else:
			rule.start = int(own)
		var start = int(rule.start)
		mana_cap[side] = int(rule.max)
		mana_gain[side] = int(rule.gain)
		for kind in range(1, 7):
			start += mods[(side * 7 + kind) * MODS + M_START_MANA]
			mana_cap[side] += mods[(side * 7 + kind) * MODS + M_MAX_MANA]
		s[MANA + side] = clampi(start, 0, mana_cap[side])
	turn_limit = int(c.get("turn_limit", 0))
	limit_winner = int(c.get("turn_limit_winner", 0))
	for side in range(2):
		var given_condition = c.get("victory", {}).get(str(1 - side * 2), {"type": "king"})
		if not _compile_condition(side, given_condition):
			return false
	return s[COUNT] > 0 and s[COUNT + 1] > 0

func _compile(loadouts: Dictionary) -> void:
	var total = FantasyData.SPECIAL_PROFILE + FantasyData.specials.size()
	mods.resize(total * MODS)
	mods.fill(0)
	for list in [base_hp, base_atk, base_shield, move_kind, unit_kind, ability_of, ultimate_of, immune]:
		list.resize(total)
		list.fill(0)
	mate_immune.resize(total)
	mate_immune.fill(0)
	for side in range(2):
		var loadout = loadouts.get(str(1 - side * 2), {})
		var army = loadout.get("army", armies[side])
		if army not in ["legion", "undead"]:
			army = armies[side]
		armies[side] = army
		var immunity = 0
		for passive in FantasyData.rules.passives:
			if passive.army != army:
				continue
			formation[side] = passive.get("reduction", formation[side])
			devotion[side] = passive.get("regen", devotion[side])
			harvest_mana[side] = passive.get("mana", harvest_mana[side])
			harvest_heal[side] = passive.get("heal", harvest_heal[side])
			for id in passive.get("immune", []):
				immunity |= 1 << FantasyData.STATUSES.find(id)
		for kind in range(1, 7):
			var pf = side * 7 + kind
			var name = FantasyData.KINDS[kind]
			for id in FantasyData.valid_skills(army, name, loadout.get("skills", {}).get(name, [])):
				_add_mods(pf, FantasyData.skill(id).mods)
			var worn = loadout.get("equipment", {}).get(name, {})
			for slot in FantasyData.SLOTS:
				var id = worn.get(slot, "")
				if id and FantasyData.can_equip(id, slot, army, name):
					_add_mods(pf, FantasyData.item(id).mods)
			var unit = FantasyData.rules.units[name]
			base_hp[pf] = unit.hp + mods[pf * MODS + M_HP]
			base_atk[pf] = unit.atk + mods[pf * MODS + M_ATK]
			base_shield[pf] = mods[pf * MODS + M_SHIELD]
			move_kind[pf] = kind
			unit_kind[pf] = kind
			var own = FantasyData.class_abilities(army, name)
			ability_of[pf] = FantasyData.ability_index.get(own[0], -1)
			ultimate_of[pf] = FantasyData.ability_index.get(own[1], -1)
			immune[pf] = immunity | (IMMOBILE if kind == 6 else 0)
	for i in range(FantasyData.specials.size()):
		var special = FantasyData.specials[i]
		var pf = FantasyData.SPECIAL_PROFILE + i
		_add_mods(pf, special.mods)
		base_hp[pf] = special.hp + mods[pf * MODS + M_HP]
		base_atk[pf] = special.atk + mods[pf * MODS + M_ATK]
		base_shield[pf] = special.shield + mods[pf * MODS + M_SHIELD]
		unit_kind[pf] = FantasyData.KINDS.find(special.kind)
		move_kind[pf] = FantasyData.KINDS.find(special.move)
		ability_of[pf] = FantasyData.ability_index.get(special.ability, -1)
		ultimate_of[pf] = -1
		for id in special.immune + (["poison"] if special.army == "undead" else []):
			immune[pf] |= 1 << FantasyData.STATUSES.find(id)
		if unit_kind[pf] == 6:
			immune[pf] |= IMMOBILE
		mate_immune[pf] = 1 if special.mate_immune else 0

func _add_mods(pf: int, given: Dictionary) -> void:
	for id in given:
		mods[pf * MODS + FantasyData.MODS.find(id)] += int(given[id])

func _compile_condition(side: int, c: Dictionary) -> bool:
	var type = CONDITIONS.find(c.get("type", "king"))
	if type < 0:
		return false
	var out = {"type": type, "king_wins": c.get("king_wins", true), "turns": int(c.get("turns", 1)), "count": int(c.get("count", 1)), "kind": 0, "profile": -1, "squares": PackedInt32Array()}
	var kind = c.get("kind", 0)
	out.kind = FantasyData.KINDS.find(kind) if typeof(kind) == TYPE_STRING else int(kind)
	var id = c.get("special", c.get("id", ""))
	if id:
		if not FantasyData.special_index.has(id):
			return false
		out.profile = FantasyData.SPECIAL_PROFILE + FantasyData.special_index[id]
	for q in c.get("squares", []):
		if int(q) < 0 or int(q) > 63:
			return false
		out.squares.append(int(q))
	out["need"] = int(c.get("need", out.squares.size()))
	if type in [4, 5, 7] and out.squares.is_empty() or type == 7 and out.profile < 0 or type == 2 and (out.kind < 1 or out.kind > 6):
		return false
	conditions[side] = out
	return true

# --- units -----------------------------------------------------------------------------------

func _place(at: int, kind: int, color: int, profile: int = -1) -> void:
	var side = 0 if color > 0 else 1
	var pf = profile if profile >= 0 else side * 7 + kind
	s[at] = kind * color
	s[PF + at] = pf
	s[HP + at] = base_hp[pf]
	s[MAX + at] = base_hp[pf]
	s[ATK + at] = base_atk[pf]
	s[SH + at] = base_shield[pf]
	s[MV + at] = move_kind[pf]
	if mods[pf * MODS + M_WARD]:
		s[ST + WARD * 64 + at] = FOREVER
		s[MASK + at] = 1 << WARD
	s[COUNT + side] += 1
	if kind == 6:
		s[KING_AT + side] = at

func _erase(at: int) -> void:
	if s[at] == 0:
		return
	var side = 0 if s[at] > 0 else 1
	s[COUNT + side] -= 1
	if s[KING_AT + side] == at:
		s[KING_AT + side] = -1
	for o in range(at, HZ, 64):
		s[o] = 0

func _relocate(f: int, t: int) -> void:
	for o in range(0, HZ, 64):
		s[o + t] = s[o + f]
		s[o + f] = 0
	s[RIGHTS] &= ChessPosition.rights_mask[f] & ChessPosition.rights_mask[t]
	if s[t] == 6:
		s[KING_AT] = t
	elif s[t] == -6:
		s[KING_AT + 1] = t

func _set_status(at: int, id: int, turns: int) -> void:
	s[ST + id * 64 + at] = turns
	if turns > 0:
		s[MASK + at] |= 1 << id
	else:
		s[MASK + at] &= ~(1 << id)

## Turns count the unit's own turns that the effect covers.
func _afflict(at: int, id: int, turns: int) -> void:
	if s[at] == 0 or turns <= 0:
		return
	var pf = s[PF + at]
	if immune[pf] & (1 << id):
		return
	if (1 << id) & HARMFUL:
		turns -= mods[pf * MODS + M_STATUS_RES]
		if turns <= 0:
			return
	var stored = turns
	# The current turn also ends for this unit, so it must not use up the effect.
	if signi(s[at]) == acting or (acting == 0 and (id == POISON or id == BURN)):
		stored += 1
	if stored > s[ST + id * 64 + at]:
		_set_status(at, id, stored)
	if recording:
		events.append({"t": "status", "at": at, "id": FantasyData.STATUSES[id], "turns": turns})

func _heal(at: int, amount: int) -> void:
	var gained = mini(amount, s[MAX + at] - s[HP + at])
	if s[at] == 0 or gained <= 0:
		return
	s[HP + at] += gained
	if recording:
		events.append({"t": "heal", "at": at, "amount": gained})

func _shield(at: int, amount: int) -> void:
	s[SH + at] = mini(s[SH + at] + amount, 40)
	if recording:
		events.append({"t": "shield", "at": at, "amount": amount, "left": s[SH + at]})

func _gain_mana(color: int, amount: int) -> void:
	var side = 0 if color > 0 else 1
	var gained = mini(amount, mana_cap[side] - s[MANA + side])
	if gained <= 0:
		return
	s[MANA + side] += gained
	if recording:
		events.append({"t": "mana", "color": color, "amount": gained})

func _near_pawn(at: int, color: int) -> bool:
	for q in ChessPosition.king_to[at]:
		if s[q] == color:
			return true
	return false

## Damage that would arrive after armour and curses, before shields. -1 when it is blocked outright.
func incoming(at: int, amount: int, mode: int) -> int:
	var mask = s[MASK + at]
	if mode <= SPELL:
		if mask & ((1 << WARD) | (1 << ETHEREAL)):
			return -1
		if mask & (1 << CURSE):
			amount += 10
	if mode == TOXIN or mode == FIRE:
		return amount
	var m = s[PF + at] * MODS
	if mode == TERRAIN:
		return maxi(amount - mods[m + M_HAZARD_RES], 0)
	amount -= mods[m + M_ARMOR]
	var color = signi(s[at])
	var guard = formation[0 if color > 0 else 1]
	if guard and _near_pawn(at, color):
		amount -= guard
	return maxi(amount, 5)

func strike_power(f: int, at: int) -> int:
	var m = s[PF + f] * MODS
	var power = s[ATK + f]
	var mask = s[MASK + f]
	if mask & (1 << EMPOWER):
		power += 15
	if mask & (1 << WEAKEN):
		power -= 15
	power += mods[m + (M_VS_HEAVY if absi(s[at]) >= 4 else M_VS_LIGHT)]
	if mods[m + M_CHARGE] and maxi(absi((f & 7) - (at & 7)), absi((f >> 3) - (at >> 3))) >= 3:
		power += mods[m + M_CHARGE]
	return maxi(power, 5)

## Whether a strike from f would destroy the unit at `at`.
func lethal(f: int, at: int) -> bool:
	var damage = incoming(at, strike_power(f, at), STRIKE)
	return damage >= s[HP + at] + maxi(s[SH + at] - mods[s[PF + f] * MODS + M_PIERCE], 0)

## Applies damage; returns the health lost, or -1 when blocked.
func _hurt(at: int, amount: int, mode: int, by: String, pierce: int = 0) -> int:
	var damage = incoming(at, amount, mode)
	if damage < 0:
		if not s[MASK + at] & (1 << ETHEREAL) and s[ST + WARD * 64 + at]:
			_set_status(at, WARD, 0)
		if recording:
			events.append({"t": "block", "at": at})
		return -1
	if damage == 0:
		return 0
	var absorbed = 0
	if mode != TOXIN:
		absorbed = mini(damage, maxi(s[SH + at] - pierce, 0))
		s[SH + at] -= absorbed
	var lost = mini(damage - absorbed, s[HP + at])
	s[HP + at] -= lost
	if mode <= SPELL:
		s[QUIET] = 0
	if recording:
		events.append({"t": "damage", "at": at, "amount": lost, "left": s[HP + at], "absorbed": absorbed})
	if s[HP + at] <= 0:
		_kill(at, by)
	elif lost and s[MASK + at] & (1 << FREEZE):
		_set_status(at, FREEZE, 0)
	return lost

func _kill(at: int, by: String) -> void:
	var color = signi(s[at])
	var kind = absi(s[at])
	var side = 0 if color > 0 else 1
	var pf = s[PF + at]
	if recording:
		events.append({"t": "death", "at": at, "kind": kind, "color": color, "by": by})
	_erase(at)
	s[RIGHTS] &= ChessPosition.rights_mask[at]
	s[QUIET] = 0
	s[LOST_KIND + side * 7 + kind] += 1
	if pf >= FantasyData.SPECIAL_PROFILE:
		s[LOST_SPECIAL + side * 40 + pf - FantasyData.SPECIAL_PROFILE] += 1
	if kind == 6:
		s[KING_DEAD + side] = 1
	var burst = mods[pf * MODS + M_BURST]
	if burst:
		for q in ChessPosition.king_to[at]:
			if s[q] * color < 0:
				_hurt(q, burst, BACKLASH, "burst")

## Resolves a strike. True when the victim fell.
func _strike(f: int, at: int, color: int) -> bool:
	var m = s[PF + f] * MODS
	var name = FantasyData.KINDS[absi(s[f])]
	if recording:
		events.append({"t": "attack", "from": f, "to": at, "style": name})
	var thorns = mods[s[PF + at] * MODS + M_THORNS]
	var lost = _hurt(at, strike_power(f, at), STRIKE, name, mods[m + M_PIERCE])
	s[QUIET] = 0
	if lost < 0:
		return false
	var fell = s[at] == 0
	var cleave = mods[m + M_CLEAVE]
	if cleave:
		for q in ChessPosition.king_to[at]:
			if s[q] * color < 0:
				_hurt(q, cleave, SPELL, name)
	if s[f] * color <= 0:
		return fell
	if lost and mods[m + M_LIFESTEAL]:
		_heal(f, mods[m + M_LIFESTEAL])
	if not fell:
		if s[at]:
			for i in range(6):
				if mods[m + M_HIT + i]:
					_afflict(at, HIT_STATUS[i], mods[m + M_HIT + i])
			if thorns:
				_hurt(f, thorns, BACKLASH, "thorns")
		return false
	var side = 0 if color > 0 else 1
	if harvest_mana[side] + mods[m + M_KILL_MANA]:
		_gain_mana(color, harvest_mana[side] + mods[m + M_KILL_MANA])
	if harvest_heal[side]:
		_heal(f, harvest_heal[side])
	if mods[m + M_KILL_SHIELD]:
		_shield(f, mods[m + M_KILL_SHIELD])
	if mods[m + M_KILL_EMPOWER]:
		_afflict(f, EMPOWER, mods[m + M_KILL_EMPOWER])
	return true

# --- terrain ---------------------------------------------------------------------------------

func _blocked(at: int) -> bool:
	return walls and s[HZ + at] > 0 and "wall" in FantasyData.hazards[s[HZ + at] - 1].on

func _remove_hazard(at: int) -> void:
	var id = FantasyData.hazards[s[HZ + at] - 1].id
	s[HZ + at] = 0
	s[HT + at] = 0
	if recording:
		events.append({"t": "hazard_end", "id": id, "squares": [at]})

func _trigger(at: int, hazard: Dictionary, on: String) -> void:
	if recording and on != "pulse":
		events.append({"t": "hazard", "id": hazard.id, "squares": [at], "on": on})
	for e in hazard.effects:
		if s[at] == 0:
			return
		match e.op:
			"damage":
				_hurt(at, e.amount, TERRAIN, hazard.id)
			"heal":
				_heal(at, e.amount)
			"mana":
				_gain_mana(signi(s[at]), e.amount)
			"status":
				_afflict(at, FantasyData.STATUSES.find(e.status), e.turns)

## A unit arrives on a square, gliding along (dx, dy) or (0, 0) for a jump. Returns where it ends, -1 if it fell.
func _arrive(at: int, dx: int, dy: int) -> int:
	while s[HZ + at]:
		var hazard = FantasyData.hazards[s[HZ + at] - 1]
		if "enter" in hazard.on:
			_trigger(at, hazard, "enter")
			if hazard.get("once", false):
				_remove_hazard(at)
			if s[at] == 0:
				return -1
		if "slide" not in hazard.on or (dx == 0 and dy == 0):
			break
		var x = (at & 7) + dx
		var y = (at >> 3) + dy
		if x < 0 or x > 7 or y < 0 or y > 7 or s[y * 8 + x] or _blocked(y * 8 + x):
			break
		if signi(s[at]) != acting and _last_row(at, y * 8 + x):
			break
		_relocate(at, y * 8 + x)
		if recording:
			events.append({"t": "push", "from": at, "to": y * 8 + x})
		at = y * 8 + x
	return at

func _promote_if_ready(at: int, choice: int) -> void:
	if at < 0 or absi(s[at]) != 1 or (at >> 3) != (0 if s[at] > 0 else 7):
		return
	var color = s[at]
	_erase(at)
	_place(at, choice if choice else 5, color)
	if recording:
		events.append({"t": "promote", "at": at, "kind": absi(s[at]), "color": color})

# --- abilities -------------------------------------------------------------------------------

func _cost(pf: int, a: Dictionary) -> int:
	return maxi(a.cost - mods[pf * MODS + (M_ULT_COST if a.ultimate else M_COST)], 1)

func _foe(at: int, color: int) -> bool:
	return s[at] * color < 0 and not s[MASK + at] & (1 << ETHEREAL)

func _targets(f: int, a: Dictionary) -> PackedInt32Array:
	var color = signi(s[f])
	var out = PackedInt32Array()
	var reach: int = a.range + (0 if a.ultimate or a.range == 0 else mods[s[PF + f] * MODS + M_RANGE])
	var mode: String = a.target
	if mode == "self":
		if _useful(f, f, a):
			out.append(f)
	elif mode.begins_with("enemy_"):
		var first = 4 if mode == "enemy_diagonal" else 0
		var last = 4 if mode == "enemy_orthogonal" else 8
		for d in range(first, last):
			var steps = 0
			for t in ChessPosition.rays[f * 8 + d]:
				steps += 1
				if steps > reach or _blocked(t):
					break
				if s[t]:
					if _foe(t, color):
						out.append(t)
					break
	else:
		var x = f & 7
		var y = f >> 3
		for row in range(maxi(y - reach, 0), mini(y + reach, 7) + 1):
			for file in range(maxi(x - reach, 0), mini(x + reach, 7) + 1):
				var t = row * 8 + file
				var ok = false
				match mode:
					"enemy":
						ok = _foe(t, color)
					"ally":
						ok = s[t] * color > 0 and _useful(f, t, a)
					"empty":
						ok = s[t] == 0 and not _blocked(t) and (a.effects[0].op != "summon" or _can_summon(t, color))
					"square":
						ok = _useful(f, t, a)
				if ok:
					out.append(t)
	return out

func _can_summon(at: int, color: int) -> bool:
	return s[at] == 0 and not _blocked(at) and (at >> 3) != (0 if color > 0 else 7) and s[COUNT + (0 if color > 0 else 1)] < FantasyData.rules.unit_cap

## An ability may only be aimed where at least one of its effects does something.
func _useful(f: int, at: int, a: Dictionary) -> bool:
	var color = signi(s[f])
	for e in a.effects:
		match e.op:
			"damage", "status", "push":
				if e.who == "enemy" or e.op == "status":
					if not _area(e, f, at, color).is_empty() and e.area != "self":
						return true
			"shield":
				if not _area(e, f, at, color).is_empty():
					return true
			"heal":
				for q in _area(e, f, at, color):
					if s[HP + q] < s[MAX + q]:
						return true
			"cleanse":
				for q in _area(e, f, at, color):
					if s[MASK + q] & HARMFUL:
						return true
			"summon":
				for q in ChessPosition.king_to[f]:
					if _can_summon(q, color):
						return true
	return false

func _area(e: Dictionary, f: int, at: int, color: int) -> PackedInt32Array:
	var out = PackedInt32Array()
	var ally: bool = e.who == "ally"
	if e.area == "self":
		out.append(f)
		return out
	if e.area == "target":
		if s[at] * color > 0 if ally else _foe(at, color):
			out.append(at)
		return out
	var centre = f if e.area == "around_self" else at
	var radius: int = e.radius
	var x = centre & 7
	var y = centre >> 3
	for row in range(maxi(y - radius, 0), mini(y + radius, 7) + 1):
		for file in range(maxi(x - radius, 0), mini(x + radius, 7) + 1):
			var q = row * 8 + file
			if s[q] and (s[q] * color > 0 if ally else _foe(q, color)):
				out.append(q)
	return out

func _use(f: int, at: int, index: int, color: int) -> void:
	var a = FantasyData.abilities[index]
	var pf = s[PF + f]
	var m = pf * MODS
	var side = 0 if color > 0 else 1
	var cost = _cost(pf, a)
	s[MANA + side] -= cost
	var power = 0
	var longer = 0
	if a.ultimate:
		s[ULTS + side] += 1
		power = mods[m + M_ULT_POWER]
	else:
		s[CD + f] = maxi(a.cooldown - mods[m + M_COOLDOWN], 1) + 1
		power = mods[m + M_POWER]
		longer = mods[m + M_TURNS]
	if recording:
		var shown = [at]
		for e in a.effects:
			if e.area.begins_with("around"):
				var centre = f if e.area == "around_self" and a.target == "self" else at
				for q in range(64):
					if q != centre and maxi(absi((q & 7) - (centre & 7)), absi((q >> 3) - (centre >> 3))) <= e.radius and q not in shown:
						shown.append(q)
		events.append({"t": "ability", "id": a.id, "from": f, "target": at, "squares": shown})
		events.append({"t": "mana", "color": color, "amount": -cost})
	var dx = signi((at & 7) - (f & 7))
	var dy = signi((at >> 3) - (f >> 3))
	var me = f
	var moved = false
	var glide = false
	for e in a.effects:
		if s[me] * color <= 0:
			break
		match e.op:
			"damage":
				for q in _area(e, me, at, color):
					if s[q] * color < 0:
						_hurt(q, e.amount + power, SPELL, a.id)
			"drain":
				if _foe(at, color):
					var lost = _hurt(at, e.amount + power, SPELL, a.id)
					if lost > 0:
						_heal(me, lost)
			"heal":
				for q in _area(e, me, at, color):
					_heal(q, e.amount + power)
			"shield":
				for q in _area(e, me, at, color):
					_shield(q, e.amount + power)
			"cleanse":
				for q in _area(e, me, at, color):
					for id in range(8):
						if s[MASK + q] & (1 << id):
							_set_status(q, id, 0)
							if recording:
								events.append({"t": "status", "at": q, "id": FantasyData.STATUSES[id], "turns": 0})
			"status":
				for q in _area(e, me, at, color):
					_afflict(q, FantasyData.STATUSES.find(e.status), e.turns + longer)
			"push":
				for q in _area(e, me, at, color):
					_push(q, signi((q & 7) - (me & 7)), signi((q >> 3) - (me >> 3)), e.slam, a.id)
			"dash":
				var stop = at - dx - dy * 8
				if stop != me:
					_relocate(me, stop)
					if recording:
						events.append({"t": "move", "from": me, "to": stop})
					me = stop
					moved = true
					glide = true
			"teleport":
				_relocate(me, at)
				if recording:
					events.append({"t": "move", "from": me, "to": at})
				me = at
				moved = true
			"pull":
				var stop = me + dx + dy * 8
				if stop != at and not _anchored(at) and not _last_row(at, stop):
					_relocate(at, stop)
					if recording:
						events.append({"t": "push", "from": at, "to": stop})
					at = _arrive(stop, -dx, -dy)
					if at < 0 or s[at] == 0:
						break
			"summon":
				var spots = [at] if e.area == "target" else Array(ChessPosition.king_to[me])
				var left: int = e.count
				for q in spots:
					if left and _can_summon(q, color):
						_place(q, FantasyData.KINDS.find(e.kind), color)
						s[QUIET] = 0
						left -= 1
						if recording:
							events.append({"t": "summon", "at": q, "kind": absi(s[q]), "color": color, "special": unit_at(q).special})
	if s[me] * color <= 0:
		return
	if not a.ultimate and mods[m + M_SELF_SHIELD]:
		_shield(me, mods[m + M_SELF_SHIELD])
	if moved:
		_arrive(me, dx if glide else 0, dy if glide else 0)

## Bosses that cannot be rooted cannot be moved either.
func _anchored(at: int) -> bool:
	return s[PF + at] >= FantasyData.SPECIAL_PROFILE and immune[s[PF + at]] & (1 << ROOT) != 0

## Pawns are never forced onto their promotion row.
func _last_row(at: int, to: int) -> bool:
	return absi(s[at]) == 1 and (to >> 3) == (0 if s[at] > 0 else 7)

func _push(at: int, dx: int, dy: int, slam: int, by: String) -> void:
	if s[at] == 0 or _anchored(at):
		return
	var x = (at & 7) + dx
	var y = (at >> 3) + dy
	if x < 0 or x > 7 or y < 0 or y > 7 or s[y * 8 + x] or _blocked(y * 8 + x) or _last_row(at, y * 8 + x):
		_hurt(at, slam, BACKLASH, by)
		return
	_relocate(at, y * 8 + x)
	if recording:
		events.append({"t": "push", "from": at, "to": y * 8 + x})
	_arrive(y * 8 + x, dx, dy)

# --- actions ---------------------------------------------------------------------------------
# Integer action: from | to << 6 | promotion << 12 | flag << 15 | type << 18

func generate() -> PackedInt32Array:
	var out = PackedInt32Array()
	if s[RESULT]:
		return out
	var c = s[TURN]
	var up = -8 * c
	var rays = ChessPosition.rays
	var purse = s[MANA + (0 if c > 0 else 1)]
	for f in range(64):
		if s[f] * c <= 0:
			continue
		var mask = s[MASK + f]
		if mask & HELPLESS:
			continue
		var pf = s[PF + f]
		if not mask & IMMOBILE:
			var first = out.size()
			var kind = s[MV + f]
			if kind == 1:
				_pawn_moves(out, f, c, up)
			elif kind == 2 or kind == 6:
				for t in (ChessPosition.knight_to[f] if kind == 2 else ChessPosition.king_to[f]):
					if s[t] == 0:
						if not walls or not _blocked(t):
							out.append(f | t << 6)
					elif s[t] * c < 0 and not s[MASK + t] & (1 << ETHEREAL):
						out.append(f | t << 6)
				if s[f] == 6 * c and s[RIGHTS] and f == (60 if c > 0 else 4):
					_castling(out, f, c)
			else:
				for d in range(4 if kind == 3 else 0, 4 if kind == 4 else 8):
					for t in rays[f * 8 + d]:
						if s[t] == 0:
							if walls and _blocked(t):
								break
							out.append(f | t << 6)
							continue
						if s[t] * c < 0 and not s[MASK + t] & (1 << ETHEREAL):
							out.append(f | t << 6)
						break
			if mods[pf * MODS + M_STEP]:
				for t in ChessPosition.king_to[f]:
					if s[t] == 0 and not _blocked(t) and out.find(f | t << 6, first) < 0 and out.find(f | t << 6 | 5 << 12, first) < 0:
						out.append(f | t << 6)
			if mask & (1 << ETHEREAL):
				var kept = PackedInt32Array()
				for i in range(first, out.size()):
					if s[(out[i] >> 6) & 63] == 0 and (out[i] >> 15) & 3 != 1:
						kept.append(out[i])
				out.resize(first)
				out.append_array(kept)
		if mask & (1 << SILENCE):
			continue
		if ability_of[pf] >= 0 and s[CD + f] == 0:
			var a = FantasyData.abilities[ability_of[pf]]
			if purse >= _cost(pf, a):
				for t in _targets(f, a):
					out.append(f | t << 6 | T_ABILITY << 18)
		if ultimate_of[pf] >= 0:
			var a = FantasyData.abilities[ultimate_of[pf]]
			if purse >= _cost(pf, a) and s[ULTS + (0 if c > 0 else 1)] < a.uses:
				for t in _targets(f, a):
					out.append(f | t << 6 | T_ULTIMATE << 18)
	if out.is_empty():
		out.append(T_PASS << 18)
	return out

func _pawn_moves(out: PackedInt32Array, f: int, c: int, up: int) -> void:
	var t = f + up
	if t < 0 or t > 63:
		return
	var last = (t >> 3) == (0 if c > 0 else 7)
	if s[t] == 0 and not _blocked(t):
		if last:
			for promotion in [5, 4, 3, 2]:
				out.append(f | t << 6 | promotion << 12)
		else:
			out.append(f | t << 6)
			if (f >> 3) == (6 if c > 0 else 1) and s[t + up] == 0 and not _blocked(t + up):
				out.append(f | (t + up) << 6)
	for dx in [-1, 1]:
		if (f & 7) + dx < 0 or (f & 7) + dx > 7:
			continue
		var q = t + dx
		if s[q] * c < 0:
			if s[MASK + q] & (1 << ETHEREAL):
				continue
			if last and lethal(f, q):
				for promotion in [5, 4, 3, 2]:
					out.append(f | q << 6 | promotion << 12)
			else:
				out.append(f | q << 6)
		elif q == s[EP] and s[q] == 0 and s[q - up] == -c and not _blocked(q) and not s[MASK + q - up] & (1 << ETHEREAL):
			out.append(f | q << 6 | 1 << 15)

func _castling(out: PackedInt32Array, f: int, c: int) -> void:
	var bit = 1 if c > 0 else 4
	for short in [true, false]:
		if not s[RIGHTS] & (bit if short else bit * 2):
			continue
		var step = 1 if short else -1
		var rook = f + 3 if short else f - 4
		var clear = s[rook] == 4 * c
		var q = f + step
		while clear and q != rook:
			clear = s[q] == 0 and not _blocked(q)
			q += step
		if clear and not attacked(f, -c) and not attacked(f + step, -c) and not attacked(f + 2 * step, -c):
			out.append(f | (f + 2 * step) << 6 | 2 << 15)

## True when a unit of colour `by` that is free to act could strike this square.
func attacked(at: int, by: int) -> bool:
	for t in ChessPosition.knight_to[at]:
		if s[t] * by > 0 and s[MV + t] == 2 and not s[MASK + t] & HARMLESS:
			return true
	for t in ChessPosition.pawn_from[at + (64 if by > 0 else 0)]:
		if s[t] * by > 0 and s[MV + t] == 1 and not s[MASK + t] & HARMLESS:
			return true
	for d in range(8):
		var near = true
		for t in ChessPosition.rays[at * 8 + d]:
			var piece = s[t] * by
			if piece:
				if piece > 0:
					var kind = s[MV + t]
					if (kind == 5 or kind == (4 if d < 4 else 3) or (near and kind == 6)) and not s[MASK + t] & HARMLESS:
						return true
				break
			if walls and _blocked(t):
				break
			near = false
	return false

func _act(a: int, c: int) -> void:
	var f = a & 63
	var t = (a >> 6) & 63
	var type = a >> 18
	var side = 0 if c > 0 else 1
	var ep = -1
	acting = c
	if type == T_ABILITY or type == T_ULTIMATE:
		_use(f, t, (ability_of if type == T_ABILITY else ultimate_of)[s[PF + f]], c)
	elif type == T_MOVE:
		var flag = (a >> 15) & 3
		var pawn = s[MV + f] == 1
		if pawn:
			s[QUIET] = 0
			if absi(t - f) == 16:
				ep = (t + f) >> 1
		var victim = t + 8 * c if flag == 1 else t
		var free = true
		if s[victim]:
			free = _strike(f, victim, c) and s[f] * c > 0 and s[t] == 0
		if free:
			var kind = s[f]
			_relocate(f, t)
			if recording:
				events.append({"t": "move", "from": f, "to": t})
			if flag == 2:
				var a0 = f + 3 if t > f else f - 4
				var a1 = f + 1 if t > f else f - 1
				_relocate(a0, a1)
				if recording:
					events.append({"t": "castle", "from": a0, "to": a1})
			var line = ChessPosition.aligned[f * 64 + t]
			var stop = _arrive(t, signi((t & 7) - (f & 7)) if line else 0, signi((t >> 3) - (f >> 3)) if line else 0) if s[HZ + t] else t
			if kind == c:
				_promote_if_ready(stop, (a >> 12) & 7)
	s[EP] = ep
	acting = 0

## Plays one action to the start of the next turn. `a` must come from generate().
func apply(a: int) -> void:
	var c = s[TURN]
	_act(a, c)
	if _decide(c):
		return
	var side = 0 if c > 0 else 1
	for f in range(64):
		if s[HT + f] > 0:
			s[HT + f] -= 1
			if s[HT + f] == 0:
				_remove_hazard(f)
		if s[f] * c <= 0:
			continue
		if s[CD + f]:
			s[CD + f] -= 1
		var mask = s[MASK + f]
		if mask:
			for id in range(12):
				if mask & (1 << id):
					var o = ST + id * 64 + f
					if s[o] < FOREVER:
						s[o] -= 1
						if s[o] <= 0:
							s[MASK + f] &= ~(1 << id)
	s[TURN] = -c
	s[PLY] += 1
	s[QUIET] += 1
	if _decide_time(side, c):
		return
	_upkeep(-c)
	if _decide(c):
		return
	if judge_mates and checkmated(-c):
		_finish(c, 2)

func _upkeep(c: int) -> void:
	var side = 0 if c > 0 else 1
	_gain_mana(c, mana_gain[side])
	if s[PLY] % 2 == 0:
		for index in pulses:
			_pulse(index, s[PLY] / 2)
	for f in range(64):
		if s[f] * c <= 0:
			continue
		var mask = s[MASK + f]
		if mask & ((1 << POISON) | (1 << BURN) | (1 << REGEN)):
			if mask & (1 << REGEN):
				_heal(f, 10)
			if mask & (1 << POISON):
				_hurt(f, 10, TOXIN, "poison")
			if s[f] and mask & (1 << BURN):
				_hurt(f, 10, FIRE, "burn")
			if s[f] == 0:
				continue
		if s[HP + f] < s[MAX + f]:
			var amount = mods[s[PF + f] * MODS + M_REGEN]
			if s[f] == 6 * c:
				amount += devotion[side]
			if amount:
				_heal(f, amount)
		if s[HZ + f]:
			var hazard = FantasyData.hazards[s[HZ + f] - 1]
			if "turn" in hazard.on:
				_trigger(f, hazard, "turn")

func _pulse(index: int, number: int) -> void:
	var hazard = FantasyData.hazards[index]
	var squares = []
	for q in range(64):
		if s[HZ + q] == index + 1:
			squares.append(q)
	if squares.is_empty():
		return
	if "pulse" in hazard.on and number % int(hazard.period) == 0:
		if recording:
			events.append({"t": "hazard", "id": hazard.id, "squares": squares, "on": "pulse"})
		for q in squares:
			if s[q]:
				_trigger(q, hazard, "pulse")
	if hazard.has("spread") and number % int(hazard.spread.period) == 0:
		var spots = []
		for q in squares:
			for d in range(4):
				var ray = ChessPosition.rays[q * 8 + d]
				if not ray.is_empty() and s[HZ + ray[0]] == 0 and ray[0] not in spots:
					spots.append(ray[0])
		if not spots.is_empty():
			s[RNG] = (s[RNG] * 1103515245 + 12345) & 0x7FFFFFFF
			var q = spots[(s[RNG] >> 8) % spots.size()]
			s[HZ + q] = index + 1
			s[HT + q] = int(hazard.spread.turns) * 2
			if recording:
				events.append({"t": "hazard", "id": hazard.id, "squares": [q], "on": "spawn"})

## Attacked king, and no action that leaves it safe. Boss kings marked mate_immune must be worn down instead.
func checkmated(c: int) -> bool:
	var side = 0 if c > 0 else 1
	var king = s[KING_AT + side]
	if king < 0 or not conditions[1 - side].king_wins or mate_immune[s[PF + king]] or not in_check(c):
		return false
	var saved = s
	var was_recording = recording
	recording = false
	var trapped = true
	for a in generate():
		s = saved.duplicate()
		_act(a, c)
		if s[KING_AT + side] >= 0 and not in_check(c):
			trapped = false
			break
	s = saved
	recording = was_recording
	return trapped

func in_check(c: int) -> bool:
	var king = s[KING_AT + (0 if c > 0 else 1)]
	return king >= 0 and not s[MASK + king] & ((1 << WARD) | (1 << ETHEREAL)) and attacked(king, -c)

# --- end of the match ------------------------------------------------------------------------

func _finish(winner: int, why: int) -> bool:
	s[RESULT] = winner
	s[REASON] = why
	if recording:
		events.append({"t": "end", "result": status(), "reason": REASONS[why]})
	return true

func _decide(first: int) -> bool:
	if s[KING_DEAD] and s[KING_DEAD + 1]:
		return _finish(2, 1)
	for c in [first, -first]:
		var side = 0 if c > 0 else 1
		var cond = conditions[side]
		if s[KING_DEAD + 1 - side] and cond.king_wins:
			return _finish(c, 1)
		if s[COUNT + 1 - side] == 0:
			return _finish(c, 3)
		match cond.type:
			2:
				if s[LOST_KIND + (1 - side) * 7 + cond.kind] >= cond.count:
					return _finish(c, 5)
			3:
				var lost = 0
				for i in range(FantasyData.specials.size()):
					if cond.profile == FantasyData.SPECIAL_PROFILE + i or (cond.profile < 0 and FantasyData.specials[i].boss):
						lost += s[LOST_SPECIAL + (1 - side) * 40 + i]
				if lost >= cond.count:
					return _finish(c, 5)
			4:
				for q in cond.squares:
					if s[q] * c > 0 and (cond.kind == 0 or absi(s[q]) == cond.kind):
						return _finish(c, 6)
			7:
				for q in cond.squares:
					if s[q] * c > 0 and s[PF + q] == cond.profile:
						return _finish(c, 8)
				if s[LOST_SPECIAL + side * 40 + cond.profile - FantasyData.SPECIAL_PROFILE]:
					return _finish(-c, 9)
	return false

func _decide_time(moved: int, c: int) -> bool:
	for side in range(2):
		var cond = conditions[side]
		if cond.type == 5:
			var color = 1 - side * 2
			var held = 0
			for q in cond.squares:
				if s[q] * color > 0:
					held += 1
			if held < cond.need:
				s[HOLD + side] = 0
			elif side == moved:
				s[HOLD + side] += 1
				if s[HOLD + side] >= cond.turns:
					return _finish(color, 7)
	if s[PLY] % 2 == 0:
		for side in range(2):
			if conditions[side].type == 1 and s[PLY] / 2 >= conditions[side].turns:
				return _finish(1 - side * 2, 4)
		if turn_limit and s[PLY] / 2 >= turn_limit:
			return _finish(limit_winner if limit_winner else 2, 10)
	if s[QUIET] >= QUIET_LIMIT and conditions[0].type != 1 and conditions[1].type != 1:
		return _finish(2, 11)
	return false

func status() -> String:
	return {0: "", 1: "white", -1: "black", 2: "draw"}[s[RESULT]]

# --- public API ------------------------------------------------------------------------------

func describe(a: int) -> Dictionary:
	var type = a >> 18
	if type == T_PASS:
		return {"type": "pass"}
	var f = a & 63
	if type == T_MOVE:
		return {"type": "move", "from": f, "to": (a >> 6) & 63, "promotion": (a >> 12) & 7, "flag": ChessPosition.FLAGS[(a >> 15) & 3]}
	var index = (ability_of if type == T_ABILITY else ultimate_of)[s[PF + f]]
	return {"type": "ability", "id": FantasyData.abilities[index].id, "from": f, "target": (a >> 6) & 63}

func legal_actions() -> Array:
	if cached_for != s[PLY] or cached.is_empty():
		cached = []
		for a in generate():
			cached.append(describe(a))
		cached_for = s[PLY]
	return cached.duplicate(true)

func _find(action: Dictionary) -> int:
	for a in generate():
		var d = describe(a)
		var same = d.type == action.get("type", "move")
		for field in ["from", "to", "promotion", "target"]:
			if same and d.has(field):
				var given = action.get(field, 0 if field == "promotion" else -1)
				same = typeof(given) in [TYPE_INT, TYPE_FLOAT] and int(given) == d[field]
		if same and d.has("id"):
			same = typeof(action.get("id")) == TYPE_STRING and action.id == d.id
		if same:
			return a
	return -1

## Plays an action and returns its events in order; empty when it is not legal.
func play(action: Dictionary) -> Array:
	var a = _find(action)
	if a < 0:
		return []
	past.append(s.duplicate())
	actions.append(a)
	cached = []
	events = []
	recording = true
	apply(a)
	var out = events
	events = []
	if out.is_empty():
		out.append({"t": "pass"})
	return out

func undo() -> bool:
	if past.is_empty():
		return false
	s = past.pop_back()
	actions.resize(actions.size() - 1)
	cached = []
	return true

## Strike preview for the interface: {"damage", "lethal", "blocked"}, or {} if this is not a strike.
func preview(from: int, to: int) -> Dictionary:
	if s[from] * s[to] >= 0:
		return {}
	var damage = incoming(to, strike_power(from, to), STRIKE)
	return {"damage": maxi(damage, 0), "lethal": damage >= 0 and lethal(from, to), "blocked": damage < 0}

func unit_at(at: int) -> Dictionary:
	if at < 0 or at > 63 or s[at] == 0:
		return {}
	var pf = s[PF + at]
	var active = {}
	for id in range(12):
		if s[MASK + at] & (1 << id):
			active[FantasyData.STATUSES[id]] = s[ST + id * 64 + at]
	var waits = {}
	if ability_of[pf] >= 0:
		waits[FantasyData.abilities[ability_of[pf]].id] = s[CD + at]
	return {"kind": absi(s[at]), "color": signi(s[at]), "hp": s[HP + at], "max_hp": s[MAX + at], "shield": s[SH + at], "atk": s[ATK + at],
		"statuses": active, "cooldowns": waits, "special": FantasyData.specials[pf - FantasyData.SPECIAL_PROFILE].id if pf >= FantasyData.SPECIAL_PROFILE else ""}

func mana(color: int) -> int:
	return s[MANA + (0 if color > 0 else 1)]

func max_mana(color: int) -> int:
	return mana_cap[0 if color > 0 else 1]

func army(color: int) -> String:
	return armies[0 if color > 0 else 1]

## Works for both colours; `ready` also requires that it is this unit's turn. uses_left is -1 when unlimited.
func abilities_for(at: int) -> Array:
	var out = []
	if at < 0 or at > 63 or s[at] == 0:
		return out
	var pf = s[PF + at]
	var side = 0 if s[at] > 0 else 1
	for index in [ability_of[pf], ultimate_of[pf]]:
		if index < 0:
			continue
		var a = FantasyData.abilities[index]
		var cost = _cost(pf, a)
		var wait = 0 if a.ultimate else s[CD + at]
		var uses = maxi(a.uses - s[ULTS + side], 0) if a.ultimate else -1
		var targets = Array(_targets(at, a))
		var able = s[RESULT] == 0 and s[TURN] * s[at] > 0 and not s[MASK + at] & (HELPLESS | (1 << SILENCE))
		out.append({"id": a.id, "cost": cost, "cooldown_left": wait, "uses_left": uses,
			"ready": able and wait == 0 and uses != 0 and s[MANA + side] >= cost and not targets.is_empty(), "targets": targets})
	return out

## Grouped by kind and time left. turns is -1 for permanent hazards; next is the rounds until a timed hazard strikes (-1 if it is not timed).
func hazards() -> Array:
	var groups = {}
	for q in range(64):
		if s[HZ + q]:
			var id = Vector2i(s[HZ + q], s[HT + q])
			if not groups.has(id):
				groups[id] = []
			groups[id].append(q)
	var out = []
	for id in groups:
		var hazard = FantasyData.hazards[id.x - 1]
		var next = -1
		if "pulse" in hazard.on:
			next = int(hazard.period) - (s[PLY] / 2) % int(hazard.period)
		out.append({"id": hazard.id, "squares": groups[id], "turns": -1 if id.y < 0 else (id.y + 1) / 2, "next": next})
	return out

## Objective progress for the interface: {"type", "done", "need"}.
func progress(color: int) -> Dictionary:
	var side = 0 if color > 0 else 1
	var cond = conditions[side]
	var done = 0
	var need = 1
	match cond.type:
		0: done = s[KING_DEAD + 1 - side]
		1:
			done = s[PLY] / 2
			need = cond.turns
		2:
			done = s[LOST_KIND + (1 - side) * 7 + cond.kind]
			need = cond.count
		3:
			for i in range(FantasyData.specials.size()):
				if cond.profile == FantasyData.SPECIAL_PROFILE + i or (cond.profile < 0 and FantasyData.specials[i].boss):
					done += s[LOST_SPECIAL + (1 - side) * 40 + i]
			need = cond.count
		5:
			done = s[HOLD + side]
			need = cond.turns
		6:
			for kind in range(1, 7):
				done += s[LOST_KIND + (1 - side) * 7 + kind]
			need = done + s[COUNT + 1 - side]
	return {"type": CONDITIONS[cond.type], "done": mini(done, need), "need": need}

## An independent match for a worker thread or an AI. The undo history is left behind.
func copy() -> FantasyMatch:
	var n = FantasyMatch.new()
	for field in ["config", "armies", "mods", "base_hp", "base_atk", "base_shield", "move_kind", "unit_kind", "ability_of", "ultimate_of", "immune",
			"mate_immune", "formation", "devotion", "harvest_mana", "harvest_heal", "mana_cap", "mana_gain", "walls", "pulses", "conditions", "turn_limit", "limit_winner"]:
		n.set(field, get(field))
	n.s = s.duplicate()
	return n

func snapshot() -> Dictionary:
	var ids = []
	for special in FantasyData.specials:
		ids.append(special.id)
	return {"v": 1, "config": config.duplicate(true), "actions": Array(actions), "state": Array(s), "specials": ids}

## Replays the saved actions, which also rebuilds undo. If the rules data changed since the save, the
## saved state is used as it was, without undo. Null when the data is damaged.
static func restore(d: Dictionary) -> FantasyMatch:
	d = FantasyData.whole(d)
	if typeof(d.get("config")) != TYPE_DICTIONARY or typeof(d.get("actions")) != TYPE_ARRAY or typeof(d.get("state")) != TYPE_ARRAY:
		return null
	if d.state.size() != SIZE or d.state.any(func(v): return typeof(v) != TYPE_INT):
		return null
	var n = create(d.config)
	if n == null:
		return null
	var saved = PackedInt32Array(d.state)
	n.recording = false
	for a in d.actions:
		if typeof(a) != TYPE_INT or not n.generate().has(a):
			break
		n.past.append(n.s.duplicate())
		n.actions.append(a)
		n.apply(a)
	n.recording = true
	if n.s != saved:
		var ids = d.get("specials", [])
		if ids.size() != FantasyData.specials.size() or range(ids.size()).any(func(i): return ids[i] != FantasyData.specials[i].id):
			return null
		n.s = saved
		n.past.clear()
		n.actions.clear()
	return n
