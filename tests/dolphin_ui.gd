## Prova con clic veri sul tavolo: riordino del Delfino, scelta dello slot, elenco degli scarti.
## godot --path . --audio-driver Dummy --script res://tests/dolphin_ui.gd -- <cartella output>
extends SceneTree

const Card := preload("res://core/card.gd")
const DB := preload("res://core/card_db.gd")
var bad := 0

func click(at: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = at
		e.global_position = at
		root.push_input(e, true)
		await process_frame
	await create_timer(0.45).timeout

func press(s, text: String) -> void:
	for b in s.modal.find_children("*", "Button", true, false):
		if b.text == text and b.is_visible_in_tree():
			await click(b.get_global_rect().get_center())
			return
	bad += 1
	print("manca il pulsante ", text)

func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0] + "/" + name + ".png")

func ok(c: bool, what: String) -> void:
	if not c:
		bad += 1
		print("FALLITO: ", what)

## Master K: la carta avversaria da scartare si tocca sul tavolo; quella di fronte non si puo' scegliere.
func _master_k(s) -> void:
	var before: Array = [s.duel.sides[0].slots.duplicate(), s.duel.sides[1].slots.duplicate()]
	for x in [[true, 2], [false, 0], [true, -1]]:   # con la conferma, slot da colpire (-1 = nessuna)
		load("res://ui/settings.gd").confirm = x[0]
		s.set_view(x[1] == 0)
		var row := {}
		for y in [[0, 1, "37_GREEN"], [1, 0, "01_RED"], [1, 1, "12_RED"], [1, 2, "14_BLUE"]]:
			row[y[2]] = Card.new(y[2], DB.cards()[y[2]], y[0])
			row[y[2]].face_up = true
			s.duel.sides[y[0]].slots[y[1]] = row[y[2]]
		s._refresh()
		await create_timer(0.7).timeout
		s.duel.Effects._master_k(s.duel, 0, row["37_GREEN"])
		await create_timer(0.5).timeout
		await click(s._at(s._slot_pos(1, 1)))   # quella di fronte: non succede nulla
		ok(s.modal.visible and s.spot == -1, "Master K: quella di fronte non si sceglie")
		if x[1] < 0:
			await press(s, "Nessuna")
		else:
			await click(s._at(s._slot_pos(1, x[1])))
		if x[0]:
			await shot("master_k%d" % x[1])
			await press(s, "Conferma")
		await create_timer(0.5).timeout
		ok(s.spots.is_empty() and not s.modal.visible, "Master K: scelta chiusa")
		for i in [0, 2]:
			ok((s.duel.sides[1].slots[i] == null) == (i == x[1]), "Master K: slot %d dopo %s" % [i, x])
		ok((s.duel.sides[0].slots[1] == null) == (x[1] >= 0), "Master K scartato %s" % [x])
	s.set_view(false)
	for p in 2:
		s.duel.sides[p].discard.clear()
		for i in 3:
			s.duel.sides[p].slots[i] = before[p][i]
	s._refresh()
	await create_timer(0.5).timeout


## Snatcher: lo scontro da annullare si sceglie toccando la carta avversaria, poi si decide se eliminare la propria.
func _snatcher(s) -> void:
	var UI = load("res://ui/settings.gd")
	var before: Array = [s.duel.sides[0].slots.duplicate(), s.duel.sides[1].slots.duplicate()]
	for y in [[0, 0, "04_BLACK"], [0, 1, "01_RED"], [0, 2, ""], [1, 0, "14_BLUE"], [1, 1, "12_RED"], [1, 2, "14_BLUE"]]:
		var k = null
		if y[2] != "":
			k = Card.new(y[2], DB.cards()[y[2]], y[0])
			k.face_up = true
		s.duel.sides[y[0]].slots[y[1]] = k
	UI.confirm = true
	s._refresh()
	var dark := func() -> float: return float(s.sky.material.get_shader_parameter("evil"))
	await create_timer(1.8).timeout
	ok(dark.call() == 1.0, "una Nera in campo incupisce lo sfondo")
	var beat := func() -> float: return load("res://ui/audio.gd").me.decks[0].pitch_scale
	ok(absf(beat.call() - s.SLOW) < 0.01, "e rallenta la musica: %s" % beat.call())
	await shot("nera")
	for m in [4, -4]:
		s.duel.marker = m
		s._refresh()
		await create_timer(1.8).timeout
		ok(dark.call() == 0.0, "non quando si sta per vincere o perdere: %d" % m)
		ok(absf(beat.call() - 1.0) < 0.01, "musica di nuovo normale")
	s.duel.marker = 0
	s.info = {"ladder": {}}
	s._refresh()
	await create_timer(1.8).timeout
	ok(absf(dark.call() - 0.35) < 0.01, "nella Scalata appena un po'")
	ok(absf(beat.call() - 1.0) < 0.01, "nella Scalata la musica non rallenta")
	s.sky.material.set_shader_parameter("rank", 1.0)
	s.sky.material.set_shader_parameter("rainbow", 1.0)
	await shot("nera_maestro")
	s.sky.material.set_shader_parameter("rank", 0.0)
	s.info = {}
	s.duel.Effects._snatch(s.duel, 0, s.duel.sides[0].slots[0])
	await create_timer(0.5).timeout
	await click(s._at(s._slot_pos(1, 2)))
	ok(s.spot == -1, "Snatcher: contro uno slot vuoto non c'e' scontro")
	await click(s._at(s._slot_pos(1, 1)))
	await shot("snatcher1")
	await press(s, "Conferma")
	await create_timer(0.6).timeout
	ok(s.duel.cancelled == [1], "Snatcher: scontro annullato %s" % [s.duel.cancelled])
	await shot("snatcher2")
	await press(s, "Si'")
	await press(s, "Conferma")
	await create_timer(0.8).timeout
	ok(s.duel.sides[0].slots[1] == null and s.duel.sides[0].removed.size() == 1 and not s.modal.visible, "Snatcher: carta eliminata")
	s.duel.cancelled = []
	s.duel.sides[0].removed.clear()
	for p in 2:
		for i in 3:
			s.duel.sides[p].slots[i] = before[p][i]
	UI.confirm = false
	s._refresh()


func _initialize() -> void:
	await preload("res://tests/window.gd").fit(root, Vector2i(1600, 900))
	root.mouse_passthrough = true  # il mouse vero non disturba la prova
	root.unfocusable = true  # le altre finestre di prova non le rubano i clic
	load("res://ui/main.gd").profile = "user://online_test_tavolo_%d.cfg" % OS.get_process_id()  # tutto suo: la prova accende la vista 3D
	load("res://ui/settings.gd").file = "user://impostazioni_test_%d.cfg" % OS.get_process_id()
	load("res://ui/updater.gd").source = "no"
	var main = load("res://ui/main.tscn").instantiate()
	root.add_child(main)
	await process_frame  # il menu carica le impostazioni
	load("res://ui/settings.gd").confirm = false  # la conferma ha la sua prova, confirm_ui.gd
	await process_frame
	main.start_duel()
	var s = main.screen
	while not s.modal.visible:
		await process_frame
	# Ferma la partita vera e usa un tavolo nuovo, senza turni in corso.
	s.duel.aborted = true
	s.answered.emit(0)
	await create_timer(0.3).timeout
	var table = s.Duel.new([], [], {}, 1)
	table.agents = s.duel.agents
	table.watcher = s
	table.turn = 1
	s.duel = table
	var c := {}
	for x in [[0, 0, "06_BLUE"], [0, 1, "28_GREEN"], [0, 2, "09_RED"], [1, 0, "14_BLUE"], [1, 1, "12_RED"]]:
		var k := Card.new(x[2], DB.cards()[x[2]], x[0])
		k.face_up = true
		s.duel.sides[x[0]].slots[x[1]] = k
		c[x[2]] = k
	var mine: Array = s.duel.sides[0].slots
	var foe: Array = s.duel.sides[1].slots
	s._refresh()
	await create_timer(0.6).timeout
	# Le mie: scambio, ricomincio, scambio di nuovo, confermo.
	s.duel.Effects._dolphin(s.duel, 0, c["06_BLUE"])
	await create_timer(0.4).timeout
	await shot("delfino1")
	await press(s, "Riordina le mie carte")
	await click(s._slot_pos(0, 0))
	await shot("delfino2")
	await click(s._slot_pos(0, 1))
	ok(mine[0] == c["28_GREEN"] and mine[1] == c["06_BLUE"], "scambio delle mie")
	await press(s, "Ricomincia")
	ok(mine[0] == c["06_BLUE"], "ricomincia")
	await click(s._slot_pos(0, 1))
	await click(s._slot_pos(0, 2))
	await press(s, "Conferma")
	await create_timer(0.6).timeout
	ok(mine == [c["06_BLUE"], c["09_RED"], c["28_GREEN"]], "conferma")
	ok(s.arranging == -1 and not s.modal.visible, "riordino chiuso")
	# Le avversarie, usando lo slot libero.
	s.duel.Effects._dolphin(s.duel, 0, c["06_BLUE"])
	await create_timer(0.4).timeout
	await press(s, "Riordina le carte avversarie")
	await click(s._slot_pos(1, 0))
	await shot("delfino3")
	await click(s._slot_pos(1, 2))
	await press(s, "Conferma")
	await create_timer(0.6).timeout
	ok(foe == [null, c["12_RED"], c["14_BLUE"]], "avversaria nello slot libero")
	# Nessun cambio.
	s.duel.Effects._dolphin(s.duel, 0, c["06_BLUE"])
	await create_timer(0.4).timeout
	await press(s, "Non cambiare nulla")
	ok(foe == [null, c["12_RED"], c["14_BLUE"]] and not s.modal.visible, "nessun cambio")
	# Guardiano della Soglia: lo slot si sceglie sul tavolo, vuoto o occupato, o dai pulsanti.
	var UI = load("res://ui/settings.gd")
	for x in [[1, 0, true], [1, 2, false], [0, 0, true]]:   # lato, slot, con la conferma
		UI.confirm = x[2]
		s.duel.next_blocked = []
		s.duel.Effects._block(s.duel, 0, c["06_BLUE"])
		await create_timer(0.4).timeout
		ok(s.spots.size() == 6, "sei slot tra cui scegliere")
		await click(s._slot_pos(x[0], x[1]))
		if x[2]:
			ok(s.spots[s.spot] == [x[0], x[1]], "slot illuminato")
			await shot("guardiano%d%d" % [x[0], x[1]])
			await press(s, "Conferma")
		await create_timer(0.3).timeout
		ok(s.duel.next_blocked == [[x[0], x[1]]] and s.spots.is_empty(), "bloccato %s: %s" % [x, s.duel.next_blocked])
	await _master_k(s)
	await _snatcher(s)
	s.duel.next_blocked = []
	UI.confirm = false
	s.duel.Effects._block(s.duel, 0, c["06_BLUE"])
	await create_timer(0.4).timeout
	await press(s, "Avversario a sinistra")
	ok(s.duel.next_blocked == [[1, 0]], "dai pulsanti: %s" % [s.duel.next_blocked])
	ok(s._slot_name(s._from_my_side("Slot 1 avversario (occupato)")) == "Tuo a destra (occupato)", "la scelta avversaria vista da qui")
	# Scarti: un clic li elenca, i miei e i suoi, anche in 3D. I mazzi non si aprono.
	for x in [[0, ["06_BLUE", "28_GREEN", "28_GREEN"]], [1, ["12_RED"] ]]:
		for id in x[1]:
			s.duel.sides[x[0]].discard.append(Card.new(id, DB.cards()[id], x[0]))
	for i in 20:
		s.duel.sides[0].deck.append(Card.new("09_RED", DB.cards()["09_RED"], 0))
	for deep in [false, true]:
		s.set_view(deep)
		s._refresh()
		await create_timer(0.5).timeout
		for p in 2:
			await click(s._at(s.lay.deck[p]))
			ok(not is_instance_valid(s.heap_view), "il mazzo non si apre")
			await click(s._at(s.lay.pile[p]))
			ok(is_instance_valid(s.heap_view), "scarti aperti %s %s" % [p, deep])
			if not is_instance_valid(s.heap_view):
				continue
			var want: Array = ["28_GREEN", "28_GREEN", "06_BLUE"] if p == 0 else ["12_RED"]
			ok(s.heap_view.who == p and s.heap_view.ids == want, "scarti giusti: %s" % [s.heap_view.ids])
			await shot("scarti%d%s" % [p, "_3d" if deep else ""])
			if p == 0 and not deep:   # carta in grande, poi una carta in piu' mentre e' aperta
				await click(s.heap_view.flow.get_child(0).get_global_rect().get_center())
				var big = s.heap_view.get_children().filter(func(n): return n is ColorRect)
				ok(big.size() == 1, "carta in grande")
				await click(Vector2(900, 1000))
				ok(s.heap_view.get_children().filter(func(n): return n is ColorRect).is_empty(), "carta richiusa")
				s.duel.sides[0].discard.append(Card.new("12_RED", DB.cards()["12_RED"], 0))
				s._refresh()
				ok(s.heap_view.ids[0] == "12_RED" and s.heap_view.ids.size() == 4, "elenco aggiornato")
				s.duel.sides[0].discard.pop_back()
				s._refresh()
				await process_frame
			for b in s.heap_view.find_children("*", "Button", true, false):
				if b.text == "Chiudi":
					await click(b.get_global_rect().get_center())
			ok(not is_instance_valid(s.heap_view), "scarti chiusi")
		await shot("tavolo_scarti%s" % ("_3d" if deep else ""))
	s.duel.sides[1].discard.clear()
	s._refresh()
	await click(s._at(s.lay.pile[1]))
	ok(is_instance_valid(s.heap_view) and "nessuna carta" in s.heap_view.head.text, "scarti vuoti")
	print("OK" if bad == 0 else "FALLITO", " delfino")
	DirAccess.remove_absolute(load("res://ui/main.gd").profile)
	quit(bad)
