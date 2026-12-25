extends SceneTree
## Seeded AI-versus-AI games to compare the two armies. Repeatable: limited by nodes, not time.
## godot --headless --path . --script tests/balance_sim.gd -- games=40 nodes=150 gear=none|skills|weapon|armor|relic|items|full without=undead_queen first=0 arena=all|none|<id>
## Fails when an army wins more than `limit` percent of the decisive games (only judged from 100 decisive games up).

const ARENAS = ["royal", "crypt", "forest", "volcano", "temple", "citadel"]
const MAX_PLIES = 200

func loadout(army: String, gear: String, without: String, random: RandomNumberGenerator) -> Dictionary:
	var out = {"army": army, "skills": {}, "equipment": {}}
	if gear == "none":
		return out
	for kind in FantasyData.KINDS.slice(1):
		if army + "_" + kind == without:
			continue
		if gear in ["skills", "full"]:
			out.skills[kind] = FantasyData.skill_tree(army, kind).map(func(n): return n.id)
		if gear != "skills":
			out.equipment[kind] = {}
			for slot in (FantasyData.SLOTS if gear in ["full", "items"] else [gear]):
				var fits = FantasyData.items.filter(func(i): return FantasyData.can_equip(i.id, slot, army, kind))
				out.equipment[kind][slot] = fits[random.randi() % fits.size()].id
	return out

func _initialize():
	var options = {"games": "12", "nodes": "60", "gear": "none", "first": "0", "arena": "all", "limit": "58", "without": ""}
	for argument in OS.get_cmdline_user_args():
		var pair = argument.split("=")
		if pair.size() == 2:
			options[pair[0]] = pair[1]
	var wins = {"white": 0, "black": 0, "draw": 0, "": 0}
	var starter_wins = 0
	var reasons = {}
	var used = {}
	var plies = 0
	var illegal = 0
	var games = int(options.games)
	for g in range(int(options.first), int(options.first) + games):
		var random = RandomNumberGenerator.new()
		random.seed = g / 2 * 31 + 5   # each pair of games shares an opening seed and swaps the first mover
		var starter = 1 if g % 2 == 0 else -1
		var arena = ARENAS[g / 2 % 6] if options.arena == "all" else options.arena
		var game = FantasyMatch.create({"turn": starter, "seed": g, "arena": arena,
			"loadouts": {"1": loadout("legion", options.gear, options.without, random), "-1": loadout("undead", options.gear, options.without, random)}})
		var brains = [FantasyAI.new(), FantasyAI.new()]
		for ai in brains:
			ai.max_nodes = int(options.nodes)
		for ply in range(MAX_PLIES):
			if game.status() != "":
				break
			var action: Dictionary
			if ply < 4:
				var quiet = game.legal_actions().filter(func(a): return a.type == "move" and game.unit_at(a.to).is_empty())
				action = quiet[random.randi() % quiet.size()]
			else:
				action = brains[ply % 2].choose(game, 2, 60000)
			if action.type == "ability":
				used[action.id] = used.get(action.id, 0) + 1
			if game.play(action).is_empty():
				illegal += 1
				break
			plies += 1
		wins[game.status()] += 1
		if game.status() == ("white" if starter == 1 else "black"):
			starter_wins += 1
		var why = game.reason if game.reason else "ply_cap"
		reasons[why] = reasons.get(why, 0) + 1
	var decisive = wins.white + wins.black
	var share = 100.0 * wins.white / maxi(decisive, 1)
	print("Balance: games %d, legion %d, undead %d, draws %d, unfinished %d" % [games, wins.white, wins.black, wins.draw, wins[""]])
	print("Legion share of decisive games %.1f%%, first mover won %d, average length %.1f plies" % [share, starter_wins, float(plies) / games])
	print("Endings ", reasons)
	print("Abilities ", used)
	var failures = illegal
	if decisive >= 100 and maxf(share, 100.0 - share) > float(options.limit):
		failures += 1
		push_error("One army is too strong")
	print("Balance failures: ", failures)
	quit(1 if failures else 0)
