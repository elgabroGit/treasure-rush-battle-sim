## Gioca una partita intera attraverso l'interfaccia e salva schermate.
## godot --path . --script res://tests/play_ui.gd -- <cartella output>
extends SceneTree

const AI := preload("res://core/ai_agent.gd")
const Card := preload("res://core/card.gd")
const DB := preload("res://core/card_db.gd")

func _initialize() -> void:
	_go()

func shot(name: String) -> void:
	await process_frame
	if OS.get_cmdline_user_args().is_empty():  # senza cartella: solo misura degli FPS
		return
	await process_frame
	await process_frame
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0] + "/" + name + ".png")

## Il registro dice quante Carte Vuoto ha ripreso Piparguta, anche quando sono zero.
func _piparguta(s) -> void:
	s.modal.hide()
	var c := Card.new("04_RED", DB.cards()["04_RED"], 0)
	c.face_up = true
	var me = s.duel.sides[0]
	me.slots[1] = c
	for used in [0, 2]:
		me.used_voids.clear()
		me.voids.clear()
		for i in 5:
			(me.used_voids if i < used else me.voids).append(Card.new("01_VOID", DB.cards()["01_VOID"], 0))
		s.on_event("effect", {"p": 0, "card": c})
		for i in 25:
			await process_frame
		await shot("piparguta_%d" % used)
		var want := "riprese: 2" if used > 0 else "nessuna Carta Vuoto usata"
		if not want in s.log_box.get_parsed_text():
			print("FALLITO: registro di Piparguta con %d usate" % used)
		await create_timer(1.0).timeout


func _go() -> void:
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1920, 1080)
	load("res://ui/main.gd").profile = "user://online_test_nessuno.cfg"  # non le impostazioni vere
	load("res://ui/settings.gd").file = "user://impostazioni_test_%d.cfg" % OS.get_process_id()
	load("res://ui/updater.gd").source = "no"
	var main = load("res://ui/main.tscn").instantiate()
	root.add_child(main)
	await shot("menu")
	main._open_editor()
	await shot("editor")
	main.opts.merge({"mine": 1, "foe": 2}, true)
	main.free.goal = 5
	main.start_duel()
	await process_frame
	var s = main.screen
	s.speed = 4.0
	var brain := AI.new()
	var shots := {}
	var t0 := Time.get_ticks_usec()
	var f0 := Engine.get_frames_drawn()
	while Time.get_ticks_usec() - t0 < 85_000_000:
		await process_frame
		var d = s.duel
		if s.modal.visible:
			if d.winner != -2:
				for i in 60:
					await process_frame
				await shot("fine")
				print("FPS medi %.0f" % ((Engine.get_frames_drawn() - f0) * 1e6 / (Time.get_ticks_usec() - t0)))
				await _piparguta(s)
				print("OK: partita finita, vincitore %d, turno %d" % [d.winner, d.turn])
				quit()
				return
			if not shots.has("modal") and d.turn > 1:
				shots.modal = true
				for i in 30:
					await process_frame
				await shot("modal")
			s.answered.emit(0)
		elif s.placing:
			var play = await brain.choose_play(d, 0)
			if play != null and not shots.has("place"):
				shots.place = true
				s.selected = play.card
				s._refresh()
				for i in 40:
					await process_frame
				await shot("place")
			s.answered.emit(play)
		elif s.fx.wave.visible and s.fx.shake > 8.0 and not shots.has("impact"):
			shots.impact = true
			await shot("impact")
		elif d.turn == 2 and d.field().any(func(c): return c.defeated) and not shots.has("clash"):
			shots.clash = true
			await shot("clash")
	print("FALLITO: la partita non e' finita: turno %d, segnalino %d, finestra %s, posizionamento %s" % [s.duel.turn, s.duel.marker, s.modal.visible, s.placing])
	quit(1)
