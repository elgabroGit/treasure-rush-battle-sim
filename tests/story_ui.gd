## Modalita' Storia dall'inizio alla fine, con clic o tocchi veri.
## godot --path . --audio-driver Dummy --script res://tests/story_ui.gd -- [--touch] [cartella schermate]
extends SceneTree

const Style := preload("res://ui/style.gd")
const DB := preload("res://core/card_db.gd")
const Story := preload("res://core/story.gd")
const Inspector := preload("res://ui/inspector.gd")
const Settings := preload("res://ui/settings.gd")
var dir := ""
var fails := 0
var checks := 0
var main: Control

func ok(c: bool, what: String) -> void:
	checks += 1
	if not c:
		fails += 1
		print("FALLITO: ", what)

func _initialize() -> void:
	DB.user_file = "user://mazzi_test_storia.json"
	Story.file = "user://storia_test_%s.json" % ("touch" if Style.touch() else "pc")
	Settings.file = "user://impostazioni_test_storia.cfg"
	_go()

func wait(t: float) -> void:
	await create_timer(t).timeout

func shot(name: String) -> void:
	if dir != "":
		for i in 4:
			await process_frame
		root.get_texture().get_image().save_png("%s/%s%s.png" % [dir, "touch_" if Style.touch() else "pc_", name])

func press(c: Control, down: bool) -> void:
	var at: Vector2 = root.get_final_transform() * c.get_global_rect().get_center()
	if Style.touch():
		var t := InputEventScreenTouch.new()
		t.position = at
		t.pressed = down
		Input.parse_input_event(t)
	else:
		var m := InputEventMouseMotion.new()
		m.position = at
		m.global_position = at
		Input.parse_input_event(m)
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = at
		e.global_position = at
		e.pressed = down
		Input.parse_input_event(e)
	await process_frame
	await process_frame

func tap(c: Control) -> void:
	await press(c, true)
	await press(c, false)
	await wait(0.12)

func find(text: String, from: Node = null) -> Button:
	for b in main.screen.find_children("*", "Button", true, false):
		if b.text == text and b.is_visible_in_tree():
			return b
	for b in (from if from != null else main.screen).find_children("*", "Button", true, false):
		if b.text.begins_with(text) and b.is_visible_in_tree():
			return b
	return null

func click(text: String) -> void:
	var b := find(text)
	ok(b != null and not b.disabled, "pulsante \"%s\"" % text)
	if b != null:
		await tap(b)

func until(text: String, most := 8.0) -> void:
	while find(text) == null and most > 0.0:
		await wait(0.1)
		most -= 0.1
	await wait(0.3)

func cards(side := -1) -> Array:
	return main.screen.page.find_children("*", "Control", true, false).filter(func(c):
		return c.has_method("flip_to") and c.is_visible_in_tree() and not c.is_queued_for_deletion() and (side < 0 or c.get_meta("side", -1) == side))

func open_one() -> void:
	await wait(0.3)
	await tap(cards()[0])

func _go() -> void:
	for a in OS.get_cmdline_user_args():
		if not a.begins_with("--"):
			dir = a
	await preload("res://tests/window.gd").fit(root, Vector2i(1560, 720) if Style.touch() else Vector2i(1600, 900))
	Story.erase()
	var m = load("res://ui/main.gd")
	m.profile = "user://online_test_storia.cfg"
	main = load("res://ui/main.tscn").instantiate()
	main.updater.source = "no"
	root.add_child(main)
	await wait(0.5)
	await shot("menu")
	await click("Storia")
	await wait(0.4)
	await shot("intro")
	await click("Avanti")
	await click("Salta")
	ok(main.screen.story.phase == "packs", "bustine iniziali")
	await wait(0.4)
	await shot("bustina")
	for i in 5:
		await open_one()
		await until("Prossima bustina" if i < 4 else "Scegli le carte")
		if i == 0:
			await shot("aperta")
			await tap(cards()[2])
			await wait(0.5)
			var big: Array = main.screen.get_children().filter(func(c): return c is Inspector)
			ok(big.size() == 1, "carta in grande")
			if not big.is_empty():
				big[0].close()
			await wait(0.4)
			main.show_story()   # come chiudere e riaprire il gioco
			ok(main.screen.story.opened == 1, "riprende dalla seconda bustina")
			continue
		await click("Prossima bustina" if i < 4 else "Scegli le carte")
	ok(main.screen.story.phase == "draft" and cards().size() == 25, "25 carte tra cui scegliere")
	ok(find("Conferma").disabled, "prima servono 10 carte")
	for i in 11:                # l'undicesima non entra
		await tap(cards()[i * 2])
	ok(main.screen.draft.size() == 10, "dieci scelte, non di piu'")
	await shot("scelta")
	await click("Le tue 15 carte")
	await shot("quindici")
	await click("Chiudi")
	await click("Conferma")
	var s = main.screen.story
	ok(s.phase == "ladder" and s.deck.size() == 25, "mazzo da 25")
	await wait(0.4)
	await shot("scala")
	# Mazzo: togli una carta, mettine un'altra, salva
	await click("Il tuo mazzo")
	await wait(0.4)
	await shot("mazzo")
	var was: Array = s.deck.duplicate()
	await tap(cards(1)[0])
	ok(main.screen.trial.size() == 25, "a mazzo pieno non se ne aggiungono")
	await tap(cards(0)[0])
	ok(main.screen.trial.size() == 24 and find("Salva").disabled, "con 24 non si salva")
	var last = cards(1).filter(func(v): return v.card_id != was[0] and main.screen.trial.count(v.card_id) < DB.max_copies(v.card_id)).front()
	await tap(last)
	ok(main.screen.trial.size() == 25, "di nuovo 25")
	await click("Salva")
	ok(s.deck.size() == 25 and s.problem(s.deck) == "", "mazzo salvato")
	# Duello: sconfitta, riprova, vittoria
	await wait(0.4)
	await click("Combatti")
	await wait(1.0)
	var d = main.screen
	ok(d.story and d.foe_name == Story.stages()[0].name and int(d.duel.rules.tokens) == 10, "duello della Storia")
	await shot("duello")
	# Pausa a meta' duello: si riprende dallo stesso punto, anche riaprendo il gioco
	Settings.confirm = false
	d.speed = 4.0
	var n := 0
	while s.duel.moves.size() < 4 and n < 200:
		n += 1
		await wait(0.1)
		if d.placing:
			var plays: Array = d.duel.legal_plays(0)
			d.answered.emit(plays[0] if not plays.is_empty() else null)
		elif d.modal.visible:
			d.answered.emit(0)
	ok(s.duel.moves.size() >= 4, "risposte salvate")
	var moves := JSON.stringify(s.duel.moves)
	if Style.touch():
		await click("Menu")
		await wait(0.5)
	await click("Pausa")
	await wait(0.4)
	await shot("pausa")
	ok(find("Il tuo mazzo").disabled, "mazzo bloccato durante la pausa")
	await click("Riprendi")
	await wait(1.5)
	d = main.screen
	ok(JSON.stringify(main.screen.moves.slice(0, 4)) == JSON.stringify(JSON.parse_string(moves).slice(0, 4)) and d.duel.turn >= 1 and d.duel.watcher == d, "duello ripreso")
	await shot("ripreso")
	d.duel.aborted = true
	d._finish(1)
	await until("Continua")
	await shot("sconfitta")
	await click("Continua")
	await wait(0.4)
	s = main.screen.story
	ok(s.phase == "over", "la sconfitta chiude la caccia")
	await shot("fine_caccia")
	await click("Nuova caccia")
	s = main.screen.story
	ok(s.phase == "packs" and s.deck.size() == 15 and s.tries == 2, "caccia nuova")
	while not s.open_pack().is_empty():
		pass
	s.packs_done()
	s.draft(s.draft_cards().slice(0, 10))
	main.show_story()
	await wait(0.4)
	await click("Combatti")
	await wait(0.6)
	d = main.screen
	d._finish(0)
	var again := Story.new()
	ok(again.restore() and again.step == 1 and again.phase == "reward", "vittoria salvata subito")
	await until("Continua")
	await shot("vittoria")
	await click("Continua")
	await wait(0.4)
	await shot("premio")
	await open_one()
	await until("Continua")
	await click("Continua")
	s = main.screen.story
	var total := 0
	for k in s.owned.values():
		total += k
	ok(s.phase == "ladder" and s.step == 1 and total == 45 and s.deck.size() == 25, "cinque carte in piu', mazzo sempre da 25")
	# Ultima sfida e finale
	while s.step < 20:
		s.win()
		s.open_pack()
		s.packs_done()
	main.show_story()
	await wait(0.4)
	await shot("finale")
	await click("Combatti")
	await wait(1.0)
	ok(int(main.screen.duel.rules.tokens) == 30, "30 Token all'ultima sfida")
	var song: String = load("res://ui/audio.gd").me.now
	main.screen.duel.marker = -9
	main.screen._pick_mood("story_final")
	ok(song == "Story_FinalBoss" and main.screen.mood == "story_final", "il boss finale tiene la sua musica: " + song)
	main.screen.duel.marker = 0
	await shot("duello_finale")
	main.screen._finish(0)
	await until("Continua")
	await click("Continua")
	await wait(0.3)
	await click("Salta")
	await wait(0.4)
	await shot("completata")
	ok(main.screen.story.phase == "end", "storia finita")
	await click("Ricomincia la storia")
	await click("Ricomincia")
	await wait(0.3)
	ok(main.screen.story.phase == "packs" and main.screen.story.best == 21, "da capo, col record")
	main.screen.back()
	await wait(0.3)
	ok(find("Storia") != null, "Indietro torna al menu")
	Story.erase()
	print("OK" if fails == 0 else "ERRORI", ": %d controlli, %d falliti" % [checks, fails])
	quit(1 if fails > 0 else 0)
