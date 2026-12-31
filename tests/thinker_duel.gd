## Quanto e' forte l'IA che ragiona. godot --headless --path . --script res://tests/thinker_duel.gd -- partite seme cheat(0/1) prove avanti millisecondi
extends SceneTree

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var Duel = load("res://core/duel.gd")
	var DB = load("res://core/card_db.gd")
	var Thinker = load("res://core/thinker.gd")
	var AI = load("res://core/ai_agent.gd")
	var decks: Array = DB.builtin_decks().values()
	var rng := RandomNumberGenerator.new()
	rng.seed = int(a[1])
	var won := 0.0
	var tries := 0
	var moves := 0
	var t0 := Time.get_ticks_msec()
	for g in int(a[0]):
		var t = Thinker.new(a[2] == "1")
		t.rounds = int(a[3])
		t.ahead = int(a[4])
		t.budget = int(a[5])
		var count := {"n": 0, "m": 0}
		t.delay = func():
			count.n += t.tried
			count.m += 1
		# a coppie: stessi mazzi, posti scambiati
		var g2 := g / 2
		rng.seed = int(a[1]) * 1000 + g2
		var x: Array = decks[rng.randi() % decks.size()]
		var y: Array = decks[rng.randi() % decks.size()]
		var me := g % 2
		var d = Duel.new(x, y, {}, rng.randi() % 1000000)
		d.agents = [t, AI.new()] if me == 0 else [AI.new(), t]
		await d.run()
		won += 1.0 if d.winner == me else (0.5 if d.winner == -1 else 0.0)
		tries += count.n
		moves += count.m
	print("RIS %.1f %d %d %d %d" % [won, int(a[0]), tries, moves, Time.get_ticks_msec() - t0])
	quit()
