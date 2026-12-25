extends Control
## Health, shields, statuses and class badges, drawn over the living statues.
var screen # BattleScreen
var floats: Array = []
var shown_mana = {1: 0, -1: 0}

func _ready():
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE

func mana_changed(_color: int, _amount: int):
	screen.refresh_bars()

func event(e: Dictionary):
	var c = UI.PALE
	var text = ""
	match e.t:
		"damage":
			# a shield that takes the whole hit
			text = "-%d" % e.amount if e.amount > 0 else tr("battle.block")
			c = UI.BAD if e.amount > 0 else UI.MANA
		"heal":
			text = "+%d" % e.amount
			c = UI.GOOD
		"block":
			text = tr("battle.block")
			c = UI.MANA
		"status":
			if e.get("turns", 1) == 0:
				return # cured, not caught
			text = tr("status.%s.name" % e.id)
			c = BattleView.STATUS_COLOR.get(e.id, UI.GOLD)
	if text != "":
		floats.append({"at": screen.view.square_pos(e.at) + Vector3(0, 1.3, 0), "text": text, "c": c, "age": 0.0})

func _process(dt):
	for f in floats:
		f.age += dt
	floats = floats.filter(func(f): return f.age < 1.2)
	queue_redraw()

func _draw():
	var v: BattleView = screen.view
	if v == null or v.rig.film:
		return
	var cam = v.rig.cam
	var unit = clampf(cam.unproject_position(Vector3(0.5, 0, 0)).distance_to(cam.unproject_position(Vector3(-0.5, 0, 0))), 24.0, 150.0)
	var badges = Save.get_setting("colorblind_markers") or v.rig.pitch > 70.0
	for s in v.actors:
		var a: PieceActor = v.actors[s]
		var top = a.global_position + Vector3(0, a.height() + 0.12, 0)
		if cam.is_position_behind(top):
			continue
		var p = cam.unproject_position(top)
		if screen.fantasy:
			var u = screen.game.unit_at(s) if not v.busy else a.get_meta("unit", {})
			if not v.busy:
				a.set_meta("unit", u)
			if not u.is_empty():
				var w = unit * 0.62
				var h = maxf(5.0, unit * 0.075)
				var r = Rect2(p.x - w / 2, p.y - h, w, h)
				draw_rect(r.grow(2), Color(0, 0, 0, 0.75))
				draw_rect(Rect2(r.position, Vector2(w * clampf(float(u.hp) / u.max_hp, 0, 1), h)), Color("#7fd68c") if a.color > 0 else Color("#e0654f"))
				if u.shield > 0:
					draw_rect(Rect2(r.position - Vector2(0, h * 0.8), Vector2(w * clampf(float(u.shield) / u.max_hp, 0, 1), h * 0.6)), UI.MANA)
				var x = r.position.x
				for id in u.statuses:
					draw_texture_rect(UI.picture(id), Rect2(x, r.position.y - unit * 0.27, unit * 0.22, unit * 0.22), false, BattleView.STATUS_COLOR.get(id, UI.GOLD))
					x += unit * 0.24
				if u.special != "":
					draw_texture_rect(UI.picture("boss"), Rect2(p.x + w / 2 + 2, p.y - unit * 0.2, unit * 0.24, unit * 0.24), false, UI.GOLD)
		if badges:
			var c = cam.unproject_position(a.global_position + Vector3(0, a.height() * 0.5, 0))
			var q = unit * 0.23
			if a.color > 0:
				draw_circle(c, q, Color("#f3e7cf"))
			else:
				draw_rect(Rect2(c - Vector2(q, q) * 0.9, Vector2(q, q) * 1.8), Color("#1a1722"))
				draw_rect(Rect2(c - Vector2(q, q) * 0.9, Vector2(q, q) * 1.8), Color("#f3e7cf"), false, 2.0)
			draw_texture_rect(UI.picture(a.cls), Rect2(c - Vector2(q, q) * 0.8, Vector2(q, q) * 1.6), false, Color("#1a1722") if a.color > 0 else Color("#f3e7cf"))
	var font = UI.head_font
	for s in screen.strikes if not v.busy else {}:
		# what a strike would do, before it is chosen
		var hit = screen.strikes[s]
		if hit.is_empty() or not v.actors.has(s):
			continue
		var p = cam.unproject_position(v.actors[s].global_position + Vector3(0, v.actors[s].height() * 0.45, 0))
		var words = tr("battle.block") if hit.blocked else "-%d" % hit.damage
		var size = int(clampf(unit * 0.30, 18, 38))
		var w = font.get_string_size(words, HORIZONTAL_ALIGNMENT_CENTER, -1, size).x
		if hit.lethal:
			draw_texture_rect(UI.picture("curse"), Rect2(p + Vector2(w / 2 + 2, -size * 0.85), Vector2(size, size)), false, UI.GOLD)
		draw_string_outline(font, p - Vector2(w / 2, 0), words, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 8, Color.BLACK)
		draw_string(font, p - Vector2(w / 2, 0), words, HORIZONTAL_ALIGNMENT_LEFT, -1, size, UI.GOLD if hit.lethal else UI.PALE)
	for f in floats:
		if cam.is_position_behind(f.at):
			continue
		var p = cam.unproject_position(f.at) - Vector2(0, f.age * unit * 0.6)
		var size = int(clampf(unit * 0.30, 18, 38))
		var w = font.get_string_size(f.text, HORIZONTAL_ALIGNMENT_CENTER, -1, size).x
		var alpha = clampf((1.2 - f.age) * 2.5, 0, 1)
		draw_string_outline(font, p - Vector2(w / 2, 0), f.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 6, Color(0, 0, 0, alpha))
		draw_string(font, p - Vector2(w / 2, 0), f.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(f.c, alpha))
