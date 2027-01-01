## Prova le canzoni: rotazione, musica di tensione, anteprime e canzoni spente.
## godot --path . --script res://tests/songs_ui.gd [-- --touch] [<cartella per le immagini>]
extends SceneTree

var bad := 0
var shots := ""


func _initialize() -> void:
	root.unfocusable = true
	for a in OS.get_cmdline_user_args():
		if not a.begins_with("--"):
			shots = a
	_run()


func ok(good: bool, what: String) -> void:
	print(("OK       " if good else "FALLITO  ") + what)
	if not good:
		bad += 1


func wait(t: float) -> void:
	await create_timer(t).timeout


func click(c: Control) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = c.get_global_rect().get_center()
		e.global_position = e.position
		root.push_input(e, true)
		await process_frame
	await wait(0.1)


func shot(name: String) -> void:
	if shots != "":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s.png" % [shots, name])


func _run() -> void:
	await process_frame
	var Main = load("res://ui/main.gd")
	Main.profile = "user://online_test_nessuno.cfg"
	var Settings = load("res://ui/settings.gd")
	Settings.file = "user://impostazioni_test_%d.cfg" % OS.get_process_id()
	load("res://ui/updater.gd").source = "no"
	var Story = load("res://core/story.gd")
	Story.file = "user://storia_test_canzoni_%d.json" % OS.get_process_id()
	load("res://net/account.gd").file = "user://account_test_canzoni.cfg"
	var P = load("res://ui/playlist.gd")
	var Audio = load("res://ui/audio.gd")

	var total := 0
	for g in P.GROUPS:
		for s in P.GROUPS[g][2]:
			total += 1
			ok(P.stream(s) != null and P.stream(s).get_length() > (3.0 if g == "ranked_up" else 5.0), "canzone " + s)
	ok(total == 65, "65 canzoni")
	ok(P.duel_group(0, 5, "story_boss", "story_boss") == "story_boss", "la Storia ha la sua musica")
	var song := ""
	var seen := {}
	var clean := true
	for i in 400:
		var n: String = P.next("battle", song)
		clean = clean and (song == "" or P.info(n)[1] != P.info(song)[1])
		seen[n] = true
		song = n
	ok(clean and seen.size() == 6, "mai due versioni dello stesso tema di fila, e si sentono tutte")
	for s in ["Battle_2", "Battle_2_var", "Battle_3", "Battle_3_var"]:
		P.set_on(s, false)
	ok(P.next("battle", "Battle_1") == "Battle_1_var", "se resta un tema solo si alternano le versioni")
	P.set_on("Battle_1", false)
	ok(P.next("battle", "Battle_1_var") == "Battle_1_var", "una sola accesa si ripete")
	P.set_on("Battle_1_var", false)
	ok(P.next("battle", "") == "", "tutte spente: silenzio")
	for s in P.GROUPS.battle[2]:
		P.set_on(s, true)
	var moods := []
	for pair in [[0, 3], [1, 3], [2, 3], [-2, 3], [1, 2], [0, 1], [3, 5], [-3, 5], [2, 4], [1, 4], [1, 5], [4, 10], [2, 10]]:
		moods.append(P.duel_group(pair[0], pair[1]))
	ok(moods == ["battle", "winning", "winning", "losing", "winning", "battle", "winning", "losing", "winning", "battle", "battle", "winning", "battle"], "musica secondo i passi: %s" % [moods])
	var mood := "battle"
	moods = []
	for marker in [0, 2, 1, 0, -1, -2, 0, 1, 2]:   # su 5 passi: resta finche' non scatta l'altra
		mood = P.duel_group(marker, 5, mood)
		moods.append(mood)
	ok(moods == ["battle", "winning", "winning", "winning", "winning", "losing", "losing", "losing", "winning"], "la musica resta finché non scatta l'altra: %s" % [moods])
	ok(P.duel_group(2, 3, "ranked_oro", "ranked_oro", "ranked_") == "ranked_winning" and P.duel_group(-2, 3, "ranked_oro", "ranked_oro", "ranked_") == "ranked_losing" and P.duel_group(0, 3, "ranked_oro", "ranked_oro", "ranked_") == "ranked_oro", "la Scalata ha le sue musiche")
	ok(load("res://net/protocol.gd").DIVISIONS.all(func(x): return P.GROUPS.has("ranked_" + x.to_lower())), "ogni rank ha la sua musica")
	mood = "ranked_oro"
	moods = []
	for marker in [2, 3, 4, 1, 0, -3, -4, -1, 0, 4, -1]:   # Scalata, su 5 passi: solo all'ultimo, e al centro torna il rank
		mood = P.duel_group(marker, 5, mood, "ranked_oro", "ranked_")
		moods.append(mood.trim_prefix("ranked_"))
	ok(moods == ["oro", "oro", "winning", "winning", "oro", "oro", "losing", "losing", "oro", "winning", "oro"], "la Scalata cambia all'ultimo passo: %s" % [moods])
	P.set_when("scalata", "winning", "mai")
	ok(P.duel_group(4, 5, "ranked_oro", "ranked_oro", "ranked_") == "ranked_oro" and P.duel_group(4, 5, "ranked_winning", "ranked_oro", "ranked_") == "ranked_oro" and P.duel_group(4, 5) == "winning", "Mai: resta il rank, le altre modalita' non cambiano")
	P.set_when("storia", "losing", "presto")
	ok(P.story_group(-2, 5, "story_boss", "story_boss") == "losing" and P.story_group(4, 5, "story_boss", "story_boss") == "story_boss", "la Storia si regola da sola")
	P.set_when("scalata", "winning", "ultimo")
	P.set_when("storia", "losing", "ultimo")
	Story.use({"music": {"scalata": {"winning": "presto"}, "storia": {"losing": "mai"}}})
	ok(P.when("scalata", "winning") == "presto" and P.when("storia", "losing") == "mai", "chi non ha scelto segue l'amministratore")
	P.set_when("scalata", "winning", "mai")
	ok(P.when("scalata", "winning") == "mai", "chi ha scelto tiene la sua")
	Story.use({"music": {"scalata": {"winning": "presto"}, "all": {"master": true}}})
	ok(P.when("scalata", "winning") == "presto" and P.when("libero", "losing") == "presto", "Master Rule: vale per tutti")
	Story.use({"music": {"scalata": {"winning": "presto"}}})
	ok(P.when("scalata", "winning") == "mai", "tolta la Master Rule torna la scelta del giocatore")
	P.set_when("scalata", "winning", "presto")
	Story.use({})
	ok(P.when("scalata", "winning") == "ultimo", "tornando al valore di tutti si segue di nuovo quello")
	for s in P.GROUPS.losing[2]:
		P.set_on(s, false)
	ok(P.duel_group(-2, 3, "winning") == "battle", "canzoni di un momento tutte spente: torna la battaglia")
	for s in P.GROUPS.losing[2]:
		P.set_on(s, true)

	await load("res://tests/window.gd").fit(root, Vector2i(1600, 900))  # 16:9: nessun margine ai lati
	var main = load("res://ui/main.tscn").instantiate()
	root.add_child(main)
	await wait(0.4)
	var a = Audio.me
	ok(a.now.begins_with("MainMenu") and a.decks[a.live].playing, "nel menu suona " + a.now)
	var Options = load("res://ui/options.gd")
	Options.open(main, false, func(_on): pass)
	var o = main.get_child(main.get_child_count() - 1)
	await wait(0.2)
	await shot("opzioni")
	ok(Rect2(0, 0, 1920, 1080).encloses(o.get_child(0).get_global_rect()), "le Opzioni stanno nello schermo: %s" % o.get_child(0).get_global_rect())
	await click(o.songs_btn)
	var page = o.songs
	ok(page != null and page.listen.size() == 49, "si apre la pagina delle canzoni")
	ok(Rect2(0, 0, 1920, 1080).encloses(page.get_child(0).get_global_rect()), "la pagina sta nello schermo: %s" % page.get_child(0).get_global_rect())
	page.close()   # chi e' entrato nella Storia Segreta trova anche le sue
	await wait(0.1)
	var tale = Story.new()
	tale.begin()
	tale.dark_tries = 1
	tale.save()
	await click(o.songs_btn)
	page = o.songs
	ok(page.listen.size() == 65 and page.listen.has("Dark_Final_1"), "canzoni della Storia Segreta: %d" % page.listen.size())
	page.close()
	Story.erase()
	await wait(0.1)
	await click(o.songs_btn)
	page = o.songs
	ok(page.listen.size() == 49, "senza esserci entrati non si vedono")
	ok(range(21, 31).map(main._story_song) == ["dark_battle", "dark_boss", "dark_battle", "dark_boss", "dark_battle", "dark_boss", "dark_battle", "dark_boss", "dark_battle", "dark_final"] and main._story_song(20) == "story_final", "ogni ombra ha la sua musica")
	ok(page.picks.size() == 6 and page.picks.scalata_losing.text == "All'ultimo passo" and page.picks.storia_winning.text == "Mai" and page.picks.libero_winning.text == "Presto", "quando cambia la musica, per ogni modalita'")
	page.picks.scalata_losing.item_selected.emit(2)
	ok(P.when("scalata", "losing") == "presto", "la scelta si salva")
	page.picks.scalata_losing.item_selected.emit(1)
	await shot("tensione")
	Story.use({"music": {"all": {"master": true}}})
	page.close()
	await wait(0.1)
	await click(o.songs_btn)
	page = o.songs
	ok(page.picks.values().all(func(x): return x.disabled), "con la Master Rule le scelte sono bloccate")
	await shot("tensione_master")
	Story.use({})
	page.close()
	await wait(0.1)
	await click(o.songs_btn)
	page = o.songs
	ok(not page.picks.values().any(func(x): return x.disabled), "e poi tornano libere")
	Audio.tempo(0.84, 0.05)
	await wait(0.2)
	ok(absf(a.decks[a.live].pitch_scale - 0.84) < 0.01, "musica rallentata")
	for sc in page.find_children("*", "ScrollContainer", true, false):
		sc.ensure_control_visible(page.listen.Battle_2)
	await wait(0.1)
	var before: String = a.now
	await click(page.listen.Battle_2)
	ok(a.decks[a.live].pitch_scale == 1.0, "l'anteprima va a velocita' normale")
	ok(a.previewing == "Battle_2" and a.now == "Battle_2" and page.listen.Battle_2.text == "Ferma", "anteprima")
	await wait(0.5)
	await shot("canzoni")
	await click(page.toggles.Battle_2)
	ok(not P.is_on("Battle_2") and a.now == "Battle_2", "spegnere una canzone non ferma la sua anteprima")
	await click(page.listen.Battle_1)
	ok(a.previewing == "Battle_1" and page.listen.Battle_2.text == "Ascolta", "un'anteprima per volta")
	await click(page.listen.Battle_1)
	ok(a.previewing == "" and a.now == before and a.decks[a.live].get_playback_position() > 0.2, "torna la musica di prima, da dov'era")
	Audio.tempo(1.0, 0.05)
	a.set_song(before, false)
	ok(a.now.begins_with("MainMenu") and a.now != before, "spenta quella in corso, parte l'altra")
	var other: String = a.now
	a.set_song(other, false)
	ok(a.now == "", "tutte spente: silenzio")
	a.set_song(other, true)
	ok(a.now == other, "riaccesa: riparte")
	a.set_song(before, true)
	for sc in page.find_children("*", "ScrollContainer", true, false):  # sul telefono sta piu' in basso
		sc.ensure_control_visible(page.listen.Winning_1)
	await wait(0.1)
	await click(page.listen.Winning_1)
	main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await wait(0.1)
	ok(not is_instance_valid(page) and is_instance_valid(o) and a.previewing == "" and a.now == other, "Indietro chiude le canzoni, ferma l'anteprima e lascia le Opzioni")
	main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await wait(0.1)
	ok(not is_instance_valid(o), "poi chiude le Opzioni")

	main.start_duel()
	await wait(0.3)
	ok(a.track == "battle" and a.now.begins_with("Battle") and a.now != "Battle_2", "nel duello suona " + a.now)
	var d = main.screen
	d.duel.marker = -(int(d.duel.rules.goal) - 1)
	d.on_event("turn", {"turn": 2})
	ok(a.now.begins_with("Losing"), "a un passo dalla sconfitta: " + a.now)
	var scary: String = a.now
	d.duel.marker = 0
	d.on_event("turn", {"turn": 3})
	ok(a.now == scary, "segnalino al centro, la musica resta: " + a.now)
	d.duel.marker = int(d.duel.rules.goal) - 1
	d.on_event("turn", {"turn": 4})
	ok(a.now.begins_with("Winning"), "scatta l'altra: " + a.now)
	P.set_when("libero", "winning", "mai")
	root.get_tree().call_group("duello", "retune")
	ok(a.now.begins_with("Battle"), "cambiando la regola si sente subito: " + a.now)
	P.set_when("libero", "winning", "presto")
	# Una Nera in campo: la musica rallenta solo dove e' permesso
	d.duel.marker = 0
	var dark = load("res://core/card.gd").new("05_BLACK", load("res://core/card_db.gd").cards()["05_BLACK"], 0)
	for allowed in [false, true]:
		Story.use({"music": {"libero": {"slow": allowed}}})
		dark.face_up = true
		d.duel.sides[0].slots[0] = dark
		d._shadow()
		await wait(1.9)
		ok(d.evil == 1.0 and absf(a.decks[a.live].pitch_scale - (0.84 if allowed else 1.0)) < 0.01, "Nera in campo, rallentamento %s: %.2f" % ["acceso" if allowed else "spento", a.decks[a.live].pitch_scale])
		d.duel.sides[0].slots[0] = null
		d._shadow()
		await wait(1.9)
		ok(a.decks[a.live].pitch_scale > 0.99, "senza Nera torna normale")
	Story.use({})
	Audio.tempo(0.84, 0.05)
	await wait(0.2)
	Audio.finale("victory", "victory")
	await wait(0.2)
	ok(a.decks[a.live].pitch_scale == 1.0, "la fanfara e' a velocita' normale")
	ok(a.now.begins_with("Victory"), "vittoria: " + a.now)
	a.decks[a.live].stop()
	a._finished(a.live)
	ok(a.now.begins_with("Victory") and not a.decks[a.live].playing, "la fanfara non si ripete")
	a.set_muted("Musica", true)
	Audio.finale("gameover", "defeat")
	ok(a.now == "" and a.voices.any(func(v): return v.playing and "defeat" in v.stream.resource_path), "musica spenta: suona l'effetto")
	a.set_muted("Musica", false)
	main.show_menu()
	ok(a.now.begins_with("MainMenu"), "tornando al menu: " + a.now)
	Audio.music("ranked_lobby")
	ok(Audio.jingle("ranked_up") and a.now.begins_with("Ranked_UP") and a.track == "ranked_lobby", "promozione: " + a.now)
	await wait(4.0)
	ok(a.now.begins_with("Ranked_Lobby") and a.decks[a.live].playing, "finito il motivo riprende la musica: " + a.now)
	a.set_muted("Musica", true)
	ok(not Audio.jingle("ranked_up"), "a musica spenta il motivo non parte")
	a.set_muted("Musica", false)
	DirAccess.remove_absolute(Settings.file)
	print("canzoni: ", "tutto OK" if bad == 0 else "%d ERRORI" % bad)
	quit(1 if bad > 0 else 0)
