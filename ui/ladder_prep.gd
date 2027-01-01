## Prima di un duello della Scalata: si sceglie la carta da bannare, si vedono i ban, si ritocca il mazzo.
## Il tempo lo tiene il server (net/server.gd): se scade decide lui e il duello parte lo stesso.
extends Control

const DB := preload("res://core/card_db.gd")
const P := preload("res://net/protocol.gd")
const Style := preload("res://ui/style.gd")
const Audio := preload("res://ui/audio.gd")
const Awards := preload("res://ui/awards.gd")
const PlayerCard := preload("res://ui/player_card.gd")
const CardView := preload("res://ui/card_view.gd")
const Inspector := preload("res://ui/inspector.gd")
const DeckEditor := preload("res://ui/ladder_deck.gd")
const RED := Color("ff7b6b")
const SHOW_S := 2.6            # quanto restano in vista i due ban

var main
var net
var views := {}
var picked := ""
var sent := false
var clock: Label
var note: Label
var go: Button
var skip: Button
var editor: DeckEditor = null
var layer := Control.new()     # la pagina dei ban
var leaving := false


func setup(m) -> void:
	main = m
	net = m.net
	var sky: ColorRect = Style.bleed(Style.shader_rect("nebula", Style.full()))
	if not main.climb.is_empty():
		Awards.sky(sky.material, main.climb.points)
	add_child(sky)
	add_child(layer)
	net.preparing.connect(_on_phase)
	net.refused.connect(_on_refused)
	net.got.connect(_on_got)
	net.line.connect(_on_line)
	_on_phase()


func _exit_tree() -> void:
	for pair in [[net.preparing, _on_phase], [net.refused, _on_refused], [net.got, _on_got], [net.line, _on_line]]:
		if pair[0].is_connected(pair[1]):
			pair[0].disconnect(pair[1])


func _on_phase() -> void:
	if net.prep.get("t") == "ban" and views.is_empty():
		_ban_page()
	elif net.prep.get("t") == "bans" and editor == null:
		_edit_page()


func _on_line(text: String) -> void:
	if is_instance_valid(note) and note.is_inside_tree():
		note.text = text
	elif editor != null and text != "":
		editor._say(text, true)


## L'avversario e' uscito, o il collegamento e' caduto.
func _on_got() -> void:
	if net.gone.is_empty() or leaving:
		return
	leaving = true
	await Inspector.confirm(self, net.gone.text + ("\nVinci tu." if net.gone.win else ""), "Continua", "Chiudi")
	main.climb_wait = 1
	main.show_ladder()


func _process(_dt: float) -> void:
	if clock != null and not net.prep.is_empty():
		var left := maxi(0, ceili((net.prep.ends - Time.get_ticks_msec()) / 1000.0))
		clock.text = "%d s" % left
		clock.add_theme_color_override("font_color", RED if left <= 10 else Style.GOLD)


## Tasto Indietro e pulsante "Abbandona".
func back() -> void:
	if editor != null and editor.back():
		return
	if leaving:
		return
	if await Inspector.confirm(self, "Se esci adesso il duello conta come una sconfitta.\nAbbandono?", "Abbandona", "Resta") and not leaving and is_inside_tree():
		leaving = true
		net.leave()
		main.climb_wait = 1
		main.show_ladder()


# ---------------------------------------------------------------- ban

func _ban_page() -> void:
	var foe: Dictionary = net.prep.rival
	var side := VBoxContainer.new()
	side.position = Vector2(60, 50)
	side.custom_minimum_size = Vector2(380, 0)
	side.add_theme_constant_override("separation", 12)
	layer.add_child(side)
	_center(side, "Il tuo avversario", Style.px(26, 32), Style.GOLD)
	side.add_child(Awards.portrait(foe.look.get("avatar", ""), foe.name, Style.px(200, 190)))
	PlayerCard.link(side.get_child(-1), self, P.clean_look(foe.look), foe.name, foe.points, foe.bot)
	_center(side, foe.name, Style.px(38, 44), Color.WHITE)
	if foe.bot:
		side.add_child(Awards.bot(int(Style.px(20, 26))))
	var marks := HBoxContainer.new()
	marks.alignment = BoxContainer.ALIGNMENT_CENTER
	marks.add_child(Awards.explain(Awards.rank(foe.points, Style.px(190, 180)), "%s\nIl suo rank nella Scalata." % P.rank_name(foe.points)))
	var chosen := Awards.chosen(P.clean_look(foe.look), Style.px(130, 125), false)
	if chosen != null:
		marks.add_child(chosen)
	side.add_child(marks)
	_center(side, P.rank_name(foe.points), Style.px(28, 34), Color("dfe8ff"))
	_center(side, "Token: tu %d, %s %d" % [foe.tokens[0], foe.name, foe.tokens[1]], Style.px(22, 28), Color("dfe8ff"))
	var title := Style.label("Banna una carta", int(Style.px(64, 62)), Color.WHITE, true)
	title.position = Vector2(480, 26)
	layer.add_child(title)
	clock = Style.label("", 56, Style.GOLD)
	clock.position = Vector2(1660, 40)
	clock.size = Vector2(200, 70)
	clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	layer.add_child(clock)
	note = Style.label("In questo duello non la potrà giocare nessuno dei due. Anche l'avversario ne sta scegliendo una.", int(Style.px(24, 28)), Color("dfe8ff"))
	note.position = Vector2(484, Style.px(112, 108))
	layer.add_child(note)
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(480, 165)
	scroll.size = Vector2(1400, 760)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	layer.add_child(scroll)
	var flow := HFlowContainer.new()
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.add_theme_constant_override("h_separation", 12)
	flow.add_theme_constant_override("v_separation", 12)
	scroll.add_child(flow)
	for id in net.prep.list:
		if not DB.cards().has(id):
			continue
		var v := CardView.new(Style.px(158, 210))
		v.small = true
		v.show_face(id)
		v.holdable = true
		v.mouse_filter = Control.MOUSE_FILTER_PASS
		v.slides(scroll)
		v.clicked.connect(_pick.bind(id))
		v.inspected.connect(func(): Inspector.zoom(self, id, v))
		flow.add_child(v)
		views[id] = v
	go = main._golden(main._button(layer, "Scegli una carta", func(): _send(picked)))
	go.position = Vector2(480, 950)
	go.size = Vector2(900, 92)
	go.clip_text = true
	go.add_theme_font_size_override("font_size", 38)
	go.disabled = true
	skip = main._button(layer, "Non bannare niente", func(): _send(""))
	skip.position = Vector2(1400, 950)
	skip.size = Vector2(460, 92)
	var out: Button = main._button(layer, "Abbandona", back)
	out.position = Vector2(60, 950)
	out.size = Vector2(380, 92)


func _center(col: Control, text: String, px: float, c: Color) -> void:
	var l := Style.label(text, int(px), c)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(l)


func _pick(id: String) -> void:
	if sent:
		return
	Audio.play("ui_click")
	if picked != "":
		views[picked].outline(Color.TRANSPARENT)
	picked = id
	views[id].outline(RED, 6)
	go.disabled = false
	go.text = "Banna " + DB.cards()[id].nome


func _send(id: String) -> void:
	if sent:
		return
	sent = true
	go.disabled = true
	skip.disabled = true
	note.text = "Aspetto la scelta di %s..." % net.prep.rival.name
	for k in views:
		views[k].set_look(0.0 if k == id else 0.8, 1.0 if k == id else 0.45)
	net.ban(id)


# ---------------------------------------------------------------- i due ban, poi il mazzo

func _edit_page() -> void:
	var p: Dictionary = net.prep
	clock = null
	layer.hide()
	layer.queue_free()
	layer = Control.new()
	add_child(layer)
	var title := Style.label("Carte bannate in questo duello", 64, Color.WHITE, true)
	title.size = Vector2(1920, 90)
	title.position = Vector2(0, 90)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layer.add_child(title)
	Audio.play("card_destroyed", "card_place")
	for i in 2:
		var id: String = p.mine if i == 0 else p.foe
		var x := 600.0 + i * 720.0
		var l := Style.label("Il tuo ban" if i == 0 else "Il ban di %s" % p.rival.name, 36, Style.GOLD)
		l.size = Vector2(700, 50)
		l.position = Vector2(x - 350, 220)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		layer.add_child(l)
		if id == "" or not DB.cards().has(id):
			var none := Style.label("Nessuna carta", 40, Color(1, 1, 1, 0.6))
			none.size = Vector2(700, 60)
			none.position = Vector2(x - 350, 540)
			none.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			layer.add_child(none)
			continue
		var v := CardView.new(400)
		v.show_face(id)
		v.outline(RED, 6)
		v.place(Vector2(x, 590), 1.5)
		v.go(Vector2(x, 590), 1.0, 0.35)
		layer.add_child(v)
	var loans: Array = p.get("loans", []).filter(func(id): return DB.cards().has(id))
	editor = DeckEditor.new()
	editor.loans = loans
	editor.prep = true
	editor.ends = p.ends
	for id in [p.mine, p.foe]:
		if id != "" and not id in editor.bans:
			editor.bans.append(id)
	for id in p.pool:
		editor.pool[id] = int(p.pool[id])
	editor.usable = P.ladder_usable(editor.pool, p.limits, editor.bans)
	editor.first_deck = p.deck
	var was: Array = net.brought.duplicate()
	for id in p.deck:
		if id in was:
			was.erase(id)
		elif not id in editor.subs:
			editor.subs.append(id)
	await get_tree().create_timer(SHOW_S).timeout
	if not is_inside_tree() or leaving:
		editor.free()   # non e' mai entrato nella scena
		editor = null
		return
	editor.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	editor.closed.connect(func(_n): back())
	editor.done.connect(func(_n, cards): net.ready_with(cards))
	add_child(editor)
	editor.material = null
	editor.color = Color.TRANSPARENT
	layer.hide()
	if loans.is_empty():
		editor._say("Ultimi ritocchi, poi premi Pronto. Il mazzo salvato non cambia." if editor.subs.is_empty() else "Le carte con \"SUB\" hanno preso il posto di quelle bannate. Ritocca il mazzo, poi premi Pronto.")
	else:
		_loan_page(loans)


## Dopo i ban non ci sono piu' abbastanza carte: si dice quali arrivano in prestito. Il tempo intanto scorre.
func _loan_page(loans: Array) -> void:
	var cover := ColorRect.new()
	cover.name = "Prestiti"
	cover.color = Color(0.01, 0.01, 0.05, 0.94)
	cover.size = Style.SIZE
	Style.cover(cover)
	cover.z_index = 60
	add_child(cover)
	clock = Style.label("", 56, Style.GOLD)
	clock.position = Vector2(1660, 40)
	clock.size = Vector2(200, 70)
	clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	cover.add_child(clock)
	var title := Style.fancy("Attenzione", int(Style.px(72, 74)))
	title.size = Vector2(1920, 90)
	title.position = Vector2(0, 50)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cover.add_child(title)
	var l := Style.label("Dopo i ban non hai abbastanza carte per giocare. %s" % (
		"Aggiungiamo al tuo mazzo questa carta casuale.\nVale solo per questo duello: non entra nella tua collezione." if loans.size() == 1 else "Aggiungiamo al tuo mazzo queste carte casuali.\nValgono solo per questo duello: non entrano nella tua collezione."), int(Style.px(30, 34)), Color("dfe8ff"))
	l.size = Vector2(1720, 110)
	l.position = Vector2(100, 160)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cover.add_child(l)
	var many := {}
	for id in loans:
		many[id] = many.get(id, 0) + 1
	var wide := minf(380.0, 1720.0 / many.size() - 24.0)
	var i := 0
	for id in many:
		var v := CardView.new(wide)
		v.show_face(id)
		v.holdable = true
		v.outline(Style.PINK, 5)
		if many[id] > 1:
			v.show_tag("x%d" % many[id])
		v.place(Vector2(960 + (i - (many.size() - 1) / 2.0) * (wide + 24.0), 610), 1.0)
		for s in [v.clicked, v.inspected]:
			s.connect(func(): Inspector.zoom(self, id, v))
		cover.add_child(v)
		i += 1
	var ok: Button = main._golden(main._button(cover, "Ho capito", func():
		clock = null
		cover.hide()
		cover.queue_free()
		editor._say("In prestito per questo duello: %s. Poi premi Pronto." % ", ".join(loans.map(func(id): return DB.cards()[id].nome)))))
	ok.position = Vector2(760, 940)
	ok.size = Vector2(400, 92)
	ok.add_theme_font_size_override("font_size", 38)


func _on_refused(text: String) -> void:
	if editor != null and editor.is_inside_tree():
		editor.save_btn.text = "Pronto"
		editor._refresh()
		editor._say(text, true)
