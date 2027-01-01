## La Scalata (classificata): rank, mazzi, bustine, negozio e classifica. I conti li fa account/ladder.py: qui si mostra
## lo stato ricevuto (main.climb) e si chiede. L'Officina e' ui/ladder_forge.gd, l'editor ui/ladder_deck.gd (li apre ui/main.gd),
## la scelta dei ban prima di un duello ui/ladder_prep.gd.
extends Control

const DB := preload("res://core/card_db.gd")
const P := preload("res://net/protocol.gd")
const Style := preload("res://ui/style.gd")
const Audio := preload("res://ui/audio.gd")
const Awards := preload("res://ui/awards.gd")
const CardView := preload("res://ui/card_view.gd")
const Inspector := preload("res://ui/inspector.gd")
const Fx := preload("res://ui/fx.gd")
const Forge := preload("res://ui/ladder_forge.gd")
const BY_RARITY := {"Comune": Color("c9d3ee"), "Non Comune": Style.CYAN, "Rara": Style.GOLD, "Segreta": Style.PINK}
const TABS := [["home", "Gioca"], ["decks", "Mazzi"], ["shop", "Bustine e negozio"], ["forge", "Officina"], ["top", "Classifica"], ["guide", "Guida"]]
const BASE := 10               # Token che restano sempre
const MOST_DECKS := 12
const RULES := "5 passi per vincere, +1 passo ogni 10 turni. Prima di ogni duello ciascuno banna una carta e può ritoccare il mazzo.\n\nChi vince guadagna punti e Token, chi perde ne perde un po'. Si gioca con i Token che si hanno, al massimo 30, e mai con più di 5 di vantaggio. I Token oltre i 10 si possono spendere: ma spendendoli ne hai meno in partita."

var main
var climb: Dictionary          # main.climb
var page := ""
var body := Control.new()
var purse := HBoxContainer.new()
var status := Label.new()
var tabs := {}
var fx := Fx.new()
var busy := false
var seek_from := 0             # quando e' iniziata la ricerca, 0 se non si cerca
var seek_note: Label
var starters := {}             # mazzi fra cui scegliere, la prima volta
var first_numbers := {}        # prezzi e punti, prima di aver cominciato
var shade: ColorRect           # finestra sopra la pagina: ricerca o bustina


## Stato ricevuto dal server: i numeri arrivano con la virgola.
static func clean(r: Dictionary) -> Dictionary:
	var out := r.duplicate()
	for k in ["points", "best", "tokens", "shards", "won", "lost", "drawn", "place", "shop_until"]:
		out[k] = int(r.get(k, 0))
	for k in ["pool", "numbers", "limits"]:
		out[k] = {}
		for id in r.get(k, {}):
			out[k][id] = int(r[k][id])
	return out


static func usable(s: Dictionary, bans: Array = []) -> Dictionary:
	return P.ladder_usable(s.pool, s.limits, bans)


static func deck_problem(s: Dictionary, name_: String) -> String:
	return P.ladder_error(s.decks.get(name_, []), usable(s))


# ---------------------------------------------------------------- schermata

func setup(m, first := "home") -> void:
	main = m
	climb = main.climb
	add_child(Style.bleed(Style.shader_rect("nebula", Style.full())))
	var title := Style.label("Scalata", int(Style.px(64, 64)), Color.WHITE, true)
	title.position = Vector2(50, Style.px(8, 6))
	add_child(title)
	var bar := HBoxContainer.new()
	bar.position = Vector2(Style.px(350, 330), Style.px(24, 16))
	bar.size = Vector2(1520 if not Style.touch() else 1540, Style.px(58, 84))
	bar.add_theme_constant_override("separation", 10)
	add_child(bar)
	for t in TABS:
		tabs[t[0]] = main._button(bar, t[1], func():
			if not busy:
				show_page(t[0]))
	main._button(bar, "Menu", back)
	for b in bar.get_children():
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.size_flags_stretch_ratio = 1.6 if b.text == "Bustine e negozio" else 1.0
		b.add_theme_font_size_override("font_size", int(Style.px(24, 29)))
	purse.position = Vector2(60, Style.px(98, 110))
	purse.size = Vector2(1800, 50)
	purse.add_theme_constant_override("separation", 40)
	add_child(purse)
	body.size = Style.SIZE
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(body)
	status.position = Vector2(60, 1026)
	status.size = Vector2(1800, 44)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.add_theme_color_override("font_color", Style.GOLD)
	status.add_theme_font_size_override("font_size", int(Style.px(24, 30)))
	add_child(status)
	fx.z_index = 300
	add_child(fx)
	main.net.seeking.connect(_on_seeking)
	main.net.failed.connect(_on_failed)
	for t in tabs.values():
		t.disabled = true
	status.text = "Carico la Scalata..." if climb.is_empty() else ""
	var before: int = _games()
	if not climb.is_empty():
		show_page(first)
	# Dopo un duello il risultato puo' arrivare agli account un attimo dopo.
	for i in 6:
		var r: Dictionary = await main.account.ask("ladder")
		if not is_inside_tree():
			return
		if r.has("error"):
			status.text = r.error
			return
		if r.get("started") == false:
			starters = r.starters
			first_numbers = r.get("numbers", {})
			_choose_start(starters)
			return
		_take(r)
		if main.climb_wait == 0 or _games() > before:
			break
		await get_tree().create_timer(0.7).timeout
		if not is_inside_tree():
			return
	var played: bool = main.climb_wait > 0 and _games() > before and before >= 0
	main.climb_wait = 0
	if seek_from == 0 and shade == null:
		show_page(page if page != "" else first)
	if played:
		_show_result()


func _games() -> int:
	return -1 if climb.is_empty() else climb.won + climb.lost + climb.drawn


func _exit_tree() -> void:
	for pair in [[main.net.seeking, _on_seeking], [main.net.failed, _on_failed]]:
		if pair[0].is_connected(pair[1]):
			pair[0].disconnect(pair[1])


func back() -> void:
	if seek_from > 0:
		_stop_seek()
	elif shade != null:
		_close_shade()
	elif page == "guide" and climb.is_empty():
		_choose_start(starters)
	elif page in ["home", "", "start"]:
		main.show_menu()
	else:
		show_page("home")


func _take(r: Dictionary) -> void:
	climb = clean(r)
	main.climb = climb


## Chiede qualcosa al server. Restituisce lo stato nuovo, o {"error"}.
func ask(what: String, data := {}) -> Dictionary:
	if busy:
		return {"error": "Un momento..."}
	busy = true
	var r: Dictionary = await main.account.ask(what, data)
	busy = false
	if not r.has("error") and r.has("pool"):
		_take(r)
		return climb
	return r


func _do(what: String, data := {}) -> Dictionary:
	status.text = ""
	var r := await ask(what, data)
	if is_inside_tree() and r.has("error"):
		status.text = r.error
		Audio.play("ui_error")
		return {}
	return r


func show_page(k: String) -> void:
	if k == "forge":
		main.open_forge()
		return
	page = k
	_clear()
	for t in tabs:
		tabs[t].disabled = false
		tabs[t].add_theme_color_override("font_color", Style.GOLD if t == k else Color(1, 1, 1, 0.8))
	_purse()
	status.text = ""
	{"home": _home, "decks": _decks, "shop": _shop, "top": _top, "guide": _guide}[k].call()


func _clear() -> void:
	for c in body.get_children():
		c.hide()
		c.queue_free()


func _purse() -> void:
	for c in purse.get_children():
		c.hide()
		c.queue_free()
	var spend: int = climb.tokens - BASE
	for t in [["%d Token" % climb.tokens, "(%d da spendere)" % spend if spend > 0 else "(i primi 10 non si spendono)"], ["%d Frammenti" % climb.shards, ""]]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		row.add_child(Style.label(t[0], int(Style.px(30, 36)), Style.GOLD))
		if t[1] != "":
			var l := Style.label(t[1], int(Style.px(22, 28)), Color(1, 1, 1, 0.65))
			l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(l)
		purse.add_child(row)


func _box(r: Rect2, text := "", scrolls := false) -> VBoxContainer:
	var p := PanelContainer.new()
	p.position = r.position
	p.size = r.size
	p.custom_minimum_size = r.size
	var b := Style.box(Style.INK, Color(Style.CYAN, 0.5), 2, 14, 14)
	b.set_content_margin_all(22)
	p.add_theme_stylebox_override("panel", b)
	body.add_child(p)
	var out := VBoxContainer.new()
	out.add_theme_constant_override("separation", int(Style.px(12, 14)))
	p.add_child(out)
	if text != "":
		out.add_child(Style.label(text, int(Style.px(28, 34)), Style.GOLD))
	if scrolls:
		var s := ScrollContainer.new()
		s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		s.size_flags_vertical = Control.SIZE_EXPAND_FILL
		out.add_child(s)
		var inner := VBoxContainer.new()
		inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		inner.add_theme_constant_override("separation", int(Style.px(8, 12)))
		s.add_child(inner)
		return inner
	return out


## Nelle righe un pulsante non deve rubare spazio al testo.
func _narrow(b: Button, wide: float) -> void:
	b.size_flags_horizontal = Control.SIZE_SHRINK_END
	b.custom_minimum_size.x = wide


func _line(col: Control, text: String, px: float, c := Color.WHITE, wrap := false) -> Label:
	var l := Style.label(text, int(px), c)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 200
	col.add_child(l)
	return l


# ---------------------------------------------------------------- il mazzo di partenza

func _choose_start(starters: Dictionary) -> void:
	status.text = ""
	page = "start"
	_clear()
	var l := Style.label("Scegli il mazzo con cui cominciare", int(Style.px(44, 48)), Color.WHITE, true)
	l.size = Vector2(1920, 70)
	l.position = Vector2(0, Style.px(110, 110))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(l)
	var hint := Style.label("Parti da Bronzo I con 10 Token e 30 carte: le 25 del mazzo e altre 5. Le altre le conquisti vincendo.", int(Style.px(25, 30)), Color("dfe8ff"))
	hint.size = Vector2(1920, 40)
	hint.position = Vector2(0, Style.px(180, 200))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(hint)
	var help: Button = main._button(body, "Come funziona la Scalata?", func():
		page = "guide"
		_clear()
		_guide())
	help.position = Vector2(1420, Style.px(112, 108))
	help.size = Vector2(440, Style.px(56, 76))
	help.add_theme_font_size_override("font_size", int(Style.px(24, 30)))
	var i := 0
	for c in ["BLUE", "RED", "GREEN"]:
		var s: Dictionary = starters[c]
		var tint: Color = Style.BY_COLOUR[c]
		var x := 90.0 + i * 590.0
		i += 1
		var col := _box(Rect2(x, 250, 560, 740))
		col.get_parent().add_theme_stylebox_override("panel", _tinted(tint))
		var t := _line(col, s.name, Style.px(38, 42), tint.lightened(0.45))
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var fan := Control.new()
		fan.custom_minimum_size = Vector2(500, 400)
		col.add_child(fan)
		var best: Array = []
		for id in s.deck:
			if not id in best:
				best.append(id)
		best = best.filter(func(id): return DB.cards()[id].colore == c)   # in mostra solo il colore principale
		best.sort_custom(func(a, b): return DB.cards()[a].valore > DB.cards()[b].valore)
		for k in 3:
			var v := CardView.new(230)
			v.show_face(best[2 - k])
			v.holdable = true
			v.inspected.connect(func(): Inspector.zoom(self, best[2 - k], v))
			v.pivot_offset = Vector2(115, 500)
			v.position = Vector2(142, 30)
			v.rotation = deg_to_rad(-14 + k * 14)
			fan.add_child(v)
		_line(col, {"BLUE": "15 Blu, più Rosse e Verdi", "RED": "15 Rosse, più Blu e Verdi", "GREEN": "15 Verdi, più Rosse e Blu"}[c], Style.px(23, 28), Color(1, 1, 1, 0.75)).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		main._button(col, "Guarda le 30 carte", func(): _look_at(s))
		var go: Button = main._golden(main._button(col, "Comincia", func():
			if busy:
				return
			if await Inspector.confirm(self, "Comincio con %s?\nLa scelta non si può cambiare." % s.name, "Comincia", "Annulla"):
				if not (await _do("ladder_start", {"starter": c})).is_empty():
					show_page("home")))
		go.add_theme_font_size_override("font_size", 40)
		go.name = "Inizio" + c


func _tinted(c: Color) -> StyleBoxFlat:
	var b := Style.box(Style.INK, Color(c, 0.8), 3, 14, 18)
	b.set_content_margin_all(22)
	return b


func _look_at(s: Dictionary) -> void:
	_open_shade(0.94)
	var flow := HFlowContainer.new()
	flow.alignment = FlowContainer.ALIGNMENT_CENTER
	flow.add_theme_constant_override("h_separation", 14)
	flow.add_theme_constant_override("v_separation", 14)
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(60, 40)
	scroll.size = Vector2(1800, 900)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.add_child(flow)
	shade.add_child(scroll)
	var many := {}
	for id in s.deck + s.extra:
		many[id] = many.get(id, 0) + 1
	for id in many:
		var v := _card(id, Style.px(190, 240))
		v.slides(scroll)
		v.show_tag("x%d" % many[id])
		flow.add_child(v)
	_shade_button("Chiudi", _close_shade)


func _card(id: String, wide: float) -> CardView:
	var v := CardView.new(wide)
	v.small = wide < 260.0
	v.show_face(id)
	v.holdable = true
	v.mouse_filter = Control.MOUSE_FILTER_PASS
	v.clicked.connect(func(): Inspector.zoom(self, id, v))
	v.inspected.connect(func(): Inspector.zoom(self, id, v))
	return v


# ---------------------------------------------------------------- finestra sopra la pagina

func _open_shade(dark := 0.9) -> void:
	_close_shade()
	shade = ColorRect.new()
	shade.color = Color(0.01, 0.01, 0.05, dark)
	shade.size = Style.SIZE
	Style.cover(shade)
	shade.z_index = 50
	add_child(shade)


func _close_shade() -> void:
	if shade != null:
		shade.hide()
		shade.queue_free()
		shade = null


func _shade_button(text: String, action: Callable) -> Button:
	var b: Button = main._button(shade, text, action)
	b.position = Vector2(760, 966)
	b.size = Vector2(400, Style.px(70, 90))
	b.add_theme_font_size_override("font_size", int(Style.px(30, 36)))
	return b


# ---------------------------------------------------------------- pagina "Gioca"

func _home() -> void:
	var left := _box(Rect2(60, 165, 560, 850))
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	var wide := Style.px(390, 380)
	left.add_child(Awards.rank(climb.points, wide))
	var name_ := Style.label(P.rank_name(climb.points), int(Style.px(64, 68)), Color.WHITE, true)
	name_.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left.add_child(name_)
	var n := P.rank_index(climb.points)
	var last := n == P.DIVISIONS.size() * 3 - 1
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.max_value = P.RANK_STEP
	bar.value = P.RANK_STEP if last else climb.points - n * P.RANK_STEP
	bar.custom_minimum_size.y = 18
	bar.add_theme_stylebox_override("background", Style.box(Color(0.06, 0.06, 0.16), Color(Style.CYAN, 0.4), 1, 9))
	bar.add_theme_stylebox_override("fill", Style.box(Style.GOLD, Color("ffe9b0"), 1, 9))
	left.add_child(bar)
	var up := "%d punti: sei in cima" % climb.points if last else "%d punti, ne mancano %d per %s" % [climb.points, (n + 1) * P.RANK_STEP - climb.points, P.rank_name((n + 1) * P.RANK_STEP)]
	_line(left, up, Style.px(22, 27), Color("dfe8ff")).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_line(left, "%d° in classifica · %d vinte, %d perse%s" % [climb.place, climb.won, climb.lost, ", %d patte" % climb.drawn if climb.drawn > 0 else ""], Style.px(22, 27), Color(1, 1, 1, 0.7)).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var right := _box(Rect2(650, 165, 1210, Style.px(430, 540)))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	right.add_child(row)
	_line(row, "Il tuo mazzo", Style.px(28, 34))
	var pick := OptionButton.new()
	pick.name = "Scelto"
	pick.clip_text = true
	pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pick.custom_minimum_size.y = Style.px(54, 80)
	for d in climb.decks:
		pick.add_item(d)
	pick.select(climb.decks.keys().find(climb.chosen))
	pick.item_selected.connect(func(i):
		if not (await _do("ladder_decks", {"decks": climb.decks, "chosen": climb.decks.keys()[i]})).is_empty():
			show_page("home"))
	row.add_child(pick)
	_narrow(main._button(row, "Modifica", func(): main.edit_ladder(climb.chosen)), Style.px(190, 230))
	var bad := deck_problem(climb, climb.chosen)
	var go: Button = main._golden(main._button(right, "Cerca un avversario", _seek))
	go.name = "Cerca"
	go.custom_minimum_size.y = Style.px(110, 120)
	go.disabled = bad != ""
	_line(right, bad if bad != "" else "Entri con %d Token" % mini(climb.tokens, P.PLAY_TOKENS), Style.px(24, 30), Color("ff9b8a") if bad != "" else Style.GOLD).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_line(right, RULES, Style.px(21, 25), Color("dfe8ff"), true)
	var log_ := _box(Rect2(650, Style.px(615, 725), 1210, Style.px(400, 290)), "Ultimi duelli", true)
	if climb.log.is_empty():
		_line(log_, "Ancora nessuno. Se non c'è un giocatore del tuo livello arriva un avversario controllato dal computer, con il segno BOT.", Style.px(23, 28), Color(1, 1, 1, 0.7), true)
	for g in climb.log:
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", 14)
		log_.add_child(r)
		var res := int(g.result)
		_line(r, {1: "Vinto", 0: "Patta", -1: "Perso"}[res], Style.px(24, 29), {1: Color("7df09a"), 0: Color.WHITE, -1: Color("ff9b8a")}[res]).custom_minimum_size.x = 90
		r.add_child(Awards.rank(int(g.foe_points), Style.px(44, 50)))
		_line(r, str(g.foe), Style.px(24, 29))
		if int(g.bot) == 1:
			r.add_child(Awards.bot(int(Style.px(16, 21))))
		var what := _line(r, "%+d punti   %+d Token" % [int(g.points), int(g.tokens)], Style.px(23, 28), Color(1, 1, 1, 0.75))
		what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		what.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


## Dopo un duello: quanto si e' guadagnato, e l'eventuale rank nuovo.
func _show_result() -> void:
	if climb.log.is_empty():
		return
	var g: Dictionary = climb.log[0]
	var was: int = climb.points - int(g.points)
	var up := P.rank_index(climb.points) - P.rank_index(was)
	_open_shade(0.86)
	var mark := Awards.rank(was if up != 0 else climb.points, 420)
	mark.position = Vector2(750, 170)
	shade.add_child(mark)
	var res := int(g.result)
	for t in [[{1: "Vittoria", 0: "Patta", -1: "Sconfitta"}[res] if up == 0 else ("Sali di rank!" if up > 0 else "Scendi di rank"), 84, 590.0, Style.GOLD if res > 0 else Color.WHITE, true],
			[P.rank_name(climb.points), 50, 700.0, Color.WHITE, false],
			["%+d punti    %+d Token" % [int(g.points), int(g.tokens)], 40, 780.0, Color("dfe8ff"), false]]:
		var l := Style.label(t[0], t[1], t[3], t[4])
		l.size = Vector2(1920, 100)
		l.position = Vector2(0, t[2])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		shade.add_child(l)
	_shade_button("Continua", _close_shade)
	if up == 0:
		return
	var here := shade
	await get_tree().create_timer(0.7).timeout
	if here != shade or not is_instance_valid(mark):
		return
	mark.material.set_shader_parameter("division", P.rank_index(climb.points) / 3)
	mark.material.set_shader_parameter("grade", P.rank_index(climb.points) % 3 + 1)
	mark.pivot_offset = mark.size / 2.0
	mark.create_tween().tween_property(mark, "scale", Vector2.ONE, 0.6).from(Vector2.ONE * 1.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if up > 0:
		Audio.play("marker_good")
		fx.burst(Vector2(960, 380), Style.GOLD, 120, 800.0)
		fx.impact(Vector2(960, 380), Style.GOLD, 900.0)


# ---------------------------------------------------------------- ricerca

func _seek() -> void:
	if busy or seek_from > 0:
		return
	busy = true
	status.text = ""
	_open_shade(0.9)
	seek_from = Time.get_ticks_msec()
	var mark := Awards.rank(climb.points, 360)
	mark.position = Vector2(780, 200)
	shade.add_child(mark)
	seek_note = Style.label("Mi collego...", 46, Color.WHITE)
	seek_note.size = Vector2(1920, 70)
	seek_note.position = Vector2(0, 600)
	seek_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	shade.add_child(seek_note)
	var l := Style.label("Cerco un giocatore del tuo livello. Se non c'è, tra poco arriva un avversario controllato dal computer.", int(Style.px(26, 32)), Color("dfe8ff"))
	l.size = Vector2(1920, 50)
	l.position = Vector2(0, 690)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	shade.add_child(l)
	_shade_button("Annulla", _stop_seek)
	var r: Dictionary = await main.account.ask("ticket")
	busy = false
	if not is_inside_tree() or seek_from == 0:
		return
	if r.has("error"):
		_on_failed(r.error)
		return
	main.net.enter({"t": "ladder", "ticket": r.ticket})


func _on_seeking(_secs: int) -> void:
	seek_from = Time.get_ticks_msec()


func _process(_dt: float) -> void:
	if seek_from > 0 and is_instance_valid(seek_note):
		seek_note.text = "Cerco un avversario... %d s" % ((Time.get_ticks_msec() - seek_from) / 1000)


func _stop_seek() -> void:
	main.net.leave()
	seek_from = 0
	_close_shade()


func _on_failed(text: String) -> void:
	if seek_from > 0:
		_stop_seek()
	status.text = text


# ---------------------------------------------------------------- mazzi

func _decks() -> void:
	var col := _box(Rect2(60, 165, 1800, 740), "I tuoi mazzi", true)
	for d in climb.decks:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		col.add_child(row)
		var on: bool = d == climb.chosen
		var texts := VBoxContainer.new()
		texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		texts.add_theme_constant_override("separation", 0)
		row.add_child(texts)
		_line(texts, d + ("   (in uso)" if on else ""), Style.px(28, 34), Style.GOLD if on else Color.WHITE)
		var bad := deck_problem(climb, d)
		_line(texts, "%d carte%s" % [climb.decks[d].size(), "" if bad == "" else ": " + bad], Style.px(20, 26), Color(1, 1, 1, 0.6) if bad == "" else Color("ff9b8a"))
		for b in [["Usa", func(): await _save_decks(climb.decks, d)], ["Modifica", func(): main.edit_ladder(d)], ["Elimina", func(): await _delete(d)]]:
			var made: Button = main._button(row, b[0], b[1])
			_narrow(made, Style.px(170, 210))
			made.custom_minimum_size.y = Style.px(54, 84)
			made.mouse_filter = Control.MOUSE_FILTER_PASS
			made.disabled = b[0] == "Usa" and on or b[0] == "Elimina" and climb.decks.size() == 1
	var go: Button = main._golden(main._button(body, "Nuovo mazzo", func(): main.edit_ladder("")))
	go.position = Vector2(700, 925)
	go.size = Vector2(520, 90)
	go.add_theme_font_size_override("font_size", 40)
	go.disabled = climb.decks.size() >= MOST_DECKS


func _save_decks(decks: Dictionary, chosen: String) -> void:
	if not (await _do("ladder_decks", {"decks": decks, "chosen": chosen})).is_empty():
		show_page("decks")


func _delete(d: String) -> void:
	if await Inspector.confirm(self, "Elimino il mazzo %s?\nLe carte restano tue." % d, "Elimina", "Annulla"):
		var left: Dictionary = climb.decks.duplicate()
		left.erase(d)
		await _save_decks(left, climb.chosen if climb.chosen != d else left.keys()[0])


# ---------------------------------------------------------------- bustine e negozio

static func kind(id: String) -> String:
	return Forge.kind(id)


func _shop() -> void:
	var n: Dictionary = climb.numbers
	var spend: int = climb.tokens - BASE
	var left := _box(Rect2(60, 165, 520, 850), "Bustina")
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	var hold := Control.new()
	hold.custom_minimum_size = Vector2(Style.px(290, 270), Style.px(425, 395))
	hold.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	left.add_child(hold)
	var pack := CardView.new(hold.custom_minimum_size.x)
	pack.show_back(Style.GOLD)
	pack.outline(Style.GOLD, 4)
	hold.add_child(pack)
	pack.clicked.connect(_open_pack)
	var total := 0
	for r in BY_RARITY:
		total += n["odds " + r]
	_line(left, "5 carte a caso.\n" + "\n".join(BY_RARITY.keys().map(func(r): return "%s %s%%" % [r, String.num(n["odds " + r] * 100.0 / maxi(1, total), 1)])), Style.px(21, 26), Color("dfe8ff")).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var go: Button = main._golden(main._button(left, "Apri: %d Token" % n.pack, _open_pack))
	go.name = "Apri"
	go.add_theme_font_size_override("font_size", 36)
	go.disabled = spend < n.pack
	var right := _box(Rect2(610, 165, 1250, 850), "Negozio di oggi")
	var until := maxi(0, climb.shop_until - int(Time.get_unix_time_from_system()))
	_line(right, "Cambia tra %d ore e %d minuti" % [until / 3600, until / 60 % 60], Style.px(21, 26), Color(1, 1, 1, 0.65))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(scroll)
	var flow := HFlowContainer.new()
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.alignment = FlowContainer.ALIGNMENT_CENTER
	flow.add_theme_constant_override("h_separation", int(Style.px(210, 120)))   # tre per fila
	flow.add_theme_constant_override("v_separation", 18)
	scroll.add_child(flow)
	for id in climb.shop:
		var col := VBoxContainer.new()
		col.mouse_filter = Control.MOUSE_FILTER_PASS
		flow.add_child(col)
		var v := _card(id, Style.px(186, 240))
		v.outline(BY_RARITY[kind(id)], 3)
		v.slides(scroll)
		col.add_child(v)
		var have: int = climb.pool.get(id, 0)
		var most: int = climb.limits.get(id, DB.max_copies(id))
		var l := _line(col, "%s · ne hai %d" % [kind(id), have], Style.px(18, 23), BY_RARITY[kind(id)])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var price: int = n["price " + kind(id)]
		var b: Button = main._button(col, "%d Token" % price if have < most else "Al completo", func(): await _buy(id, price))
		b.custom_minimum_size.y = Style.px(46, 78)
		b.mouse_filter = Control.MOUSE_FILTER_PASS
		b.disabled = have >= most or spend < price


func _buy(id: String, price: int) -> void:
	if await Inspector.confirm(self, "Compro %s per %d Token?\nTi restano %d Token, anche per giocare." % [DB.cards()[id].nome, price, climb.tokens - price], "Compra", "Annulla"):
		if not (await _do("ladder_buy", {"card": id})).is_empty():
			show_page("shop")
			Audio.play("card_place")
			status.text = "Hai comprato %s." % DB.cards()[id].nome


func _open_pack() -> void:
	if busy or shade != null or climb.tokens - BASE < climb.numbers.pack:
		return
	var had: Dictionary = climb.pool.duplicate()
	var r := await _do("ladder_pack")
	if r.is_empty():
		return
	_open_shade(0.9)
	var here := shade
	var top := 0
	for id in r.got:
		top = maxi(top, BY_RARITY.keys().find(kind(id)))
	var light: Color = BY_RARITY.values()[top]
	Audio.play("card_draw")
	fx.impact(Vector2(960, 480), light, 800.0 + top * 200.0)
	fx.burst(Vector2(960, 480), light, 60 + top * 40, 700.0)
	var views: Array = []
	for i in 5:
		var v := CardView.new(330)
		v.show_back(Style.GOLD)
		v.holdable = true
		v.place(Vector2(960, 480), 0.6)
		shade.add_child(v)
		v.go(Vector2(226 + i * 367, 480), 1.0, 0.4)
		for s in [v.clicked, v.inspected]:
			s.connect(func():
				if v.face:
					Inspector.zoom(self, r.got[i], v))
		views.append(v)
	await get_tree().create_timer(0.5).timeout
	for i in 5:
		if here != shade:
			return
		var id: String = r.got[i]
		var c: Color = BY_RARITY[kind(id)]
		views[i].flip_to(id, 0.35)
		Audio.play("card_place")
		await get_tree().create_timer(0.3).timeout
		if here != shade:
			return
		views[i].outline(c, 4)
		if kind(id) in ["Rara", "Segreta"]:
			fx.burst(Vector2(226 + i * 367, 480), c, 90, 600.0)
			fx.impact(Vector2(226 + i * 367, 480), c, 600.0)
		var l := Style.label(kind(id) + ("" if had.get(id, 0) > 0 else "  ·  NUOVA"), 28, c)
		l.size = Vector2(360, 40)
		l.position = Vector2(46 + i * 367, 750)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		shade.add_child(l)
		had[id] = had.get(id, 0) + 1
	_shade_button("Continua", func():
		_close_shade()
		show_page("shop"))


# ---------------------------------------------------------------- guida

## I rank, tutti completi, e le regole. I numeri sono quelli del server: l'amministratore li puo' cambiare.
func _guide() -> void:
	var n: Dictionary = first_numbers if climb.is_empty() else climb.numbers
	var col := _box(Rect2(60, 165, 1800, 850), "I rank della Scalata", true)
	var row := HBoxContainer.new()
	row.name = "Rank"
	col.add_child(row)
	var here := -1 if climb.is_empty() else P.rank_index(climb.points) / 3
	for d in P.DIVISIONS.size():
		var from := d * 3 * P.RANK_STEP
		var one := VBoxContainer.new()
		one.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		one.add_theme_constant_override("separation", 0)
		row.add_child(one)
		one.add_child(Awards.division(d, 3, Style.px(270, 290)))
		for t in [[P.DIVISIONS[d], Style.px(34, 40), Color.WHITE], ["da %d a %d punti" % [from, from + 3 * P.RANK_STEP - 1] if d < P.DIVISIONS.size() - 1 else "da %d punti in su" % from, Style.px(21, 26), Color("dfe8ff")],
				["Sei qui: %s" % P.rank_name(climb.points) if d == here else "", Style.px(22, 27), Style.GOLD]]:
			_line(one, t[0], t[1], t[2]).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_line(col, "Ogni divisione ha tre gradini, I, II e III: sono le gemme sotto lo stemma. Se ne accende una ogni %d punti, e dopo la terza si passa alla divisione successiva." % P.RANK_STEP, Style.px(24, 30), Color("dfe8ff"), true).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var both := HBoxContainer.new()
	both.add_theme_constant_override("separation", 50)
	col.add_child(both)
	var sides: Array = []
	for i in 2:
		var side := VBoxContainer.new()
		side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		side.add_theme_constant_override("separation", int(Style.px(6, 10)))
		both.add_child(side)
		sides.append(side)
	var num := func(k: String, usual: int) -> int: return int(n.get(k, usual))
	var texts := [
		["Come si comincia", "Scegli uno dei tre mazzi di partenza: parti da Bronzo I con %d Token e 30 carte. Nella Scalata si gioca solo con le carte che possiedi qui, non con quelle degli altri modi di gioco." % BASE],
		["Un duello", "5 passi per vincere, +1 passo ogni 10 turni. Il gioco cerca un giocatore del tuo livello; se non c'è arriva un avversario controllato dal computer, con il segno BOT. Più sali e più i bot sono bravi."],
		["Card Ban Phase", "Prima di ogni duello ciascuno sceglie di nascosto una carta da bannare, fra le più forti. I due ban valgono per entrambi. Poi hai un minuto per ritoccare il mazzo: quello salvato non cambia."],
		["Punti", "Una vittoria dà circa %d punti, una sconfitta ne toglie circa %d a Bronzo e un po' di più a ogni divisione. Battere chi sta più in alto vale di più, perdere contro di lui costa meno. Si può scendere di rank, ma gli stemmi raggiunti restano nella Bacheca del profilo." % [num.call("win_points", 25), num.call("lose_points", 10)]],
		["Token", "Una vittoria ne dà %d, una sconfitta ne toglie %d. I primi %d sono tuoi per sempre. In duello usi quelli che hai, al massimo %d e con non più di 5 di vantaggio sull'avversario." % [num.call("win_tokens", 4), num.call("lose_tokens", 2), BASE, P.PLAY_TOKENS]],
		["Spendere o tenere?", "I Token oltre i %d si possono spendere, ma poi ne hai meno in partita: carte migliori oppure più Token, la scelta è tua." % BASE],
		["Carte nuove", "Una bustina costa %d Token e ha 5 carte a caso. Nel negozio trovi ogni giorno carte diverse, uguali per tutti. Nell'Officina sbricioli quelle che non usi e con i Frammenti crei quelle che ti mancano." % num.call("pack", 6)],
		["Carte limitate", "Per tenere equilibrato il gioco alcune carte possono essere bannate dalla Scalata o permesse in meno copie. Se ne hai una nel mazzo, il gioco te lo dice."],
	]
	for i in texts.size():
		var side: Control = sides[0 if i < 4 else 1]
		_line(side, texts[i][0], Style.px(28, 34), Style.GOLD)
		_line(side, texts[i][1], Style.px(23, 29), Color("dfe8ff"), true)


# ---------------------------------------------------------------- classifica

func _top() -> void:
	var col := _box(Rect2(60, 165, 1800, 850), "Classifica", true)
	var r := await ask("ladder_top")
	if page != "top" or not is_inside_tree() or not is_instance_valid(col):
		return
	if r.has("error"):
		status.text = r.error
		return
	var i := 0
	for x in r.top:
		i += 1
		var me: bool = x.username == main.account.me.get("username")
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 18)
		col.add_child(row)
		var c := Style.GOLD if me or i <= 3 else Color.WHITE
		_line(row, "%d°" % i, Style.px(28, 34), c).custom_minimum_size.x = 70
		row.add_child(Awards.rank(int(x.points), Style.px(64, 76)))
		_line(row, P.rank_name(int(x.points)), Style.px(23, 28), Color("dfe8ff")).custom_minimum_size.x = Style.px(150, 180)
		row.add_child(Awards.face(P.clean_look(x), str(x.name), Style.px(52, 64)))
		var n := _line(row, str(x.name), Style.px(28, 34), c)
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		n.clip_text = true
		for t in [["%d punti" % int(x.points), 170], ["%d Token" % int(x.tokens), 160], ["%d vinte · %d perse" % [int(x.won), int(x.lost)], 270]]:
			var l := _line(row, t[0], Style.px(23, 28), Color("dfe8ff"))
			l.custom_minimum_size.x = t[1] * Style.px(1.0, 1.2)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
