## Prova la pagina "Come si gioca": dal menu, dalle Opzioni e durante un duello.
## godot --path . --script res://tests/rules_ui.gd [-- --touch] [<cartella per le immagini>]
extends SceneTree

const Rules := preload("res://ui/rules.gd")
const DB := preload("res://core/card_db.gd")
var bad := 0
var shots := ""
var opened := []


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
	Rules.launch = func(url: String) -> void: opened.append(url)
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
	await click(p.video_btn)
	ok(opened == [Rules.VIDEO] and Rules.VIDEO.contains("CLL1CvJ3qtE"), "il pulsante apre il video")
	main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await process_frame
	ok(page(main) == null and main.screen != null, "Indietro chiude la pagina")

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
	o.close()
	ok(o.is_queued_for_deletion() and main.screen.get_script() == load("res://ui/duel_screen.gd"), "e poi al duello")
	print("regole: ", "tutto OK" if bad == 0 else "%d ERRORI" % bad)
	quit(1 if bad else 0)
