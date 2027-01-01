## Immagine e premi di un giocatore: si vedono nel profilo, nell'elenco delle partite e durante un duello online.
## Un premio nuovo si aggiunge qui, in AWARDS di account/server.py (che decide chi l'ha vinto) e in P.AWARDS.
extends RefCounted

const DB := preload("res://core/card_db.gd")
const Style := preload("res://ui/style.gd")
const CardView := preload("res://ui/card_view.gd")
const P := preload("res://net/protocol.gd")
## "secret": finche' non e' conquistato, in bacheca non si dice che cos'e'.
const ALL := {
	"story": {"name": "Stella del Tesoro", "text": "Hai vinto la Scalata del Forte, nella Storia.", "how": "Vinci la Scalata del Forte, nella Storia."},
	"dark": {"name": "Stella Nera", "text": "Hai vinto la Discesa sotto il Forte.", "how": "Qualcosa che non si trova alla luce.", "secret": true},
}


static func star(key: String, wide: float, earned := true) -> ColorRect:
	var s := Style.shader_rect("star", Rect2(0, 0, wide, wide))
	s.custom_minimum_size = Vector2(wide, wide)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.material.set_shader_parameter("dark", 1.0 if key == "dark" else 0.0)
	s.material.set_shader_parameter("earned", 1.0 if earned else 0.0)
	s.material.set_shader_parameter("seed", randf() * 20.0)
	return s


## Le stelle conquistate, una accanto all'altra.
static func stars(won: Array, wide: float) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", int(-wide * 0.3))
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for k in ALL:
		if k in won:
			row.add_child(star(k, wide))
	return row


## Lo stemma di un rank della Scalata.
static func rank(points: int, wide: float) -> ColorRect:
	var s := Style.shader_rect("rank", Rect2(0, 0, wide, wide))
	s.custom_minimum_size = Vector2(wide, wide)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	s.material.set_shader_parameter("division", P.rank_index(points) / 3)
	s.material.set_shader_parameter("grade", P.rank_index(points) % 3 + 1)
	s.material.set_shader_parameter("seed", randf() * 20.0)
	return s


## Lo stemma di una divisione con "lit" gemme accese. Spento se non e' ancora stata raggiunta.
static func division(d: int, lit: int, wide: float, earned := true) -> ColorRect:
	var s := rank(d * 3 * P.RANK_STEP, wide)
	s.material.set_shader_parameter("grade", lit)
	s.material.set_shader_parameter("earned", 1.0 if earned else 0.0)
	return s


## Colora lo sfondo (shaders/nebula.gdshader) con il rank. Maestro: arcobaleno.
const SKY := [[Color("b8683a"), Color("7a3a24")], [Color("aebbd6"), Color("6f86b0")], [Color("f2b62c"), Color("b06a14")], [Color("2fd0c4"), Color("2f86c4")], [Color.WHITE, Color.WHITE]]

static func sky(m: ShaderMaterial, points: int) -> void:
	var d := P.rank_index(points) / 3
	m.set_shader_parameter("rank", 1.0)
	m.set_shader_parameter("rank_a", SKY[d][0])
	m.set_shader_parameter("rank_b", SKY[d][1])
	m.set_shader_parameter("rainbow", 1.0 if d == P.DIVISIONS.size() - 1 else 0.0)


## Lo stesso per l'editor e l'Officina. Sui telefoni lo sfondo lo disegna un nodo a parte, messo da ui/main.gd.
static func sky_behind(screen: Control, points: int) -> void:
	sky(screen.material if screen.material != null else screen.get_child(0, true).material, points)


## Il piccolo segno di un avversario finto.
static func bot(px: int) -> Label:
	var l := Style.label("BOT", px, Color("cfe6ff"))
	var b := Style.box(Color(0.1, 0.16, 0.34, 0.95), Color(Style.CYAN, 0.8), 1, 6)
	b.content_margin_left = 8
	b.content_margin_right = 8
	b.content_margin_top = 0
	b.content_margin_bottom = 0
	l.add_theme_stylebox_override("normal", b)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	l.tooltip_text = "Avversario controllato dal computer"
	return l


## L'immagine scelta; senza, l'iniziale del nome.
static func portrait(id: String, who: String, wide: float) -> TextureRect:
	var t := TextureRect.new()
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.custom_minimum_size = Vector2(wide, wide)
	t.size = t.custom_minimum_size
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.material = Style.shader("portrait")
	if DB.cards().has(id):
		t.texture = load(CardView.art_path(id, wide <= 200.0))
		t.material.set_shader_parameter("rim", Style.BY_COLOUR[DB.cards()[id].colore])
		return t
	t.texture = PlaceholderTexture2D.new()
	t.material.set_shader_parameter("plain", Color.from_hsv(absi(who.hash()) % 360 / 360.0, 0.55, 0.5))
	t.material.set_shader_parameter("rim", Color(Style.CYAN, 1.0))
	var l := Style.label(who.left(1).to_upper(), int(wide * 0.5), Color.WHITE)
	l.add_theme_font_override("font", Style.BOLD_FONT)
	l.size = t.size
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	t.add_child(l)
	return t


## Immagine e stelle di un giocatore visto online. "look" arriva dal server (P.clean_look); vuoto senza account.
static func face(look: Dictionary, who: String, wide: float) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(portrait(look.get("avatar", ""), who, wide))
	row.add_child(stars(look.get("awards", []), wide * 1.25))
	return row
