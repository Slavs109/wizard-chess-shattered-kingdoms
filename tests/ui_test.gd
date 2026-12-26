extends Node
## Opens every page in both languages and orientations, then plays by touch through the real input path.
var failures = 0
var app

func expect(ok: bool, what: String):
	if not ok:
		failures += 1
		push_error("FAILED: " + what)

func texts(n: Node, out: Array = []) -> Array:
	if (n is Label or n is Button) and n.text != "":
		out.append(n)
	for c in n.get_children():
		texts(c, out)
	return out

func check_page(what: String):
	var key = RegEx.create_from_string("^[a-z_]+\\.[a-z_0-9.]+$")
	var width = app.root.get_viewport_rect().size.x
	for t in texts(app):
		expect(key.search(t.text) == null, "%s: untranslated %s" % [what, t.text])
		expect(not t.text.contains("{"), "%s: placeholder left in %s" % [what, t.text])
		if t.is_visible_in_tree() and t.name != "" and not t.get_parent() is Control == false:
			var r = t.get_global_rect()
			if r.size.x > 0 and not t.get_parent().get_parent() is ScrollContainer and what != "map":
				expect(r.end.x <= width + 2 and r.position.x >= -2, "%s: '%s' is off screen (%s of %d)" % [what, t.text.left(30), r, width])

func tap(square: int):
	var b: BattleScreen = app.battle
	var p = b.touch_point(square)
	if b.view.actors.has(square):
		expect(b.square_at(p) == square, "tap finds the statue on %d, got %d" % [square, b.square_at(p)])
	for down in [true, false]:
		var e = InputEventScreenTouch.new()
		e.pressed = down
		e.position = p
		b._unhandled_input(e)

func settle():
	Engine.time_scale = 25.0
	for i in 3:
		await get_tree().process_frame
	while app.battle and (app.battle.view.busy or app.battle.thinking):
		await get_tree().process_frame
	Engine.time_scale = 1.0

var root: Window

func _ready():
	root = get_tree().root
	var save = root.get_node("Save")
	save.folder = "user://ui_test"
	save.reload()
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await get_tree().process_frame
	app.slot = save.create_slot(0, "Test", false)
	app.slot_index = 0
	app.slot.gold = 5000
	app.slot.xp = 5000
	# Rebuilding battle HUDs must not accumulate unattached controls.
	var orphans = Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	for i in 25:
		var hud = BattleScreen.new()
		hud.build_hud()
		hud.free()
	expect(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT) == orphans, "battle HUD leaves no orphan Controls")
	# Navigation can change multiple times before deferred button logging runs.
	for i in 4:
		app.open("settings")
		app.open("credits")
		app.open("menu")
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	expect(app.screen_name == "menu" and is_instance_valid(app.screen), "rapid page replacement leaves a live screen")
	for size in ([] if OS.get_environment("QUICK") else [Vector2i(1080, 2400), Vector2i(2400, 1080), Vector2i(1200, 1920)]):
		root.size = size
		await get_tree().process_frame
		for lang in ["en", "es"]:
			save.set_setting("language", lang)
			for scale in [1.0, 1.3]:
				save.set_setting("text_size", scale)
				await get_tree().process_frame
				for page in ["menu", "sagas", "quick", "lessons", "achievements", "settings", "credits", "map"]:
					app.open(page, {})
					await get_tree().process_frame
					await get_tree().process_frame
					check_page(page)
				for l in [Progress.levels()[0], Progress.levels()[29]]:
					app.open("level", {"id": l.id})
					await get_tree().process_frame
					check_page("level")
				for tab in ["skills", "gear", "look"]:
					app.open("army", {"army": "undead", "cls": "queen", "tab": tab})
					await get_tree().process_frame
					check_page("army " + tab)
	save.set_setting("text_size", 1.0)
	root.size = Vector2i(1080, 2400)
	# classic, two players, by touch: fool's mate with an illegal try and an undo
	await app.open_battle({"mode": "classic", "arena": "temple", "player": 0})
	await get_tree().create_timer(1.6).timeout
	var b: BattleScreen = app.battle
	# the device test taps where the log says the squares are: that must be the resting view, not the opening sweep
	for i in 300:
		if b.layout_points.size():
			break
		await get_tree().process_frame
	expect(b.layout_points.size() == 66, "layout logged after the opening sweep")
	if b.layout_points.size() == 66:
		var to_screen = b.get_window().get_screen_transform()
		for i in 64:
			var at = b.layout_points[i].split(",")
			expect(Vector2(int(at[0]), int(at[1])).distance_to(to_screen * b.touch_point(i)) < 12.0, "logged square %d is where it is drawn" % i)
	# sent to the background and turned mid-battle: the board is laid out again, and still answers where it is drawn
	app.notification(NOTIFICATION_APPLICATION_PAUSED)
	app.notification(NOTIFICATION_APPLICATION_RESUMED)
	for size in [Vector2i(2400, 1080), Vector2i(1080, 2400)]:
		var before = b.layout_points
		root.size = size
		for i in 200:
			await get_tree().process_frame
			if b.layout_points != before:
				break
		expect(b.layout_points != before, "layout logged again after turning to %s" % size)
	b.view.rig.go(0, 57, 1, 0.01)
	await get_tree().create_timer(0.1).timeout
	tap(60); tap(44)
	expect(b.game.history.size() == 1, "illegal king move refused")
	b.selected = -1
	tap(52); tap(36); await settle()
	expect(b.game.position.board[36] == 1, "e4 played by touch")
	b.undo()
	expect(b.game.position.board[52] == 1, "undo")
	for m in [[53, 45], [12, 28], [54, 38], [3, 39]]:
		tap(m[0]); tap(m[1])
		await settle()
	expect(b.game.status() == "checkmate", "fool's mate by touch: " + b.game.status())
	await get_tree().create_timer(2.6).timeout
	expect(app.over_layer.get_child_count() == 1, "result page")
	check_page("result")
	app.over_layer.get_child(0).leave()
	await get_tree().process_frame
	expect(app.screen_name == "menu", "back at the menu")
	# a campaign battle against the AI survives being closed and resumed
	await app.open_battle({"mode": "classic", "level": "legion_01", "arena": "royal", "difficulty": 0, "player": 1, "save": "slot_0"})
	b = app.battle
	await settle()
	var first = b.legal()[0]
	await b.play(first)
	await settle()
	var fen = b.game.position.to_fen()
	b.save()
	app.leave_battle()
	await get_tree().process_frame
	expect(app.resume("slot_0"), "resume offered")
	for i in 8:
		await get_tree().process_frame
	expect(app.battle.game.position.to_fen() == fen, "resumed position matches")
	app.leave_battle()
	await review_regressions(save)
	# every lesson can be finished by doing what it asks
	for l in Progress.table("tutorial").lessons:
		if l.id == "skills":
			continue
		await app.open_battle({"mode": l.mode, "arena": "temple", "lesson": l, "player": 1})
		b = app.battle
		await settle()
		check_page("lesson " + l.id)
		for n in l.steps.size():
			if not is_instance_valid(b) or b.over:
				break
			var at = b.step
			for a in b.legal():
				var g = b.game.copy()
				var d = a.duplicate()
				if not b.fantasy:
					d.erase("type")
				if b.fantasy: g.play(d)
				else: g.play(d)
				if Objectives.accepts(l.steps[at].wanted, a, g):
					Engine.time_scale = 25.0
					await b.choose(a)
					Engine.time_scale = 1.0
					break
			if is_instance_valid(b) and b.step == at and not b.over:
				expect(false, "lesson %s step %d can be done" % [l.id, at])
				break
		await get_tree().create_timer(0.1).timeout
		if app.battle:
			app.leave_battle()
		await get_tree().process_frame
	app.queue_free()
	for i in 4:
		await get_tree().process_frame
	print("ui failures: ", failures)
	get_tree().quit(1 if failures else 0)


## Defects found by the release review.
func review_regressions(save):
	var frames = func(n):
		for i in n:
			await get_tree().process_frame
	# a bought board is drawn in campaign battles
	app.slot.board = "board_crystal"
	expect(Progress.board(app.slot) in preload("res://scripts/view/arena.gd").BOARDS, "the arena knows the chosen board")
	app.slot.board = ""
	# a win counts at once, even if the player leaves before the result page
	await app.open_battle({"mode": "classic", "level": "legion_01", "arena": "royal", "difficulty": 0, "player": 1, "save": "slot_0"})
	app.battle.finish("win")
	expect(save.load_match("slot_0").is_empty(), "a finished battle cannot be resumed")
	app.leave_battle()
	expect(save.load_slot(0).stats.battles > 0, "the result is saved before the result page")
	# giving up a hardcore battle books its losses
	var s = app.slot
	app.slot = Progress.new_slot("Hard", true)
	var before = app.slot.stats.battles
	await app.open_battle({"mode": "classic", "level": "legion_01", "arena": "royal", "difficulty": 0, "player": 1, "save": "slot_0"})
	app.battle.save()
	expect(app.forfeits("slot_0"), "a hardcore battle in progress is a forfeit")
	app.leave_battle()
	app.play_level("legion_01")
	expect(is_instance_valid(app.dialog_box), "asked before giving up a hardcore battle")
	app.close_dialog()
	app.forfeit("slot_0")
	expect(app.slot.stats.battles == before + 1 and save.load_match("slot_0").is_empty(), "the forfeit is booked")
	app.slot = s
	app.save_slot()
	# "Again" after a resumed quick battle starts from the beginning, and the quick page offers a saved one
	await app.open_battle({"mode": "classic", "arena": "temple", "player": 0, "save": "quick"})
	await app.battle.play(app.battle.legal()[0])
	app.leave_battle()
	app.open("quick")
	await frames.call(2)
	expect(app.screen.find_child("Resume", true, false) != null, "the quick page offers the saved battle")
	expect(app.resume("quick"), "quick battle resumes")
	await frames.call(8)
	var again = app.fresh(app.battle.spec)
	expect(not again.has("snapshot") and not again.has("objectives") and not again.has("last"), "again is a new battle")
	# the AI stops as soon as nobody waits for it
	app.battle.player = -app.battle.turn()
	app.battle.spec.difficulty = 2
	app.battle.think()
	await frames.call(2)
	var t = Time.get_ticks_msec()
	app.leave_battle()
	expect(Time.get_ticks_msec() - t < 700, "leaving does not wait for the AI (%d ms)" % (Time.get_ticks_msec() - t))
	save.clear_match("quick")
	# the quick page keeps its choices when the phone is turned, and pages over a battle are laid out again
	app.open("quick", {"mode": "fantasy", "rival": 9})
	await frames.call(2)
	app.screen.args.arena = "crypt"
	root.size = Vector2i(2400, 1080)
	await frames.call(4)
	expect(app.screen.args.arena == "crypt" and app.screen.args.mode == "fantasy", "choices survive turning")
	app.open_result({"outcome": "draw", "winner": 0, "stars": [false, false, false], "hidden": false, "facts": {}, "reason": "stalemate"}, {"player": 1}, {})
	await frames.call(2)
	expect(texts(app).any(func(q): return q.text == tr("reason.stalemate")), "the result says why it ended")
	root.size = Vector2i(1080, 2400)
	await frames.call(4)
	var page = app.over_layer.get_child(0)
	expect(page.portrait and page.size.x <= root.get_visible_rect().size.x + 1, "result page rebuilt for portrait")
	app.leave_result()
	# counters and strike previews
	await app.open_battle({"mode": "fantasy", "level": "legion_03", "arena": Progress.level("legion_03").arena, "difficulty": 0, "player": 1, "save": "slot_0"})
	app.battle.refresh()
	expect(app.battle.goal_label.text.contains("/"), "the goal shows a counter: " + app.battle.goal_label.text)
	app.leave_battle()
	save.clear_match("slot_0")
	await app.open_battle({"mode": "fantasy", "arena": "temple", "player": 0})
	var b: BattleScreen = app.battle
	for i in 40:
		var hits = b.legal().filter(func(q): return q.type == "move" and b.view.actors.has(q.to))
		if hits.size():
			b.selected = hits[0].from
			b.refresh()
			expect(b.strikes.get(hits[0].to, {}).get("damage", 0) > 0, "a strike shows its damage first")
			break
		Engine.time_scale = 25.0
		await b.play(b.legal()[randi() % b.legal().size()])
		Engine.time_scale = 1.0
	app.leave_battle()
	# the ending
	var all = Progress.new_slot("Done", false)
	for l in Progress.levels():
		all.levels[l.id] = Progress._blank_level()
		all.levels[l.id].won = true
	expect(Progress.both_finished(all) and not Progress.both_finished(s), "both campaigns finished")
	app.slot = all
	app.open("map")
	await frames.call(2)
	expect(app.screen.find_child("Epilogue", true, false) != null, "the epilogue can be read again")
	app.slot = s
