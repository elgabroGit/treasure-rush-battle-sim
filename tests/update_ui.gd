## Aggiornamenti, con un finto GitHub sul PC (si avvia e si ferma da solo; serve Python).
## godot --path . --audio-driver Dummy --script res://tests/update_ui.gd -- [--touch] [cartella schermate]
extends SceneTree

const PORT := 8799
var dir := ""
var fails := 0
var checks := 0
var home := "user://prova_aggiornamenti_%d" % OS.get_process_id()

func ok(c: bool, what: String) -> void:
	checks += 1
	if not c:
		fails += 1
		print("FALLITO: ", what)

func shot(name: String) -> void:
	for i in 4:
		await process_frame
	if dir != "":
		root.get_texture().get_image().save_png("%s/%s.png" % [dir, name])

func put(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()

func until(what: Callable) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 8000:
		if what.call():
			return true
		await process_frame
	return false

func _initialize() -> void:
	var touch := "--touch" in OS.get_cmdline_user_args()
	for a in OS.get_cmdline_user_args():
		if not a.begins_with("--"):
			dir = a
	var port := PORT + (1 if touch else 0)
	DirAccess.make_dir_recursive_absolute(home + "/web")
	DirAccess.make_dir_recursive_absolute(home + "/gioco")
	var web := ProjectSettings.globalize_path(home + "/web")
	var z := ZIPPacker.new()
	z.open(home + "/web/G.zip")
	z.start_file("TreasureRush/TreasureRush.exe")
	z.write_file("versione nuova".to_utf8_buffer())
	z.close_file()
	z.close()
	var good := {"code": 999, "name": "9.9", "notes": "Carte nuove e tavolo in 3D.", "windows": {"file": "G.zip", "sha256": FileAccess.get_sha256(home + "/web/G.zip")}}
	put(home + "/web/versione.json", JSON.stringify(good))
	put(home + "/gioco/Gioco.exe", "versione vecchia")
	var server := OS.create_process("python", ["-m", "http.server", str(port), "--bind", "127.0.0.1", "--directory", web])
	await create_timer(1.5).timeout
	load("res://ui/settings.gd").file = home + "/impostazioni.cfg"
	load("res://ui/main.gd").profile = home + "/online.cfg"
	var Updater = load("res://ui/updater.gd")
	Updater.source = "http://127.0.0.1:%d" % port
	Updater.folder = home + "/scaricato"
	# Dati strani: mai accettati
	for bad in [null, [], {}, {"code": 5.0}, {"code": "9", "windows": good.windows}, {"code": 9.0, "windows": {"file": "../x.exe", "sha256": good.windows.sha256}},
			{"code": 9.0, "windows": {"file": "G.zip", "sha256": "123"}}]:
		ok(Updater.clean(bad, "windows").is_empty(), "accettato %s" % [bad])
	root.mode = Window.MODE_WINDOWED
	root.mouse_passthrough = true
	root.unfocusable = true  # le altre finestre di prova non le rubano i clic
	root.size = Vector2i(1920, 1080)
	var main = load("res://ui/main.tscn").instantiate()
	main.updater.target = ProjectSettings.globalize_path(home + "/gioco/Gioco.exe")
	var ran: Array = []
	main.updater.launch = func(path, args):
		ran.append([path, args])
		return false  # cosi' la prova non si chiude
	root.add_child(main)
	ok(not main.news.visible, "avviso prima di sapere")
	ok(await until(func(): return main.updater.state == "found"), "versione nuova non trovata")
	ok(main.news.visible and main.news_text.text.contains("9.9") and main.news_btn.text == "Aggiorna", "avviso nel menu")
	await shot("aggiorna_trovata")
	main.news_btn.pressed.emit()
	ok(await until(func(): return main.updater.state in ["ready", "error"]), "scaricamento mai finito")
	ok(main.updater.state == "ready" and FileAccess.get_file_as_string(Updater.folder + "/TreasureRush.exe") == "versione nuova", "scaricamento: " + main.updater.problem)
	main.show_menu()
	ok(main.news.visible and main.news_btn.text == "Installa e riavvia", "l'avviso sparisce tornando al menu")
	await shot("aggiorna_pronta")
	main.news_btn.pressed.emit()
	ok(ran.size() == 1 and ran[0][1] == ["--", "--installa=" + main.updater.target], "avvio della versione nuova: %s" % [ran])
	ok(main.updater.state == "error", "Windows che blocca l'avvio")
	# Sostituzione: riesce, e se il file non e' quello giusto non tocca nulla
	ok(await Updater.replace(Updater.folder + "/TreasureRush.exe", main.updater.target, self, 2) and FileAccess.get_file_as_string(main.updater.target) == "versione nuova", "sostituzione")
	ok(not await Updater.replace(home + "/manca.exe", main.updater.target, self, 1) and FileAccess.get_file_as_string(main.updater.target) == "versione nuova", "sostituzione senza file nuovo")
	# File rovinato
	good.windows.sha256 = "0".repeat(64)
	put(home + "/web/versione.json", JSON.stringify(good))
	main.updater.state = ""
	await main.updater.check()
	await main.updater.download()
	ok(main.updater.state == "error" and not FileAccess.file_exists(Updater.folder + "/nuovo.zip"), "file rovinato accettato")
	await shot("aggiorna_errore")
	# Stessa versione, o niente rete: nessun avviso
	good.code = Updater.current().code
	put(home + "/web/versione.json", JSON.stringify(good))
	main.updater.state = ""
	await main.updater.check()
	ok(main.updater.state == "", "avviso per la versione che ho gia'")
	OS.kill(server)
	await create_timer(0.3).timeout
	await main.updater.check()
	ok(main.updater.state == "", "avviso senza rete")
	for d in ["/web", "/gioco", "/scaricato", ""]:
		for f in DirAccess.get_files_at(home + d):
			DirAccess.remove_absolute(home + d + "/" + f)
		DirAccess.remove_absolute(home + d)
	print("%s aggiornamenti: %d controlli, %d falliti" % ["OK" if fails == 0 else "ERRORI", checks, fails])
	quit(1 if fails > 0 else 0)
