## "Clicca e conferma", annulla, pannelli del telefono e chat, con tocchi simulati.
## godot --path . --audio-driver Dummy --script res://tests/confirm_ui.gd -- [--touch] [cartella schermate]
extends SceneTree

const Style := preload("res://ui/style.gd")
const DB := preload("res://core/card_db.gd")
const P := preload("res://net/protocol.gd")
const Card := preload("res://core/card.gd")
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
	main.opts.merge({"mine": 0, "foe": 1, "goal": 3, "tokens": 3}, true)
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
	if Style.touch():
		await _editor(main)
	print("%s conferma: %d controlli, %d falliti" % ["OK" if fails == 0 else "ERRORI", checks, fails])
	quit(1 if fails > 0 else 0)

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

## Editor dei mazzi: niente anteprima da mouse, e i pannelli seguono lo schermo che cambia misura.
func _editor(main) -> void:
	main._open_editor()
	await wait(0.5)
	var e = main.screen
	var hint: String = e.preview_text.text
	var n: int = e.deck.size()
	var free = e.views.keys().filter(func(id): return e.views[id].visible and not id in e.deck and e.views[id].get_global_rect().get_center().y < 700)[0]
	await click(middle(e.views[free]))
	ok(e.deck.size() == n + 1, "il tocco non aggiunge la carta")
	ok(not e.preview.visible and e.preview_text.text == hint, "anteprima da mouse sul telefono")
	for wanted in [Vector2i(1600, 620), Vector2i(1600, 900)]:   # con la barra del browser, poi 16:9
		await load("res://tests/window.gd").fit(root, wanted)
		await wait(0.2)
		from = main.position
		var last: Control = e.right_side[0]
		ok(absf(e.left_side[0].position.x - Style.left(16)) < 1.0 and absf(last.position.x + last.size.x - Style.right(16)) < 1.0, "pannelli lontani dai bordi: %s" % wanted)
		var g: Rect2 = e.grid.get_parent().get_rect()
		ok(g.position.x > e.left_side[0].position.x + e.left_side[0].size.x and g.end.x < last.position.x, "la griglia tocca i pannelli: %s" % g)
	await shot("editor")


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
