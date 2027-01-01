## Schermata online con clic simulati e altri giocatori finti. Serve un server locale.
## godot --path . --audio-driver Dummy --script res://tests/lobby_ui.gd -- --server=ws://127.0.0.1:8790 [--touch] [cartella schermate]
extends SceneTree

const Net := preload("res://net/client.gd")
const DB := preload("res://core/card_db.gd")
const Style := preload("res://ui/style.gd")
const DuelScreen := preload("res://ui/duel_screen.gd")
var dir := ""
var fails := 0
var checks := 0
var bots: Array = []

func ok(c: bool, what: String) -> void:
	checks += 1
	if not c:
		fails += 1
		print("FALLITO: ", what)

func until(cond: Callable, secs := 8.0) -> bool:
	var t0 := Time.get_ticks_msec()
	while not cond.call():
		if Time.get_ticks_msec() - t0 > secs * 1000:
			return false
		await process_frame
	return true

func wait(t: float) -> void:
	await create_timer(t).timeout

func shot(name: String) -> void:
	await wait(0.2)
	if dir != "":
		root.get_texture().get_image().save_png("%s/%s%s.png" % [dir, "touch_" if Style.touch() else "pc_", name])

func press(where: Node, text: String) -> void:
	for b in where.find_children("*", "Button", true, false):
		if b.text == text and b.is_visible_in_tree():
			for down in [true, false]:
				var e := InputEventMouseButton.new()
				e.button_index = MOUSE_BUTTON_LEFT
				e.pressed = down
				e.position = b.get_global_rect().get_center()
				e.global_position = e.position
				root.push_input(e, true)
			await process_frame
			return
	ok(false, "manca il pulsante " + text)

func bot(who: String) -> Node:
	var n := Net.new()
	n.url = Net.server_url()
	n.set_meta("name", who)
	n.room_ready.connect(func(c): n.set_meta("code", c))
	n.failed.connect(func(t): n.set_meta("error", t))
	n.started.connect(func(_i): n.set_meta("started", true))
	root.add_child(n)
	bots.append(n)
	return n

func enter(n: Node, first: Dictionary) -> void:
	first.merge({"name": n.get_meta("name"), "deck": DB.builtin_decks().values()[0]})
	n.enter(first)

func _initialize() -> void:
	DB.user_file = "user://mazzi_test_lobby.json"
	for a in OS.get_cmdline_user_args():
		if not a.begins_with("--"):
			dir = a
	root.mode = Window.MODE_WINDOWED
	await load("res://tests/window.gd").fit(root, Vector2i(1600, 900))  # 16:9: nessun margine ai lati
	root.mouse_passthrough = true
	var tag := "t" if Style.touch() else "p"   # le due versioni possono girare insieme
	var open := bot(tag + "Marta")
	var invite := bot(tag + "Luca")
	var p1 := bot(tag + "Sara")
	var p2 := bot(tag + "Nico")
	enter(open, {"t": "create", "vis": "open", "rules": {"goal": 5, "tokens": 20, "escalate": 5, "pace": "libero"}})
	enter(invite, {"t": "create", "vis": "invite"})
	enter(p1, {"t": "create", "vis": "open"})
	await until(func(): return p1.has_meta("code"))
	enter(p2, {"t": "join", "code": p1.get_meta("code")})
	await until(func(): return p2.has_meta("started"))
	load("res://ui/main.gd").profile = "user://online_test_%s.cfg" % tag
	load("res://ui/settings.gd").file = "user://impostazioni_test_%d.cfg" % OS.get_process_id()
	load("res://ui/updater.gd").source = "no"
	var main = load("res://ui/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.show_online()
	var s = main.screen
	s.who.text = tag + "Io"
	var row := func(who: String) -> Dictionary:
		for w in s.rows.values():
			if (tag + who) in w.name.text:
				return w
		return {}
	ok(await until(func(): return not row.call("Marta").is_empty() and not row.call("Luca").is_empty() and not row.call("Sara").is_empty()), "elenco incompleto")
	ok(row.call("Marta").info.text.begins_with("Senza limiti di tempo") and not "tempo" in row.call("Luca").info.text, "tempo nell'elenco: " + row.call("Marta").info.text)
	await shot("elenco")
	ok(row.call("Marta").button.visible and not row.call("Luca").button.visible and not row.call("Sara").button.visible, "pulsanti sbagliati")
	# Rifiutato
	await press(row.call("Marta").box, "Chiedi di giocare")
	ok(await until(func(): return open.knocks.size() == 1 and s.page == "wait"), "richiesta non partita: pagina %s, stato '%s', a %s, ricevute %s" % [s.page, s.status.text, s.target.get("names"), open.knocks])
	await shot("attesa")
	open.admit(open.knocks[0].n, false)
	ok(await until(func(): return s.page == "list" and row.call("Marta").button.disabled), "rifiuto non mostrato: %s" % s.status.text)
	await shot("rifiuto")
	# Crea, riceve due richieste, ne rifiuta una e accetta l'altra
	await press(s, "Crea una stanza")
	main.opts.pace = 4
	s.show_page("create")
	var picks: Array = s.pages.create.find_children("*", "OptionButton", true, false)
	picks[-1].select(4)
	ok(picks[-1].text == "Lampo: 30 secondi" and root.get_visible_rect().encloses(picks[-1].get_global_rect()), "scelta del tempo")
	await shot("crea")
	await press(s, "Crea la stanza")
	ok(await until(func(): return s.page == "room"), "stanza non creata: %s" % s.status.text)
	var code: String = s.code_label.text
	var guests := [bot(tag + "Gino"), bot(tag + "Pia")]
	var mine := func() -> int:
		for r in s.lobby.rooms:
			if r.names == [tag + "Io"]:
				return r.id
		return -1
	ok(await until(func(): return mine.call() >= 0), "la mia stanza non e' in elenco")
	for g in guests:
		enter(g, {"t": "knock", "id": mine.call()})
	ok(await until(func(): return s.ask_rows.size() == 2), "richieste non mostrate")
	await shot("richieste")
	ok(code.contains("-"), "codice non mostrato")
	await press(s.asks, "Rifiuta")
	ok(await until(func(): return s.ask_rows.size() == 1), "rifiuto non funziona")
	await press(s.asks, "Accetta")
	ok(await until(func(): return main.screen is DuelScreen), "partita non iniziata")
	ok(guests.filter(func(g): return g.has_meta("started")).size() == 1 and guests.filter(func(g): return g.get_meta("error", "") != "").size() == 1, "ospiti sbagliati")
	ok(main.screen.rules.pace == "lampo" and await until(func(): return get_nodes_in_group("avviso").size() == 1, 5.0), "la partita lampo si annuncia")
	await wait(0.5)
	await shot("partita")
	main.opts.pace = 0
	# Indietro dalla stanza riporta all'elenco e la chiude
	main.show_online()
	s = main.screen
	s.show_page("create")
	await press(s, "Crea la stanza")
	await until(func(): return s.page == "room")
	main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await wait(0.3)
	ok(main.screen == s and s.page == "list" and main.net.token == "", "indietro dalla stanza")
	main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await wait(0.2)
	ok(main.screen != s and not main.in_lobby, "indietro dall'elenco")
	print("%s stanze: %d controlli, %d falliti" % ["OK" if fails == 0 else "ERRORI", checks, fails])
	for n in bots:
		n.leave()
	quit(1 if fails > 0 else 0)
