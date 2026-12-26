extends Node
## App shell: screens, dialogs, settings, saves and the live battle behind the menu.
const ARENAS = ["royal", "crypt", "forest", "volcano", "temple", "citadel"]
var root: Control
var layer: Control
var over_layer: Control
var toast_layer: Control
var theme: Theme
var screen: Control
var screen_name = ""
var args: Dictionary = {}
var backdrop: BattleView
var backdrop_on = false
var slot: Dictionary = {}
var slot_index = -1
var battle: BattleScreen
var dialog_box: Control
var losses = 0

func _ready():
	get_tree().quit_on_go_back = false
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	for n in ["layer", "over_layer", "toast_layer"]:
		var c = Control.new()
		c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(c)
		set(n, c)
	apply_settings()
	Save.setting_changed.connect(func(_k, _v): apply_settings.call_deferred())
	get_window().size_changed.connect(resized)
	slot_index = Save.get_setting("active_slot")
	if slot_index >= 0:
		slot = Save.load_slot(slot_index)
		if slot.is_empty():
			slot_index = -1
	resized()
	open("menu")

## Moves and touch points go to the device log so the emulator can test the release build itself. Nothing personal is logged.
func trace(m: String):
	print("WCTEST ", m)

## Where every named button of a page is, for the emulator test.
func log_buttons(page_id: int):
	# A second UI action can free the old page before this deferred call dispatches.
	# Resolve the ID after each yield, and only log the current screen.
	var page: Control
	for i in 3:
		await get_tree().process_frame
		page = instance_from_id(page_id) as Control
		if not is_instance_valid(page) or not page.is_inside_tree() or page != screen or page.is_queued_for_deletion():
			return
	var to_screen = get_window().get_screen_transform()
	var out = PackedStringArray()
	for b in page.find_children("*", "BaseButton", true, false):
		if b.is_visible_in_tree() and not str(b.name).begins_with("@"):
			var p = to_screen * b.get_global_rect().get_center()
			out.append("%s:%d,%d" % [b.name, p.x, p.y])
	trace("buttons %s %s" % [screen_name, " ".join(out)])

func portrait() -> bool:
	return get_window().size.y > get_window().size.x

func resized():
	trace("window %dx%d" % [get_window().size.x, get_window().size.y])
	get_window().content_scale_factor = 1.8 if portrait() else 1.0
	if screen and screen_name != "battle":
		reopen.call_deferred()
	rebuild_over.call_deferred()

## Pages shown over a battle follow the screen's shape too.
func rebuild_over():
	for old in over_layer.get_children():
		if old.has_method("build") and not old.is_queued_for_deletion():
			var s: Control = load("res://scripts/ui/screens.gd").new()
			over_layer.remove_child(old)
			old.queue_free()
			over_layer.add_child(s)
			s.name = old.name
			s.build(self, old.page, old.args)

func reopen():
	if screen_name != "battle" and screen_name != "":
		open(screen_name, args)

## Space taken by cutouts and rounded corners, in canvas units: left, top, right, bottom.
func safe_margins() -> Vector4:
	if not OS.has_feature("mobile"):
		return Vector4.ZERO
	var w = Vector2(get_window().size)
	var r = DisplayServer.get_display_safe_area()
	var k = root.get_viewport_rect().size.x / w.x
	return Vector4(maxf(0, r.position.x), maxf(0, r.position.y), maxf(0, w.x - r.end.x), maxf(0, w.y - r.end.y)) * k

func quality() -> int:
	match Save.get_setting("quality"):
		"low": return 0
		"medium": return 1
		"high": return 2
	var ram = OS.get_memory_info().get("physical", 0)
	return 0 if OS.has_feature("mobile") and ram > 0 and ram < 3500000000 else (1 if OS.has_feature("mobile") else 2)

func view_options() -> Dictionary:
	return {"quality": quality(), "cinematic": Save.get_setting("cinematic_camera"), "speed": Save.get_setting("animation_speed"), "reduced": Save.get_setting("reduced_motion")}

func apply_settings():
	var scale_ = Save.get_setting("text_size")
	if theme == null or not is_equal_approx(scale_, UI.text_scale):
		theme = UI.theme(scale_)
	root.theme = theme
	var q = quality()
	get_viewport().msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][q]
	get_viewport().mesh_lod_threshold = [4.0, 1.5, 1.0][q]
	get_viewport().scaling_3d_scale = [0.75, 1.0, 1.0][q]
	Engine.max_fps = [30, 60, 60][q]
	var m = Save.get_setting("volume_master")
	Sound.set_levels({"Music": Save.get_setting("volume_music") * m, "Effects": Save.get_setting("volume_effects") * m, "Voices": Save.get_setting("volume_voice") * m, "Ambience": Save.get_setting("volume_ambient") * m})
	if is_instance_valid(battle):
		battle.settings_changed()

func save_slot():
	if slot_index >= 0:
		Save.save_slot(slot_index, slot)

func looks() -> Dictionary:
	return {"legion": Progress.look(slot, "legion"), "undead": Progress.look(slot, "undead")} if slot else {}

# ---- screens ----------------------------------------------------------------

func open(name_: String, a: Dictionary = {}):
	close_dialog()
	var same = screen_name == name_
	screen_name = name_
	args = a
	if screen:
		# stays in the tree until the end of the frame: its own button may be asking for this page
		screen.hide()
		screen.queue_free()
	var s: Control = load("res://scripts/ui/screens.gd").new()
	screen = s
	layer.add_child(s)
	s.build(self, name_, a)
	show_backdrop(name_ in ["menu", "sagas", "settings", "credits", "quick", "lessons", "achievements"])
	if name_ in ["map", "level", "army"]:
		Sound.music("map")
	elif not name_ == "result":
		Sound.music("menu")
		Sound.ambience("menu")
	if not same:
		trace("screen " + name_)
	log_buttons.call_deferred(s.get_instance_id())

func show_backdrop(on: bool):
	if on and backdrop == null and DisplayServer.get_name() != "headless":
		backdrop = BattleView.new()
		add_child(backdrop)
		move_child(backdrop, 0)
		var o = view_options()
		o.cinematic = false
		backdrop.setup(ARENAS[randi() % ARENAS.size()], "", looks(), o)
		backdrop_on = true
		run_backdrop(backdrop)
	elif not on and backdrop:
		backdrop_on = false
		backdrop.queue_free()
		remove_child(backdrop)
		backdrop = null
		Engine.time_scale = 1.0

## The menu is a real game between two computer players.
func run_backdrop(v: BattleView):
	while is_instance_valid(v) and backdrop_on:
		var g = ChessMatch.new()
		var list = []
		for i in 64:
			if g.position.board[i]:
				list.append({"square": i, "kind": absi(g.position.board[i]), "color": signi(g.position.board[i])})
		v.populate(list)
		v.fx.clear()
		v.rig.margin = Vector4(-0.25, -0.1, -0.25, -0.1)
		v.rig.pitch = 24.0
		v.rig.yaw = randf() * 360.0
		v.rig.zoom = 0.8
		spin(v)
		while g.result() == "" and is_instance_valid(v) and g.history.size() < 90:
			var t = Thread.new()
			var c = g.copy()
			t.start(func(): return ChessAI.new().choose(c, 1, 350))
			while t.is_alive():
				await get_tree().process_frame
			var m = t.wait_to_finish()
			if not is_instance_valid(v) or not v.is_inside_tree() or m.is_empty():
				return
			v.turn_color = g.position.turn
			var e = g.play_events(m)
			await v.perform(e)
			if not is_instance_valid(v) or not v.is_inside_tree():
				return
			await get_tree().create_timer(0.35).timeout
		await get_tree().create_timer(3.0).timeout

func spin(v: BattleView):
	if Save.get_setting("reduced_motion"):
		return
	var t = v.create_tween().set_loops()
	t.tween_method(func(y):
		v.rig.yaw = y
		v.rig.apply(), v.rig.yaw, v.rig.yaw + 360.0, 110.0)

func open_battle(spec: Dictionary):
	close_dialog()
	loading(true)
	await get_tree().process_frame
	await get_tree().process_frame
	show_backdrop(false)
	if screen:
		screen.queue_free()
		layer.remove_child(screen)
		screen = null
	if is_instance_valid(battle):
		battle.queue_free()
		layer.remove_child(battle)
	screen_name = "battle"
	args = spec
	battle = BattleScreen.new()
	layer.add_child(battle)
	battle.start(self, spec)
	battle.finished.connect(battle_over.bind(spec))
	trace("screen battle")
	await get_tree().process_frame
	loading(false)

func loading(on: bool):
	UI.wipe(over_layer)
	if on:
		var bg = ColorRect.new()
		bg.color = Color("#0d0c11")
		bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		over_layer.add_child(bg)
		var l = UI.head(tr("ui.loading"), 34)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		over_layer.add_child(l)

func drop_battle():
	if is_instance_valid(battle):
		layer.remove_child(battle)
		battle.queue_free()
	battle = null

func leave_battle():
	var spec = battle.spec if is_instance_valid(battle) else {}
	drop_battle()
	if spec.has("lesson"):
		open("lessons")
	elif spec.get("level", "") != "":
		open("map", {"army": Progress.level(spec.level).army})
	else:
		open("menu")

func battle_over(report: Dictionary, spec: Dictionary):
	if report.has("lesson"):
		var new = Progress.finish_tutorial(slot, report.lesson) if slot else []
		save_slot()
		drop_battle()
		open("lessons")
		toast(tr("tutorial.done"))
		celebrate_achievements(new)
		return
	open_result(report, spec, report.gains)

## Rewards and losses of a battle that has just ended.
func book(report: Dictionary, spec: Dictionary) -> Dictionary:
	losses = losses + 1 if report.outcome == "loss" else 0
	if slot.is_empty():
		return {}
	var gains = Progress.finish(slot, spec.get("level", ""), report, {"fantasy": spec.get("mode") == "fantasy", "difficulty": spec.get("difficulty", 1), "shared": spec.get("player", 1) == 0})
	save_slot()
	return gains

## The same battle from its beginning.
func fresh(spec: Dictionary) -> Dictionary:
	var s = spec.duplicate()
	for k in ["snapshot", "objectives", "last"]:
		s.erase(k)
	return s

## Giving up a hardcore battle that has begun counts as losing it.
func forfeits(key: String) -> bool:
	return not slot.is_empty() and slot.hardcore and key == "slot_%d" % slot_index and not Save.load_match(key).is_empty()

func forfeit(key: String):
	if forfeits(key):
		var d = Save.load_match(key)
		var facts = Objectives.from_dict(d.objectives).facts()
		book({"outcome": "loss", "stars": [false, false, false], "hidden": false, "facts": facts}, d.spec)
	Save.clear_match(key)

func open_result(report: Dictionary, spec: Dictionary, gains: Dictionary):
	var s: Control = load("res://scripts/ui/screens.gd").new()
	over_layer.add_child(s)
	s.name = "Result"
	s.build(self, "result", {"report": report, "spec": spec, "gains": gains, "losses": losses})
	trace("result " + str(report.outcome))
	celebrate_achievements(gains.get("achievements", []))

func celebrate_achievements(ids: Array):
	for id in ids:
		toast(tr("ui.achievement") + ": " + tr("achievement.%s.name" % id), "trophy")

func leave_result():
	UI.wipe(over_layer)

func open_settings_over():
	var s: Control = load("res://scripts/ui/screens.gd").new()
	over_layer.add_child(s)
	s.build(self, "settings", {"over": true})

func play_level(id: String):
	var key = "slot_%d" % slot_index
	if forfeits(key):
		confirm(tr("ui.forfeit_ask"), func():
			forfeit(key)
			play_level(id))
		return
	Save.clear_match(key)
	var l = Progress.level(id)
	open_battle({"mode": "fantasy" if l.fantasy else "classic", "level": id, "arena": l.arena, "board": Progress.board(slot), "difficulty": maxi(0, l.difficulty - (1 if losses >= 3 else 0)), "player": Progress.COLOR[l.army], "save": "slot_%d" % slot_index, "looks": looks()})

func resume(key: String) -> bool:
	var d = Save.load_match(key)
	if d.is_empty():
		return false
	var s: Dictionary = d.spec.duplicate()
	s.snapshot = d.snapshot
	s.objectives = d.objectives
	s.last = d.last.map(func(q): return int(q))
	s.looks = looks()
	open_battle(s)
	return true

# ---- dialogs ----------------------------------------------------------------

func close_dialog():
	if is_instance_valid(dialog_box):
		dialog_box.queue_free()
	dialog_box = null

func dialog(title: String, text: String, items: Array, plain := false):
	close_dialog()
	var shade = ColorRect.new()
	shade.color = Color(0, 0, 0, 0.62)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed:
			close_dialog())
	var col = UI.column([UI.head(title, 32)], 14)
	if text != "":
		col.add_child(UI.label(text, 25, UI.PALE, true))
	for i in items:
		UI.grow(i)
		col.add_child(i)
	if not plain:
		col.add_child(UI.button(tr("ui.close"), close_dialog))
	var p = UI.panel(col, UI.GOLD)
	var c = CenterContainer.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.custom_minimum_size.x = minf(root.get_viewport_rect().size.x - 40, 620)
	c.add_child(p)
	shade.add_child(c)
	dialog_box = shade
	toast_layer.add_child(shade)

func confirm(text: String, yes: Callable):
	dialog(tr("ui.sure"), text, [UI.button(tr("ui.yes"), func():
		close_dialog()
		yes.call())])

func toast(text: String, icon_id := ""):
	var items = [UI.label(text, 25, UI.PALE, true)]
	if icon_id != "":
		items.push_front(UI.icon(icon_id, 36, UI.GOLD))
	var p = UI.panel(UI.row(items), UI.GOLD, Color("#241f16f4"))
	toast_layer.add_child(p)
	var s = root.get_viewport_rect().size
	p.custom_minimum_size.x = minf(s.x - 40, 620)
	p.position = Vector2((s.x - p.custom_minimum_size.x) / 2.0, safe_margins().y + 90 + 96 * (toast_layer.get_child_count() - 1))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t = p.create_tween()
	t.tween_property(p, "modulate:a", 1.0, 0.2).from(0.0)
	t.tween_interval(2.8)
	t.tween_property(p, "modulate:a", 0.0, 0.4)
	t.tween_callback(p.queue_free)

func go_back():
	if is_instance_valid(dialog_box):
		close_dialog()
	elif over_layer.get_child_count():
		var s = over_layer.get_child(-1)
		if s.has_method("back"):
			s.back()
	elif screen_name == "battle":
		battle.pause_menu()
	elif screen_name == "menu":
		confirm(tr("ui.quit_ask"), func(): get_tree().quit())
	else:
		screen.back()

## Nothing is drawn in the background. Android may replace the screen's surface there, and a frame that
## ends on the old one (EGL_BAD_SURFACE) leaves the engine waiting for ever: a frozen game on return.
func awake(on: bool):
	RenderingServer.render_loop_enabled = on
	OS.low_processor_usage_mode = not on # otherwise the engine still swaps empty frames
	get_tree().paused = not on

func _notification(what):
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		go_back()
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		awake(true)
		trace("app resumed")
	elif what == NOTIFICATION_APPLICATION_PAUSED:
		awake(false)
		trace("app paused")
		if is_instance_valid(battle) and not battle.over and battle.lesson.is_empty():
			battle.save()

func _unhandled_key_input(e):
	if e.is_action_pressed("ui_cancel"):
		go_back()
