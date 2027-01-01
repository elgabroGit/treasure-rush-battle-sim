## Colori, font e tema comuni.
extends RefCounted

const CYAN := Color("29d9ff")
const PINK := Color("ff409e")
const GOLD := Color("ffc64d")
const VOID := Color("b79bff")
const INK := Color(0.03, 0.035, 0.09, 0.88)
const BY_COLOUR := {"BLUE": Color("2fa8ff"), "RED": Color("ff5a2e"), "GREEN": Color("3be05a"), "WHITE": Color("fff3c4"), "PURPLE": Color("c044ff"), "BLACK": Color("8a879c"), "VOID": VOID}

const TITLE_FONT := preload("res://assets/fonts/MetalMania-Regular.ttf")
const TEXT_FONT := preload("res://assets/fonts/ChakraPetch-Medium.ttf")
const BOLD_FONT := preload("res://assets/fonts/ChakraPetch-Bold.ttf")


## Il gioco e' disegnato su 1920x1080. Sui telefoni lo schermo e' quasi sempre piu' largo:
## "margin" e' lo spazio in piu' su ogni lato, "notch" la parte coperta dalla fotocamera (sinistra, destra).
## Li aggiorna ui/main.gd.
const SIZE := Vector2(1920, 1080)
static var margin := Vector2.ZERO
static var notch := Vector2.ZERO


## Tutto lo schermo, margini compresi.
static func full() -> Rect2:
	return Rect2(-margin, SIZE + margin * 2.0)


## Distanza dal bordo vero dello schermo, a sinistra e a destra.
static func left(x: float) -> float:
	return x - margin.x + notch.x


static func right(x: float) -> float:
	return SIZE.x + margin.x - notch.y - x


## Il nodo riempie tutto lo schermo, anche quando cambia misura.
static func bleed(n: Control) -> Control:
	n.add_to_group("pieno")
	n.position = full().position
	n.size = full().size
	return n


## Oscura tutto lo schermo dietro a una finestra.
static func cover(window: ColorRect) -> void:
	var c := ColorRect.new()
	c.color = window.color
	c.mouse_filter = Control.MOUSE_FILTER_PASS   # i tocchi arrivano alla finestra
	window.color = Color.TRANSPARENT
	window.add_child(bleed(c), false, Node.INTERNAL_MODE_FRONT)


## Telefono o tablet: comandi piu' grandi e lettura delle carte tenendo premuto.
## Sul PC si prova con "-- --touch".
static func touch() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios") or "--touch" in OS.get_cmdline_user_args()


## Misura per il mouse o per le dita.
static func px(mouse: float, finger: float) -> float:
	return finger if touch() else mouse


static func box(bg: Color, border: Color, width := 2, radius := 8, glow := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(radius)
	s.corner_detail = 1 if radius < 16 else 8  # angoli tagliati, come le cornici delle carte
	if glow > 0:
		s.shadow_color = Color(border, 0.35)
		s.shadow_size = glow
	s.set_content_margin_all(10)
	return s


static func theme() -> Theme:
	var t := Theme.new()
	t.default_font = TEXT_FONT
	t.default_font_size = int(px(20, 31))
	if touch():
		t.set_constant("v_separation", "PopupMenu", 34)
		t.set_constant("scroll_deadzone", "ScrollContainer", 12)
		t.set_icon("grabber", "HSlider", _knob())
		t.set_icon("grabber_highlight", "HSlider", _knob())
	# Barra di scorrimento abbastanza larga da prenderla col mouse e col dito
	var rail := box(Color(1, 1, 1, 0.07), Color.TRANSPARENT, 0, 6)
	rail.set_content_margin_all(px(6, 15))
	t.set_stylebox("scroll", "VScrollBar", rail)
	for look in [["grabber", 0.55], ["grabber_highlight", 0.8], ["grabber_pressed", 1.0]]:
		t.set_stylebox(look[0], "VScrollBar", box(Color(CYAN, look[1]), Color.TRANSPARENT, 0, 6))
	for type in ["Button", "OptionButton"]:
		t.set_stylebox("normal", type, box(Color(0.07, 0.08, 0.19, 0.92), Color(CYAN, 0.45), 2, 10))
		t.set_stylebox("hover", type, box(Color(0.12, 0.13, 0.30, 0.95), GOLD, 2, 10, 10))
		t.set_stylebox("pressed", type, box(Color(0.25, 0.18, 0.08, 0.95), GOLD, 3, 10, 14))
		t.set_stylebox("disabled", type, box(Color(0.05, 0.05, 0.1, 0.7), Color(1, 1, 1, 0.12), 2, 10))
		t.set_stylebox("focus", type, StyleBoxEmpty.new())
		t.set_color("font_color", type, Color("dfe8ff"))
		t.set_color("font_hover_color", type, Color("fff1c9"))
	t.set_stylebox("normal", "LineEdit", box(Color(0.03, 0.03, 0.09, 0.9), Color(CYAN, 0.4), 2, 10))
	t.set_stylebox("panel", "PopupMenu", box(Color(0.05, 0.055, 0.14, 0.98), Color(CYAN, 0.6), 2, 10))
	t.set_font("bold_font", "RichTextLabel", BOLD_FONT)
	return t


static func _knob() -> ImageTexture:
	var img := Image.create_empty(48, 48, false, Image.FORMAT_RGBA8)
	for y in 48:
		for x in 48:
			var d := Vector2(x - 23.5, y - 23.5).length()
			img.set_pixel(x, y, Color(1, 1, 1, clampf(23.0 - d, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)


static func shader(name: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % name)
	return m


static func shader_rect(name: String, r: Rect2) -> ColorRect:
	var c := ColorRect.new()
	c.material = shader(name)
	c.position = r.position
	c.size = r.size
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


## Una luce che gira sul bordo di un pulsante (shaders/beckon.gdshader). "strength" sotto 1: piu' discreta.
## Sparisce da sola quando il pulsante e' spento.
const DANGER := Color("ff4a3d")
const ADD := Color("4be38a")
const BACK := Color("8fc7ff")
const BACK_TEXTS := ["Torna al menu", "Menu", "Indietro"]

static func glow(b: Button, tint := GOLD, strength := 1.0) -> Button:
	var g := shader_rect("beckon", Rect2())
	var m := 26.0   # come "margin" nello shader
	g.name = "Luce"
	g.material.set_shader_parameter("tint", tint)
	g.material.set_shader_parameter("strength", strength)
	b.add_child(g)
	g.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in [SIDE_LEFT, SIDE_TOP]:
		g.set_offset(side, -m)
	for side in [SIDE_RIGHT, SIDE_BOTTOM]:
		g.set_offset(side, m)
	g.resized.connect(func(): g.material.set_shader_parameter("box", g.size))
	g.material.set_shader_parameter("box", g.size)
	b.draw.connect(func(): g.self_modulate.a = 0.0 if b.disabled else 1.0)
	b.add_theme_color_override("font_color", tint.lightened(0.55))
	return b


## I pulsanti per tornare indietro si riconoscono dal testo, uguali in ogni schermata.
static func back_glow(b: Button) -> Button:
	return glow(b, BACK, 0.7) if b.text in BACK_TEXTS else b


static func label(text: String, font_size: int, color := Color.WHITE, title := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.06, 0.9))
	l.add_theme_constant_override("outline_size", maxi(4, font_size / 6))
	if title:
		l.add_theme_font_override("font", TITLE_FONT)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Scritta di metallo colorato con un riflesso (shaders/letters.gdshader). "big": il carattere dei titoli.
static func fancy(text: String, font_size: int, tint := GOLD, big := true) -> Label:
	var l := label(text, font_size, Color.WHITE, big)
	if not big:
		l.add_theme_font_override("font", BOLD_FONT)
	l.material = shader("letters")
	l.material.set_shader_parameter("tint", tint)
	l.material.set_shader_parameter("seed", randf())
	var fit := func(): l.material.set_shader_parameter("box", l.size)
	l.resized.connect(fit)
	fit.call()
	return l
