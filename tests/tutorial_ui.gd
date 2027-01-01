## Gioca tutto il tutorial con clic veri, seguendo solo cio' che indica il fumetto, e prova a disobbedire.
## godot --path . --audio-driver Dummy --script res://tests/tutorial_ui.gd -- [--touch] [--deep] [--fast] [cartella schermate]
extends SceneTree

const Style := preload("res://ui/style.gd")
var dir := ""
var bad := 0
var g
var s


func ok(c: bool, what: String) -> void:
	if not c:
		bad += 1
		print("FALLITO: ", what)


func shot(name: String) -> void:
	if dir != "":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("%s/%s.jpg" % [dir, name])


func click(at: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = at
		e.global_position = at
		root.push_input(e, true)
		await process_frame


func button(where: Node, text: String) -> Button:
	for b in where.find_children("*", "Button", true, false):
		if b.text == text and b.is_visible_in_tree():
			return b
	return null


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	for a in args:
		if not a.begins_with("--"):
			dir = a
	root.mouse_passthrough = true
	root.unfocusable = true
	var Main = load("res://ui/main.gd")
	var UI = load("res://ui/settings.gd")
	Main.profile = "user://online_test_tutorial_%d.cfg" % OS.get_process_id()
	UI.file = "user://impostazioni_test_tutorial_%d.cfg" % OS.get_process_id()
	load("res://net/account.gd").file = "user://account_test_%d.cfg" % OS.get_process_id()
	load("res://core/story.gd").file = "user://storia_test_tutorial_%d.json" % OS.get_process_id()
	load("res://ui/updater.gd").source = "no"
	await load("res://tests/window.gd").fit(root, Vector2i(1600, 740) if Style.touch() else Vector2i(1600, 900))
	var main = load("res://ui/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(0.3).timeout
	var all := Rect2(0, 0, 1920, 1080).grow(1).merge(Style.full())
	for t in ["Gioca il tutorial", "Come si gioca", "Opzioni", "Esci"]:
		var b := button(main, t)
		ok(b != null and all.encloses(b.get_global_rect()) and b.size.x >= b.get_minimum_size().x, "nel menu: " + t)
	ok(button(main, "Gioca il tutorial").has_node("Luce"), "pulsante illuminato se non l'hai mai fatto")
	await shot("menu")
	# La proposta del primo avvio
	main.offer_tutorial()
	await create_timer(0.3).timeout
	await shot("proposta")
	UI.confirm = not "--fast" in args
	UI.speed = 4.0
	main.three = "--deep" in args
	await click(button(main, "Gioca il tutorial") .get_global_rect().get_center() if not _dialog(main) else _dialog(main).get_global_rect().get_center())
	await create_timer(0.3).timeout
	s = main.screen
	g = s.guide
	ok(g != null, "tutorial aperto")
	if g == null:
		quit(1)
		return
	s._set_speed(12.0)
	all.position += main.global_position
	var seen := []
	var marks := {}
	var tried := {}
	var end := Time.get_ticks_msec() + 55000
	while s.duel.turn < g.FREE_FROM and Time.get_ticks_msec() < end:
		await process_frame
		marks[s.duel.turn] = s.duel.marker
		if g.mode == "" and s.modal.visible:   # dal turno 4 la pesca e' libera
			ok(s.duel.turn >= 4, "una domanda senza fumetto al turno %d" % s.duel.turn)
			s.answered.emit(s.duel.turn % 2)
			await create_timer(0.1).timeout
		if g.mode == "" or not g.balloon.visible or g.balloon.modulate.a < 1.0:
			continue
		if not g.words.text in seen:
			seen.append(g.words.text)
			await process_frame
			await process_frame
			var b: Rect2 = g.balloon.get_global_rect()
			ok(all.encloses(b), "fumetto dentro lo schermo: %s %s" % [b, g.words.text])
			ok(not b.intersects(Rect2(g.spot.position + g.global_position, g.spot.size)), "il fumetto copre cio' che indica: " + g.words.text)
			ok(not s.modal.visible or not b.intersects(s.modal.get_global_rect()), "il fumetto copre la domanda: " + g.words.text)
			await shot("%02d" % seen.size())
		if g.mode == "act" and s.placing and not tried.has(s.duel.turn):   # disobbedire non serve a niente
			tried[s.duel.turn] = true
			var hand: Array = s.duel.sides[0].hand
			var right = s.selected
			for c in [hand[-1], hand[0]]:
				if c.id != g.MY_PLAY[s.duel.turn][0] and not c.is_void:
					await click(s._c(s.views[c]))
					await click(s.pass_btn.get_global_rect().get_center())
					ok(s.selected == right and not s.passing, "si sceglie solo la carta della lezione")
		elif g.mode == "act" or g.mode == "tell":
			var words: String = g.words.text
			var at: Vector2 = g.go.get_global_rect().get_center() if g.mode == "tell" else g.aim.call().get_center()
			g.since = 0   # senza aspettare la pausa contro i doppi clic
			if g.mode != "" and g.words.text == words:
				await click(at)
				await create_timer(0.1).timeout
	ok(s.duel.turn == g.FREE_FROM, "arrivato al turno %d" % s.duel.turn)
	ok(marks.get(2) == 2 and marks.get(3) == 3 and marks.get(4) == 3 and marks.get(5) == 3, "sfera turno per turno: %s" % marks)
	ok(seen.size() >= 29, "fumetti letti: %d" % seen.size())
	ok(seen.filter(func(t): return "Clicca e conferma" in t and ("spegni" if UI.confirm else "accendi") in t).size() == 1, "si dice che \"Clicca e conferma\" si cambia nelle Opzioni")
	ok(s.duel.sides[0].slots[0] == null and s.duel.sides[1].slots[0] != null and s.duel.sides[1].slots[0].id == "13_GREEN", "campo pronto per il finale")
	# Da qui si gioca davvero: una mossa qualsiasi finche' non finisce
	var picks := RandomNumberGenerator.new()
	while s.duel.winner == -2 and Time.get_ticks_msec() < end:
		await process_frame
		if g.mode == "tell" and g.balloon.modulate.a >= 1.0:
			await shot("finale%d" % g.words.text.length())
			g.since = 0
			await click(g.go.get_global_rect().get_center())
		elif s.modal.visible:
			s.answered.emit(0)
			await create_timer(0.1).timeout
		elif s.placing and g.mode == "":
			var plays: Array = s.duel.legal_plays(0)
			s.answered.emit(plays[picks.randi() % plays.size()])
			await create_timer(0.1).timeout
	ok(s.duel.winner != -2, "partita finita")
	while (not s.modal.visible or button(s.modal, "Menu") == null) and Time.get_ticks_msec() < end + 8000:
		await process_frame
	await create_timer(0.3).timeout
	await shot("fine")
	ok(button(s.modal, "Vai alla Storia" if s.duel.winner == 0 else "Rifai il tutorial") != null, "finestra finale")
	await click(button(s.modal, "Menu").get_global_rect().get_center())
	await create_timer(0.3).timeout
	ok(main.screen != s and button(main, "Gioca il tutorial") != null, "ritorno al menu")
	ok(not button(main, "Gioca il tutorial").has_node("Luce"), "tutorial fatto: pulsante normale")
	var again := ConfigFile.new()
	again.load(Main.profile)
	ok(again.get_value("tutorial", "fatto", false) == true, "resta ricordato al prossimo avvio")
	await shot("menu_dopo")
	# Uscire a meta'
	main.start_tutorial()
	s = main.screen
	g = s.guide
	while g.mode != "tell" or g.balloon.modulate.a < 1.0:
		await process_frame
	await click(g.skip.get_global_rect().get_center())
	await create_timer(0.3).timeout
	var out := button(s, "Esci")
	ok(out != null, "chiede conferma prima di uscire")
	if out != null:
		await click(out.get_global_rect().get_center())
		await create_timer(0.3).timeout
		ok(main.screen != s, "uscito dal tutorial")
	for f in [Main.profile, UI.file]:
		DirAccess.remove_absolute(f)
	print("OK tutorial" if bad == 0 else "FALLITO tutorial", " fumetti ", seen.size(), " sfera ", marks)
	quit(1 if bad else 0)


## Il pulsante della finestra di proposta, che sta sopra a quello del menu.
func _dialog(main) -> Button:
	var last: Node = main.get_child(main.get_child_count() - 1)
	return button(last, "Gioca il tutorial")
