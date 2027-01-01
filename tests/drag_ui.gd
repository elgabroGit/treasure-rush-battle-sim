## Trascinamento delle carte e comandi touch, con eventi simulati.
## godot --path . --audio-driver Dummy --script res://tests/drag_ui.gd -- [--touch] [cartella schermate]
extends SceneTree

const AI := preload("res://core/ai_agent.gd")
const Style := preload("res://ui/style.gd")
const DuelScreen := preload("res://ui/duel_screen.gd")
const DB := preload("res://core/card_db.gd")
var dir := ""
var fails := 0
var checks := 0

func ok(c: bool, what: String) -> void:
	checks += 1
	if not c:
		fails += 1
		print("FALLITO: ", what)

func _initialize() -> void:
	DB.user_file = "user://mazzi_test_drag.json"
	_go()

func shot(name: String) -> void:
	for i in 4:
		await process_frame
	if dir != "":
		root.get_texture().get_image().save_png("%s/%s%s.png" % [dir, "touch_" if Style.touch() else "pc_", name])

func wait(t: float) -> void:
	await create_timer(t).timeout

func button(at: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.position = at
	e.global_position = at
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	root.push_input(e, true)

func move(from: Vector2, to: Vector2) -> void:
	for i in 8:
		var e := InputEventMouseMotion.new()
		e.position = from.lerp(to, (i + 1) / 8.0)
		e.global_position = e.position
		e.relative = (to - from) / 8.0
		e.button_mask = MOUSE_BUTTON_MASK_LEFT
		root.push_input(e, true)
		await process_frame

func _go() -> void:
	for a in OS.get_cmdline_user_args():
		if not a.begins_with("--"):
			dir = a
	root.mode = Window.MODE_WINDOWED
	root.mouse_passthrough = true  # il mouse vero non disturba la prova
	root.unfocusable = true  # le altre finestre di prova non le rubano i clic
	await load("res://tests/window.gd").fit(root, Vector2i(1600, 900))  # 16:9: nessun margine ai lati
	load("res://ui/main.gd").profile = "user://online_test_nessuno.cfg"  # non le impostazioni vere
	load("res://ui/settings.gd").file = "user://impostazioni_test_%d.cfg" % OS.get_process_id()
	load("res://ui/updater.gd").source = "no"
	var main = load("res://ui/main.tscn").instantiate()
	root.add_child(main)
	await process_frame  # il menu carica le impostazioni
	load("res://ui/settings.gd").confirm = false  # la conferma ha la sua prova, confirm_ui.gd
	await process_frame
	await shot("menu")
	main.show_online()
	await shot("online")
	main._open_editor()
	await shot("editor")
	main.show_menu()
	await process_frame
	main.opts.merge({"mine": 0, "foe": 1}, true)
	main.free.merge({"goal": 5, "tokens": 30}, true)
	main.start_duel()
	await process_frame
	var s = main.screen
	s.speed = 4.0
	var t0 := Time.get_ticks_msec()
	while not s.placing and Time.get_ticks_msec() - t0 < 20000:
		await process_frame
		if s.modal.visible:
			s.answered.emit(0)
	await wait(0.6)
	var up := Vector2(0, Style.px(0, 110))
	var card = s.duel.sides[0].hand[0]
	var home: Vector2 = s.views[card].center()
	# Trascinata fuori dagli slot: torna in mano
	button(home, true)
	await move(home, Vector2(700, 760) + up)
	ok(s.dragged == card and s.selected == card, "trascinamento non iniziato")
	ok(s.views[card].center().distance_to(Vector2(700, 760)) < 3.0, "la carta non segue: %s" % s.views[card].center())
	button(Vector2(700, 760) + up, false)
	await wait(0.4)
	ok(s.dragged == null and card in s.duel.sides[0].hand and s.views[card].center().distance_to(home) < 4.0, "la carta non torna in mano")
	# Nello slot centrale
	button(home, true)
	var slot: Vector2 = s._slot_pos(0, 1)
	await move(home, slot + up)
	await shot("trascino")
	button(slot + up, false)
	await wait(0.5)
	ok(s.duel.sides[0].slots[1] == card, "carta non giocata")
	while not s.placing and Time.get_ticks_msec() - t0 < 30000:
		await process_frame
		if s.modal.visible:  # Il Macellaio chiede quanti Token spendere
			s.answered.emit(0)
	await wait(0.4)
	# Slot occupato
	card = s.duel.sides[0].hand[0]
	home = s.views[card].center()
	button(home, true)
	await move(home, slot + up)
	button(slot + up, false)
	await wait(0.4)
	ok(s.placing and card in s.duel.sides[0].hand and s.selected == null, "slot occupato accettato: placing %s, in mano %s, scelta %s, trascinata %s, carta %s casa %s" % [s.placing, card in s.duel.sides[0].hand, s.selected != null, s.dragged != null, card.id, home])
	# Senza Token
	var saved: int = s.duel.sides[0].avail
	s.duel.sides[0].avail = 0
	var dear = s.duel.sides[0].hand.filter(func(c): return s.duel.cost_of(0, c) > 0)[0]
	home = s.views[dear].center()
	button(home, true)
	await move(home, slot + up)
	ok(s.dragged == null, "trascinata una carta troppo cara")
	button(slot + up, false)
	s.duel.sides[0].avail = saved
	s._refresh()
	await wait(0.4)
	# Il clic funziona ancora
	home = s.views[card].center()
	button(home, true)
	button(home, false)
	await wait(0.3)
	ok(s.selected == card, "clic non seleziona")
	s.selected = null
	s._refresh()
	home = s.views[card].center()
	button(home, true)
	await move(home, home + Vector2(20, 0))
	button(home + Vector2(20, 0), false)
	await wait(0.3)
	ok(s.selected == card and s.dragged == null, "clic scivolato non seleziona")
	# Tenere premuto: lettura in grande solo su touch
	button(s.views[card].center(), true)
	await wait(0.6)
	var open: Array = s.get_children().filter(func(c): return c.get_script() == load("res://ui/inspector.gd"))
	ok(open.size() == (1 if Style.touch() else 0), "lettura in grande: %d" % open.size())
	await shot("lettura")
	button(s.views[card].center(), false)
	await wait(0.3)
	if not open.is_empty():
		ok(is_instance_valid(open[0]), "si chiude al rilascio")
		button(Vector2(900, 500), true)
		button(Vector2(900, 500), false)
		await wait(0.1)
		ok(not is_instance_valid(open[0]), "non si chiude")
	# Indietro di Android: chiede conferma e non esce da solo
	main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await shot("indietro")
	ok(main.screen == s, "uscito senza conferma")
	main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await wait(0.1)
	ok(main.screen == s and s.get_children().filter(func(c): return c.get_script() == load("res://ui/inspector.gd")).is_empty(), "la conferma resta aperta")
	print("%s trascinamento: %d controlli, %d falliti" % ["OK" if fails == 0 else "ERRORI", checks, fails])
	quit(1 if fails > 0 else 0)
