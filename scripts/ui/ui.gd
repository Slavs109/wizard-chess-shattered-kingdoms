class_name UI
extends RefCounted
## Shared look: charcoal stone, gold edges, carved capitals.
const GOLD = Color("#e2b659")
const PALE = Color("#f3e7cf")
const DIM = Color("#a99d8a")
const INK = Color("#14131a")
const GOOD = Color("#7fd68c")
const BAD = Color("#f0705a")
const MANA = Color("#59b7ff")
const CLASS_ID = ["", "pawn", "knight", "bishop", "rook", "queen", "king"]
static var text_scale = 1.0
static var head_font: FontVariation

static func box(bg: Color, edge := Color.TRANSPARENT, width := 0, radius := 10, pad := 12) -> StyleBoxFlat:
	var s = StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = edge
	s.set_border_width_all(width)
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad
	s.content_margin_right = pad
	s.content_margin_top = pad * 0.7
	s.content_margin_bottom = pad * 0.7
	return s

static func theme(scale_: float) -> Theme:
	text_scale = scale_
	var t = Theme.new()
	t.default_font = load("res://assets/ui/fonts/AlegreyaSans-Regular.ttf")
	t.default_font_size = int(24 * scale_)
	head_font = FontVariation.new()
	head_font.base_font = load("res://assets/ui/fonts/Cinzel.ttf")
	head_font.variation_opentype = {"wght": 700}
	var normal = box(Color("#2a2731f2"), Color("#8a6f3d"), 2, 9, 18)
	normal.shadow_color = Color(0, 0, 0, 0.45)
	normal.shadow_size = 5
	var hover = normal.duplicate()
	hover.bg_color = Color("#3a3542f2")
	var down = normal.duplicate()
	down.bg_color = Color("#5a4522")
	down.border_color = GOLD
	var off = normal.duplicate()
	off.bg_color = Color("#201e25c0")
	off.border_color = Color("#4a4338")
	for c in ["Button", "OptionButton"]:
		t.set_stylebox("normal", c, normal)
		t.set_stylebox("hover", c, hover)
		t.set_stylebox("pressed", c, down)
		t.set_stylebox("hover_pressed", c, down)
		t.set_stylebox("disabled", c, off)
		t.set_stylebox("focus", c, StyleBoxEmpty.new())
		t.set_color("font_color", c, PALE)
		t.set_color("font_hover_color", c, Color.WHITE)
		t.set_color("font_pressed_color", c, GOLD)
		t.set_color("font_hover_pressed_color", c, GOLD)
		t.set_color("font_disabled_color", c, Color("#77705f"))
		t.set_font("font", c, load("res://assets/ui/fonts/AlegreyaSans-Bold.ttf"))
		t.set_constant("h_separation", c, 10)
		t.set_constant("icon_max_width", c, int(34 * scale_))
	t.set_color("font_color", "Label", PALE)
	t.set_stylebox("panel", "PanelContainer", box(Color("#17151df0"), Color("#7a6336"), 2, 12, 18))
	t.set_stylebox("panel", "PopupMenu", box(Color("#1d1a23"), GOLD, 2, 8, 12))
	t.set_font_size("font_size", "PopupMenu", int(26 * scale_))
	t.set_constant("v_separation", "PopupMenu", 14)
	t.set_constant("separation", "VBoxContainer", 10)
	t.set_constant("separation", "HBoxContainer", 10)
	t.set_constant("h_separation", "GridContainer", 10)
	t.set_constant("v_separation", "GridContainer", 10)
	t.set_stylebox("background", "ProgressBar", box(Color("#0d0c11"), Color("#4a4338"), 1, 6, 0))
	t.set_stylebox("fill", "ProgressBar", box(GOLD, Color.TRANSPARENT, 0, 6, 0))
	t.set_stylebox("slider", "HSlider", box(Color("#0d0c11"), Color("#6a5a3a"), 1, 6, 5))
	t.set_stylebox("grabber_area", "HSlider", box(GOLD, Color.TRANSPARENT, 0, 6, 5))
	t.set_stylebox("grabber_area_highlight", "HSlider", box(GOLD, Color.TRANSPARENT, 0, 6, 5))
	var knob = knob_texture(int(34 * scale_))
	for k in ["grabber", "grabber_highlight", "grabber_disabled"]:
		t.set_icon(k, "HSlider", knob)
	return t

static func knob_texture(n: int) -> ImageTexture:
	var img = Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var r = Vector2(x + 0.5 - n / 2.0, y + 0.5 - n / 2.0).length() / (n / 2.0)
			img.set_pixel(x, y, Color(PALE if r < 0.72 else GOLD, smoothstep(1.0, 0.92, r)))
	return ImageTexture.create_from_image(img)

static func label(text: String, size := 0, color := PALE, wrap := false) -> Label:
	var l = Label.new()
	l.text = text
	if size:
		l.add_theme_font_size_override("font_size", int(size * text_scale))
	l.add_theme_color_override("font_color", color)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l

static func head(text: String, size := 34, color := GOLD) -> Label:
	var l = label(text, size, color)
	l.add_theme_font_override("font", head_font)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("shadow_offset_y", 3)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l

static func icon(id: String, size := 34, color := Color.WHITE) -> TextureRect:
	var t = TextureRect.new()
	t.texture = picture(id)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2.ONE * size * text_scale
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.modulate = color
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t

static func picture(id: String) -> Texture2D:
	var p = "res://assets/ui/icons/%s.svg" % id
	return load(p) if ResourceLoader.exists(p) else load("res://assets/ui/icons/star.svg")

static func button(text: String, action: Callable, icon_id := "", tall := 62) -> Button:
	var b = Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(tall, tall) * maxf(1.0, text_scale)
	if icon_id != "":
		b.icon = picture(icon_id)
		b.expand_icon = text == ""
		if text == "":
			for st in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
				var sb = box({"normal": Color("#2a2731f2"), "hover": Color("#3a3542f2"), "disabled": Color("#201e25c0")}.get(st, Color("#5a4522")), Color("#4a4338") if st == "disabled" else (Color("#8a6f3d") if st in ["normal", "hover"] else GOLD), 2, 9, 9)
				sb.content_margin_top = 9
				sb.content_margin_bottom = 9
				b.add_theme_stylebox_override(st, sb)
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER if text == "" else HORIZONTAL_ALIGNMENT_LEFT
	b.pressed.connect(func():
		Sound.cue("ui_click")
		action.call())
	return b

static func row(items: Array, gap := 10) -> HBoxContainer:
	var h = HBoxContainer.new()
	h.add_theme_constant_override("separation", gap)
	for i in items:
		h.add_child(i)
	return h

static func column(items: Array, gap := 10) -> VBoxContainer:
	var v = VBoxContainer.new()
	v.add_theme_constant_override("separation", gap)
	for i in items:
		v.add_child(i)
	return v

static func panel(child: Control, edge := Color("#7a6336"), bg := Color("#17151df0")) -> PanelContainer:
	var p = PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(bg, edge, 2, 12, 16))
	p.add_child(child)
	return p

static func grow(c: Control, v := false) -> Control:
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if v:
		c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return c

static func space(h := 0.0) -> Control:
	var c = Control.new()
	if h > 0:
		c.custom_minimum_size.y = h
	else:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

static func scroll(child: Control) -> ScrollContainer:
	var s = ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.scroll_deadzone = 14
	grow(s, true)
	grow(child)
	s.add_child(child)
	return s

static func stars(got: Array, size := 34) -> HBoxContainer:
	return row(got.map(func(g): return icon("star", size, GOLD if g else Color("#4b4654"))), 4)

static func wipe(n: Node):
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()
