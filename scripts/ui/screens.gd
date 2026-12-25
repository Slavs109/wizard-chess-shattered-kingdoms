extends Control
## Every menu page. Pages are rebuilt on rotation, so they hold no state beyond `args`.
var app
var page = ""
var args: Dictionary = {}
var portrait = true
var preview: SubViewport
var preview_actor: PieceActor
var preview_yaw = 0.35

func build(a, p: String, given: Dictionary):
	app = a
	page = p
	args = given
	theme = app.theme
	portrait = app.portrait()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE if page == "menu" else MOUSE_FILTER_STOP
	call("page_" + page)

func back():
	match page:
		"level": app.open("map", {"army": Progress.level(args.id).army})
		"map", "army": app.open("menu")
		"settings":
			if args.get("over", false):
				queue_free()
			else:
				app.open("menu")
		"result": leave()
		_: app.open("menu")

func frame(title: String, body: Control, shade := Color("#0d0c11c8"), extra: Array = []) -> VBoxContainer:
	var bg = ColorRect.new()
	bg.color = shade
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	bg.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(bg)
	var m = MarginContainer.new()
	m.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var s = app.safe_margins()
	m.add_theme_constant_override("margin_left", int(s.x) + 18)
	m.add_theme_constant_override("margin_right", int(s.z) + 18)
	m.add_theme_constant_override("margin_top", int(s.y) + 14)
	m.add_theme_constant_override("margin_bottom", int(s.w) + 14)
	add_child(m)
	var b = UI.button("", back, "back", 58)
	b.name = "Back"
	var bar = UI.row([b, UI.head(title, 32)] + extra)
	var col = UI.column([bar, body], 14)
	UI.grow(body, true)
	m.add_child(col)
	return col

func purse() -> Array:
	if app.slot.is_empty():
		return []
	return [UI.icon("gold", 28, UI.GOLD), UI.label(str(app.slot.gold), 24), UI.icon("xp", 28, UI.MANA), UI.label(str(app.slot.xp), 24)]

# ---- menu -------------------------------------------------------------------

func page_menu():
	var g = TextureRect.new()
	var gt = GradientTexture2D.new()
	gt.gradient = Gradient.new()
	gt.gradient.colors = PackedColorArray([Color(0.03, 0.03, 0.05, 0.88), Color(0.03, 0.03, 0.05, 0.0)])
	gt.fill_to = Vector2(0, 1) if portrait else Vector2(1, 0)
	gt.gradient.offsets = PackedFloat32Array([0.18, 0.85])
	g.texture = gt
	g.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	g.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	g.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(g)
	var title = UI.head("WIZARD CHESS", 60 if portrait else 52, UI.GOLD)
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var sub = UI.head(tr("ui.subtitle"), 25, UI.PALE)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var items = [title, sub, UI.space(14)]
	if not Save.load_match("slot_%d" % app.slot_index).is_empty() if app.slot_index >= 0 else false:
		items.append(big("ui.continue", func(): app.resume("slot_%d" % app.slot_index), "battle", true))
	elif not Save.load_match("quick").is_empty():
		items.append(big("ui.continue", func(): app.resume("quick"), "battle", true))
	items.append(big("ui.campaign", func(): app.open("map", {}) if app.slot else app.open("sagas"), "map"))
	items.append(big("ui.quick", func(): app.open("quick"), "battle"))
	items.append(big("ui.lessons", func(): app.open("lessons"), "book"))
	if app.slot:
		items.append(big("ui.armory", func(): app.open("army", {}), "army"))
	var small = [["sagas", "scroll"], ["achievements", "trophy"], ["settings", "settings"], ["credits", "help"]]
	var r = UI.row(small.map(func(q):
		var b = UI.button("", func(): app.open(q[0]), q[1], 70)
		b.name = q[0]
		b.tooltip_text = tr("ui." + q[0])
		return UI.grow(b)))
	items.append(r)
	var col = UI.column(items, 11)
	var m = MarginContainer.new()
	var s = app.safe_margins()
	var size_ = app.root.get_viewport_rect().size
	m.position = Vector2(s.x + (30 if portrait else 40), s.y + (50 if portrait else 24))
	m.size = Vector2(size_.x - 60 - s.x - s.z if portrait else 470.0, 0)
	m.add_child(col)
	add_child(m)

func big(key: String, action: Callable, icon_id: String, hot := false) -> Button:
	var b = UI.button(tr(key), action, icon_id, 74 if portrait else 62)
	b.name = key.trim_prefix("ui.")
	b.add_theme_font_size_override("font_size", int(30 * UI.text_scale))
	if hot:
		b.add_theme_stylebox_override("normal", UI.box(Color("#6b4f1ff0"), UI.GOLD, 2, 9, 18))
	return b

# ---- sagas (save slots) -----------------------------------------------------

func page_sagas():
	var list = UI.column([], 12)
	var all = Save.summaries()
	for i in all.size():
		var s: Dictionary = all[i]
		var name_ = tr("ui.saga").format({"n": i + 1})
		if s.is_empty():
			var hard = CheckBox.new()
			hard.text = tr("hardcore.name")
			hard.tooltip_text = tr("hardcore.desc")
			var why = UI.label(tr("hardcore.desc"), 19, UI.DIM, true)
			var b = UI.button(tr("ui.new_saga"), func():
				var made = Save.create_slot(i, name_, hard.button_pressed)
				app.trace("new campaign %d: %d fields, save error %d" % [i, made.size(), Save.last_error])
				if made.is_empty():
					app.toast(tr("ui.save_failed"), "tomb")
					return
				app.slot = made
				app.slot_index = i
				Save.set_setting("active_slot", i)
				app.open("map", {}), "flag")
			b.name = "New%d" % i
			list.add_child(UI.panel(UI.column([UI.head(name_, 28, UI.DIM), b, hard, why], 8)))
		else:
			var info = UI.row([UI.icon("star", 28, UI.GOLD), UI.label("%d" % s.get("stars", 0), 24), UI.icon("gold", 28, UI.GOLD), UI.label(str(s.get("gold", 0)), 24)] + ([UI.icon("tomb", 28, UI.BAD), UI.label(tr("hardcore.name"), 22, UI.BAD)] if s.get("hardcore", false) else []))
			var use = UI.button(tr("ui.play"), func():
				app.slot = Save.load_slot(i)
				app.slot_index = i
				Save.set_setting("active_slot", i)
				app.open("map", {}), "battle")
			var kill = UI.button("", func(): app.confirm(tr("ui.delete_ask").format({"name": name_}), func():
				Save.delete_slot(i)
				Save.clear_match("slot_%d" % i)
				if app.slot_index == i:
					app.slot = {}
					app.slot_index = -1
					Save.set_setting("active_slot", -1)
				app.open("sagas")), "exit")
			list.add_child(UI.panel(UI.column([UI.head(name_, 28, UI.GOLD if i == app.slot_index else UI.PALE), info, UI.row([UI.grow(use), kill])], 8), UI.GOLD if i == app.slot_index else Color("#7a6336")))
	frame(tr("ui.sagas"), UI.scroll(list))

# ---- campaign map -----------------------------------------------------------

func page_map():
	if app.slot.is_empty():
		app.trace("map without a campaign, slot %d, save error %d" % [app.slot_index, Save.last_error])
		app.open.call_deferred("sagas")
		return
	var army: String = args.get("army", "legion")
	var box = Control.new()
	box.clip_contents = true
	var tex = TextureRect.new()
	tex.texture = load("res://assets/env/map_%s.png" % army)
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.mouse_filter = MOUSE_FILTER_IGNORE
	var hold = Control.new()
	box.add_child(hold)
	hold.add_child(tex)
	var tabs = UI.row(["legion", "undead"].map(func(q):
		var b = UI.button(tr("army." + q), func(): app.open("map", {"army": q}), "crown" if q == "legion" else "curse", 58)
		b.toggle_mode = true
		b.button_pressed = q == army
		return UI.grow(b)))
	var next = Progress.next_level(app.slot, army)
	var story = UI.label(tr("campaign.%s.name" % army) + "  ·  ★ %d/45" % Progress.stars(app.slot, army), 23, UI.PALE, true)
	var go = UI.button(tr("ui.armory"), func(): app.open("army", {"army": army}), "army")
	var line = [UI.grow(story), go]
	if Progress.both_finished(app.slot):
		var end = UI.button("", func(): app.dialog(tr("campaign.epilogue"), tr("campaign.epilogue_text"), []), "book")
		end.name = "Epilogue"
		end.tooltip_text = tr("campaign.epilogue")
		line.insert(1, end)
	var col = UI.column([tabs, UI.row(line), UI.grow(box, true)], 10)
	frame(tr("ui.campaign"), col, Color("#0d0c11"), purse())
	var place = func():
		var s = box.size
		if s.x < 10:
			return
		# the map keeps its shape; on a tall screen it scrolls sideways
		var h = maxf(s.y, s.x * 9.0 / 16.0)
		var w = h * 16.0 / 9.0
		tex.size = Vector2(w, h)
		hold.custom_minimum_size = tex.size
		for c in hold.get_children():
			if c != tex:
				hold.remove_child(c) # at once, or the new buttons cannot take the same names
				c.queue_free()
		var focus = Vector2.ZERO
		for l in Progress.levels(army):
			var p = Vector2(l.map[0], l.map[1]) * tex.size
			var open_ = Progress.unlocked(app.slot, l.id)
			var won = Progress.won(app.slot, l.id)
			var n = 84.0 if l.boss else 68.0
			var b = Button.new()
			b.custom_minimum_size = Vector2(n, n)
			b.size = Vector2(n, n)
			b.position = p - Vector2(n, n) / 2.0
			b.icon = UI.picture("lock" if not open_ else ("boss" if l.boss else "battle"))
			b.expand_icon = true
			b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			b.name = l.id
			var edge = UI.GOLD if l.id == next else (Color("#8fd08a") if won else Color("#8a6f3d"))
			for st in ["normal", "hover", "pressed", "disabled"]:
				var sb = UI.box(Color("#2a1c14f0") if open_ else Color("#201e25d0"), edge if open_ else Color("#5a5148"), 5 if l.id == next else 3, int(n / 2), 14)
				b.add_theme_stylebox_override(st, sb)
			b.disabled = not open_
			b.pressed.connect(func():
				Sound.cue("ui_click")
				app.open("level", {"id": l.id}))
			hold.add_child(b)
			if won:
				var st = UI.stars(Progress.level_state(app.slot, l.id).stars, 24)
				st.position = p + Vector2(-40, n / 2 - 4)
				hold.add_child(st)
			if l.id == next or focus == Vector2.ZERO:
				focus = p
		hold.position = Vector2(clampf(s.x / 2 - focus.x, s.x - w, 0), clampf(s.y / 2 - focus.y, s.y - h, 0))
	box.resized.connect(place)
	box.gui_input.connect(func(e):
		if e is InputEventScreenDrag or (e is InputEventMouseMotion and e.button_mask & 1 and not DisplayServer.is_touchscreen_available()):
			hold.position = Vector2(clampf(hold.position.x + e.relative.x, box.size.x - tex.size.x, 0), clampf(hold.position.y + e.relative.y, box.size.y - tex.size.y, 0)))
	place.call_deferred()

func page_level():
	var l = Progress.level(args.id)
	var state = Progress.level_state(app.slot, l.id)
	var art = TextureRect.new()
	art.texture = story_art(l.id)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.custom_minimum_size = Vector2(0, 330 if portrait else 250)
	UI.grow(art)
	var story = UI.label(tr(l.intro), 25, UI.PALE, true)
	var goals = [UI.row([UI.icon("flag", 30, UI.GOLD), UI.label(Objectives.describe(Objectives.goal(l)), 25, UI.GOLD, true)])]
	for i in 3:
		goals.append(UI.row([UI.icon("star", 28, UI.GOLD if state.stars[i] else Color("#4b4654")), UI.label(Objectives.describe(l.stars[i]), 23, UI.PALE, true)]))
	goals.append(UI.row([UI.icon("hidden", 28, UI.GOLD if state.hidden else Color("#4b4654")), UI.label(Objectives.describe(l.hidden) if state.hidden else tr("ui.hidden_objective"), 23, UI.DIM, true)]))
	var pay = UI.row([UI.icon("gold", 28, UI.GOLD), UI.label(str(l.rewards.gold), 23), UI.icon("xp", 28, UI.MANA), UI.label(str(l.rewards.xp), 23)] + ([UI.icon("relic", 28, UI.GOLD), UI.label(tr("equipment.%s.name" % l.rewards.item), 23, UI.PALE, true)] if l.rewards.item else []))
	var saved = Save.load_match("slot_%d" % app.slot_index)
	var buttons = []
	if not saved.is_empty() and saved.spec.level == l.id:
		buttons.append(UI.grow(big("ui.continue", func(): app.resume("slot_%d" % app.slot_index), "battle", true)))
	buttons.append(UI.grow(big("ui.fight", func(): app.play_level(l.id), "battle", buttons.is_empty())))
	var mode = tr("ui.mode_fantasy" if l.fantasy else "ui.mode_classic") + "  ·  " + tr("arena." + l.arena) + "  ·  " + tr("ui.difficulty_%d" % l.difficulty)
	var text = UI.column([UI.label(tr("chapter.%s.%d" % [l.army, l.chapter]), 25, UI.GOLD, true), UI.label(mode, 21, UI.DIM, true), story, UI.panel(UI.column(goals, 6)), pay], 12)
	var body: Control
	if portrait:
		body = UI.column([UI.scroll(UI.column([art, text], 12)), UI.row(buttons)], 12)
	else:
		art.size_flags_vertical = SIZE_EXPAND_FILL
		body = UI.row([UI.grow(UI.column([art, UI.row(buttons)], 12), true), UI.scroll(text)], 20)
	frame(tr(l.name), body, Color("#0d0c11"))

func story_art(id: String) -> Texture2D:
	var p = "res://assets/story/%s.webp" % id
	return load(p) if ResourceLoader.exists(p) else load("res://assets/env/map_%s.png" % Progress.level(id).army)

# ---- quick battle -----------------------------------------------------------

func choice(key: String, options: Array, value, changed: Callable) -> Control:
	var o = OptionButton.new()
	o.custom_minimum_size.y = 58 * UI.text_scale
	o.fit_to_longest_item = false
	o.clip_text = true
	o.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	for i in options.size():
		o.add_item(options[i][1], i)
		if options[i][0] == value:
			o.select(i)
	o.item_selected.connect(func(i):
		Sound.cue("ui_click")
		changed.call(options[i][0]))
	UI.grow(o)
	o.name = key.get_slice(".", 1)
	var l = UI.label(tr(key), 24, UI.DIM)
	l.custom_minimum_size.x = 210 * minf(UI.text_scale, 1.2)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return UI.row([l, o], 12)

func page_quick():
	var q = {"mode": "classic", "rival": 1, "side": 1, "arena": "royal", "board": ""}
	q.merge(args, true)
	args = q
	app.args = q # so that turning the phone keeps the choices
	var set_ = func(k): return func(v): args[k] = v
	var boards = [["", tr("ui.board_auto")]] + Progress.cosmetics_of("board").filter(func(c): return app.slot and (c.get("free", false) or c.id in app.slot.get("cosmetics", []))).map(func(c): return [c.id.trim_prefix("board_"), tr(c.name)])
	var col = UI.column([
		choice("ui.mode", [["classic", tr("ui.mode_classic")], ["fantasy", tr("ui.mode_fantasy")]], q.mode, set_.call("mode")),
		choice("ui.rival", [[0, tr("ui.difficulty_0")], [1, tr("ui.difficulty_1")], [2, tr("ui.difficulty_2")], [9, tr("ui.two_players")]], q.rival, set_.call("rival")),
		choice("ui.side", [[1, tr("army.legion")], [-1, tr("army.undead")]], q.side, set_.call("side")),
		choice("ui.arena", app.ARENAS.map(func(a): return [a, tr("arena." + a)]), q.arena, set_.call("arena")),
		choice("ui.board", boards, q.board, set_.call("board")),
		UI.label(tr("ui.quick_help"), 22, UI.DIM, true), UI.space(6),
		big("ui.fight", func(): app.open_battle(quick_spec()), "battle", true)], 14)
	if not Save.load_match("quick").is_empty():
		var go = big("ui.continue", func(): app.resume("quick"), "battle", true)
		go.name = "Resume"
		col.add_child(go)
		col.move_child(go, 0)
	frame(tr("ui.quick"), UI.scroll(col))

func quick_spec() -> Dictionary:
	var loads = {}
	if args.mode == "fantasy" and app.slot:
		var own = "legion" if args.side > 0 else "undead"
		loads[str(args.side)] = Progress.loadout(app.slot, own)
	return {"mode": args.mode, "arena": args.arena, "board": args.board, "difficulty": 1 if args.rival == 9 else args.rival, "player": 0 if args.rival == 9 else args.side, "save": "quick", "looks": app.looks(), "loadouts": loads}

# ---- lessons ----------------------------------------------------------------

func page_lessons():
	var list = UI.column([UI.label(tr("ui.lessons_help"), 23, UI.DIM, true)], 10)
	var done: Array = app.slot.get("tutorials", []) if app.slot else []
	for l in Progress.table("tutorial").lessons:
		var b = big(l.name, func():
			if l.id == "skills":
				if app.slot:
					app.celebrate_achievements(Progress.finish_tutorial(app.slot, l.id))
					app.save_slot()
					app.open("army", {"tab": "skills"})
				app.toast(tr(l.steps[0].text))
			else:
				app.open_battle({"mode": l.mode, "arena": "temple" if l.mode == "classic" else "forest", "lesson": l, "player": 1, "looks": app.looks()}), "star" if l.id in done else "book")
		b.name = "Lesson_" + l.id
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		list.add_child(b)
	frame(tr("ui.lessons"), UI.scroll(list))

# ---- armoury ----------------------------------------------------------------

func page_army():
	if app.slot.is_empty():
		app.open.call_deferred("sagas")
		return
	var army: String = args.get("army", "legion")
	var cls: String = args.get("cls", "king")
	var tab: String = args.get("tab", "skills")
	var go = func(k, v):
		var n = {"army": army, "cls": cls, "tab": tab, "yaw": preview_yaw}
		n[k] = v
		app.open("army", n)
	preview_yaw = args.get("yaw", 0.35)
	var armies = UI.row(["legion", "undead"].map(func(q):
		var b = UI.button(tr("army." + q), func(): go.call("army", q), "crown" if q == "legion" else "curse", 54)
		b.toggle_mode = true
		b.button_pressed = q == army
		return UI.grow(b)), 8)
	var classes = UI.row(Progress.CLASSES.map(func(q):
		var b = UI.button("", func(): go.call("cls", q), q, 62)
		b.toggle_mode = true
		b.button_pressed = q == cls
		b.name = "Class_" + q
		return UI.grow(b)), 6)
	var tabs = UI.row([["skills", "skill"], ["gear", "weapon"], ["look", "look"]].map(func(q):
		var b = UI.button(tr("ui." + q[0]), func(): go.call("tab", q[0]), q[1], 56)
		b.toggle_mode = true
		b.button_pressed = q[0] == tab
		b.name = "Tab_" + q[0]
		return UI.grow(b)), 6)
	var show_ = make_preview(army, cls)
	var content = UI.scroll(call("army_" + tab, army, cls, go))
	var body: Control
	if portrait:
		show_.custom_minimum_size.y = 400
		body = UI.column([armies, show_, classes, tabs, content], 9)
	else:
		body = UI.row([UI.grow(UI.column([armies, UI.grow(show_, true), classes], 9), true), UI.grow(UI.column([tabs, content], 9), true)], 18)
	frame(tr("ui.armory"), body, Color("#0d0c11"), purse())

func make_preview(army: String, cls: String) -> Control:
	var c = SubViewportContainer.new()
	c.stretch = true
	UI.grow(c)
	preview = SubViewport.new()
	preview.own_world_3d = true
	preview.msaa_3d = Viewport.MSAA_4X
	preview.transparent_bg = false
	c.add_child(preview)
	var e = WorldEnvironment.new()
	e.environment = Environment.new()
	e.environment.background_mode = Environment.BG_SKY
	var sky = Sky.new()
	var sm = ProceduralSkyMaterial.new()
	sm.sky_top_color = Color("#20202e")
	sm.sky_horizon_color = Color("#2e2a2c")
	sm.ground_bottom_color = Color("#0d0c11")
	sm.ground_horizon_color = Color("#2e2a2c")
	sky.sky_material = sm
	e.environment.sky = sky
	e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.environment.ambient_light_energy = 2.2
	e.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	preview.add_child(e)
	var s = DirectionalLight3D.new()
	s.rotation_degrees = Vector3(-42, -36, 0)
	s.light_color = Color(1, 0.92, 0.8)
	s.light_energy = 1.5
	s.shadow_enabled = true
	preview.add_child(s)
	var rim = OmniLight3D.new()
	rim.position = Vector3(1.6, 1.6, -1.6)
	rim.light_color = Color(0.4, 0.6, 1.0)
	rim.light_energy = 2.5
	preview.add_child(rim)
	var disc = MeshInstance3D.new()
	var cm = CylinderMesh.new()
	cm.top_radius = 0.85
	cm.bottom_radius = 0.95
	cm.height = 0.16
	disc.mesh = cm
	var dm = StandardMaterial3D.new()
	dm.albedo_texture = load("res://assets/textures/obsidian_albedo.png")
	dm.albedo_color = Color(1.4, 1.4, 1.5)
	dm.roughness = 0.3
	dm.uv1_scale = Vector3(3, 1, 1)
	disc.material_override = dm
	disc.position.y = -0.08
	preview.add_child(disc)
	var turn = Node3D.new()
	preview.add_child(turn)
	preview_actor = PieceActor.new()
	turn.add_child(preview_actor)
	preview_actor.setup(UI.CLASS_ID.find(cls), 1 if army == "legion" else -1, StatueLook.resolve(army, Progress.look(app.slot, army)))
	preview_actor.rotation.y = 0.0
	turn.rotation.y = preview_yaw
	var cam = Camera3D.new()
	cam.fov = 30
	preview.add_child(cam)
	# far enough back for the tallest crown and lance
	cam.look_at_from_position(Vector3(0, 1.3, 4.05), Vector3(0, 0.8, 0))
	c.gui_input.connect(func(ev):
		if ev is InputEventScreenDrag or (ev is InputEventMouseMotion and ev.button_mask & 1):
			preview_yaw += ev.relative.x * 0.01
			turn.rotation.y = preview_yaw
		elif ev is InputEventMouseButton and ev.pressed and ev.double_click:
			preview_actor.play(preview_actor.pick_attack())
			preview_actor.player.queue("idle"))
	return c

func army_skills(army: String, cls: String, go: Callable) -> Control:
	var col = UI.column([], 8)
	var kind = Progress.skills_for(army, cls)
	for branch in 2:
		var mine = kind.filter(func(s): return int(s.branch) == branch)
		if mine.is_empty():
			continue
		col.add_child(UI.head(tr(mine[0].branch_name), 24))
		for s in mine:
			var has = Progress.has_skill(app.slot, s.id)
			var ready = s.requires.all(func(r): return Progress.has_skill(app.slot, r))
			var b = UI.button(tr("ui.refund") if has else str(int(s.xp)), func():
				var why = Progress.refund_skill(app.slot, s.id) if has else Progress.buy_skill(app.slot, s.id)
				if why != "":
					app.toast(tr(why))
					Sound.cue("illegal")
					return
				Sound.cue("level_up" if not has else "ui_back")
				app.save_slot()
				app.celebrate_achievements(Progress.check_achievements(app.slot))
				go.call("tab", "skills"), "xp" if not has else "undo", 54)
			b.disabled = not has and (not ready or app.slot.xp < s.xp)
			b.custom_minimum_size.x = 150
			var text = UI.column([UI.label(tr(s.name), 25, UI.GOLD if has else (UI.PALE if ready else UI.DIM), true), UI.label(tr(s.desc), 21, UI.DIM, true)], 0)
			var r = UI.row([UI.grow(text), b])
			var m = MarginContainer.new()
			m.add_theme_constant_override("margin_left", 22 * (int(s.tier) - 1))
			m.add_child(UI.panel(r, UI.GOLD if has else Color("#4a4338")))
			col.add_child(m)
	return col

func army_gear(army: String, cls: String, go: Callable) -> Control:
	var col = UI.column([], 8)
	var worn: Dictionary = Progress.loadout(app.slot, army).equipment.get(cls, {})
	for part in Progress.SLOT_TYPES:
		col.add_child(UI.head(tr("ui.part_" + part), 24))
		for i in Progress.table("equipment").items:
			if i.slot != part or not Progress.fits(i.id, army, cls):
				continue
			var on = worn.get(part, "") == i.id
			var free = Progress.free_copies(app.slot, army, i.id)
			var b = UI.button(tr("ui.take_off") if on else (tr("ui.wear") if free > 0 else str(int(i.gold))), func():
				var why = ""
				if on:
					Progress.unequip(app.slot, army, cls, part)
				elif free > 0:
					why = Progress.equip(app.slot, army, cls, i.id)
				else:
					why = Progress.buy_item(app.slot, i.id)
					if why == "":
						why = Progress.equip(app.slot, army, cls, i.id)
				if why != "":
					app.toast(tr(why))
					Sound.cue("illegal")
					return
				Sound.cue("coin" if not on else "ui_back")
				app.save_slot()
				app.celebrate_achievements(Progress.check_achievements(app.slot))
				go.call("tab", "gear"), "" if on or free > 0 else "gold", 54)
			b.disabled = not on and free <= 0 and app.slot.gold < i.gold
			b.custom_minimum_size.x = 150
			var text = UI.column([UI.label(tr(i.name), 25, UI.GOLD if on else UI.PALE, true), UI.label(tr(i.desc), 21, UI.DIM, true)], 0)
			col.add_child(UI.panel(UI.row([UI.icon({"weapon": "weapon", "armor": "armor", "relic": "relic"}[part], 40, UI.GOLD), UI.grow(text), b]), UI.GOLD if on else Color("#4a4338")))
	if app.slot.hardcore:
		for c in Progress.ROSTER:
			var lost = Progress.ROSTER[c] - Progress.officers(app.slot, army, c)
			if lost > 0:
				col.add_child(UI.button(tr("ui.ransom").format({"name": tr("piece." + c), "n": lost, "gold": Progress.RANSOM[c]}), func():
					var why = Progress.ransom(app.slot, army, c)
					if why != "":
						app.toast(tr(why))
					app.save_slot()
					go.call("tab", "gear"), "tomb"))
	return col

func army_look(army: String, _cls: String, go: Callable) -> Control:
	var col = UI.column([], 8)
	var now = Progress.look(app.slot, army)
	for type in Progress.COSMETIC_TYPES:
		col.add_child(UI.head(tr("cosmetic_type." + type), 24))
		var grid = GridContainer.new()
		grid.columns = 2
		for c in Progress.cosmetics_of(type):
			if not c.get("army", "") in ["", army]:
				continue
			var own = c.get("free", false) or c.id in app.slot.get("cosmetics", [])
			var on = (now.get(type, "") if type != "board" else app.slot.board) == c.id
			var lock = Progress.cosmetic_lock(app.slot, c.id)
			var b = UI.button(tr(c.name) + ("" if own else "\n%d" % int(c.gold)), func():
				var why = ""
				if not own:
					why = Progress.buy_cosmetic(app.slot, c.id)
				if why == "":
					why = Progress.choose_cosmetic(app.slot, army, c.id)
				if why != "":
					app.toast(tr(why).format({"level": tr(Progress.level(c.get("needs", "")).get("name", ""))}))
					Sound.cue("illegal")
					return
				Sound.cue("unlock" if not own else "ui_click")
				app.save_slot()
				go.call("tab", "look"), "lock" if lock != "" and not own else ("star" if on else ("gold" if not own else "look")), 66)
			if c.has("color"):
				b.add_theme_color_override("icon_normal_color", Color(c.color))
			if on:
				b.add_theme_stylebox_override("normal", UI.box(Color("#4a3818f0"), UI.GOLD, 2, 9, 14))
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.clip_text = false
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			grid.add_child(UI.grow(b))
		col.add_child(grid)
	return col

# ---- settings ---------------------------------------------------------------

func toggle(key: String) -> Control:
	var b = UI.button("", func(): pass, "", 54)
	b.toggle_mode = true
	b.button_pressed = Save.get_setting(key)
	b.text = tr("ui.on" if b.button_pressed else "ui.off")
	b.custom_minimum_size.x = 130
	b.name = key
	b.toggled.connect(func(v):
		b.text = tr("ui.on" if v else "ui.off")
		Save.set_setting(key, v))
	return UI.row([UI.label(tr("set." + key), 24, UI.PALE, true), b])

func slider(key: String, low: float, high: float, stp: float) -> Control:
	var s = HSlider.new()
	s.min_value = low
	s.max_value = high
	s.step = stp
	s.value = Save.get_setting(key)
	s.custom_minimum_size = Vector2(240, 46)
	UI.grow(s)
	s.size_flags_vertical = SIZE_SHRINK_CENTER
	s.drag_ended.connect(func(ok):
		if ok:
			Save.set_setting(key, s.value)
			Sound.cue("ui_click")
			if key == "text_size":
				rebuild())
	var l = UI.label(tr("set." + key), 24)
	l.custom_minimum_size.x = 210 * minf(UI.text_scale, 1.2)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return UI.row([l, s])

func rebuild():
	var a = app
	var g = args
	var p = page
	await get_tree().process_frame
	UI.wipe(self)
	build(a, p, g)

func page_settings():
	var pick = func(key, options, again := false): return choice("set." + key, options, Save.get_setting(key), func(v):
		Save.set_setting(key, v)
		if again:
			rebuild())
	var col = UI.column([
		pick.call("language", [["auto", tr("set.language_auto")], ["en", "English"], ["es", "Español"]], true),
		pick.call("quality", [["auto", tr("set.quality_auto")], ["low", tr("set.quality_low")], ["medium", tr("set.quality_medium")], ["high", tr("set.quality_high")]]),
		pick.call("animation_speed", [[0.5, tr("set.speed_slow")], [1.0, tr("set.speed_normal")], [2.0, tr("set.speed_fast")], [4.0, tr("set.speed_instant")]]),
		slider("text_size", 0.8, 1.6, 0.1),
		toggle("move_hints"), toggle("drag"), toggle("board_rotation"), toggle("cinematic_camera"), toggle("reduced_motion"), toggle("haptics"), toggle("colorblind_markers"),
		UI.head(tr("set.sound"), 26),
		slider("volume_master", 0, 1, 0.05), slider("volume_music", 0, 1, 0.05), slider("volume_effects", 0, 1, 0.05), slider("volume_voice", 0, 1, 0.05), slider("volume_ambient", 0, 1, 0.05),
		UI.button(tr("set.reset"), func(): app.confirm(tr("set.reset_ask"), func():
			Save.reset_settings()
			rebuild()), "undo")], 12)
	frame(tr("ui.settings"), UI.scroll(col), Color("#0d0c11e8"))

# ---- achievements, credits --------------------------------------------------

func page_achievements():
	var col = UI.column([], 8)
	if app.slot.is_empty():
		col.add_child(UI.label(tr("ui.need_saga"), 25, UI.PALE, true))
	else:
		for a in Progress.achievements():
			var p = Progress.achievement_progress(app.slot, a.id)
			var bar = ProgressBar.new()
			bar.max_value = p.goal
			bar.value = p.value
			bar.show_percentage = false
			bar.custom_minimum_size.y = 12
			var c = UI.GOLD if p.done else UI.DIM
			col.add_child(UI.panel(UI.row([UI.icon("trophy", 46, c), UI.grow(UI.column([UI.label(tr(a.name), 25, c, true), UI.label(tr(a.desc), 21, UI.PALE if p.done else UI.DIM, true), bar], 4)), UI.label("%d/%d" % [p.value, p.goal], 21, c)]), c.darkened(0.3)))
	frame(tr("ui.achievements"), UI.scroll(col))

func page_credits():
	var col = UI.column([UI.head("Wizard Chess: The Shattered Kingdoms", 28), UI.label(tr("credits.made"), 24, UI.PALE, true), UI.label("v" + str(ProjectSettings.get_setting("application/config/version", "")), 20, UI.DIM)], 10)
	for k in ["art", "faces", "icons", "fonts", "sound"]:
		col.add_child(UI.head(tr("credits.%s_title" % k), 24))
		col.add_child(UI.label(tr("credits." + k), 21, UI.PALE, true))
	col.add_child(UI.head("Godot Engine", 24))
	col.add_child(UI.label(Engine.get_license_text(), 18, UI.DIM, true))
	var more = UI.button(tr("credits.third_party"), func(): pass, "scroll")
	col.add_child(more)
	more.pressed.connect(func():
		more.disabled = true
		var text = ""
		for c in Engine.get_copyright_info():
			text += "• " + c.name + "\n"
			for p in c.parts:
				text += "   © " + "; ".join(p.copyright) + " — " + p.license + "\n"
		col.add_child(UI.label(text, 16, UI.DIM, true))
		var all = Engine.get_license_info()
		for n in all:
			col.add_child(UI.label(n, 20, UI.GOLD))
			col.add_child(UI.label(all[n], 14, UI.DIM, true)))
	frame(tr("ui.credits"), UI.scroll(col), Color("#0d0c11e8"))

# ---- result -----------------------------------------------------------------

func leave():
	app.leave_result()
	app.leave_battle()

func page_result():
	var r: Dictionary = args.report
	var spec: Dictionary = args.spec
	var g: Dictionary = args.gains
	var shared = spec.get("player", 1) == 0
	var won = r.outcome == "win"
	var l = Progress.level(spec.get("level", ""))
	var head = tr("result.draw") if r.winner == 0 else (tr("result.side_wins").format({"side": tr("army.legion" if r.winner > 0 else "army.undead")}) if shared else tr("result.win" if won else "result.loss"))
	var title = UI.head(head, 46, UI.GOLD if won or shared else UI.BAD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var col = UI.column([title], 14)
	var why = "reason." + str(r.get("reason", ""))
	if tr(why) != why:
		var because = UI.label(tr(why), 25, UI.PALE, true)
		because.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(because)
	if l and won:
		var art = TextureRect.new()
		art.texture = story_art(l.id)
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		art.custom_minimum_size.y = 230
		col.add_child(UI.grow(art))
		var st = UI.stars(r.stars, 62)
		st.alignment = BoxContainer.ALIGNMENT_CENTER
		col.add_child(st)
		col.add_child(UI.label(tr(l.outro), 25, UI.PALE, true))
		Sound.cue("star")
	elif not won and not shared and args.losses >= 3:
		col.add_child(UI.label(tr("result.easier"), 24, UI.PALE, true))
	if g.get("gold", 0) or g.get("xp", 0):
		var pay = UI.row([UI.icon("gold", 34, UI.GOLD), UI.label("+%d" % g.gold, 28), UI.icon("xp", 34, UI.MANA), UI.label("+%d" % g.xp, 28)])
		pay.alignment = BoxContainer.ALIGNMENT_CENTER
		col.add_child(pay)
	if l and g.get("first", false) and Progress.both_finished(app.slot):
		col.add_child(UI.head(tr("campaign.epilogue"), 34, UI.GOLD))
		col.add_child(UI.label(tr("campaign.epilogue_text"), 25, UI.PALE, true))
	if g.get("item", "") != "":
		col.add_child(UI.row([UI.icon("relic", 34, UI.GOLD), UI.label(tr("equipment.%s.name" % g.item), 26, UI.GOLD, true)]))
	if g.get("hidden", false):
		col.add_child(UI.row([UI.icon("hidden", 34, UI.GOLD), UI.label(tr("result.hidden") + " " + Objectives.describe(l.hidden), 24, UI.GOLD, true)]))
	for c in g.get("fallen", {}):
		col.add_child(UI.row([UI.icon("tomb", 34, UI.BAD), UI.label("%s ×%d" % [tr("piece." + c), g.fallen[c]], 24, UI.BAD)]))
	if l and won:
		var next = Progress.next_level(app.slot, l.army)
		if next != "":
			col.add_child(big("ui.next", func():
				app.leave_result()
				app.drop_battle()
				app.open("level", {"id": next}), "map", true))
	col.add_child(big("ui.again", func():
		app.leave_result()
		if l:
			app.play_level(l.id)
		else:
			app.open_battle(app.fresh(spec)), "undo", not won))
	col.add_child(big("ui.leave", leave, "exit"))
	var bg = ColorRect.new()
	bg.color = Color("#0d0c11b8")
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(bg)
	var m = MarginContainer.new()
	m.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var side = 40 if portrait else int(app.root.get_viewport_rect().size.x * 0.24)
	for q in ["left", "right"]:
		m.add_theme_constant_override("margin_" + q, side)
	m.add_theme_constant_override("margin_top", int(app.safe_margins().y) + (110 if portrait else 24))
	m.add_theme_constant_override("margin_bottom", 40)
	add_child(m)
	m.add_child(UI.scroll(UI.panel(col, UI.GOLD)))
