## Menu e Duello Libero: pulsanti dentro lo schermo, regole, modalita' veloci, salvate e ricordate.
## godot --path . --script res://tests/free_ui.gd -- [--touch] [cartella schermate]
extends SceneTree

const Style := preload("res://ui/style.gd")
const DB := preload("res://core/card_db.gd")
const Inspector := preload("res://ui/inspector.gd")
const Free := preload("res://ui/free_duel.gd")
const Options := preload("res://ui/options.gd")
const Main := preload("res://ui/main.gd")
const Updater := preload("res://ui/updater.gd")
const Settings := preload("res://ui/settings.gd")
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
	for b in main.find_children("*", "Button", true, false):
		if b.text == text and b.is_visible_in_tree():
			await click(b.get_global_rect().get_center())
			return
	ok(false, "manca il pulsante " + text)


func tile(name_: String) -> Button:
	for b in main.screen.tiles.get_children():
		if b.find_children("*", "Label", true, false).any(func(l): return l.text == name_):
			return b
	return null


func tap(c: Control) -> void:
	await click(c.get_global_rect().get_center())


func inside(what: String) -> void:
	var all := Rect2(Vector2.ZERO, Style.SIZE).grow(1)
	var out: Array = main.screen.find_children("*", "Control", true, false).filter(func(c):
		return (c is Button or c is OptionButton) and c.is_visible_in_tree() and not all.encloses(Rect2(c.global_position - main.global_position, c.size)))
	ok(out.is_empty(), what + ": tutto dentro lo schermo " + str(out.map(func(c): return c.text)))


func _start() -> void:
	main = load("res://ui/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(0.3).timeout


func _run() -> void:
	var tag := "touch" if Style.touch() else "pc"
	Main.profile = "user://online_test_libero_%s.cfg" % tag
	Settings.file = "user://impostazioni_test_libero_%s.cfg" % tag
	DB.user_file = "user://mazzi_test_libero_%s.json" % tag
	Updater.source = "no"
	DirAccess.remove_absolute(Main.profile)
	await load("res://tests/window.gd").fit(root, Vector2i(1560, 720) if Style.touch() else Vector2i(1600, 900))

	# Valori salvati: il file puo' essere vecchio o rovinato
	ok(Free.clean(null) == Free.READY[0].rules and Free.clean({"tokens": 999, "goal": "x", "escalate": 2, "advantage": 3, "open_slot_hits": 1}) == {"tokens": 99, "goal": 3, "escalate": 2, "advantage": "costo", "open_slot_hits": true}, "regole rovinate ripulite")
	ok(Free.clean_modes([3, {"name": "  "}, {"name": "Epica", "rules": {}}, {"name": "A", "rules": {}}, {"name": "a", "rules": {}}]).size() == 1 and Free.clean_modes("x") == [], "modalita' rovinate scartate")
	ok(Free.clean_modes(range(20).map(func(i): return {"name": "M%d" % i, "rules": {}})).size() == Free.MOST, "non piu' di %d" % Free.MOST)

	await _start()
	inside("menu")
	await shot("menu")
	await press("Duello Libero")
	await create_timer(0.3).timeout
	ok(main.screen is Free and main.free == Free.READY[0].rules, "si parte dalle regole classiche")
	ok(main.screen.tiles.get_node("Salva").disabled, "regole gia' tra le modalita': niente da salvare")
	inside("Duello Libero")
	await shot("libero")

	# Una modalita' pronta: 30 Token, 5 passi, +1 ogni 2 turni
	await tap(tile("Epica"))
	ok(main.free.tokens == 30 and main.free.goal == 5 and main.free.escalate == 2 and main.screen.steppers.tokens.value == 30, "un tocco cambia tutte le regole")

	# Regole mie, salvate con un nome
	await tap(main.screen.steppers.tokens.buttons[1])
	await tap(main.screen.steppers.goal.buttons[0])
	ok(main.free.tokens == 31 and main.free.goal == 4 and Free.READY[1].rules.tokens == 30, "cambiare le regole non cambia la modalita' pronta")
	await tap(main.screen.tiles.get_node("Salva"))
	await create_timer(0.2).timeout
	var page: Options = main.get_children().filter(func(c): return c is Options)[0]
	var field: LineEdit = page.find_children("*", "LineEdit", true, false)[0]
	await press("Salva")
	field.text = "epica"
	await press("Salva")
	ok(main.modes.is_empty() and is_instance_valid(page), "serve un nome, e nuovo")
	await shot("nome")
	field.text = "Serata tra amici"
	await press("Salva")
	await create_timer(0.2).timeout
	ok(main.modes.size() == 1 and tile("Serata tra amici") != null and main.screen.tiles.get_node("Salva").disabled, "salvata")
	await tap(tile("Classica"))
	ok(main.free == Free.READY[0].rules and main.modes[0].rules.tokens == 31, "la modalita' salvata resta com'e'")
	await tap(tile("Serata tra amici"))

	# Il duello usa quelle regole, e dopo si torna qui
	await press("Inizia duello")
	await create_timer(0.5).timeout
	var r: Dictionary = main.screen.duel.rules
	ok(r.tokens == 31 and r.goal == 4 and r.escalate == 2, "il duello usa le regole scelte")
	main.screen.quit_to_menu.emit()
	await create_timer(0.3).timeout
	ok(main.screen is Free, "dopo il duello si torna al Duello Libero")
	await press("Modalità esperto")
	await create_timer(0.3).timeout
	main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await create_timer(0.2).timeout
	ok(main.screen is Free, "Indietro dalla Modalita' esperto")
	main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await create_timer(0.2).timeout
	ok(not main.screen is Free, "Indietro torna al menu")

	# Chiudere e riaprire il gioco
	main.queue_free()
	await process_frame
	await _start()
	ok(main.free.tokens == 31 and main.modes.size() == 1 and main.modes[0].name == "Serata tra amici", "tutto ricordato")
	main.modes.append_array(range(Free.MOST - 1).map(func(i): return {"name": "WWWWWWWWWWWWWW %d" % i, "rules": Free.clean({"tokens": 40 + i, "goal": 10, "escalate": 10 + i, "advantage": "doppio", "open_slot_hits": false})}))
	main.show_free()
	await create_timer(0.3).timeout
	ok(main.screen.tiles.get_child_count() == 8 and not main.screen.tiles.has_node("Salva"), "elenco pieno: non si salva altro")
	inside("elenco pieno")
	await shot("pieno")
	await tap(tile("Serata tra amici").get_node("Togli"))
	await create_timer(0.2).timeout
	ok(main.free.tokens == 31, "la x non sceglie la modalita'")
	await press("Elimina")
	await create_timer(0.2).timeout
	ok(tile("Serata tra amici") == null and main.screen.tiles.has_node("Salva") and main.modes.size() == Free.MOST - 1, "eliminata")
	for f in [Main.profile, Settings.file, DB.user_file]:
		DirAccess.remove_absolute(f)
	print("libero: ", "tutto OK" if bad == 0 else "%d ERRORI" % bad)
	quit(1 if bad else 0)
