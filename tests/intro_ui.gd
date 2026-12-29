## Prova l'avvio: intro completa, intro saltata con un clic, carte casuali del menu.
## godot --path . --script res://tests/intro_ui.gd [-- <cartella per le immagini>]
extends SceneTree

var bad := 0
var shots := ""


func _initialize() -> void:
	root.unfocusable = true
	for a in OS.get_cmdline_user_args():
		if not a.begins_with("--"):
			shots = a
	_run()


func check(ok: bool, what: String) -> void:
	print(("OK       " if ok else "FALLITO  ") + what)
	if not ok:
		bad += 1


func shot(name: String) -> void:
	if shots != "":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s.png" % [shots, name])


func _run() -> void:
	await process_frame
	var Main = load("res://ui/main.gd")
	Main.profile = "user://online_test_nessuno.cfg"
	load("res://ui/settings.gd").file = "user://impostazioni_test_%d.cfg" % OS.get_process_id()
	load("res://ui/updater.gd").source = "no"
	load("res://ui/intro.gd").forced = true
	var cards: Dictionary = load("res://core/card_db.gd").cards()
	var seen := {}
	for i in 30:
		var fan: Array = Main.random_fan()
		var colours := {}
		for id in fan:
			colours[cards[id].colore] = true
			seen[id] = true
		if fan.size() != 4 or colours.size() != 4:
			check(false, "ventaglio sbagliato: %s" % [fan])
	check(seen.size() > 20, "le carte del menu cambiano (%d diverse in 30 prove)" % seen.size())

	var main = load("res://ui/main.tscn").instantiate()
	root.add_child(main)
	var intro = main.intro
	check(intro != null and not main.screen.visible, "l'intro parte con il menu nascosto")
	check(main.get_children().any(func(c): return "track" in c and c.track == ""), "la musica aspetta")
	for i in 9:
		await create_timer(0.5).timeout
		await shot("intro_%d" % i)
	var left := 80
	while is_instance_valid(intro) and left > 0:
		left -= 1
		await create_timer(0.1).timeout
	check(not is_instance_valid(intro) and main.screen.visible, "finita l'intro resta il menu")
	check(main.get_children().any(func(c): return "track" in c and c.track == "menu" and c.now.begins_with("MainMenu")), "parte la musica del menu")
	check(main.screen.get_children().any(func(c): return c is Label and c.text == "Treasure Rush" and c.visible), "il titolo del menu si vede")
	await shot("menu")
	main.queue_free()
	await create_timer(0.2).timeout

	main = load("res://ui/main.tscn").instantiate()
	root.add_child(main)
	intro = main.intro
	await create_timer(0.8).timeout
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	e.position = Vector2(1400, 700)
	root.push_input(e)
	await process_frame
	check(main.screen.visible, "un clic salta l'intro")
	await create_timer(1.2).timeout
	check(not is_instance_valid(intro) and not main.in_expert, "e non preme i pulsanti del menu sotto")
	print("avvio: ", "tutto OK" if bad == 0 else "%d ERRORI" % bad)
	quit(1 if bad > 0 else 0)
