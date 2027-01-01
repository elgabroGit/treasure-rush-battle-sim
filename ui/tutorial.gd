## Partita guidata. Sta tra il motore e il tavolo: fa da avversario con mosse gia' scritte, risponde al posto dello
## schermo per le domande del motore (chiedendo al giocatore solo la mossa della lezione) e mostra i fumetti.
## Le carte arrivano sempre nello stesso ordine. Dal turno 6 si gioca davvero, contro l'IA facile.
extends Control

signal next
signal learned                   # lezioni finite: da qui si gioca da soli

const Style := preload("res://ui/style.gd")
const Audio := preload("res://ui/audio.gd")
const AI := preload("res://core/ai_agent.gd")
const Inspector := preload("res://ui/inspector.gd")
const FREE_FROM := 6
const RULES := {"goal": 5}
## I mazzi, nell'ordine in cui si pescano.
const MINE := ["22_RED", "12_BLUE", "14_BLUE", "27_RED", "33_GREEN", "26_GREEN", "25_RED", "21_BLUE", "12_RED", "05_GREEN",
	"13_BLUE", "08_RED", "25_GREEN", "11_BLUE", "23_RED", "12_GREEN", "29_BLUE", "22_BLUE", "34_GREEN", "31_BLUE"]
const FOE := ["24_RED", "14_RED", "24_BLUE", "08_RED", "13_GREEN", "05_GREEN", "31_GREEN", "11_BLUE", "31_BLUE", "09_RED",
	"26_GREEN", "32_GREEN", "27_RED", "08_BLUE", "22_GREEN", "11_GREEN", "12_GREEN", "19_GREEN", "01_BLUE", "24_RED"]
## Mosse dell'avversario turno per turno: [carta, slot]. "VOID" e' una Carta Vuoto qualsiasi.
const FOE_PLAYS := {1: [["24_RED", 1]], 2: [["14_RED", 2]], 3: [["VOID", 1]],
	4: [["24_BLUE", 1], ["08_RED", 0], ["VOID", 2]], 5: [["13_GREEN", 0], ["VOID", 2]]}
const FOE_VOIDS := {1: 1, 2: 1, 3: 1, 4: 0, 5: 0}
## Mossa richiesta al giocatore, turno per turno: poi, se resta spazio, "Fine posizionamento".
const MY_PLAY := {1: ["22_RED", 1], 2: ["VOID", 2], 3: ["12_BLUE", 2], 4: ["14_BLUE", 0], 5: ["25_RED", 1]}

var s                            # ui/duel_screen.gd
var foe := AI.new(true)
var played := 0                  # mosse gia' fatte dall'avversario in questo turno
var mode := ""                   # "" nascosto, "tell" si legge e si va avanti, "act" si aspetta la mossa
var aim := Callable()            # che cosa indica il fumetto adesso
var open := Callable()           # dove si puo' cliccare durante "act"
var since := 0
var time := 0.0
var spot := Rect2()
var balloon := PanelContainer.new()
var words := RichTextLabel.new()
var go := Button.new()
var skip := Button.new()
var ring := Style.box(Color.TRANSPARENT, Style.GOLD, 4, 16)   # senza ombra: velerebbe cio' che sta dentro


func _init() -> void:
	z_index = 150
	size = Vector2(1920, 1080)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var box := Style.box(Color(0.05, 0.05, 0.15, 0.97), Style.GOLD, 3, 18, 14)
	box.set_content_margin_all(Style.px(20, 24))
	balloon.add_theme_stylebox_override("panel", box)
	balloon.mouse_filter = Control.MOUSE_FILTER_PASS
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_PASS
	col.add_theme_constant_override("separation", 12)
	words.bbcode_enabled = true
	words.fit_content = true
	words.scroll_active = false
	words.mouse_filter = Control.MOUSE_FILTER_PASS
	words.custom_minimum_size.x = Style.px(440, 600)
	for n in ["normal_font_size", "bold_font_size"]:
		words.add_theme_font_size_override(n, int(Style.px(22, 32)))
	col.add_child(words)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	skip.text = "Esci dal tutorial"
	skip.flat = true
	skip.add_theme_font_size_override("font_size", int(Style.px(17, 26)))
	skip.add_theme_color_override("font_color", Color(1, 1, 1, 0.6))
	skip.pressed.connect(func():
		Audio.play("ui_click")
		s._give_up())
	row.add_child(skip)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(gap)
	go.text = "Avanti"
	go.custom_minimum_size = Vector2(Style.px(130, 200), Style.px(44, 76))
	go.pressed.connect(_advance)
	row.add_child(go)
	col.add_child(row)
	balloon.add_child(col)
	add_child(balloon)
	hide()


func begin(screen) -> void:
	s = screen
	s.add_child(self)
	foe.delay = func(): await s._wait(0.45)
	var d = s.duel
	for p in 2:
		var deck: Array = d.sides[p].deck
		var sorted: Array = []
		for id in (MINE if p == 0 else FOE):
			for c in deck:
				if c.id == id and not c in sorted:
					sorted.append(c)
					break
		sorted.reverse()   # il motore pesca dal fondo
		d.sides[p].deck = sorted
	d.agents = [self, self]
	d.watcher = self


# ---------------------------------------------------------------- domande del motore

func choose_voids(d, p: int, most: int, need: int) -> int:
	if p == 1:
		played = 0
		return FOE_VOIDS[d.turn] if d.turn < FREE_FROM else foe.choose_voids(d, p, most, need)
	match d.turn:
		1:
			return 0
		2:
			await _tell("A ogni turno torni ad avere [b]6 carte[/b]. Puoi pescare dal mazzo, oppure prendere una [color=#b79bff][b]Carta Vuoto[/b][/color]: è uno [b]scudo gratuito[/b]. Ne hai solo 5 per tutta la partita.", func(): return _pile(s.lay.deck[0] + Vector2(Style.px(112, 132), 0)))
			_options("Prendi una [b]Carta Vuoto[/b]: tra un attimo ti servirà.", [1])
		3:
			_options("Questa volta pesca [b]dal mazzo[/b]: 0 Carte Vuoto.", [0])
		4:
			await _tell("Da adesso scegli tu che cosa pescare.", _hand)
	var n: int = await s.choose_voids(d, p, most, need)
	_hush()
	return n


func choose_play(d, p: int) -> Variant:
	if p == 1:
		return await _foe_play(d)
	if d.turn >= FREE_FROM:
		if d.turn == FREE_FROM:
			await _last_lesson(d)
		return await s.choose_play(d, p)
	var card: String = MY_PLAY[d.turn][0]
	var slot: int = MY_PLAY[d.turn][1]
	if d.sides[0].slots[slot] != null:   # la mossa della lezione e' fatta
		if d.turn == 1:
			await _tell(_confirm_text(), _options_btn)
		_finish_turn("Per questo turno basta così: premi [b]Fine posizionamento[/b]." if d.turn != 3 else
				"Tieni da parte i 6 Token che ti restano: ti servono nel prossimo turno. Premi [b]Fine posizionamento[/b].")
		if d.turn == 2:
			words.text = "Se in un turno [b]non spendi Token[/b], in quello dopo recuperi tutti quelli spesi. Premi [b]Fine posizionamento[/b]."
		var end: Variant = await s.choose_play(d, p)
		while end != null and not d.over():
			end = await s.choose_play(d, p)
		_hush()
		return null
	await _before_play(d.turn)
	var c = d.sides[0].hand.filter(func(x): return x.id == card or (card == "VOID" and x.is_void))[0]
	_play(_play_text(d.turn), c, slot)
	while true:
		var play: Variant = await s.choose_play(d, p)
		if d.over() or (play != null and play.card == c and play.slot == slot):
			_hush()
			return play
	return null


func choose(d, p: int, req: Dictionary) -> int:
	if p == 1:
		return foe.choose(d, p, req)
	if d.turn == 5 and req.card.id == "25_RED":
		_options("Questa carta ha un [b]effetto[/b]: ogni Token in più le dà +4 Valore, ma quel Token [b]lo perdi per tutta la partita[/b]. L'Eroe, Blu contro il tuo Rosso, vale 7: con 0 sarebbe parità e sparirebbero tutte e due. Spendine [b]almeno 1[/b]: qui uno basta.", range(1, req.options.size()))
	var k: int = await s.choose(d, p, req)
	_hush()
	return k


func arrange(d, p: int, req: Dictionary) -> int:
	return await s.arrange(d, p, req) if p == 0 else foe.arrange(d, p, req)


func _foe_play(d) -> Variant:
	if d.turn >= FREE_FROM:
		return await foe.choose_play(d, 1)
	await s._wait(0.45)
	var plan: Array = FOE_PLAYS[d.turn]
	if played >= plan.size():
		return null
	var want: Array = plan[played]
	played += 1
	for c in d.sides[1].hand:
		if c.id == want[0] or (want[0] == "VOID" and c.is_void):
			return {"card": c, "slot": want[1]}
	return null


# ---------------------------------------------------------------- le lezioni

func _before_play(turn: int) -> void:
	match turn:
		1:
			await _tell("[b]Benvenuto in Treasure Rush![/b]\nVinci se porti la [color=#ffc64d][b]sfera dorata[/b][/color] fino a [color=#29d9ff][b]VINCI TU[/b][/color]. L'avversario la tira dalla sua parte, come nel tiro alla fune. In questa partita servono 5 passi.", _track)
			await _tell("Queste sono le [b]tue carte[/b]. L'avversario non le vede.", _hand)
			var c = s.duel.sides[0].hand[0]
			await _tell("In alto a destra c'è il [color=#ff6b8a][b]costo[/b][/color]: Flame l'Ornitorinco costa [b]3 Token[/b].", func(): return _corner(c, 0.86, 0.12))
			await _tell("In basso a destra c'è il [color=#ffc64d][b]Valore[/b][/color], cioè la sua forza: [b]6[/b]." + ("\nPer leggere bene una carta, tienila premuta." if Style.touch() else ""), func(): return _corner(c, 0.86, 0.89))
			await _tell("Questi sono i tuoi [b]Token[/b]. Ne hai 10 e ogni carta si paga subito.", _tokens)
		3:
			await _tell("Hob Goblin è rimasto in campo, e 8 è tanto. Però è [color=#ff5a2e][b]Rosso[/b][/color].\n[color=#2fa8ff][b]Blu[/b][/color] batte [color=#ff5a2e][b]Rosso[/b][/color], [color=#ff5a2e][b]Rosso[/b][/color] batte [color=#3be05a][b]Verde[/b][/color], [color=#3be05a][b]Verde[/b][/color] batte [color=#2fa8ff][b]Blu[/b][/color].", func(): return _slot(1, 2))
			await _tell("Chi ha il colore giusto [b]aggiunge il proprio costo al Valore[/b]. Il tuo Corsaro Sbronzo è Blu: 5 + 4 fa [b]9[/b]!", func(): return _view(_mine("12_BLUE")))
			await _tell("Ci sono anche tre colori speciali. Il [color=#fff3c4][b]Bianco[/b][/color] ha vantaggio su tutti. Il [color=#c044ff][b]Viola[/b][/color] resta fuori dal giro: niente vantaggi, né a favore né contro. Con un [color=#a5a2b8][b]Nero[/b][/color] in campo i vantaggi spariscono per tutti.", func(): return _view(_mine("12_BLUE")))
		4:
			await _tell("Hai [b]6 Token[/b]. Se arrivi a [b]zero esatto[/b], nel prossimo turno li recuperi tutti.", _tokens)
		5:
			await _tell("L'Eroe avversario è ancora al centro. Contro di lui serve qualcosa di speciale. Molte carte hanno un [b]effetto[/b], scritto in basso.", func(): return _slot(1, 1))


## "Clicca e conferma" piace a qualcuno e ad altri no: si dice subito che si puo' cambiare.
func _confirm_text() -> String:
	var where := "nelle [b]Opzioni[/b]%s, anche a partita in corso" % (", dentro Menu" if Style.touch() else "")
	if s.Settings.confirm:
		return "Hai visto il tasto [b]Conferma[/b]? Serve a ripensarci: finché non lo premi puoi annullare la mossa. Se preferisci giocare con un clic solo, spegni [b]\"Clicca e conferma\"[/b] %s." % where
	return "La carta è andata giù subito. Se vuoi poterci ripensare prima di ogni mossa, accendi [b]\"Clicca e conferma\"[/b] %s." % where


func _play_text(turn: int) -> String:
	var how := "Scegli la carta, poi lo slot%s. Puoi anche trascinarla." % (", poi [b]Conferma[/b]" if s.Settings.confirm else "")
	match turn:
		1:
			return "Gioca [b]Flame l'Ornitorinco[/b] nello slot al centro. " + how
		2:
			return "Copri quello slot con la tua [color=#b79bff][b]Carta Vuoto[/b][/color]. " + how
		3:
			return "Gioca [b]Corsaro Sbronzo[/b] davanti a Hob Goblin."
		4:
			return "[b]Re di Atelassyan[/b] costa proprio 6: giocalo nello slot a sinistra."
	return "Gioca [b]Il Macellaio[/b] davanti a L'Eroe."


## Dopo che lo schermo ha mostrato l'evento, il commento.
func on_event(type: String, e: Dictionary) -> void:
	await s.on_event(type, e)
	if s.duel.over() or s.duel.turn >= FREE_FROM:
		return
	match [s.duel.turn, type]:
		[1, "reveal"]:
			await _tell("Le carte si girano e si scontrano quelle [b]una di fronte all'altra[/b]. Vince il Valore più alto: 6 contro 3, è tuo!", _column.bind(1))
		[1, "cleanup"]:
			await _tell("La sfera ha fatto [b]un passo verso di te[/b]. Chi perde va negli scarti, chi vince [b]resta in campo[/b] anche nei turni dopo.", _track)
		[2, "place"]:
			if e.p == 1:
				await _tell("L'avversario ha messo una carta [b]coperta[/b]. Se davanti non trova nessuno, la sfera va verso di lui: non lasciare slot scoperti!", func(): return _slot(1, 2))
		[2, "reveal"]:
			await _tell("Hob Goblin vale [b]8[/b]! La Carta Vuoto vale 0 e perderà, ma è uno scudo: [b]la sfera non si muove[/b].", _column.bind(2))
		[2, "cleanup"]:
			await _tell("Lo scudo ha tenuto. E Flame non aveva [b]nessuno di fronte[/b]: ha colpito lo slot scoperto, un altro passo per te!", _track)
		[3, "recover"]:
			if e.p == 0:
				await _tell("Nel turno scorso non hai speso niente, quindi i tuoi Token sono [b]tornati tutti[/b].", _tokens)
		[3, "cleanup"]:
			await _tell("9 contro 8: un altro passo! Al centro invece l'avversario si è difeso con una Carta Vuoto, quindi lì la sfera è rimasta ferma.", _track)
		[4, "turn"]:
			await _tell("Guarda le [color=#ffc64d][b]frecce dorate[/b][/color]: dicono in che ordine si combatte. Il verso cambia a ogni turno, adesso si va [b]da destra a sinistra[/b].", func(): return _slot(0, 1).merge(_slot(0, 2)).merge(_slot(0, 0)))
		[4, "reveal"]:
			await _tell("Attento, i colori valgono anche per lui! L'Eroe è Blu: 4 + 3 fa [b]7[/b] e batte il tuo Flame, che vale 6.", _column.bind(1))
		[4, "cleanup"]:
			await _tell("Un passo perso al centro, uno guadagnato a sinistra: la sfera è dov'era prima.", _track)
		[5, "recover"]:
			if e.p == 0:
				await _tell("Eri arrivato a zero esatto: i [b]10 Token[/b] sono tornati!", _tokens)
		[5, "reveal"]:
			await _tell("Il \"DURO\" dei Goblin è Verde e il tuo Re è Blu: 5 + 4 fa [b]9[/b] contro 8. Uno lo perdi, ma il Macellaio vince il suo.", _column.bind(0))
		[5, "cleanup"]:
			await _tell("Il Re è finito negli [b]scarti[/b]. Puoi aprirli quando vuoi con un %s, anche quelli avversari." % ("tocco" if Style.touch() else "clic"), func(): return _pile(s.lay.pile[0]))


func _last_lesson(d) -> void:
	learned.emit()
	var left: int = int(d.rules.goal) - d.marker
	await _tell("Ora sai tutto quello che serve. Ti mancano [b]%d passi[/b]: finisci tu la partita!" % left, _track)
	var c = _mine("27_RED")
	if c != null and d.sides[0].slots[0] == null:
		await _tell("Un consiglio: Monaco delle Sabbie è Rosso, e contro un Verde vale 4 + 2 = [b]6[/b]. Davanti al \"DURO\", che vale 5, starebbe bene.", func(): return _view(c))


## Titolo e pulsante della finestra finale.
func goodbye(winner: int) -> Array:
	if winner == 0:
		return ["Tutorial completato! La Storia ti aspetta, oppure scegli un mazzo in \"Duello Libero\".", "Vai alla Storia"]
	return ["Questa volta è andata male, ma le regole ora le sai. Le ritrovi quando vuoi in \"Come si gioca\".", "Rifai il tutorial"]


# ---------------------------------------------------------------- fumetti

func _show(text: String, how: String, target: Callable) -> void:
	words.text = text
	mode = how
	aim = target
	go.visible = how == "tell"
	since = Time.get_ticks_msec()
	balloon.reset_size()
	balloon.modulate.a = 0.0
	spot = Rect2()
	show()


## Un fumetto da leggere: si va avanti con il pulsante o con un clic qualsiasi.
func _tell(text: String, target: Callable) -> void:
	_show(text, "tell", target)
	Audio.play("card_hover")
	await next
	_hush()


func _advance() -> void:
	if mode == "tell" and Time.get_ticks_msec() - since > 300:   # non il secondo colpo di un doppio clic
		Audio.play("ui_click")
		next.emit()


func _hush() -> void:
	mode = ""
	hide()


## Aspetta che la carta vada nello slot, indicando ogni volta la cosa da toccare.
func _play(text: String, card, slot: int) -> void:
	_show(text, "act", func():
		if s.selected != card:
			return _view(card)
		if s.pick == slot and s.dragged == null and s.Settings.confirm:
			return s.confirm_btn.get_global_rect()
		return _slot(0, slot))
	open = func():
		if s.selected == card and s.pick >= 0 and s.pick != slot and s.dragged == null:   # lasciata nello slot sbagliato
			s.pick = -1
			s._refresh()
		var out := [_view(card)]
		if s.selected == card:
			out.append(_slot(0, slot))
		if s.confirm_btn.visible:
			out.append_array([s.confirm_btn.get_global_rect(), s.undo_btn.get_global_rect()])
		return out


func _finish_turn(text: String) -> void:
	_show(text, "act", func(): return (s.confirm_btn if s.passing else s.pass_btn).get_global_rect())
	open = func(): return [aim.call(), s.undo_btn.get_global_rect()] if s.passing else [aim.call()]


## Una scelta nella finestra: "good" sono le risposte che si possono dare.
func _options(text: String, good: Array) -> void:
	var allowed := func() -> Array:
		var out := []
		for f in s.modal.find_children("*", "HFlowContainer", true, false):
			if f.is_visible_in_tree():
				for i in good:
					if i < f.get_child_count():
						out.append(f.get_child(i).get_global_rect())
		return out
	var sure := func() -> Button:
		for b in s.modal.find_children("*", "Button", true, false):
			if b.text == "Conferma" and b.is_visible_in_tree() and not b.disabled:
				return b
		return null
	_show(text, "act", func():
		if sure.call() != null:
			return sure.call().get_global_rect()
		var all := Rect2()
		for r in allowed.call():
			all = r if not all.has_area() else all.merge(r)
		return all)
	open = func(): return allowed.call() + ([sure.call().get_global_rect()] if sure.call() != null else [])


## I comandi del duello restano sempre raggiungibili.
func _always() -> Array:
	var out: Array = []
	for b in ([s.menu_btn, s.menu_box, s.log_btn, s.log_box] if Style.touch() else []):
		if b.is_visible_in_tree():
			out.append(b.get_global_rect())
	return out if Style.touch() else [Rect2(1566, 955, 340, 110)]


## I clic passano solo dove serve. "p" e' relativo a questo nodo, che sta nell'angolo del tavolo.
func _has_point(p: Vector2) -> bool:
	if mode == "":
		return false
	if balloon.visible and balloon.get_rect().has_point(p):
		return true
	var at := p + global_position
	return not (_always() + (open.call() if mode == "act" else [])).any(func(r): return r.has_point(at))


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed:
		_advance()


func _process(dt: float) -> void:
	if mode == "":
		return
	time += dt
	spot = aim.call()
	# Sul telefono registro e menu, se aperti, stanno al posto del fumetto.
	balloon.visible = spot.has_area() and not s.open_panels.values().has(true)
	if balloon.visible:
		spot.position -= global_position
		var to := _place()
		balloon.position = to if balloon.modulate.a == 0.0 else balloon.position.lerp(to, minf(1.0, dt * 14.0))
		balloon.modulate.a = minf(1.0, balloon.modulate.a + dt * 6.0)
	queue_redraw()


## Accanto alla cosa indicata, dove non copre niente di utile.
func _place() -> Vector2:
	var b := balloon.size
	var area := Rect2(Style.left(16), 12, Style.right(16) - Style.left(16), 1056)
	var r := spot.grow(44)
	var mid := r.get_center() - b / 2.0
	var busy: Array = open.call() if mode == "act" else []
	var tries := [Vector2(r.end.x, mid.y), Vector2(r.position.x - b.x, mid.y), Vector2(mid.x, r.position.y - b.y), Vector2(mid.x, r.end.y)]
	if s.modal.visible:   # una domanda: si deve leggere tutta
		busy.append(s.modal.get_global_rect())
		tries.append(Vector2(mid.x, s.modal.position.y - b.y - 18.0))
	var fits := []
	for at in tries:
		at = at.clamp(area.position, (area.end - b).max(area.position))
		var here := Rect2(at, b)
		if here.intersects(spot.grow(10)):
			continue
		fits.append(at)
		if not busy.any(func(q): return here.intersects(Rect2(q.position - global_position, q.size))):
			return at
	return fits[0] if not fits.is_empty() else Vector2(mid.x, area.position.y).clamp(area.position, area.end - b)


func _draw() -> void:
	if not balloon.visible or not spot.has_area():
		return
	var beat := 0.5 + 0.5 * sin(time * 5.0)
	ring.border_color = Color(Style.GOLD, 0.55 + 0.45 * beat)
	ring.draw_center = false
	for k in 3:   # l'alone, solo verso fuori
		ring.border_color.a = (0.55 + 0.45 * beat) * [1.0, 0.35, 0.14][k]
		draw_style_box(ring, spot.grow(7.0 + 4.0 * beat + 4.0 * k))
	# La punta del fumetto
	var b := balloon.get_rect()
	var to := b.get_center().clamp(spot.position, spot.end)
	var from := to.clamp(b.position + Vector2(24, 24), b.end - Vector2(24, 24))
	var way := (to - from).normalized()
	var side := way.orthogonal() * 20.0
	var edge := to.clamp(b.position, b.end)
	var tip := edge + (to - edge).limit_length(46.0)
	if tip.distance_to(edge) > 6.0:
		draw_colored_polygon(PackedVector2Array([from + side, from - side, tip]), Color(Style.GOLD, balloon.modulate.a))


# ---------------------------------------------------------------- dove stanno le cose, in coordinate dello schermo

func _depth(at: Vector2) -> float:
	return s.deep.size_at(at) if s.deep != null else 1.0


func _around(at: Vector2, wide: Vector2) -> Rect2:
	var w := wide * _depth(at)
	return Rect2(s.global_position + s._at(at) - w / 2.0, w)


func _slot(p: int, i: int) -> Rect2:
	return _around(s._slot_pos(p, i), Vector2(s.CARD_W, s.CARD_W * s.CardView.RATIO) * s.SLOT_SCALE)


func _column(i: int) -> Rect2:
	return _slot(0, i).merge(_slot(1, i))


func _pile(at: Vector2) -> Rect2:
	return _around(at, Vector2(1.0, s.CardView.RATIO) * Style.px(92, 112))


func _track() -> Rect2:
	return _around(Vector2(s.MID, s.lay.track), Vector2(860, 56))


func _tokens() -> Rect2:
	var big: float = s.token_bars[0].scale.x
	return _around(s.token_bars[0].position + Vector2(116, 14) * big, Vector2(250, 38) * big)


func _options_btn() -> Rect2:
	if Style.touch():
		return s.menu_btn.get_global_rect()
	for b in s.find_children("*", "Button", true, false):
		if b.text == "Opzioni" and b.is_visible_in_tree():
			return b.get_global_rect()
	return _hand()


func _mine(id: String):
	for c in s.duel.sides[0].hand:
		if c.id == id:
			return c
	return null


func _view(card) -> Rect2:
	var v = s.views.get(card)
	if v == null:
		return Rect2()
	var on_table: bool = v.get_parent() == s.cards
	var w: Vector2 = v.size * v.scale * (_depth(v.center()) if on_table else 1.0)
	return Rect2(s.global_position + s._c(v) - w / 2.0, w)


func _hand() -> Rect2:
	var all := Rect2()
	for c in s.duel.sides[0].hand:
		all = _view(c) if not all.has_area() else all.merge(_view(c))
	return all


## Un punto preciso di una carta: costo e Valore.
func _corner(card, x: float, y: float) -> Rect2:
	var r := _view(card)
	var w := r.size.x * 0.3
	return Rect2(r.position + r.size * Vector2(x, y) - Vector2(w, w) / 2.0, Vector2(w, w))
