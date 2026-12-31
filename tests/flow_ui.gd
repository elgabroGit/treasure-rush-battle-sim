## Sfondo che cambia se vinci o perdi. Verso degli scontri: frecce, scia dopo i posizionamenti, vista 3D e punto di vista di chi e' ospite online.
## godot --path . --audio-driver Dummy --script res://tests/flow_ui.gd -- [--touch] [cartella schermate]
extends SceneTree

const Style := preload("res://ui/style.gd")
const Card := preload("res://core/card.gd")
const DB := preload("res://core/card_db.gd")
var dir := ""
var fails := 0


func ok(c: bool, what: String) -> void:
	if not c:
		fails += 1
		print("FALLITO: ", what)


func shot(name: String) -> void:
	if dir != "":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s%s.png" % [dir, "touch_" if Style.touch() else "pc_", name])


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if not a.begins_with("--"):
			dir = a
	root.mode = Window.MODE_WINDOWED
	root.mouse_passthrough = true
	root.unfocusable = true
	root.size = Vector2i(1920, 1080)
	load("res://ui/main.gd").profile = "user://online_test_verso_%d.cfg" % OS.get_process_id()
	load("res://ui/settings.gd").file = "user://impostazioni_test_verso_%d.cfg" % OS.get_process_id()
	load("res://ui/updater.gd").source = "no"
	var main = load("res://ui/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	if Style.touch():
		await load("res://tests/window.gd").fit(root, Vector2i(1600, 740))
	main.start_duel()
	var s = main.screen
	var t0 := Time.get_ticks_msec()
	while not s.placing and Time.get_ticks_msec() - t0 < 20000:
		await process_frame
		if s.modal.visible:
			s.answered.emit(0)
	ok(s.placing, "il duello non e' partito")
	# Il motore resta fermo ad aspettare la mossa: qui si cambia solo il turno e si guarda il disegno.
	for p in 2:
		for i in 3:
			var c := Card.new("12_RED" if p == 0 else "21_BLUE", DB.cards()["12_RED" if p == 0 else "21_BLUE"], p)
			c.face_up = i == 1
			s.duel.sides[p].slots[i] = c
	for k in [[1, false, false, 1], [2, false, false, -1], [3, false, true, 1], [2, false, true, -1], [1, true, false, -1], [2, true, false, 1]]:
		s.duel.turn = k[0]
		s.flip = k[1]
		s.set_view(k[2])
		s._refresh()
		await create_timer(0.7).timeout
		ok(s.turn_label.text == "TURNO %d" % k[0] and s.turn_label.is_visible_in_tree(), "numero del turno sul tavolo: " + s.turn_label.text)
		var what := "turno %d%s%s" % [k[0], ", ospite" if k[1] else "", ", 3D" if k[2] else ""]
		ok(s.flow.way == k[3] and is_equal_approx(s.flow._dir, k[3]), "frecce: " + what)
		ok(s.flow.order()[0] == (0 if k[3] > 0 else 2), "ordine: " + what)
		if not k[1]:
			await shot("frecce_%d%s" % [k[0], "_3d" if k[2] else ""])
		var text: int = s.log_box.get_parsed_text().length()
		var over := {"yes": false}
		var run := func():
			await s.on_event("reveal", {})
			over.yes = true
		run.call()
		await create_timer(0.55).timeout
		ok(s.flow._sweep > 0.3 and s.flow._sweep < 1.0, "scia non partita: " + what)
		if not k[1]:
			await shot("scia_%d%s" % [k[0], "_3d" if k[2] else ""])
		t0 = Time.get_ticks_msec()
		while not over.yes and Time.get_ticks_msec() - t0 < 6000:
			await process_frame
		ok(over.yes and s.flow._sweep < 0.0, "scia non finita: " + what)
		ok(s.log_box.get_parsed_text().length() > text, "rivelazione non arrivata: " + what)
	# Sfondo: segnalino vero, in entrambi i sensi, poi di nuovo in parita'.
	s.flip = false
	s.duel.turn = 1
	s.set_view(false)
	var goal := int(s.duel.rules.goal)
	for m in [1, goal - 1, 0, -1, 1 - goal]:
		s.duel.marker = m
		s._marker({"p": 0 if m >= 0 else 1, "steps": 1})
		await create_timer(4.0 if m == goal - 1 else 1.7).timeout
		var mood: float = s.sky.material.get_shader_parameter("mood")
		ok(is_equal_approx(mood, float(m) / goal), "sfondo con segnalino %d: %s" % [m, mood])
		ok(s.motes.emitting == (m > 0), "pulviscolo con segnalino %d" % m)
		await shot("sfondo_%d" % m)
		if m == 1 - goal and dir != "":
			await create_timer(1.3).timeout
			await shot("sfondo_battito")
	var Settings = load("res://ui/settings.gd")
	Settings.set_effect("sfondo", false)
	Settings.set_effect("particelle", false)
	await create_timer(0.3).timeout
	ok(not s.motes.visible, "pulviscolo acceso con le particelle spente")
	await shot("sfondo_leggero_perdi")
	s._set_mood(0.67)
	await shot("sfondo_leggero_vinci")
	print("verso: %s" % ("OK" if fails == 0 else "%d falliti" % fails))
	quit(1 if fails else 0)
