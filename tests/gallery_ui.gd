## Bacheca "Tutte le carte": si apre dal menu, si cerca, si ingrandisce e non tocca i mazzi.
## godot --path . --script res://tests/gallery_ui.gd -- [--touch] [cartella schermate]
extends SceneTree

const Style := preload("res://ui/style.gd")
const DB := preload("res://core/card_db.gd")
const Inspector := preload("res://ui/inspector.gd")
const Gallery := preload("res://ui/gallery.gd")
var bad := 0
var shots := ""
var main


func _initialize() -> void:
	root.unfocusable = true
	for a in OS.get_cmdline_user_args():
		if not a.begins_with("--"):
			shots = a
	_run()


func ok(good: bool, what: String) -> void:
	print(("OK       " if good else "FALLITO  ") + what)
	if not good:
		bad += 1


func shot(name: String) -> void:
	if shots != "":
		await create_timer(0.5).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s%s.png" % [shots, "touch_" if Style.touch() else "pc_", name])


func click(at: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.position = root.get_final_transform() * at
		e.global_position = e.position
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		Input.parse_input_event(e)
		await process_frame
		await process_frame


func press(text: String) -> void:
	for b in main.screen.find_children("*", "Button", true, false):
		if b.text == text and b.is_visible_in_tree():
			await click(b.get_global_rect().get_center())
			return
	ok(false, "manca il pulsante " + text)


func shown() -> Array:
	return main.screen.views.keys().filter(func(id): return main.screen.views[id].visible)


func zoomed() -> Array:
	return main.screen.get_children().filter(func(c): return c is Inspector and not c.is_queued_for_deletion())


func _run() -> void:
	var tag := "touch" if Style.touch() else "pc"
	DB.user_file = "user://mazzi_test_bacheca_%s.json" % tag
	load("res://ui/main.gd").profile = "user://online_test_bacheca_%s.cfg" % tag
	load("res://ui/settings.gd").file = "user://impostazioni_test_bacheca_%s.cfg" % tag
	load("res://net/account.gd").file = "user://account_test_bacheca_%s.cfg" % tag
	load("res://core/story.gd").file = "user://storia_test_bacheca_%s.json" % tag
	load("res://net/tuning.gd").folder = "user://test_bacheca_%s" % tag
	load("res://ui/updater.gd").source = "no"
	await load("res://tests/window.gd").fit(root, Vector2i(1600, 740 if Style.touch() else 900))
	main = load("res://ui/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(0.5).timeout
	await shot("menu")
	for b in main.screen.find_children("*", "Button", true, false):
		if b.is_visible_in_tree():
			ok(Rect2(-Style.margin, Vector2(1920, 1080) + 2 * Style.margin).encloses(b.get_global_rect()), "nel menu ci sta \"%s\"" % b.text)
	await press("Tutte le carte")
	var g = main.screen
	ok(g is Gallery, "si apre dal menu")
	ok(shown().size() == DB.cards().size() and g.state.text == "%d carte" % DB.cards().size(), "ci sono tutte: " + g.state.text)
	ok(range(DB.cards().size() - 8, DB.cards().size()).all(func(i): return g.views.find_key(g.grid.get_child(i)).ends_with("VOID")), "le Vuoto in fondo")
	ok(g.picked != "" and g.preview.visible, "una carta e' gia' mostrata")
	for t in ["Aggiungi", "Togli", "Salva", "Altro", "Aggiungi carte", "Chiudi", "Mazzi"]:
		ok(not g.find_children("*", "Button", true, false).any(func(b): return b.text == t and b.is_visible_in_tree()), "niente \"%s\"" % t)
	await create_timer(1.5).timeout
	await shot("bacheca")

	# un clic la mostra a sinistra, il secondo la ingrandisce
	var id: String = g.views.find_key(g.grid.get_child(2))
	await click(g.views[id].get_global_rect().get_center())
	ok(g.picked == id and zoomed().is_empty(), "un clic la mostra a sinistra")
	await click(g.views[id].get_global_rect().get_center())
	ok(zoomed().size() == 1, "il secondo la ingrandisce")
	await shot("grande")
	await create_timer(0.3).timeout
	await click(Vector2(200, 900))
	await create_timer(0.6).timeout
	ok(zoomed().is_empty(), "un clic la richiude")

	# filtri e ricerca
	await press("Vuoto")
	ok(shown().size() == 8 and shown().all(func(k): return k.ends_with("VOID")), "linguetta Vuoto")
	await press("Rosse")
	ok(shown().all(func(k): return DB.cards()[k].colore == "RED") and g.state.text == "%d carte" % shown().size(), "linguetta Rosse")
	await press("Tutte")
	g.search.text = "judas"
	g._apply_filter()
	ok("23_BLUE" in shown() and shown().size() < 5, "ricerca")
	g.search.text = "zzzz"
	g._apply_filter()
	ok(g.state.text == "Nessuna carta trovata", "ricerca vuota")
	g._pick("26_BLUE")
	ok(g.preview_text.text.contains("Mr. President") and g.preview_many.text == "Rara", "testo e rarita'")
	ok(g.deck.is_empty() and not FileAccess.file_exists(DB.user_file), "nessun mazzo toccato")
	await press("Indietro")
	ok(main.screen != g, "si torna al menu")
	print("bacheca: %s" % ("tutto OK" if bad == 0 else "%d FALLITI" % bad))
	quit(1 if bad else 0)
