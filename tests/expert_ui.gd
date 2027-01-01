## Vista 3D, Modalita' esperto e debug, con clic veri.
## godot --path . --audio-driver Dummy --script res://tests/expert_ui.gd -- [--touch] [cartella schermate]
extends SceneTree

const Card := preload("res://core/card.gd")
const Checker := preload("res://core/checker.gd")
const DB := preload("res://core/card_db.gd")
var dir := ""
var fails := 0
var checks := 0

func ok(c: bool, what: String) -> void:
	checks += 1
	if not c:
		fails += 1
		print("FALLITO: ", what)

func wait(t: float) -> void:
	await create_timer(t).timeout

func shot(name: String) -> void:
	for i in 3:
		await process_frame
	if dir != "":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s.png" % [dir, name])

func button(at: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.position = at
	e.global_position = at
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	root.push_input(e, true)

func move(from: Vector2, to: Vector2, held := true) -> void:
	for i in 8:
		var e := InputEventMouseMotion.new()
		e.position = from.lerp(to, (i + 1) / 8.0)
		e.global_position = e.position
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
		root.push_input(e, true)
		await process_frame

func click(at: Vector2) -> void:
	button(at, true)
	await process_frame
	button(at, false)
	await process_frame

## Aspetta che tocchi a noi posizionare.
func my_turn(s) -> void:
	var t0 := Time.get_ticks_msec()
	while not s.placing and Time.get_ticks_msec() - t0 < 25000:
		await process_frame
		if s.modal.visible:
			s.answered.emit(0)
	ok(s.placing, "non tocca mai a noi")
	await wait(0.6)

func middle(c: Control) -> Vector2:
	return c.get_global_rect().get_center()

func options_of(s: Node) -> Control:
	for c in s.get_children():
		if c.get_script() == load("res://ui/options.gd") and not c.is_queued_for_deletion():
			return c
	return null

func press(s: Node, text: String) -> void:
	for b in s.find_children("*", "Button", true, false):
		if b.text == text and b.is_visible_in_tree():
			await click(middle(b))
			await wait(0.1)
			return
	ok(false, "manca il pulsante " + text)

## Opzioni dal menu: volumi, muto, effetti; tutto salvato e applicato subito.
func _options(main) -> void:
	var Settings = load("res://ui/settings.gd")
	var Audio = load("res://ui/audio.gd")
	DirAccess.remove_absolute(Settings.file)
	await press(main, "Opzioni")
	var o := options_of(main)
	ok(o != null, "le Opzioni non si aprono dal menu")
	await shot("opzioni_menu")
	ok(Rect2(0, 0, 1920, 1080).encloses(o.get_child(0).get_global_rect()), "Opzioni fuori dallo schermo: %s" % o.get_child(0).get_global_rect())
	o.sliders.Musica.value = 0.35
	await click(middle(o.mutes.Musica))
	var bus := AudioServer.get_bus_index("Musica")
	ok(AudioServer.is_bus_mute(bus) and is_equal_approx(Audio.me.volume.Musica, 0.35), "muto")
	await click(middle(o.mutes.Musica))
	ok(not AudioServer.is_bus_mute(bus), "muto non si toglie")
	await click(middle(o.mutes.Effetti))
	var nebula: Shader = load("res://shaders/nebula.gdshader")
	var full := nebula.code
	await click(middle(o.switches.sfondo))
	ok(not Settings.on("sfondo") and nebula.code != full, "sfondo leggero")
	Settings.load_all()  # come a un nuovo avvio
	var cfg := ConfigFile.new()
	cfg.load(Settings.file)
	ok(not Settings.on("sfondo") and Settings.on("scosse") and cfg.get_value("muto", "Effetti") == true and is_equal_approx(cfg.get_value("volume", "Musica"), 0.35), "opzioni non salvate")
	await click(middle(o.switches.sfondo))
	ok(nebula.code == full, "sfondo animato non torna")
	o.mutes.Effetti.button_pressed = true
	main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await process_frame
	ok(options_of(main) == null and main.screen != null, "Indietro non chiude le Opzioni")

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if not a.begins_with("--"):
			dir = a
	DB.user_file = "user://mazzi_test_esperto.json"
	var Main = load("res://ui/main.gd")
	Main.profile = "user://online_test_esperto_%d.cfg" % OS.get_process_id()
	DirAccess.remove_absolute(Main.profile)
	root.mode = Window.MODE_WINDOWED
	root.mouse_passthrough = true
	root.unfocusable = true  # le altre finestre di prova non le rubano i clic
	await load("res://tests/window.gd").fit(root, Vector2i(1600, 900))  # 16:9: nessun margine ai lati
	load("res://ui/settings.gd").file = "user://impostazioni_test_%d.cfg" % OS.get_process_id()
	load("res://ui/updater.gd").source = "no"
	var main = load("res://ui/main.tscn").instantiate()
	root.add_child(main)
	await process_frame  # il menu carica le impostazioni
	load("res://ui/settings.gd").confirm = false  # la conferma ha la sua prova, confirm_ui.gd
	await shot("menu")
	await _options(main)
	load("res://ui/settings.gd").confirm = false
	main.show_expert()
	await wait(0.2)
	# Numeri liberi: clic vero su +
	var st = main.screen.steppers.tokens
	await click(st.buttons[1].get_global_rect().get_center())
	ok(main.expert.tokens == 11, "il + non cambia i Token: %s" % main.expert.tokens)
	await shot("esperto")
	var cfg := ConfigFile.new()
	cfg.load(Main.profile)
	ok(cfg.get_value("esperto", "valori", {}).get("tokens") == 11, "valori non salvati")
	main.save_nick("Prova")
	cfg.load(Main.profile)
	ok(cfg.get_value("esperto", "valori", {}).get("tokens") == 11, "salvare il nome cancella gli altri valori")
	ok(Main.Expert.clean({"tokens": 5000, "goal": "x", "debug": 3}).tokens == 99, "valori salvati non ripuliti")
	await main.screen.check()
	ok(main.screen.report.get_parsed_text().contains("Nessun errore del motore"), "controllo completo: " + main.screen.report.get_parsed_text().right(300))
	await shot("controllo")
	# Duello con regole libere e debug
	main.expert.merge({"tokens": 40, "foe_tokens": 7, "hand": 8, "goal": 12, "step": 2, "debug": true, "number": 77}, true)
	main.opts.merge({"mine": 0, "foe": 1}, true)
	main.start_expert()
	await process_frame
	var s = main.screen
	s.speed = 4.0
	ok(s.duel.sides[0].avail == 40 and s.duel.sides[1].avail == 7 and s.duel.step_value() == 2, "regole non applicate")
	var order: Array = s.duel.sides[0].deck.map(func(c): return c.id)
	ok(s.Duel.new(s.decks[0], s.decks[1], s.rules, 77).sides[0].deck.slice(0, 12).map(func(c): return c.id) == order.slice(0, 12), "la partita non si ripete")
	await my_turn(s)
	ok(s.duel.sides[0].hand.size() == 8, "carte in mano %d" % s.duel.sides[0].hand.size())
	# Debug: Token, carta nuova, carta sul campo avversario
	s.panel._set_tokens(50, 0)
	s.panel.add_card("26_BLUE", [0, -1])
	s.panel.add_card("28_GREEN", [1, 1])
	s.panel.marker.step(1)
	ok(s.duel.sides[0].avail == 50 and s.duel.sides[0].hand.back().id == "26_BLUE" and s.duel.sides[1].slots[1].id == "28_GREEN" and s.duel.marker == 1, "modifiche debug")
	s.panel.find_children("*", "CheckButton", true, false)[0].button_pressed = true
	await wait(0.5)
	await shot("debug_2d")
	# Vista 3D a partita in corso
	s.set_view(true)
	await wait(0.6)
	ok(s.views[s.duel.sides[1].slots[1]].face, "carta avversaria non visibile")
	s.panel.hide()
	await shot("3d_mano")
	# Opzioni durante il duello: tutto leggero, poi vista e ritorno
	if s.Style.touch():
		s._toggle_menu()
		await wait(0.4)
	await press(s, "Opzioni")
	var o := options_of(s)
	ok(o != null and o.view.button_pressed, "Opzioni nel duello")
	await shot("opzioni_duello")
	await press(o, "Spegni tutti gli effetti")
	ok(not o._any() and o.all_btn.text.begins_with("Accendi"), "spegni tutti")
	await click(middle(o.view))
	await wait(0.2)
	ok(s.deep == null and not main.three, "vista 3D dalle Opzioni")
	await click(middle(o.view))
	await press(o, "Chiudi")
	ok(options_of(s) == null and s.deep != null and s.placing, "chiusura Opzioni")
	var before: int = s.fx.get_child_count()
	s.fx.burst(Vector2(900, 500), Color.WHITE)
	s.fx.shockwave(Vector2(900, 500))
	s.fx.shake = 30.0
	await process_frame
	ok(s.fx.get_child_count() == before and not s.fx.wave.visible and s.stage.position == Vector2.ZERO, "effetti spenti che partono lo stesso")
	s.fx.shake = 0.0
	await wait(0.6)
	await shot("3d_leggero")
	s.set_view(false)
	await wait(0.5)
	await shot("2d_leggero")
	s.set_view(true)
	await wait(0.6)
	for e in s.Options.Settings.EFFECTS:
		s.Options.Settings.set_effect(e, true)
	for p in [Vector2(500, 300), Vector2(960, 540), Vector2(1400, 800)]:
		ok(s.deep.unproject(s.deep.project(p)).distance_to(p) < 0.5, "andata e ritorno di %s" % p)
	# Trascina dalla mano a uno slot del tavolo inclinato
	var card = s.duel.sides[0].hand[0]
	var from: Vector2 = s._c(s.views[card])
	var up := Vector2(0, s.Style.px(0, 110))
	button(from, true)
	await move(from, s._at(s._slot_pos(0, 2)) + up)
	ok(s.dragged == card, "3D: trascinamento non iniziato")
	await shot("3d_trascino")
	button(s._at(s._slot_pos(0, 2)) + up, false)
	await wait(0.5)
	ok(s.duel.sides[0].slots[2] == card, "3D: carta non giocata")
	await my_turn(s)
	# Clic sulla carta, poi clic sullo slot
	card = s.duel.sides[0].hand[0]
	await click(s._c(s.views[card]))
	ok(s.selected == card, "3D: clic in mano")
	await wait(0.4)
	await click(s._at(s._slot_pos(0, 0)))
	await wait(0.5)
	ok(s.duel.sides[0].slots[0] == card, "3D: clic sullo slot")
	await my_turn(s)
	# Il mouse su una carta del tavolo la mostra a sinistra, con il calcolo del Valore
	var there = s.duel.sides[1].slots[1]
	there.face_up = true
	s._refresh()
	await wait(0.4)
	s.zoom_text.text = ""
	var at: Vector2 = s._at(s._slot_pos(1, 1))
	await move(at + Vector2(300, 0), at, false)
	ok(s.zoom_text.text.contains("Golem Galattico") and s.zoom_text.text.contains("VALORE ORA"), "3D: lettura sul tavolo: " + s.zoom_text.text.left(60))
	await shot("3d_lettura")
	there.face_up = false
	# Avanti e indietro tra le viste, poi turno completo con i controlli
	s.set_view(false)
	await wait(0.3)
	ok(s.deep == null and s._c(s.views[there]).distance_to(s._slot_pos(1, 1)) < 3.0, "ritorno in 2D")
	s.set_view(true)
	s.answered.emit(null)
	var t0 := Time.get_ticks_msec()
	var n := 0
	while s.duel.turn == 1 and Time.get_ticks_msec() - t0 < 20000:
		await process_frame
		if s.modal.visible:
			s.answered.emit(0)
		if s.fx.shake > 6.0 and n < 2 and dir != "":
			n += 1
			await shot("3d_scontro%d" % n)
			await wait(0.3)
	ok(s.tested > 10 and s.problems.is_empty(), "controlli in partita: %d, %s" % [s.tested, s.problems.keys()])
	# Il controllore deve accorgersi di un guasto vero
	await my_turn(s)
	s.duel.sides[0].hand.pop_back()
	s.duel.sides[1].avail = -1
	ok(Checker.duel_errors(s.duel, s.want).size() >= 2, "il controllore non vede i guasti")
	s.duel.sides[1].avail = 0
	s.panel._changed("prova")
	# Riordino del Delfino sul tavolo inclinato
	s.duel.aborted = true
	s.answered.emit(null)
	await wait(0.6)
	var table = s.Duel.new([], [], {}, 1)
	table.agents = s.duel.agents
	table.turn = 1
	s.duel = table
	s.debug = false
	for x in [[0, 0, "06_BLUE"], [0, 1, "28_GREEN"], [0, 2, "09_RED"], [1, 0, "14_BLUE"], [1, 1, "12_RED"]]:
		var k := Card.new(x[2], DB.cards()[x[2]], x[0])
		k.face_up = true
		table.sides[x[0]].slots[x[1]] = k
	s._refresh()
	await wait(0.5)
	var mine: Array = table.sides[0].slots
	var a = mine[0]
	var c = mine[2]
	table.Effects._dolphin(table, 0, a)
	await wait(0.3)
	s.answered.emit(1)
	await wait(0.4)
	await click(s._at(s._slot_pos(0, 0)))
	await wait(0.3)
	await click(s._at(s._slot_pos(0, 2)))
	await wait(0.4)
	ok(mine[0] == c and mine[2] == a, "3D: scambio con i clic")
	from = s._at(s._slot_pos(0, 0))
	button(from, true)
	await move(from, s._at(s._slot_pos(0, 1)) + up)
	button(s._at(s._slot_pos(0, 1)) + up, false)
	await wait(0.4)
	ok(mine[1] == c, "3D: scambio trascinando")
	await shot("3d_delfino")
	s.answered.emit(0)
	await wait(0.3)
	# Formicidae: due carte con lo stesso nome, si sceglie sul tavolo. Prima in 3D, poi in 2D.
	for flat in [false, true]:
		s.set_view(not flat)
		for p in 2:
			for i in 3:
				table.sides[p].slots[i] = null
		var on := {}
		for x in [[0, 0, "05_BLUE"], [0, 2, "28_GREEN"], [1, 0, "28_GREEN"], [1, 1, "12_RED"]]:
			var k := Card.new(x[2], DB.cards()[x[2]], x[0])
			k.face_up = true
			table.sides[x[0]].slots[x[1]] = k
			on[[x[0], x[1]]] = k
		s._refresh()
		await wait(0.5)
		var mine2 = on[[0, 2]]
		var foe2 = on[[1, 0]]
		var red = on[[1, 1]]
		var name := "2D" if flat else "3D"
		table.Effects.on_reveal(table, 0, on[[0, 0]])
		await wait(0.4)
		await click(s._at(s._slot_pos(0, 2)))
		await wait(0.2)
		ok(s.swap_first == mine2, name + ": prima carta di Formicidae")
		await click(s._at(s._slot_pos(1, 1)))
		await wait(0.5)
		ok(table.sides[1].slots[1] == mine2 and table.sides[0].slots[2] == red, name + ": anteprima dello scambio")
		s.answered.emit(1)  # ricomincia
		await wait(0.5)
		ok(table.sides[0].slots[2] == mine2 and table.sides[1].slots[1] == red, name + ": ricomincia non rimette a posto")
		# Trascinando la gemella avversaria sulla mia
		var a1: Vector2 = s._at(s._slot_pos(1, 0))
		var b1: Vector2 = s._at(s._slot_pos(0, 2)) + up
		button(a1, true)
		await move(a1, b1)
		var held: bool = s.dragged == foe2
		var over: Vector2 = s.views[foe2].center()
		button(b1, false)
		ok(held and s.swap_done >= 0, "%s: scambio trascinando (presa %s, lasciata a %s)" % [name, held, over])
		await wait(0.5)
		await shot("formicidae_" + name)
		s.answered.emit(0)
		await wait(0.5)
		ok(table.sides[0].slots[2] == foe2 and table.sides[1].slots[0] == mine2 and s.swap_pairs.is_empty(), name + ": scambio confermato")
		table.Effects.on_reveal(table, 0, on[[0, 0]])
		await wait(0.3)
		await click(s._at(s._slot_pos(0, 2)))
		await click(s._at(s._slot_pos(1, 1)))
		s.answered.emit(2)
		await wait(0.4)
		ok(table.sides[0].slots[2] == foe2 and table.sides[1].slots[1] == red, name + ": nessuno scambio")
	# Fisk: solo le avversarie. Canguro: una mia Vuoto con una avversaria.
	s.set_view(true)
	for x in [["18_GREEN", [1, 0], [1, 2], [0, 1]], ["17_RED", [0, 2], [1, 2], [0, 1]]]:
		for p in 2:
			for i in 3:
				table.sides[p].slots[i] = null
		for y in [[0, 0, x[0]], [0, 1, "28_GREEN"], [0, 2, "01_VOID"], [1, 0, "12_RED"], [1, 2, "12_RED"]]:
			var k := Card.new(y[2], DB.cards()[y[2]], y[0])
			k.face_up = true
			table.sides[y[0]].slots[y[1]] = k
		s._refresh()
		await wait(0.5)
		var one = table.sides[x[1][0]].slots[x[1][1]]
		var two = table.sides[x[2][0]].slots[x[2][1]]
		var other = table.sides[x[3][0]].slots[x[3][1]]
		table.Effects.on_reveal(table, 0, table.sides[0].slots[0])
		await wait(0.4)
		ok(s.views[one].draggable and s.views[two].draggable and not s.views[other].draggable, x[0] + ": carte evidenziate")
		await click(s._at(s._slot_pos(x[3][0], x[3][1])))
		ok(s.swap_first == null, x[0] + ": accetta una carta non valida")
		await click(s._at(s._slot_pos(x[1][0], x[1][1])))
		await click(s._at(s._slot_pos(x[3][0], x[3][1])))
		ok(s.swap_first == one and s.swap_done == -1, x[0] + ": scambio non valido")
		await shot("scambio_" + x[0])
		await click(s._at(s._slot_pos(x[2][0], x[2][1])))
		s.answered.emit(0)
		await wait(0.4)
		ok(table.sides[x[2][0]].slots[x[2][1]] == one and table.sides[x[1][0]].slots[x[1][1]] == two, x[0] + ": scambio confermato")
	# Serpente: la carta che diventa Vuoto si clicca sul tavolo, mia o avversaria
	for sure in [false, true]:
		load("res://ui/settings.gd").confirm = sure
		for p in 2:
			for i in 3:
				table.sides[p].slots[i] = null
		for y in [[0, 0, "19_RED"], [0, 2, "01_VOID"], [1, 0, "12_RED"], [1, 2, "12_RED"]]:
			var k := Card.new(y[2], DB.cards()[y[2]], y[0])
			k.face_up = true
			table.sides[y[0]].slots[y[1]] = k
		s._refresh()
		await wait(0.5)
		var victim = table.sides[1].slots[2]
		table.Effects.on_reveal(table, 0, table.sides[0].slots[0])
		await wait(0.4)
		ok(s.spots == [[-1, -1], [0, 0], [1, 0], [1, 2]], "Serpente: carte da scegliere %s" % [s.spots])
		await click(s._at(s._slot_pos(0, 2)))
		ok(not s.spots.is_empty(), "Serpente: una Vuoto non si sceglie")
		await click(s._at(s._slot_pos(1, 2)))
		await wait(0.2)
		if sure:
			ok(s.spot == 3 and not victim.as_void, "Serpente: prima della conferma e' solo scelta")
			await shot("serpente")
			s.answered.emit(3)
			await wait(0.3)
		ok(victim.as_void and not table.sides[1].slots[0].as_void and s.spots.is_empty(), "Serpente: la carta cliccata diventa Vuoto")
	load("res://ui/settings.gd").confirm = false
	# Attacchi grandi in 3D
	if dir != "":
		for i in 3:
			for p in 2:
				table.sides[p].slots[i] = null
		for x in [[0, 0, "32_RED", 0.55], [1, 2, "35_BLUE", 1.1]]:
			var k := Card.new(x[2], DB.cards()[x[2]], x[0])
			k.face_up = true
			table.sides[x[0]].slots[x[1]] = k
			s.speed = 1.0
			s.fx.speed = 1.0
			s._refresh()
			await wait(0.6)
			s._open_hit(k)
			await wait(x[3])
			await shot("3d_colpo_%d" % x[0])
			await wait(2.0)
			table.sides[x[0]].slots[x[1]] = null
	DirAccess.remove_absolute(Main.profile)
	DirAccess.remove_absolute(load("res://ui/settings.gd").file)
	print("%s esperto: %d controlli, %d falliti" % ["OK" if fails == 0 else "ERRORI", checks, fails])
	quit(1 if fails > 0 else 0)
