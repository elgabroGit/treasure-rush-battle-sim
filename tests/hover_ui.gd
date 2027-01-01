## Due partite con rivincita, col mouse che entra ed esce di continuo dalle carte.
## godot --path . --audio-driver Dummy --script res://tests/hover_ui.gd
extends SceneTree

const AI := preload("res://core/ai_agent.gd")

func _initialize() -> void:
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1280, 720)
	load("res://ui/main.gd").profile = "user://online_test_nessuno.cfg"  # non le impostazioni vere
	load("res://ui/settings.gd").file = "user://impostazioni_test_%d.cfg" % OS.get_process_id()
	load("res://ui/updater.gd").source = "no"
	var main = load("res://ui/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.opts.merge({"mine": 1, "foe": 2}, true)
	main.free.merge({"goal": 2, "escalate": 5}, true)
	main.start_duel()
	await process_frame
	var brain := AI.new()
	var games := 0
	var wrong := 0
	var hovers := 0
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 50000 and games < 2:
		await process_frame
		var s = main.screen
		s.speed = 4.0
		for v in s.views.values():
			if randf() < 0.15:
				hovers += 1
				if v.over: v._exit()
				else: v._enter()
		if s.modal.visible:
			if s.duel.winner != -2:
				games += 1
			s.answered.emit(0)   # a fine partita: Rivincita
			await process_frame
		elif s.placing:
			# Finita l'animazione, ogni carta in mano deve mostrare la propria faccia.
			await create_timer(0.3).timeout
			for c in s.duel.sides[0].hand:
				if s.views[c].shown_id != c.id or not s.views[c].art.visible:
					wrong += 1
			s.answered.emit(await brain.choose_play(s.duel, 0))
	print("%s: partite %d, passaggi del mouse %d, carte rimaste girate male %d" % ["OK" if games == 2 and wrong == 0 else "FALLITO", games, hovers, wrong])
	quit(0 if games == 2 and wrong == 0 else 1)
