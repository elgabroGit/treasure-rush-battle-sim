## "Clicca e conferma", annulla, pannelli del telefono e chat, con tocchi simulati.
## godot --path . --audio-driver Dummy --script res://tests/confirm_ui.gd -- [--touch] [cartella schermate]
extends SceneTree

const Style := preload("res://ui/style.gd")
const DB := preload("res://core/card_db.gd")
const P := preload("res://net/protocol.gd")
const Card := preload("res://core/card.gd")
const Inspector := preload("res://ui/inspector.gd")
var dir := ""
var fails := 0
var checks := 0
var from := Vector2.ZERO      # la finestra larga sposta il gioco verso destra

## Fa le veci di net/client.gd per provare la sola chat.
class FakeNet extends Node:
	signal talk
	var chat: Array = [[true, "di prima"]]
	var full := false
	func say(t: String) -> bool:
		if full:
			return false
		chat.append([true, t])
		talk.emit()
		return true

func ok(c: bool, what: String) -> void:
	checks += 1
	if not c:
		fails += 1
		print("FALLITO: ", what)

func _initialize() -> void:
	DB.user_file = "user://mazzi_test_conferma.json"
	_go()

func wait(t: float) -> void:
	await create_timer(t).timeout

func shot(name: String) -> void:
	if dir != "":
		for i in 4:
			await process_frame
		root.get_texture().get_image().save_png("%s/%s%s.png" % [dir, "touch_" if Style.touch() else "pc_", name])

## Col telefono si mandano tocchi veri, che Godot trasforma da solo in clic.
func button(at: Vector2, down: bool) -> void:
	if Style.touch():
		var t := InputEventScreenTouch.new()
		t.position = root.get_final_transform() * (at + from)
		t.pressed = down
		Input.parse_input_event(t)
		Input.flush_buffered_events()
		return
	var e := InputEventMouseButton.new()
	e.position = at + from
	e.global_position = e.position
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	root.push_input(e, true)

func click(at: Vector2) -> void:
	if not Style.touch():   # il mouse arriva prima di premere, il dito no
		var m := InputEventMouseMotion.new()
		m.position = at + from
		m.global_position = m.position
		root.push_input(m, true)
		await process_frame
	button(at, true)
	await process_frame
	button(at, false)
	await wait(0.35)

func move(a: Vector2, b: Vector2) -> void:
	for i in 8:
		if Style.touch():
			var t := InputEventScreenDrag.new()
			t.position = root.get_final_transform() * (a.lerp(b, (i + 1) / 8.0) + from)
			t.relative = root.get_final_transform().basis_xform((b - a) / 8.0)
			Input.parse_input_event(t)
			Input.flush_buffered_events()
			await process_frame
			continue
		var e := InputEventMouseMotion.new()
		e.position = a.lerp(b, (i + 1) / 8.0) + from
		e.global_position = e.position
		e.relative = (b - a) / 8.0
		e.button_mask = MOUSE_BUTTON_MASK_LEFT
		root.push_input(e, true)
		await process_frame

func middle(c: Control) -> Vector2:
	return c.get_global_rect().get_center() - from

func my_turn(s) -> void:
	var t0 := Time.get_ticks_msec()
	while not s.placing and Time.get_ticks_msec() - t0 < 20000:
		await process_frame
		if s.modal.visible:
			s.answered.emit(0)
	await wait(0.5)

## Una mano nota: niente effetti che fanno domande.
func deal(s) -> void:
	var side = s.duel.sides[0]
	side.hand = []
	for id in ["28_GREEN", "26_BLUE", "06_BLUE", "12_RED"]:
		side.hand.append(Card.new(id, DB.cards()[id], 0))
	side.avail = 90
	s._refresh()
	await wait(0.5)

func _go() -> void:
	for a in OS.get_cmdline_user_args():
		if not a.begins_with("--"):
			dir = a
	root.mode = Window.MODE_WINDOWED
	root.mouse_passthrough = true
	root.unfocusable = true
	root.size = Vector2i(1920, 1080)
	load("res://ui/main.gd").profile = "user://online_test_conferma_%d.cfg" % OS.get_process_id()
	var Settings = load("res://ui/settings.gd")
	Settings.file = "user://impostazioni_test_conferma_%d.cfg" % OS.get_process_id()
	DirAccess.remove_absolute(Settings.file)
	load("res://ui/updater.gd").source = "no"
	var main = load("res://ui/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	ok(Settings.confirm, "la conferma deve essere accesa all'inizio")
	Settings.set_confirm(false)
	Settings.load_all()
	ok(not Settings.confirm, "scelta non salvata")
	Settings.set_confirm(true)
	if Style.touch():  # schermo largo come quello di un telefono
		await load("res://tests/window.gd").fit(root, Vector2i(1600, 740))
		from = main.position
		ok(from.x > 150 and is_equal_approx(from.x, Style.margin.x) and main.size.is_equal_approx(Vector2(1920, 1080)), "margini: %s %s %s" % [from, Style.margin, main.size])
	main.opts.merge({"mine": 0, "foe": 1}, true)
	main.free.merge({"goal": 5, "tokens": 30}, true)
	main.start_duel()
	await process_frame
	var s = main.screen
	s.speed = 4.0
	# Domanda con conferma: il clic sceglie soltanto
	while not s.modal.visible:
		await process_frame
	await wait(0.3)
	var opts: Array = s.modal.find_children("*", "Button", true, false)
	await click(middle(opts[2]))
	ok(s.modal.visible, "la scelta e' partita senza conferma")
	await click(middle(opts[1]))
	ok(not opts[0].disabled and opts[0].text == "Conferma", "manca Conferma nella domanda")
	await click(middle(opts[0]))
	await my_turn(s)
	ok(s.duel.sides[0].hand.any(func(c): return c.is_void) == false, "doveva valere l'ultima scelta: nessuna Vuoto")
	await deal(s)
	var hand: Array = s.duel.sides[0].hand
	var slots: Array = s.duel.sides[0].slots
	var a = hand[0]
	var b = hand[1]
	# Carta, slot, un altro slot, annulla
	await click(s._c(s.views[a]))
	ok(s.selected == a and s.undo_btn.visible and s.confirm_btn.disabled and not s.pass_btn.visible, "carta scelta")
	await click(s._slot_pos(0, 0))
	ok(s.pick == 0 and slots[0] == null and not s.confirm_btn.disabled, "la carta non deve essere gia' giocata")
	await click(s._slot_pos(0, 2))
	ok(s.pick == 2 and s._c(s.views[a]).distance_to(s._slot_pos(0, 2)) < 4.0, "cambio di slot")
	await shot("conferma")
	await click(middle(s.undo_btn))
	ok(s.selected == null and s.pick == -1 and a in hand and s.views[a].center().y > 850 and s.pass_btn.visible, "annulla")
	# Annulla anche ricliccando la carta nello slot
	await click(s._c(s.views[a]))
	await click(s._slot_pos(0, 1))
	await click(s._slot_pos(0, 1))
	ok(s.pick == -1 and s.selected == null and slots[1] == null, "clic sulla carta da confermare")
	# Prima lo slot, poi la carta, poi un'altra carta al suo posto
	await click(s._slot_pos(0, 1))
	ok(s.pick == 1 and s.selected == null, "prima lo slot")
	await click(s._c(s.views[a]))
	await click(s._c(s.views[b]))
	ok(s.pick == 1 and s.selected == b, "sostituire la carta")
	await click(middle(s.confirm_btn))
	ok(slots[1] == b, "conferma")
	await my_turn(s)
	# Trascinata: resta da confermare
	var up := Vector2(0, Style.px(0, 110))
	var home: Vector2 = s._c(s.views[a])
	button(home, true)
	await move(home, s._slot_pos(0, 0) + up)
	button(s._slot_pos(0, 0) + up, false)
	await wait(0.3)
	ok(s.pick == 0 and slots[0] == null and s.selected == a, "trascinata e giocata senza conferma")
	main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	ok(s.pick == -1 and main.screen == s, "Indietro annulla la mossa")
	# Vista 3D: la carta sospesa sta sopra lo slot
	s.set_view(true)
	await wait(0.5)
	await click(s._c(s.views[a]))
	await click(s._at(s._slot_pos(0, 0)))
	ok(s.pick == 0 and s.views[a].center().distance_to(s._at(s._slot_pos(0, 0))) < 4.0, "3D: carta da confermare: scelta %s slot %d, distanza %s" % [s.selected == a, s.pick, s.views[a].center() - s._at(s._slot_pos(0, 0))])
	await shot("conferma_3d")
	await click(s.views[a].center())
	ok(s.pick == -1, "3D: annulla con un clic")
	s.set_view(false)
	await wait(0.4)
	# Goblin Francone si gioca sopra Goblin Franchino, con clic o trascinandolo
	var small = Card.new("08_PURPLE", DB.cards()["08_PURPLE"], 0)
	small.face_up = true
	slots[2] = small
	var huge = Card.new("09_PURPLE", DB.cards()["09_PURPLE"], 0)
	hand.append(huge)
	s.duel.sides[0].avail = 5
	s._refresh()
	await wait(0.8)
	await click(s._c(s.views[huge]))
	ok(s.selected == huge, "Francone: con 5 Token si sceglie")
	await shot("francone_scelta")
	await click(s._c(s.views[small]))
	ok(s.pick == 2 and slots[2] == small and not s.confirm_btn.disabled, "Francone: clic su Franchino (%d)" % s.pick)
	await shot("francone")
	await click(middle(s.undo_btn))
	ok(s.pick == -1 and huge in hand and slots[2] == small, "Francone: annulla")
	home = s._c(s.views[huge])
	button(home, true)
	await move(home, s._slot_pos(0, 2) + up)
	button(s._slot_pos(0, 2) + up, false)
	await wait(0.3)
	ok(s.pick == 2 and s.selected == huge, "Francone: trascinato su Franchino (%d)" % s.pick)
	await click(middle(s.confirm_btn))
	ok(slots[2] == huge and small in s.duel.sides[0].discard and s.duel.sides[0].avail == 0, "Francone: al posto di Franchino, per 5 Token")
	s.duel.sides[0].avail = 90
	await my_turn(s)
	await shot("francone_dopo")
	# Fine posizionamento per sbaglio
	await click(middle(s.pass_btn))
	ok(s.passing and s.placing, "Fine posizionamento senza conferma")
	await click(middle(s.undo_btn))
	ok(not s.passing and s.placing, "annullare la fine")
	# Senza conferma si gioca come prima
	Settings.set_confirm(false)
	s._refresh()
	await click(s._c(s.views[a]))
	await click(s._slot_pos(0, 0))
	ok(slots[0] == a, "senza conferma la carta va giocata subito")
	await my_turn(s)
	Settings.set_confirm(true)
	if Style.touch():
		await _panels(s, main)
	await _chat(s)
	# Durante la prima domanda di un duello nuovo: la risposta di prova vale anche per quella
	main.start_duel()
	await process_frame
	s = main.screen
	while not s.modal.visible:
		await process_frame
	await _long_list(s)
	await _editor(main)
	print("%s conferma: %d controlli, %d falliti" % ["OK" if fails == 0 else "ERRORI", checks, fails])
	quit(1 if fails > 0 else 0)

func wheel(at: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.position = at + from
		e.global_position = e.position
		e.button_index = MOUSE_BUTTON_WHEEL_DOWN
		e.factor = 1.0
		e.pressed = down
		root.push_input(e, true)
	await process_frame

## Papera e Contabile: l'elenco e' lungo, deve stare nello schermo e scorrere fino all'ultima carta.
func _long_list(s) -> void:
	var opts: Array = []
	for id in DB.cards().keys().slice(0, 24):
		opts.append({"label": DB.cards()[id].nome, "card": Card.new(id, DB.cards()[id], 0), "score": 0.0})
	var got := {"k": -1}
	var ask := func(): got.k = await s._modal("Papera: evoca una carta dal mazzo", opts, 740.0, true)
	ask.call()
	await wait(0.4)
	var list: ScrollContainer = s.modal.get_child(-1).find_children("*", "ScrollContainer", true, false)[0]
	var bar := list.get_v_scroll_bar()
	ok(s.modal.get_global_rect().end.y - from.y <= 1080.0, "elenco fuori dallo schermo: %s" % s.modal.get_global_rect())
	ok(list.size.y >= list.get_child(0).get_child(0).size.y, "non si vede una carta intera: %s" % list.size)
	ok(bar.max_value > bar.page + 100, "l'elenco non ha nulla da scorrere: %s di %s" % [bar.page, bar.max_value])
	var at := middle(list)
	if not Style.touch():
		await move(at + Vector2(0, 4), at)
		await wheel(at)
		await wheel(at)
		ok(list.scroll_vertical > 0, "la rotella non scorre l'elenco")
		list.scroll_vertical = 0
	button(at, true)
	await move(at, at - Vector2(0, 100))
	button(at - Vector2(0, 100), false)
	await wait(0.3)
	ok(list.scroll_vertical > 50, "trascinando l'elenco non scorre: %d" % list.scroll_vertical)
	ok(s.modal.visible and s.modal.get_child(-1).find_children("*", "Button", true, false)[0].disabled, "trascinando ha scelto una carta")
	await shot("elenco")
	list.scroll_vertical = 99999
	await wait(0.2)
	await click(middle(list.get_child(0).get_child(23)))
	await click(middle(s.modal.get_child(-1).find_children("*", "Button", true, false)[0]))
	ok(got.k == 23, "l'ultima carta dell'elenco non si sceglie: %s" % got.k)

func _panels(s, main) -> void:
	var screen := Rect2(-Style.margin, Vector2(1920, 1080) + Style.margin * 2.0)
	ok(not s.zoom.visible and not s.log_box.visible and not s.menu_box.visible, "all'inizio e' tutto chiuso")
	await click(middle(s.log_btn))
	ok(s.log_box.visible and screen.encloses(Rect2(s.log_box.position, s.log_box.size)), "registro aperto: %s" % s.log_box.get_rect())
	await shot("registro")
	await click(middle(s.log_box))
	ok(not s.log_box.visible, "un tocco non chiude il registro")
	await click(middle(s.menu_btn))
	ok(s.menu_box.visible and screen.encloses(Rect2(s.menu_box.position, s.menu_box.size)), "menu aperto")
	main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await wait(0.4)
	ok(not s.menu_box.visible and main.screen == s, "Indietro chiude il menu")
	for b in [s.menu_btn, s.log_btn, s.pass_btn]:
		ok(screen.encloses(Rect2(b.position, b.size)), "pulsante fuori dallo schermo: %s %s" % [b.text, b.get_rect()])
	# Lettura: si apre tenendo premuto, si chiude con un tocco, e intanto non sceglie niente
	if s.duel.sides[0].slots[1] == null:   # puo' essere stata battuta nel frattempo
		s.duel.sides[0].slots[1] = Card.new("06_BLUE", DB.cards()["06_BLUE"], 0)
		s._refresh()
		await wait(0.6)
	var v = s.views[s.duel.sides[0].slots[1]]
	button(s._c(v), true)
	await wait(0.6)
	button(s._c(v), false)
	await wait(0.2)
	var open: Array = s.get_children().filter(func(c): return c.get_script() == load("res://ui/inspector.gd"))
	ok(open.size() == 1, "tenendo premuto non si legge")
	await shot("lettura")
	await click(Vector2(-Style.margin.x + 30, 500))  # anche dal margine
	ok(not is_instance_valid(open[0]), "la lettura non si chiude")

## Editor dei mazzi: tendina, elenco, scelta e aggiunta, carta in grande, schermo che cambia misura.
func _editor(main) -> void:
	main._open_editor()
	await wait(0.6)
	from = main.position
	var e = main.screen
	var big := Style.touch()
	ok(e.tiles.size() > 5 and e.picked != "" and not e.list.visible and not e.drawer.visible, "all'inizio si vede il mazzo")
	ok(e.side.visible != big, "la carta a sinistra, sul telefono, compare solo aggiungendo")
	await shot("editor")
	# La tendina spinge il resto
	var x: float = e.deck_scroll.position.x
	await click(middle(e.menu_btn))
	ok(e.drawer.visible and absf(e.deck_scroll.position.x - x - 310.0) < 1.0 and e.drawer.position.x + e.drawer.size.x < e.bar.position.x, "la tendina spinge il mazzo")
	await shot("editor_tendina")
	# L'elenco chiude la tendina
	await click(middle(e.add_btn))
	await wait(0.2)
	ok(e.list.visible and not e.drawer.visible and e.side.visible, "si apre l'elenco")
	ok(e.deck_scroll.visible != big, "il mazzo resta visibile solo se c'e' spazio")
	ok(e.list.get_rect().position.x >= e.side.position.x + e.side.size.x and absf(e.list.get_rect().end.x - Style.right(16)) < 1.0, "l'elenco sta nello schermo")
	if not big:
		ok(e.deck_scroll.get_rect().end.x <= e.list.position.x, "l'elenco non copre il mazzo")
	var seen: Rect2 = e.grid.get_parent().get_global_rect()
	var free = e.views.keys().filter(func(id): return not id in e.deck and seen.encloses(e.views[id].get_global_rect()))
	var n: int = e.deck.size()
	await click(middle(e.views[free[0]]))
	ok(e.picked == free[0] and e.preview.shown_id == free[0] and e.deck.size() == n, "un clic sceglie soltanto")
	await click(middle(e.plus_btn))
	ok(e.deck.count(free[0]) == 1 and e.tiles.has(free[0]), "Aggiungi")
	await click(middle(e.minus_btn))
	ok(e.deck.size() == n and not e.tiles.has(free[0]), "Togli")
	var at := middle(e.views[free[1]])
	for i in 2:
		button(at, true)
		await process_frame
		button(at, false)
		await process_frame
	await wait(0.3)
	ok(e.deck.count(free[1]) == 1, "due clic aggiungono una copia: %d" % e.deck.count(free[1]))
	await shot("editor_elenco")
	# Tenere premuto porta la carta al centro, un clic la rimanda al suo posto
	var v = e.views[free[1]]
	button(at, true)
	await wait(0.45)
	await shot("editor_volo")
	await wait(0.5)
	button(at, false)
	await wait(0.1)
	var z = e.get_children().filter(func(c): return c is Inspector)
	ok(z.size() == 1 and z[0].card.center().distance_to(Vector2(960, 540)) < 1.0 and z[0].card.scale.x > 0.99 and v.modulate.a == 0.0, "tenuta premuta, vola al centro")
	await shot("editor_grande")
	await click(Vector2(960, 540))
	await wait(0.2)
	ok(not is_instance_valid(z[0]) and v.modulate.a == 1.0 and e.deck.count(free[1]) == 1, "un clic e torna al suo posto")
	await click(middle(e.preview))
	await wait(0.3)
	z = e.get_children().filter(func(c): return c is Inspector)
	ok(z.size() == 1, "un clic sulla carta a sinistra la ingrandisce")
	main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await wait(0.4)
	ok(z.is_empty() or not is_instance_valid(z[0]), "Indietro chiude la carta")
	main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await wait(0.4)
	ok(main.screen == e and not e.list.visible, "Indietro chiude l'elenco, non l'editor")
	if big:
		e.deck_scroll.scroll_vertical = 0
		await wait(0.1)
		await click(middle(e.tiles.values()[0].card))
		await wait(0.3)
		ok(e.get_children().any(func(c): return c is Inspector), "nel mazzo un tocco apre la carta")
		main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
		await wait(0.4)
		for wanted in [Vector2i(1600, 620), Vector2i(1600, 900)]:   # con la barra del browser, poi 16:9
			await load("res://tests/window.gd").fit(root, wanted)
			await wait(0.2)
			from = main.position
			ok(absf(e.bar.position.x - Style.left(16)) < 1.0 and absf(e.bar.position.x + e.bar.size.x - Style.right(16)) < 1.0, "comandi lontani dai bordi: %s" % wanted)
			e.show_list(true)
			await wait(0.4)
			ok(e.list.position.x >= e.side.position.x + e.side.size.x and absf(e.list.position.x + e.list.size.x - Style.right(16)) < 1.0, "elenco fuori posto: %s" % wanted)
			await shot("editor_%d" % wanted.y)
			e.show_list(false)
			await wait(0.4)


func _chat(s) -> void:
	var net := FakeNet.new()
	root.add_child(net)
	s.foe_name = "Bruno"
	s.chat = s.Chat.new()
	s.add_child(s.chat)
	s.chat.arrived.connect(s._on_chat)
	s.chat.closing.connect(s._toggle_chat)
	s.chat.setup(net, "Bruno", true)
	s.fit()
	await wait(0.2)
	ok(s.chat.box.get_parsed_text().contains("di prima"), "messaggi precedenti")
	net.chat.append([false, "ciao [b]x[/b]"])
	net.talk.emit()
	ok(s.chat.box.get_parsed_text().contains("Bruno: ciao [b]x[/b]"), "il testo dell'avversario non va interpretato")
	if Style.touch():
		ok(not s.chat.visible and s.chat_btn.text == "Chat (1)", "messaggi non letti")
		await click(middle(s.chat_btn))
		ok(s.chat.visible and s.chat_btn.text == "Chat", "chat aperta")
	s.chat.field.text = "bella partita"
	await click(middle(s.chat.send_btn))
	ok(net.chat.back() == [true, "bella partita"] and s.chat.field.text == "", "invio: %s, campo %s" % [net.chat.back(), s.chat.field.text])
	await shot("chat")
	net.full = true
	s.chat.field.text = "troppi"
	await click(middle(s.chat.send_btn))
	ok(s.chat.field.text == "troppi", "un messaggio non partito non va perso")
	await click(middle(s.chat.mute_btn))
	net.chat.append([false, "disturbo"])
	net.talk.emit()
	ok(not s.chat.box.get_parsed_text().contains("disturbo"), "silenzia")
	if Style.touch():
		await click(middle(s.chat.close_btn))
		ok(not s.chat.visible, "chat chiusa")
	ok(P.clean_chat("  a\nb\u202Ec  ") == "abc" and P.clean_chat("x".repeat(900)).length() == P.MAX_CHAT and P.clean_chat(7) == "", "pulizia dei messaggi")
