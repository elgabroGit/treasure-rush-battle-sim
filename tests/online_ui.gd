## Una finestra di gioco che partecipa a una partita online vera, giocando con l'IA.
## godot --path . --script res://tests/online_ui.gd -- --server=ws://127.0.0.1:8795 <host|guest> <cartella>
## Le due finestre si passano il codice con il file <cartella>/codice.txt
extends SceneTree

const AI := preload("res://core/ai_agent.gd")
const DuelScreen := preload("res://ui/duel_screen.gd")
var dir := ""
var role := ""

func _initialize() -> void:
	_go()

func shot(name: String) -> void:
	for i in 3:
		await process_frame
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [dir, role, name])

func _go() -> void:
	var args := Array(OS.get_cmdline_user_args()).filter(func(a): return not a.begins_with("--"))
	role = args[0]
	dir = args[1]
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1920, 1080)
	load("res://ui/main.gd").profile = "user://online_test_nessuno.cfg"  # non le impostazioni vere
	load("res://ui/settings.gd").file = "user://impostazioni_test_%d.cfg" % OS.get_process_id()
	load("res://ui/updater.gd").source = "no"
	var main = load("res://ui/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.opts.merge({"mine": 1 if role == "host" else 3, "goal": 0}, true)
	main.show_online()
	await process_frame
	var file := dir + "/codice.txt"
	if role == "host":
		main.net.room_ready.connect(func(c):
			var f := FileAccess.open(file, FileAccess.WRITE)
			f.store_string(c))
		main.net.enter({"t": "create", "name": "Anna", "deck": main.DB.all_decks().values()[1], "rules": main._rules()})
		for i in 30:
			await process_frame
		await shot("stanza")
	else:
		while not FileAccess.file_exists(file):
			await process_frame
		await create_timer(1.0).timeout
		main.net.enter({"t": "join", "name": "Bruno", "deck": main.DB.all_decks().values()[3], "code": FileAccess.get_file_as_string(file)})
	var brain := AI.new()
	var shots := {}
	var done := 0
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 55_000:
		await process_frame
		var s = main.screen
		if not s is DuelScreen:
			if done == 2:
				print("OK %s: due partite e ritorno al menu" % role)
				quit()
				return
			continue
		if s.duel == null:
			continue
		s.speed = 4.0
		if s.modal.visible:
			if s.duel.winner != -2:
				if done < 2 and not s.has_meta("fatto"):
					s.set_meta("fatto", true)
					done += 1
					print("%s: partita %d, vincitore %d, segnalino %d" % [role, done, s.duel.winner, s.duel.marker])
					await shot("fine%d" % done)
					if done == 1:
						s.answered.emit(0)
					elif role == "host":
						s.answered.emit(1)
				elif not s.net.gone.is_empty():
					await shot("uscito")
					s.answered.emit(0)
				elif done == 2 and role == "guest":
					s.answered.emit(0)  # chiede la rivincita a chi e' gia' uscito
			else:
				s.answered.emit(0)
		elif s.placing:
			if s.duel.turn == 2 and not shots.has("t2"):
				shots.t2 = true
				for i in 30:
					await process_frame
				await shot("turno2")
			s.answered.emit(await brain.choose_play(s.duel, 0))
	print("FALLITO %s: tempo scaduto, partite %d" % [role, done])
	await shot("bloccato")
	quit(1)
