## Prova il riordino del Delfino con clic veri sul tavolo.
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

func _initialize() -> void:
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1920, 1080)
	root.mouse_passthrough = true  # il mouse vero non disturba la prova
	root.unfocusable = true  # le altre finestre di prova non le rubano i clic
	load("res://ui/main.gd").profile = "user://online_test_nessuno.cfg"  # non le impostazioni vere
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
	s.duel.next_blocked = []
	UI.confirm = false
	s.duel.Effects._block(s.duel, 0, c["06_BLUE"])
	await create_timer(0.4).timeout
	await press(s, "Avversario a sinistra")
	ok(s.duel.next_blocked == [[1, 0]], "dai pulsanti: %s" % [s.duel.next_blocked])
	ok(s._slot_name(s._from_my_side("Slot 1 avversario (occupato)")) == "Tuo a destra (occupato)", "la scelta avversaria vista da qui")
	print("OK" if bad == 0 else "FALLITO", " delfino")
	quit(bad)
