## Il profilo di un giocatore, in una finestra sopra al gioco: si apre toccando la sua immagine.
## I dati li manda account/server.py (api_profile), che tiene fuori quelli che il giocatore ha scelto di nascondere.
## Si chiude toccando fuori, con la X, con Esc o con il tasto Indietro (che main.gd manda a ogni Inspector).
extends "res://ui/inspector.gd"

const Awards := preload("res://ui/awards.gd")
const Inspector := preload("res://ui/inspector.gd")
const AccountScreen := preload("res://ui/account.gd")
const P := preload("res://net/protocol.gd")
const CARD_WIDE := 150.0

static var ask := Callable()   # ask di net/account.gd, messo da ui/main.gd

var fetch := Callable()        # al posto di "ask": il pannello amministratore riceve il profilo completo
var panel := PanelContainer.new()
var face := VBoxContainer.new()    # a sinistra: immagine, nome, stelle
var body := VBoxContainer.new()    # a destra: tutto il resto
var ready_ := false                # dati arrivati (lo guardano le prove)


## Rende toccabile l'immagine o la riga di un giocatore. Senza account non c'e' un profilo da aprire.
static func link(n: Control, screen: Control, look: Dictionary, who: String, points := -1, bot := false) -> void:
	if not bot and look.get("user", "") == "":
		return
	n.mouse_filter = Control.MOUSE_FILTER_PASS   # si scorre anche trascinando da qui
	n.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	n.tooltip_text = "Vedi il profilo"
	n.set_meta("profilo", look.get("user", ""))
	if not Style.touch():
		n.mouse_entered.connect(func(): n.modulate = Color(1.3, 1.3, 1.3))
		n.mouse_exited.connect(func(): n.modulate = Color.WHITE)
	var start := {"at": Vector2.INF}
	n.gui_input.connect(func(e: InputEvent):
		if not e is InputEventMouseButton or e.button_index != MOUSE_BUTTON_LEFT:
			return
		if e.pressed:
			start.at = e.global_position
		elif start.at.distance_to(e.global_position) < 16.0:   # se il dito si e' spostato stava scorrendo
			n.accept_event()
			Audio.play("ui_click")
			show_player(screen, look, who, points, bot))


static func show_player(screen: Control, look: Dictionary, who: String, points := -1, bot := false, from := Callable()) -> void:
	var me := new()
	me.fetch = from if from.is_valid() else ask
	me.reading = true
	screen.add_child(me)
	me._build(look, who, bot)
	if bot:
		me._bot(points)
	else:
		me._load(look.user)


func _build(look: Dictionary, who: String, bot: bool) -> void:
	var box := Style.box(Color(0.04, 0.045, 0.13, 0.98), Style.GOLD, 2, 14, 16)
	box.set_content_margin_all(30)
	panel.add_theme_stylebox_override("panel", box)
	panel.size = Vector2(Style.px(1300, 1560), Style.px(420, 480) if bot else Style.px(860, 960))
	panel.position = (Style.SIZE - panel.size) / 2.0
	panel.pivot_offset = panel.size / 2.0
	add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 36)
	panel.add_child(row)
	face.custom_minimum_size.x = Style.px(300, 360)
	face.alignment = BoxContainer.ALIGNMENT_CENTER
	face.add_theme_constant_override("separation", 8)
	row.add_child(face)
	face.add_child(Awards.portrait(look.get("avatar", ""), who, Style.px(230, 260)))
	_middle(who, Style.px(36, 42), Color.WHITE)
	if bot:
		face.add_child(Awards.bot(int(Style.px(20, 26))))
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	row.add_child(scroll)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	scroll.add_child(body)
	var x := Button.new()
	x.text = "X"
	x.tooltip_text = "Chiudi"
	x.custom_minimum_size = Vector2.ONE * Style.px(52, 84)
	x.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	x.pressed.connect(close)
	row.add_child(x)
	modulate.a = 0.0
	panel.scale = Vector2.ONE * 0.88
	var t := create_tween().set_parallel()
	t.tween_property(self, "modulate:a", 1.0, 0.16)
	t.tween_property(panel, "scale", Vector2.ONE, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func close() -> void:
	if closing:
		return
	closing = true
	var t := create_tween().set_parallel()
	t.tween_property(self, "modulate:a", 0.0, 0.14)
	t.tween_property(panel, "scale", Vector2.ONE * 0.92, 0.14)
	t.chain().tween_callback(queue_free)


func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		close()


func _bot(points: int) -> void:
	_head("Scalata")
	_climb(points)
	_text("È un avversario controllato dal computer: arriva quando non c'è un giocatore del tuo livello.", 0.75)
	ready_ = true


func _load(user: String) -> void:
	_text("Carico il profilo...", 0.6)
	var r: Dictionary = await fetch.call("profile", {"username": user}) if fetch.is_valid() else {"error": "Profilo non disponibile."}
	if not is_inside_tree() or closing:
		return
	for c in body.get_children():
		c.hide()
		c.queue_free()
	if not r.get("profile") is Dictionary:
		_text(str(r.get("error", "Profilo non disponibile.")), 0.8)
		return
	_fill(r.profile)
	ready_ = true


func _fill(p: Dictionary) -> void:
	var hidden: Array = p.get("hidden", [])
	var note := func(k: String) -> String: return " (nascosto agli altri)" if k in hidden else ""
	if p.has("private") and p.avatar != "":   # dal pannello si conosce solo il nome
		var old := face.get_child(0)
		old.hide()
		old.queue_free()
		var mine := Awards.portrait(p.avatar, p.name, Style.px(230, 260))
		face.add_child(mine)
		face.move_child(mine, 0)
	_middle(p.username, Style.px(20, 26), Color(1, 1, 1, 0.65))
	_middle("Iscritto dal %s" % AccountScreen._day(p.created), Style.px(18, 24), Color(1, 1, 1, 0.55))
	var mark := Awards.chosen(p.get("face", {}), Style.px(130, 150), false)   # il rank si vede gia' qui accanto
	if mark != null:
		mark.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		face.add_child(mark)
		_middle(Awards.info(p.face.badge).name, Style.px(20, 26), Style.GOLD)
	var climb: Variant = p.get("ladder")
	_head("Scalata")
	if climb is Dictionary:
		_climb(int(climb.points), "%d vinte, %d perse%s" % [climb.won, climb.lost, AccountScreen.draws(climb.get("drawn", 0))])
	else:
		_text("Non ha ancora giocato la Scalata.", 0.6)
	if p.has("private"):
		_private(p.private)
	_head("Partite online contro altri giocatori" + note.call("stats"))
	_text(AccountScreen._score(p.stats) if p.has("stats") else "Ha scelto di non mostrarle.", 0.95 if p.has("stats") else 0.6)
	_shelf(p.get("awards", {}), climb)
	for k in ["place", "favorite", "bio"]:
		if str(p.get(k, "")) != "":
			_head(AccountScreen.SHOWN[k] + note.call(k))
			_text(p[k])
			if k == "favorite":
				_favorite(p[k])
	if not p.get("matches", []).is_empty():
		_head(AccountScreen.SHOWN.matches + note.call("matches"))
		for m in p.matches.slice(0, 10 if p.has("private") else 5):
			_text("%s contro %s, %s" % [m.result.capitalize(), m.foe_name, AccountScreen._day(m.at)])


## Cio' che vede solo il proprietario. Arriva solo all'amministratore.
func _private(d: Dictionary) -> void:
	_head("Solo per il giocatore e per te")
	_text("Email: " + d.email)
	if d.has("tokens"):
		_text("Scalata: %d Token, %d Frammenti, %d carte" % [d.tokens, d.shards, d.cards])
		_text("Mazzi della Scalata: " + ", ".join(d.climb_decks))
	_text("Mazzi: " + (", ".join(d.decks) if not d.decks.is_empty() else "nessuno"))


## La carta preferita e' un testo libero: se e' il nome di una carta vera si vede anche la carta.
func _favorite(text: String) -> void:
	for id in DB.cards():
		if DB.cards()[id].nome.to_lower() == text.strip_edges().to_lower():
			var v := CardView.new(Style.px(CARD_WIDE, CARD_WIDE * 1.3))
			v.small = true
			v.show_face(id)
			v.slides(body.get_parent())
			v.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			v.clicked.connect(func(): Inspector.open(self, id))
			v.set_meta("preferita", id)
			body.add_child(v)
			return


## Stemma, rank e punti.
func _climb(points: int, score := "") -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	body.add_child(row)
	row.add_child(Awards.rank(points, Style.px(120, 140)))
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(col)
	col.add_child(Style.label(P.rank_name(points), int(Style.px(36, 42)), Style.GOLD))
	col.add_child(Style.label("%d punti" % points, int(Style.px(24, 30))))
	if score != "":
		col.add_child(Style.label(score, int(Style.px(20, 26)), Color(1, 1, 1, 0.75)))


## Solo cio' che ha conquistato: le stelle della Storia, e per la Scalata il gradino piu' alto di ogni divisione e le medaglie.
func _shelf(won: Dictionary, climb: Variant) -> void:
	var wide := Style.px(140, 150)
	var flows := {}
	for part in ["story", "ladder"]:
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 14)
		flow.add_theme_constant_override("v_separation", 10)
		flow.set_meta("bacheca", part)   # la cercano le prove
		if part == "ladder" and climb is Dictionary:
			var best := P.rank_index(int(climb.best))
			for d in best / 3 + 1:
				var lit := clampi(best - d * 3 + 1, 1, 3)
				var rank := P.rank_name((d * 3 + lit - 1) * P.RANK_STEP)
				_prize(flow, Awards.explain(Awards.division(d, lit, wide), "%s\nIl gradino più alto raggiunto in questa divisione della Scalata." % rank), rank)
		for k in Awards.part(part):
			if won.has(k):
				_prize(flow, Awards.explain_prize(Awards.mark(k, wide), k), Awards.info(k).name)
		flows[part] = flow
	for part in flows:
		if flows[part].get_child_count() == 0:
			flows[part].free()   # mai entrato nella scena
			continue
		_head("Bacheca: " + AccountScreen.PARTS[part])
		body.add_child(flows[part])
	if flows.values().all(func(x): return not is_instance_valid(x)):
		_head("Bacheca")
		_text("Nessun premio, per ora.", 0.6)


func _prize(flow: Control, mark: Control, text: String) -> void:
	var col := VBoxContainer.new()
	col.custom_minimum_size.x = Style.px(180, 200)
	col.add_theme_constant_override("separation", 0)
	mark.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(mark)
	var l := Style.label(text, int(Style.px(20, 23)), Color(1, 1, 1, 0.8))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(l)
	flow.add_child(col)


func _middle(text: String, px: float, c: Color) -> void:
	var l := Style.label(text, int(px), c)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	face.add_child(l)


func _head(text: String) -> void:
	body.add_child(Style.label(text, int(Style.px(28, 32)), Style.CYAN))


func _text(text: String, strong := 0.95) -> void:
	var l := Style.label(text, int(Style.px(25, 29)), Color(1, 1, 1, strong))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(l)
