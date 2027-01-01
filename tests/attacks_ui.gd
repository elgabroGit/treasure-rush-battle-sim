## Mostra i quattro livelli d'attacco su slot vuoto e ne salva i fotogrammi.
## godot --path . --audio-driver Dummy --script res://tests/attacks_ui.gd -- <cartella output>
extends SceneTree
# Senza cartella non fotografa. A x4 i due attacchi piu' forti devono durare come a x1, e poi la velocita' torna quella di prima.

const Card := preload("res://core/card.gd")
const DB := preload("res://core/card_db.gd")
# carta, lato, istanti da fotografare
const CASES := [["13_BLUE", 0, [0.5]], ["30_BLUE", 0, [0.72, 0.85]], ["32_RED", 0, [0.95]], ["35_BLUE", 1, [0.7, 1.22, 1.45]],
	["01_WHITE", 0, [0.9, 1.9, 2.5, 2.95, 3.4, 4.0]]]

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if not args.is_empty() else ""
	var bad := 0
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1920, 1080)
	load("res://ui/main.gd").profile = "user://online_test_nessuno.cfg"  # non le impostazioni vere
	load("res://ui/settings.gd").file = "user://impostazioni_test_%d.cfg" % OS.get_process_id()
	load("res://ui/updater.gd").source = "no"
	var main = load("res://ui/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.start_duel()
	var s = main.screen
	while not s.modal.visible:
		await process_frame
	s.modal.hide()
	for k in CASES.size():
		var c := Card.new(CASES[k][0], DB.cards()[CASES[k][0]], CASES[k][1])
		c.face_up = true
		s.duel.sides[c.owner].slots[1] = c
		s._refresh()
		await create_timer(0.8).timeout
		var t0 := Time.get_ticks_msec()
		s._open_hit(c)
		for at in CASES[k][2] if out != "" else []:
			while Time.get_ticks_msec() - t0 < at * 1000.0:
				await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg("%s/att_%d_%03d.jpg" % [out, k, at * 100])
		while s.views[c].z_index != 0 or Time.get_ticks_msec() - t0 < 1500:
			await process_frame
		print("Valore %d: %.1f s" % [s.duel.value(c), (Time.get_ticks_msec() - t0) / 1000.0])
		s.duel.sides[c.owner].slots[1] = null
		s._refresh()
		await create_timer(0.9).timeout
	for k in CASES.size():
		var c := Card.new(CASES[k][0], DB.cards()[CASES[k][0]], CASES[k][1])
		c.face_up = true
		s.duel.sides[c.owner].slots[1] = c
		s._set_speed(4.0)
		s._refresh()
		await create_timer(0.5).timeout
		var strong: bool = s.duel.value(c) >= 21
		var t0 := Time.get_ticks_msec()
		if strong:   # il pulsante premuto durante l'attacco: da x4 si passa a x1, poi a x2
			create_timer(0.3).timeout.connect(func():
				s._toggle_speed()
				s._toggle_speed())
		await s._open_hit(c)
		var took := (Time.get_ticks_msec() - t0) / 1000.0
		var back := 2.0 if strong else 4.0
		if (took < 1.9) == strong or s.speed != back or s.fx.speed != back or s.speed_btn.text != "Velocità x%d" % int(back):
			bad += 1
			print("FALLITO: a x4 Valore %d dura %.1f s, poi x%s" % [s.duel.value(c), took, s.speed])
		else:
			print("a x4 Valore %d: %.1f s" % [s.duel.value(c), took])
		s.duel.sides[c.owner].slots[1] = null
		s._refresh()
	print("errori: %d" % bad)
	quit(1 if bad else 0)
