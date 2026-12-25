class_name BattleScreen
extends Control
## One battle from first move to result. Works for classic and fantasy, campaign, quick play, two players and lessons.
signal finished(report: Dictionary)
var save_warned = false
var brain # the AI that is thinking
var strikes: Dictionary = {} # square -> what a strike by the chosen unit would do
var layout_due = true
var layout_points = PackedStringArray()
var camera_seen = Transform3D()
var still = 0
var app
var spec: Dictionary # {mode, level, arena, board, difficulty, player (1,-1,0 = both), snapshot, lesson, looks}
var game
var fantasy = false
var view: BattleView
var overlay
var log_: Objectives
var level: Dictionary = {}
var player = 1
var selected = -1
var ability = ""
var actions: Array = []
var last: Array = []
var hint: Array = []
var over = false
var thinking = false
var thread: Thread
var step = 0
var lesson: Dictionary = {}
var touches: Dictionary = {}
var moved = 0.0
var dragging = -1
var pinch = 0.0
var twist = 0.0
var turn_label: Label
var goal_label: Label
var mana_box: HBoxContainer
var unit_box: PanelContainer
var bar: HBoxContainer
var skip_button: Button
var undo_button: Button
var hint_button: Button
var draw_button: Button
var lesson_label: Label
var top: PanelContainer
var bottom: VBoxContainer
var losses_in_row = 0
var ending = false

func start(a, s: Dictionary):
	app = a
	spec = s
	theme = app.theme
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	level = Progress.level(spec.get("level", ""))
	lesson = spec.get("lesson", {})
	fantasy = spec.get("mode", "classic") == "fantasy"
	player = int(spec.get("player", 1))
	if spec.get("snapshot"):
		if fantasy:
			game = FantasyMatch.restore(spec.snapshot)
		else:
			game = ChessMatch.restore(spec.snapshot)
	elif not lesson.is_empty():
		load_step_game(lesson.steps[0])
	elif not level.is_empty():
		game = Progress.create_match(app.slot, level.id)
	elif fantasy:
		game = FantasyMatch.create({"arena": spec.arena, "seed": randi() % 100000, "loadouts": spec.get("loadouts", {}), "hazards": FantasyData.arena_hazards(spec.arena)})
	else:
		game = ChessMatch.new()
	log_ = Objectives.from_dict(spec.objectives) if spec.get("objectives") else Objectives.create(game, level, player if player != 0 else 1)
	last = spec.get("last", [])
	view = BattleView.new()
	add_child(view)
	view.setup(spec.arena, spec.get("board", ""), spec.get("looks", {}), app.view_options())
	overlay = preload("res://scripts/ui/overlay.gd").new()
	overlay.screen = self
	view.overlay = overlay
	add_child(overlay)
	build_hud()
	reset_board()
	view.rig.turn_to(player if player != 0 else turn())
	Sound.music(spec.arena)
	Sound.ambience(spec.arena)
	refresh()
	if Save.get_setting("reduced_motion"):
		view.rig.reset()
	else:
		view.rig.pitch = 28.0
		view.rig.zoom = 1.3
		view.rig.yaw = view.rig.home_yaw + 50.0
		view.rig.go(view.rig.home_yaw, CameraRig.PRESETS[0].y, 1.0, 1.4)
	get_window().size_changed.connect(relayout)
	relayout.call_deferred()
	next_turn.call_deferred()

# ---- rules access -----------------------------------------------------------

func turn() -> int:
	return game.s[FantasyMatch.TURN] if fantasy else game.position.turn

func units() -> Array:
	var out = []
	for i in 64:
		if fantasy:
			var u = game.unit_at(i)
			if not u.is_empty():
				out.append({"square": i, "kind": u.kind, "color": u.color, "special": u.special, "boss": u.special != "" and FantasyData.special(u.special).get("boss", false)})
		elif game.position.board[i] != 0:
			out.append({"square": i, "kind": absi(game.position.board[i]), "color": signi(game.position.board[i])})
	return out

func legal() -> Array:
	if fantasy:
		return game.legal_actions()
	return game.position.legal_moves().map(func(m):
		var d = m.duplicate()
		d.type = "move"
		return d)

func commit(a: Dictionary) -> Array:
	if fantasy:
		return game.play(a)
	var m = a.duplicate()
	m.erase("type")
	return game.play_events(m)

func outcome() -> String:
	if not lesson.is_empty():
		return ""
	return log_.outcome(game)

func check_square() -> int:
	if fantasy:
		for i in 64:
			if game.s[i] == 6 * turn():
				return i if game.in_check(turn()) else -1
		return -1
	return game.position.board.find(6 * game.position.turn) if game.position.in_check(game.position.turn) else -1

func mine() -> bool:
	return not over and not thinking and not view.busy and (player == 0 or turn() == player)

func reset_board():
	log_layout()
	view.populate(units())
	if fantasy:
		view.show_hazards(game.hazards())

# ---- turn flow --------------------------------------------------------------

func next_turn():
	if over or not is_inside_tree():
		return
	var end = outcome()
	if end != "":
		finish(end)
		return
	actions = legal()
	refresh()
	if player == 0 and Save.get_setting("board_rotation"):
		view.rig.turn_to(turn())
	if fantasy and actions.size() == 1 and actions[0].type == "pass":
		await play(actions[0])
		return
	if lesson.is_empty() and player != 0 and turn() != player:
		think()

func think():
	thinking = true
	refresh()
	var copy = game.copy()
	var difficulty = int(spec.get("difficulty", 1))
	brain = new_brain()
	var mind = brain
	thread = Thread.new()
	thread.start(func():
		return mind.choose(copy, difficulty, [500, 1200, 2600][difficulty]))
	while is_inside_tree() and thread.is_alive():
		await get_tree().process_frame
	var a = thread.wait_to_finish()
	thread = null
	if not is_inside_tree() or over:
		return
	thinking = false
	if a is Dictionary and not a.is_empty():
		if not a.has("type"):
			a.type = "move"
		await play(a)

## Written as a plain `if`: a ternary that mixes two script classes corrupts memory in Godot 4.3-4.5 (see tests/lint.py).
func new_brain():
	if fantasy:
		return FantasyAI.new()
	return ChessAI.new()

func play(a: Dictionary):
	var color = turn()
	view.turn_color = color
	var events = commit(a)
	if events.is_empty():
		Sound.cue("illegal")
		return false
	log_.record(color, a, events)
	app.trace("move %d-%d %s" % [a.get("from", -1), a.get("to", a.get("target", -1)), game.status()])
	selected = -1
	ability = ""
	hint = []
	last = [a.from, a.get("to", a.get("target", a.from))] if a.has("from") else []
	save()
	refresh()
	Sound.intensity(tension())
	haptic(18)
	await view.perform(events)
	if not is_inside_tree():
		return true
	verify_board()
	if fantasy:
		view.show_hazards(game.hazards())
	log_layout()
	if check_square() >= 0 and outcome() == "":
		Sound.cue("check")
	if not lesson.is_empty():
		return true
	await next_turn()
	return true

## The picture must always equal the rules.
func verify_board():
	var want = {}
	for u in units():
		want[u.square] = u
	var same = want.size() == view.actors.size()
	for s in want:
		if not view.actors.has(s) or view.actors[s].kind != want[s].kind or view.actors[s].color != want[s].color:
			same = false
	if not same:
		if OS.is_debug_build():
			push_warning("View differed from rules; rebuilt")
		view.populate(want.values())

func tension() -> float:
	var n = units().size()
	return clampf((32.0 - n) / 18.0 + (0.4 if check_square() >= 0 else 0.0), 0.0, 1.0)

func haptic(ms: int):
	if Save.get_setting("haptics"):
		Input.vibrate_handheld(ms)

func save():
	if not lesson.is_empty():
		return
	var key = spec.get("save", "quick")
	var saved = Save.save_match(key, {"snapshot": game.snapshot(), "objectives": log_.to_dict(), "last": last, "spec": {"mode": spec.get("mode", "classic"), "level": spec.get("level", ""), "arena": spec.arena, "board": spec.get("board", ""), "difficulty": spec.get("difficulty", 1), "player": player, "save": key}})
	if not saved and not save_warned:
		save_warned = true
		app.toast(tr("ui.save_failed"), "tomb")

func finish(result: String):
	over = true
	refresh()
	var own = player if player != 0 else 1
	var winner = 0 if result == "draw" else (own if result == "win" else -own)
	if winner != 0:
		view.celebrate(winner)
	Sound.sting("victory" if result == "win" or player == 0 else ("defeat" if result == "loss" else "story"))
	var report = log_.report(game)
	report.winner = winner
	report.reason = str(game.reason) if fantasy else game.status()
	# booked before the pause for the last scene, so leaving or losing the app cannot lose the result
	report.gains = app.book(report, spec)
	Save.clear_match(spec.get("save", "quick"))
	await get_tree().create_timer(1.9).timeout
	if is_inside_tree():
		finished.emit(report)

func undo():
	if view.busy or thinking or over or not lesson.is_empty():
		return
	var n = 0
	if game.undo():
		n = 1
		while player != 0 and turn() != player and game.undo():
			n += 1
	if n == 0:
		return
	log_.undo(n)
	app.trace("undo")
	Sound.cue("ui_back")
	last = []
	hint = []
	selected = -1
	ability = ""
	actions = legal()
	reset_board()
	save()
	refresh()
	if player != 0 and turn() != player:
		think()

func show_hint():
	if not mine():
		return
	thinking = true
	refresh()
	var copy = game.copy()
	brain = new_brain()
	var mind = brain
	thread = Thread.new()
	thread.start(func(): return mind.choose(copy, 2, 1500))
	while is_inside_tree() and thread.is_alive():
		await get_tree().process_frame
	var a = thread.wait_to_finish()
	thread = null
	if not is_inside_tree():
		return
	thinking = false
	if a is Dictionary and a.has("from"):
		selected = -1
		hint = [a.from, a.get("to", a.get("target", a.from))]
		if a.get("type", "move") == "ability":
			app.toast(tr("battle.hint_ability").format({"name": tr("ability.%s.name" % a.id)}))
	refresh()

# ---- lessons ----------------------------------------------------------------

func load_step_game(s: Dictionary):
	if s.has("fen"):
		game = ChessMatch.from_fen(s.fen)
	elif s.has("config"):
		game = FantasyMatch.create(s.config)

func after_lesson_move(a: Dictionary, before):
	var s: Dictionary = lesson.steps[step]
	if not Objectives.accepts(s.wanted, a, game):
		await get_tree().create_timer(0.3).timeout
		app.toast(tr("tutorial.try_again") + "\n" + tr(s.hint))
		Sound.cue("illegal")
		game = before
		last = []
		actions = legal()
		reset_board()
		refresh()
		return
	Sound.cue("star")
	if s.has("reply"):
		var r = s.reply
		for m in legal():
			if m.get("from") == int(r.from) and m.get("to", m.get("target")) == int(r.to):
				await play(m)
				break
	step += 1
	if step >= lesson.steps.size():
		over = true
		refresh()
		view.celebrate(1)
		Sound.sting("victory")
		await get_tree().create_timer(1.4).timeout
		if is_inside_tree():
			finished.emit({"outcome": "win", "lesson": lesson.id})
		return
	var n: Dictionary = lesson.steps[step]
	if n.has("fen") or n.has("config"):
		await get_tree().create_timer(0.7).timeout
		load_step_game(n)
		last = []
		reset_board()
	actions = legal()
	refresh()

# ---- choosing ---------------------------------------------------------------

func tap_square(i: int):
	if view.busy:
		view.skip()
		return
	if not mine():
		return
	hint = []
	if ability != "":
		var list = actions.filter(func(q): return q.type == "ability" and q.id == ability and q.from == selected and q.target == i)
		if list.size():
			choose(list[0])
			return
		ability = ""
	var options = actions.filter(func(q): return q.type == "move" and q.from == selected and q.to == i) if selected >= 0 else []
	if options.size() > 1:
		ask_promotion(options)
		return
	if options.size() == 1:
		choose(options[0])
		return
	var u = view.actors.get(i)
	if u and u.color == turn() and (player == 0 or u.color == player):
		selected = -1 if i == selected else i
		Sound.cue("select")
		if selected >= 0:
			Sound.voice(u.army, u.cls, "grunt")
	elif u and fantasy:
		selected = i
		Sound.cue("select")
	else:
		if selected >= 0:
			Sound.cue("illegal")
			app.trace("refused %d-%d" % [selected, i])
		selected = -1
	refresh()

func choose(a: Dictionary):
	var before = game.copy() if not lesson.is_empty() else null
	var ok = await play(a)
	if ok and not lesson.is_empty() and is_inside_tree():
		await after_lesson_move(a, before)

func ask_promotion(options: Array):
	var items = []
	for k in [5, 4, 3, 2]:
		for o in options:
			if o.promotion == k:
				var b = UI.button(tr("piece." + UI.CLASS_ID[k]), func():
					app.close_dialog()
					choose(o), UI.CLASS_ID[k], 72)
				items.append(b)
	app.dialog(tr("battle.promote"), "", items)

func square_at(p: Vector2) -> int:
	var cam = view.rig.cam
	var from = cam.project_ray_origin(p)
	var dir = cam.project_ray_normal(p)
	# a statue's body counts as its square, nearest first
	var best = -1
	var near = 1e9
	for s in view.actors:
		var a: PieceActor = view.actors[s]
		# the engine's cylinder lies along Z, so Y and Z trade places
		var c = a.global_position + Vector3(0, a.height() * 0.45, 0)
		var p0 = from - c
		var p1 = p0 + dir * 90.0
		var hit = Geometry3D.segment_intersects_cylinder(Vector3(p0.x, p0.z, p0.y), Vector3(p1.x, p1.z, p1.y), a.height() * 0.9, 0.27)
		if hit.size():
			var d = hit[0].distance_to(Vector3(p0.x, p0.z, p0.y))
			if d < near:
				near = d
				best = s
	var ground = Plane(Vector3.UP, 0.0).intersects_ray(from, dir)
	var g = -1
	if ground != null and absf(ground.x) < 4.0 and absf(ground.z) < 4.0:
		g = floori(ground.z + 4.0) * 8 + floori(ground.x + 4.0)
	# with a piece chosen, a tap on a legal destination square wins over the body in front of it
	if selected >= 0 and g >= 0 and g != best:
		var goals = actions.filter(func(q): return q.get("from", -1) == selected and q.get("to", q.get("target", -1)) == g and (q.type == "move") == (ability == ""))
		var best_goal = actions.any(func(q): return q.get("from", -1) == selected and q.get("to", q.get("target", -1)) == best)
		if goals.size() and not best_goal:
			return g
	return best if best >= 0 else g

func _unhandled_input(e):
	if view == null:
		return
	if e is InputEventScreenTouch:
		if e.pressed:
			touches[e.index] = e.position
			if touches.size() == 1:
				moved = 0.0
				dragging = -1
				var s = square_at(e.position)
				if Save.get_setting("drag") and mine() and s >= 0 and view.actors.has(s) and view.actors[s].color == turn() and ability == "":
					dragging = s
			elif touches.size() == 2:
				if dragging >= 0:
					drop(Vector2(-1, -1))
				dragging = -1
				moved = 99.0
				var t = touches.values()
				pinch = t[0].distance_to(t[1])
				twist = (t[1] - t[0]).angle()
		else:
			var was = touches.size()
			touches.erase(e.index)
			if was == 1:
				if dragging >= 0 and moved > 14.0:
					drop(e.position)
				elif moved <= 14.0:
					var s = square_at(e.position)
					if s >= 0 or view.busy:
						tap_square(s)
					else:
						selected = -1
						ability = ""
						refresh()
				dragging = -1
	elif e is InputEventScreenDrag:
		if not touches.has(e.index):
			return
		touches[e.index] = e.position
		moved += e.relative.length()
		if touches.size() == 1:
			if moved <= 14.0:
				return
			if dragging >= 0:
				drag(e.position)
			elif not view.rig.film:
				view.rig.orbit(e.relative)
		elif touches.size() == 2 and not view.rig.film:
			var t = touches.values()
			var d = t[0].distance_to(t[1])
			var a = (t[1] - t[0]).angle()
			if pinch > 1.0:
				view.rig.zoom = clampf(view.rig.zoom * pinch / maxf(d, 1.0), 0.45, 1.35)
			view.rig.yaw += rad_to_deg(wrapf(a - twist, -PI, PI))
			view.rig.apply()
			pinch = d
			twist = a
	elif e is InputEventMouseButton and e.pressed and e.device != InputEvent.DEVICE_ID_EMULATION:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			view.rig.scale_by(0.93)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			view.rig.scale_by(1.07)

func drag(p: Vector2):
	var a: PieceActor = view.actors.get(dragging)
	if a == null:
		return
	if selected != dragging:
		selected = dragging
		refresh()
	var cam = view.rig.cam
	# the statue floats a little above the finger so it stays visible
	var hit = Plane(Vector3.UP, 0.0).intersects_ray(cam.project_ray_origin(p), cam.project_ray_normal(p))
	if hit != null:
		a.position = Vector3(clampf(hit.x, -4.4, 4.4), 0.45, clampf(hit.z, -4.4, 4.4))

func drop(p: Vector2):
	var from = dragging
	var a: PieceActor = view.actors.get(from)
	var to = -1
	if p.x >= 0:
		var cam = view.rig.cam
		var hit = Plane(Vector3.UP, 0.0).intersects_ray(cam.project_ray_origin(p), cam.project_ray_normal(p))
		if hit != null and absf(hit.x) < 4.0 and absf(hit.z) < 4.0:
			to = floori(hit.z + 4.0) * 8 + floori(hit.x + 4.0)
	if a:
		a.position = view.square_pos(from)
	if to >= 0 and to != from:
		selected = from
		var options = actions.filter(func(q): return q.type == "move" and q.from == from and q.to == to)
		if options.size():
			if options.size() > 1:
				ask_promotion(options)
			else:
				if a and not options[0].flag == "castle" and not view.actors.has(to):
					a.position = view.square_pos(to)
				choose(options[0])
			return
		Sound.cue("illegal")
	refresh()

# ---- interface --------------------------------------------------------------

func build_hud():
	turn_label = UI.label("", 24, UI.PALE)
	turn_label.add_theme_font_override("font", UI.head_font)
	goal_label = UI.label("", 20, UI.DIM, true)
	mana_box = UI.row([], 14)
	var col = UI.column([UI.row([turn_label, UI.space(), mana_box]), goal_label], 2)
	top = UI.panel(col, Color("#7a633680"), Color("#17151dcc"))
	add_child(top)
	lesson_label = UI.label("", 25, UI.PALE, true)
	unit_box = UI.panel(Control.new(), Color("#7a633690"), Color("#17151de0"))
	bar = UI.row([], 8)
	undo_button = UI.button("", undo, "undo", 66)
	hint_button = UI.button("", show_hint, "hint", 66)
	draw_button = UI.button(tr("battle.claim_draw"), func():
		if not fantasy and game.claim_draw():
			next_turn(), "flag", 60)
	var cam_button = UI.button("", func(): view.rig.next_preset(), "camera", 66)
	skip_button = UI.button("", func(): view.skip(), "fast", 66)
	var menu_button = UI.button("", pause_menu, "menu", 66)
	undo_button.name = "Undo"
	menu_button.name = "Menu"
	for b in [undo_button, hint_button, draw_button, UI.space(), skip_button, cam_button, menu_button]:
		bar.add_child(b)
	bottom = UI.column([unit_box, bar], 8)
	bottom.mouse_filter = MOUSE_FILTER_IGNORE
	bar.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(bottom)

func relayout():
	if not is_inside_tree():
		return
	var s = get_viewport_rect().size
	var m = app.safe_margins()
	var wide = s.x > s.y
	var w = s.x - m.x - m.z - 20
	top.position = Vector2(m.x + 10, m.y + 8)
	top.size = Vector2(minf(w, 420.0 if wide else w), 0)
	bottom.size = Vector2(minf(w, 430.0 if wide else w), 0)
	bottom.position = Vector2((s.x - m.z - 10 - bottom.size.x) if wide else m.x + 10, s.y - m.w - 10 - bottom.get_combined_minimum_size().y)
	bottom.size.y = 0
	view.rig.margin = Vector4(0.02, 0.05, 0.02, 0.04) if wide else Vector4(0.02, 0.12, 0.02, 0.13)
	view.rig.fit_key = Vector4.ZERO
	if not view.rig.film:
		view.rig.apply()
	log_layout.call_deferred()

func refresh_bars():
	if not fantasy:
		return
	UI.wipe(mana_box)
	for c in [1, -1]:
		mana_box.add_child(UI.row([UI.icon("mana", 24, UI.MANA if c > 0 else UI.GOOD), UI.label("%d/%d" % [game.mana(c), game.max_mana(c)], 22)], 3))

func refresh():
	if view == null or not is_inside_tree():
		return
	var side = tr("army.legion" if turn() > 0 else "army.undead")
	var head = side
	if over:
		head = tr("battle.over")
	elif thinking:
		head = tr("battle.thinking").format({"side": side})
	elif check_square() >= 0:
		head = tr("battle.check").format({"side": side})
	turn_label.text = head
	turn_label.add_theme_color_override("font_color", UI.BAD if check_square() >= 0 else (UI.GOLD if turn() > 0 else UI.GOOD))
	if not lesson.is_empty():
		goal_label.text = tr(lesson.steps[mini(step, lesson.steps.size() - 1)].text)
		goal_label.add_theme_color_override("font_color", UI.PALE)
	elif not level.is_empty():
		goal_label.text = Objectives.describe(Objectives.goal(level))
		if fantasy:
			var count = game.progress(player if player != 0 else 1)
			if count.need > 1:
				goal_label.text += "  (%d/%d)" % [count.done, count.need]
	else:
		goal_label.visible = false
	refresh_bars()
	undo_button.disabled = view.busy or thinking or over or not can_undo()
	undo_button.visible = lesson.is_empty() and (level.is_empty() or Progress.undo_allowed(app.slot))
	hint_button.visible = lesson.is_empty()
	hint_button.disabled = not mine()
	draw_button.visible = not fantasy and not over and game.can_claim_draw() and mine()
	var marks = {"selected": selected, "last": last, "check": check_square(), "hint": hint, "goal": goal_squares()}
	strikes = {}
	if selected >= 0 and Save.get_setting("move_hints") or ability != "":
		var moves = []
		var captures = []
		var targets = []
		for a in actions:
			if a.get("from", -1) != selected:
				continue
			if ability != "" and a.type == "ability" and a.id == ability:
				targets.append(a.target)
			elif ability == "" and a.type == "move":
				(captures if view.actors.has(a.to) or a.flag == "ep" else moves).append(a.to)
				if fantasy and view.actors.has(a.to):
					strikes[a.to] = game.preview(selected, a.to)
		marks.merge({"moves": moves, "captures": captures, "targets": targets})
	view.show_marks(marks)
	fill_unit_box()
	relayout.call_deferred()

func can_undo() -> bool:
	return log_.log.size() > 0

func goal_squares() -> Array:
	if level.is_empty() or not fantasy:
		return []
	var c = level.config.get("victory", {}).get(str(player), {})
	return c.get("squares", [])

func fill_unit_box():
	unit_box.visible = false
	if selected < 0 or not fantasy:
		return
	var u = game.unit_at(selected)
	if u.is_empty():
		return
	unit_box.visible = true
	UI.wipe(unit_box)
	var name_ = tr("special.%s.name" % u.special) if u.special != "" else tr("piece." + UI.CLASS_ID[u.kind])
	var stats = UI.row([UI.icon(UI.CLASS_ID[u.kind], 32, UI.GOLD), UI.label(name_, 24), UI.space(), UI.icon("health", 22, UI.GOOD), UI.label("%d/%d" % [u.hp, u.max_hp], 22), UI.icon("weapon", 22, UI.BAD), UI.label(str(u.atk), 22)], 6)
	if u.shield > 0:
		stats.add_child(UI.icon("shield", 22, UI.MANA))
		stats.add_child(UI.label(str(u.shield), 22))
	var col = UI.column([stats], 6)
	for a in game.abilities_for(selected):
		var info = FantasyData.ability(a.id)
		var note = str(a.cost)
		var b = UI.button(tr(info.name), func():
			if not mine() or u.color != turn():
				return
			ability = "" if ability == a.id else a.id
			refresh(), a.id, 58)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.toggle_mode = true
		b.button_pressed = ability == a.id
		b.disabled = not a.ready or u.color != turn() or not mine()
		UI.grow(b)
		var side = UI.row([UI.icon("mana", 22, UI.MANA), UI.label(note, 22)], 2)
		if a.cooldown_left > 0:
			side.add_child(UI.icon("time", 22, UI.DIM))
			side.add_child(UI.label(str(a.cooldown_left), 22, UI.DIM))
		if a.uses_left >= 0:
			side.add_child(UI.label("×%d" % a.uses_left, 22, UI.GOLD))
		var help = UI.button("", func(): app.dialog(tr(info.name), tr(info.desc), []), "help", 46)
		col.add_child(UI.row([b, side, help], 8))
	if u.statuses.size():
		col.add_child(UI.label(", ".join(u.statuses.keys().map(func(q): return "%s (%d)" % [tr("status.%s.name" % q), u.statuses[q]])), 20, UI.DIM, true))
	unit_box.add_child(col)

func pause_menu():
	var items = [UI.button(tr("ui.resume"), app.close_dialog, "battle")]
	if not level.is_empty():
		items.append(UI.button(tr("ui.objectives"), func():
			app.close_dialog()
			show_objectives(), "star"))
	if lesson.is_empty():
		items.append(UI.button(tr("ui.restart"), func(): app.confirm(tr("ui.forfeit_ask" if app.forfeits(spec.get("save", "quick")) else "ui.restart_ask"), func():
			app.forfeit(spec.get("save", "quick"))
			app.open_battle(app.fresh(spec))), "undo"))
	items.append(UI.button(tr("ui.settings"), func():
		app.close_dialog()
		app.open_settings_over(), "settings"))
	items.append(UI.button(tr("ui.leave"), func():
		app.close_dialog()
		app.leave_battle(), "exit"))
	app.dialog(tr("ui.paused"), "", items, true)

func show_objectives():
	var f = log_.facts()
	var rows = []
	for o in level.stars + [level.hidden]:
		var known = o != level.hidden or Progress.level_state(app.slot, level.id).hidden
		var ok = Objectives.still_possible(o, f, log_.undos)
		rows.append(UI.row([UI.icon("star" if o != level.hidden else "hidden", 28, UI.GOLD if ok else UI.BAD), UI.label(Objectives.describe(o) if known else tr("ui.hidden_objective"), 23, UI.PALE if ok else UI.DIM, true)]))
	app.dialog(Objectives.describe(Objectives.goal(level)), "", rows)

func settings_changed():
	view.speed = Save.get_setting("animation_speed")
	view.cinematic = Save.get_setting("cinematic_camera")
	view.rig.reduced = Save.get_setting("reduced_motion")
	view.fx.reduced = view.rig.reduced
	for a in view.actors.values():
		a.speed = view.speed
	refresh()

func _process(_dt):
	if skip_button:
		skip_button.visible = view.busy
	var seen = view.rig.cam.global_transform
	still = still + 1 if seen.is_equal_approx(camera_seen) else 0
	camera_seen = seen
	if still == 0:
		layout_due = true
	elif layout_due and still >= 4 and not view.rig.film and not view.busy:
		layout_due = false
		write_layout()

func _exit_tree():
	Engine.time_scale = 1.0
	if thread and thread.is_started():
		brain.cancel = true
		thread.wait_to_finish()

## Where a person would touch a square: the statue's chest, or the floor when it is empty.
func touch_point(i: int) -> Vector2:
	var a = view.actors.get(i)
	return view.rig.cam.unproject_position(view.square_pos(i) + Vector3(0, a.height() * 0.62 if a else 0.0, 0))

## Logs where every square and button is, for the emulator test, once the camera has come to rest.
func log_layout():
	layout_due = true
	still = 0

func write_layout():
	var to_screen = get_window().get_screen_transform()
	var points = PackedStringArray()
	for i in 64:
		var p = to_screen * touch_point(i)
		points.append("%d,%d" % [p.x, p.y])
	for b in [undo_button, bar.get_node("Menu")]:
		var p = to_screen * b.get_global_rect().get_center()
		points.append("%d,%d" % [p.x, p.y])
	layout_points = points
	app.trace("layout %dx%d %s" % [get_window().size.x, get_window().size.y, " ".join(points)])
