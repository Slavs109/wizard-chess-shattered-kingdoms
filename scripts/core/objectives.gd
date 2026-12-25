class_name Objectives
extends RefCounted
## Follows one battle and judges it: goal, stars, hidden objective and totals for achievements.
## Works the same for ChessMatch and FantasyMatch. Call record() after every action of either side,
## undo() after every undone action, then outcome() to know whether the battle is over.

const CLASSES = ["", "pawn", "knight", "bishop", "rook", "queen", "king"]
const KEPT = ["move", "castle", "push", "death", "promote", "summon", "damage", "ability", "end"]

var level: Dictionary = {}
var color = 1
## Units at the start: {square (int): {"kind","color","special","born"}}. born = summoned or promoted.
var start: Dictionary = {}
## [{"c": colour, "f": from, "x": flag, "e": events}]
var log: Array = []
var undos = 0

## `match_state` must be at its start position. For quick play pass an empty level and the colour to follow.
static func create(match_state, for_level: Dictionary = {}, for_color: int = 1) -> Objectives:
	var o = Objectives.new()
	o.level = for_level
	o.color = Progress.COLOR[for_level.army] if for_level else for_color
	for square in range(64):
		var unit = _unit(match_state, square)
		if unit:
			o.start[square] = unit
	return o

static func _unit(match_state, square: int) -> Dictionary:
	if match_state is ChessMatch:
		var piece = match_state.position.board[square]
		return {"kind": absi(piece), "color": signi(piece), "special": "", "born": false} if piece else {}
	var unit = match_state.unit_at(square)
	return {"kind": unit.kind, "color": unit.color, "special": str(unit.special), "born": false} if unit else {}

func record(by: int, action: Dictionary, events: Array) -> void:
	log.append({"c": by, "f": int(action.get("from", -1)), "x": str(action.get("flag", "")), "e": events.filter(func(e): return e.t in KEPT)})

func undo(actions: int = 1) -> void:
	for i in range(mini(actions, log.size())):
		log.pop_back()
	undos += 1

func to_dict() -> Dictionary:
	return {"level": level.get("id", ""), "color": color, "start": start.duplicate(true), "log": log.duplicate(true), "undos": undos}

## Null when the data is damaged.
static func from_dict(d: Dictionary) -> Objectives:
	if not (d.get("start") is Dictionary and d.get("log") is Array and d.get("level") is String):
		return null
	var o = Objectives.new()
	o.level = Progress.level(d.level)
	if d.level != "" and o.level.is_empty():
		return null
	o.color = -1 if int(d.get("color", 1)) < 0 else 1
	o.undos = int(d.get("undos", 0))
	for square in d.start:
		var u = d.start[square]
		if not (u is Dictionary and u.has("kind") and u.has("color")):
			return null
		o.start[int(square)] = {"kind": int(u.kind), "color": int(u.color), "special": str(u.get("special", "")), "born": u.get("born") == true}
	for entry in d.log:
		if not (entry is Dictionary and entry.get("e") is Array and entry.has("c")):
			return null
		if entry.e.any(func(e): return not (e is Dictionary and e.get("t") is String)):
			return null
	o.log = d.log.duplicate(true)
	return o

## Everything that happened, seen from the player's side.
func facts() -> Dictionary:
	var out = {"turns": 0, "lost": {}, "lost_total": 0, "lost_officers": {}, "killed": {}, "killed_total": 0, "killed_specials": {}, "slayers": {},
		"abilities": 0, "ultimates": 0, "ability_ids": {}, "promotions": 0, "castles": 0, "en_passant": 0, "king_moved": false, "king_damage": 0,
		"first_blood": 0, "visited": {}, "last_actor": 0, "checkmate": false, "promoted_at": []}
	var units = {}
	for square in start:
		units[square] = start[square].duplicate()
	for entry in log:
		var mine = int(entry.c) == color
		var actor = units.get(int(entry.f), {}).get("kind", 0)
		if mine:
			out.turns += 1
			out.last_actor = actor
			if entry.x == "ep":
				out.en_passant += 1
		for e in entry.e:
			match e.t:
				"move", "push", "castle":
					var unit = units.get(int(e.from))
					if unit == null:
						continue
					units.erase(int(e.from))
					units[int(e.to)] = unit
					if unit.color == color:
						out.visited[int(e.to)] = true
						if e.t == "castle":
							out.castles += 1
						elif e.t == "move" and unit.kind == 6:
							out.king_moved = true
				"promote":
					var unit = units.get(int(e.at))
					if unit:
						unit.kind = int(e.kind)
						unit.born = true
						if unit.color == color:
							out.promotions += 1
							out.promoted_at.append(int(e.at))
				"summon":
					units[int(e.at)] = {"kind": int(e.kind), "color": int(e.color), "special": "", "born": true}
				"damage":
					var unit = units.get(int(e.at), {})
					if unit.get("kind") == 6 and unit.color == color:
						out.king_damage += int(e.amount)
				"ability":
					if mine:
						out.abilities += 1
						out.ability_ids[e.id] = out.ability_ids.get(e.id, 0) + 1
						if FantasyData.ability(e.id).get("ultimate", false):
							out.ultimates += 1
				"death":
					var unit = units.get(int(e.at), {"kind": int(e.kind), "color": int(e.color), "special": "", "born": false})
					units.erase(int(e.at))
					var by = str(e.get("by", ""))
					if out.first_blood == 0:
						out.first_blood = -1 if int(e.color) == color else 1
					if int(e.color) == color:
						out.lost[int(e.kind)] = out.lost.get(int(e.kind), 0) + 1
						out.lost_total += 1
						if not unit.born and unit.special == "" and int(e.kind) in [2, 3, 4, 5]:
							var name = CLASSES[int(e.kind)]
							out.lost_officers[name] = out.lost_officers.get(name, 0) + 1
					else:
						out.killed[int(e.kind)] = out.killed.get(int(e.kind), 0) + 1
						out.killed_total += 1
						if unit.special:
							out.killed_specials[unit.special] = out.killed_specials.get(unit.special, 0) + 1
						if mine and (by in CLASSES or FantasyData.ability(by)):
							out.slayers[actor] = out.slayers.get(actor, 0) + 1
				"end":
					out.checkmate = mine and e.get("reason") == "checkmate"
	return out

## "", "win", "loss" or "draw" from the player's side, including the special goals of classic levels.
func outcome(match_state) -> String:
	var own = "white" if color == 1 else "black"
	if not match_state is ChessMatch:
		var state = match_state.status()
		return "" if state == "" else "draw" if state == "draw" else "win" if state == own else "loss"
	var result = match_state.result()
	var goal = level.get("config", {}).get("victory", {})
	if result == own:
		return "win"
	if result != "" and result != "draw":
		return "loss"
	var turns = 0
	for entry in log:
		if int(entry.c) == color:
			turns += 1
	var to_move = match_state.position.turn == color
	match goal.get("type", "checkmate"):
		"survive":
			if result == "draw" or (turns >= goal.turns and to_move):
				return "win"
		"promote":
			for square in facts().promoted_at:
				var piece = match_state.position.board[square] * color
				if piece > 1 and piece < 6 and (to_move or not match_state.position.legal_moves().any(func(m): return m.to == square)):
					return "win"
	if result == "draw":
		return "draw"
	if goal.get("limit", 0) and turns >= goal.limit:
		return "loss"
	return ""

## {"outcome","stars": [3 bool],"hidden": bool,"facts"}: what Progress.finish() needs.
func report(match_state) -> Dictionary:
	var result = outcome(match_state)
	var found = facts()
	var out = {"outcome": result, "stars": [false, false, false], "hidden": false, "facts": found}
	if level and result == "win":
		for i in range(3):
			out.stars[i] = met(level.stars[i], found, undos)
		out.hidden = met(level.hidden, found, undos)
	return out

## Whether the facts satisfy one objective. Stars count only once the battle is won.
static func met(o: Dictionary, f: Dictionary, undone: int = 0) -> bool:
	var n = int(o.get("n", 1))
	var kind = CLASSES.find(o.get("kind", ""))
	match o.type:
		"win": return true
		"turns": return f.turns <= n
		"losses": return f.lost_total <= n
		"keep": return f.lost.get(kind, 0) == 0
		"kill": return (f.killed_total if kind <= 0 else f.killed.get(kind, 0)) >= n
		"kill_special": return f.killed_specials.get(o.id, 0) >= n
		"mercy": return f.killed_total <= n
		"abilities": return f.abilities >= n
		"no_abilities": return f.abilities == 0
		"ultimate": return f.ultimates >= n
		"promote": return f.promotions >= n
		"castle": return f.castles > 0
		"king_still": return not f.king_moved and f.castles == 0
		"king_unhurt": return f.king_damage == 0
		"slayer": return f.slayers.get(kind, 0) >= n
		"finish": return f.last_actor == kind
		"first_blood": return f.first_blood == 1
		"visit": return o.squares.any(func(q): return f.visited.has(int(q)))
		"no_undo": return undone == 0
	push_error("Unknown objective type " + str(o.type))
	return false

## False once an objective can no longer be met in this battle, for the in-game list.
static func still_possible(o: Dictionary, f: Dictionary, undone: int = 0) -> bool:
	if o.type in ["win", "kill", "kill_special", "abilities", "ultimate", "promote", "castle", "slayer", "finish", "visit"]:
		return true
	if o.type == "first_blood" and f.first_blood == 0:
		return true
	return met(o, f, undone)

## Translated text of an objective or goal.
static func describe(o: Dictionary) -> String:
	return str(TranslationServer.translate(o.text)).format(o)

## Goal of a level as {"text", …} for describe().
static func goal(for_level: Dictionary) -> Dictionary:
	return for_level.goal

# Tutorial

## Whether an action is what a tutorial step asks for. `after` is the match once it was played.
static func accepts(wanted: Dictionary, action: Dictionary, after = null) -> bool:
	for field in ["type", "id", "flag"]:
		if wanted.has(field) and str(action.get(field, "move" if field == "type" else "")) != wanted[field]:
			return false
	for field in ["from", "to", "target", "promotion"]:
		if wanted.has(field) and not int(action.get(field, -1)) in wanted[field].map(func(v): return int(v)):
			return false
	if wanted.has("result") and after is ChessMatch:
		match wanted.result:
			"check": return after.position.in_check(after.position.turn)
			"checkmate": return after.status() == "checkmate"
	return true
