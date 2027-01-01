## Immagine e premi di un giocatore: si vedono nel profilo, nell'elenco delle partite e durante un duello online.
## Nomi e testi dei premi stanno in core/prizes.gd.
extends RefCounted

const DB := preload("res://core/card_db.gd")
const Style := preload("res://ui/style.gd")
const CardView := preload("res://ui/card_view.gd")
const P := preload("res://net/protocol.gd")
const Story := preload("res://core/story.gd")
const Prizes := preload("res://core/prizes.gd")
const ALL := Prizes.ALL


## Nome e testi di un premio, con le modifiche fatte dal pannello amministratore.
static func info(key: String) -> Dictionary:
	var a: Dictionary = ALL[key].merged(Story.tuning.get("prizes", {}).get(key, {}), true)
	for k in ["text", "how"]:
		a[k] = a[k].replace("{n}", str(a.get("goal", "")))
	return a


static func part(name: String) -> Array:
	return ALL.keys().filter(func(k): return ALL[k].part == name)


## Il disegno di un premio: stella per la Storia, medaglia per la Scalata, buco nero arcobaleno per chi li ha tutti.
static func mark(key: String, wide: float, earned := true) -> ColorRect:
	if ALL[key].part == "story":
		return star(key, wide, earned)
	var s := Style.shader_rect("singularity" if key == "winner" else "badge", Rect2(0, 0, wide, wide))
	s.custom_minimum_size = Vector2(wide, wide)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if ALL[key].has("icon"):
		s.material.set_shader_parameter("icon", ALL[key].icon)
		s.material.set_shader_parameter("tier", ALL[key].tier)
	s.material.set_shader_parameter("earned", 1.0 if earned else 0.0)
	s.material.set_shader_parameter("seed", randf() * 20.0)
	return s


## Spiega un premio: passandoci sopra con il mouse, o tenendo premuto con il dito.
static func explain(n: Control, text: String) -> Control:
	n.mouse_filter = Control.MOUSE_FILTER_PASS
	n.tooltip_text = text
	if not Style.touch():
		return n
	var hold := {"at": Vector2.INF, "id": 0, "bubble": null}
	var drop := func():
		hold.at = Vector2.INF
		hold.id += 1
		if is_instance_valid(hold.bubble):
			hold.bubble.queue_free()
		hold.bubble = null
	n.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseMotion and hold.at != Vector2.INF and hold.at.distance_to(e.global_position) > 24.0:
			drop.call()   # sta scorrendo
		if not e is InputEventMouseButton or e.button_index != MOUSE_BUTTON_LEFT:
			return
		if not e.pressed:
			if hold.bubble != null:
				n.accept_event()   # era una lettura, non un tocco: il profilo non si apre
			drop.call()
			return
		drop.call()
		hold.at = e.global_position
		var id: int = hold.id
		await n.get_tree().create_timer(0.4).timeout
		if is_instance_valid(n) and n.is_visible_in_tree() and hold.id == id:
			hold.bubble = _bubble(n, text))
	return n


static func _bubble(n: Control, text: String) -> Label:
	var l := Style.label(text, 30)
	var b := Style.box(Color(0.04, 0.045, 0.13, 0.98), Style.GOLD, 2, 10)
	b.set_content_margin_all(16)
	l.add_theme_stylebox_override("normal", b)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.top_level = true   # fuori dagli elenchi che scorrono
	l.z_index = 1000
	n.add_child(l)
	l.size = Vector2(620, 0)
	l.size.y = l.get_minimum_size().y
	var r := n.get_global_rect()
	var full := n.get_viewport_rect().size
	var y := r.position.y - l.size.y - 14.0
	l.global_position = Vector2(clampf(r.get_center().x - 310.0, 10.0, full.x - 630.0), y if y > 10.0 else r.end.y + 14.0)
	return l


static func explain_prize(n: Control, key: String) -> Control:
	var a := info(key)
	return explain(n, "%s\n%s" % [a.name, a.text])


## Il premio che un giocatore ha scelto di mostrare accanto al nome. null se non ne mostra.
## "rank_too" a false dove il rank si vede gia'.
static func chosen(look: Dictionary, wide: float, rank_too := true) -> Control:
	var key: String = look.get("badge", "")
	if key == "rank":
		return explain(rank(int(look.get("rank", 0)), wide), "%s\nIl suo rank nella Scalata." % P.rank_name(int(look.get("rank", 0)))) if rank_too else null
	return explain_prize(mark(key, wide), key) if ALL.has(key) else null


static func star(key: String, wide: float, earned := true) -> ColorRect:
	var s := Style.shader_rect("star", Rect2(0, 0, wide, wide))
	s.custom_minimum_size = Vector2(wide, wide)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.material.set_shader_parameter("dark", 1.0 if key == "dark" else 0.0)
	s.material.set_shader_parameter("earned", 1.0 if earned else 0.0)
	s.material.set_shader_parameter("seed", randf() * 20.0)
	return s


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
		if DB.cards()[id].colore == "VOID":   # senza barra del titolo: la figura sta piu' in alto
			t.material.set_shader_parameter("area", Vector4(0.11, 0.02, 0.76, 0.5217))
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


## Immagine e premio scelto di un giocatore visto online. "look" arriva dal server (P.clean_look); vuoto senza account.
static func face(look: Dictionary, who: String, wide: float, rank_too := true) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(portrait(look.get("avatar", ""), who, wide))
	var m := chosen(look, wide * 1.25, rank_too)
	if m != null:
		row.add_child(m)
	return row
