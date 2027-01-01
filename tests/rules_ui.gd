## Prova la pagina "Come si gioca": dal menu, dalle Opzioni e durante un duello.
## godot --path . --script res://tests/rules_ui.gd [-- --touch] [<cartella per le immagini>]
extends SceneTree

const Rules := preload("res://ui/rules.gd")
const DB := preload("res://core/card_db.gd")
var bad := 0
var shots := ""


func _initialize() -> void:
	root.unfocusable = true
	root.mode = Window.MODE_WINDOWED
	await load("res://tests/window.gd").fit(root, Vector2i(1600, 900))  # 16:9: nessun margine ai lati
	for a in OS.get_cmdline_user_args():
		if not a.begins_with("--"):
			shots = a
	_run()


func ok(good: bool, what: String) -> void:
	print(("OK       " if good else "FALLITO  ") + what)
	if not good:
		bad += 1


func click(c: Control) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = c.get_global_rect().get_center()
		e.global_position = e.position
		root.push_input(e, true)
		await process_frame
	await create_timer(0.2).timeout


func shot(name: String) -> void:
	if shots != "":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s.png" % [shots, name])


func button(where: Node, text: String) -> Button:
	for b in where.find_children("*", "Button", true, false):
		if b.text == text and b.is_visible_in_tree():
			return b
	return null


func page(where: Node) -> Control:
	for c in where.get_children():
		if c.get_script() == Rules and not c.is_queued_for_deletion():
			return c
	return null


func _run() -> void:
	await process_frame
	var Main = load("res://ui/main.gd")
	Main.profile = "user://online_test_nessuno.cfg"
	load("res://ui/settings.gd").file = "user://impostazioni_test_%d.cfg" % OS.get_process_id()
	load("res://net/account.gd").file = "user://account_test_%d.cfg" % OS.get_process_id()
	DB.user_file = "user://mazzi_test_regole.json"
	load("res://ui/updater.gd").source = "no"
	var main = load("res://ui/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(0.4).timeout
	var all := Rect2(0, 0, 1920, 1080)
	await shot("menu")
	var b := button(main, "Come si gioca")
	ok(b != null and all.encloses(b.get_global_rect()) and all.encloses(button(main, "Opzioni").get_global_rect()), "pulsante nel menu, dentro lo schermo")
	await click(b)
	var p := page(main)
	ok(p != null and all.encloses(p.get_child(0).get_global_rect()), "pagina aperta, dentro lo schermo: %s" % (p.get_child(0).get_global_rect() if p != null else ""))
	await shot("regole")
	p.scroll.scroll_vertical = 100000
	await create_timer(0.2).timeout
	ok(p.scroll.get_child(0).get_child_count() == Rules.TEXT.size() * 2 and p.scroll.scroll_vertical > 0, "tutte le sezioni, si scorre")
	await shot("regole_fondo")
	ok(not p.find_children("*", "Button", true, false).any(func(x): return "video" in x.text.to_lower()), "nessun rimando al video")
	main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await process_frame
	ok(page(main) == null and main.screen != null, "Indietro chiude la pagina")

	var links: Array = main.find_children("*", "LinkButton", true, false)
	ok(links.size() == 3 and links.all(func(l): return all.encloses(l.get_global_rect()) and not main.screen.find_children("*", "Button", true, false).any(func(x): return x.is_visible_in_tree() and x.get_global_rect().intersects(l.get_global_rect()))), "tre collegamenti nel menu, dentro lo schermo e liberi")
	var went := []
	var Screen2 = load("res://ui/account.gd")
	var usual: Callable = Screen2.launch
	Screen2.launch = func(url): went.append(url.get_file())
	for l in links:
		await click(l)
	Screen2.launch = usual
	ok(went == ["termini.html", "privacy.html"], "aprono le pagine del sito: %s" % [went])
	var made: Array = main.get_children().filter(func(c): return c.get_script() == load("res://ui/credits.gd"))
	ok(made.size() == 1, "crediti dal menu")
	main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	ok(made[0].is_queued_for_deletion() and main.screen != null, "Indietro chiude i crediti")
	await process_frame

	main.start_duel()
	await create_timer(0.4).timeout
	if load("res://ui/style.gd").touch():  # sul telefono sta nel menu del duello
		main.screen._toggle_menu()
		await create_timer(0.4).timeout
	await click(button(main.screen, "Opzioni"))
	var o: Control = null
	for c in main.screen.get_children():
		if c.get_script() == load("res://ui/options.gd"):
			o = c
	ok(all.encloses(o.get_child(0).get_global_rect()), "Opzioni dentro lo schermo")
	await shot("opzioni")
	await click(o.rules_btn)
	ok(page(o) != null, "si apre anche durante il duello")
	await click(button(page(o), "Indietro"))
	ok(page(o) == null and not o.is_queued_for_deletion(), "si torna alle Opzioni")
	await click(o.credits_btn)
	ok(o.credits != null and all.encloses(o.credits.get_child(0).get_global_rect()), "crediti aperti, dentro lo schermo: %s" % o.credits.get_child(0).get_global_rect())
	await shot("crediti")
	await click(button(o.credits, "Indietro"))
	ok((not is_instance_valid(o.credits) or o.credits.is_queued_for_deletion()) and not o.is_queued_for_deletion(), "dai crediti si torna alle Opzioni")
	o.close()
	ok(o.is_queued_for_deletion() and main.screen.get_script() == load("res://ui/duel_screen.gd"), "e poi al duello")
	print("regole: ", "tutto OK" if bad == 0 else "%d ERRORI" % bad)
	quit(1 if bad else 0)
