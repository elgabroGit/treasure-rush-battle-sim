## Pannello amministratore: accesso, modifiche, prova di una sfida, "solo qui" e pubblicazione per tutti.
## Serve il servizio degli account in locale con ADMIN_HASH di prova (vedi deploy/test.sh).
## godot --path . --script res://tests/admin_ui.gd -- --account=http://127.0.0.1:8793/api [--touch] [cartella schermate]
extends SceneTree

const Style := preload("res://ui/style.gd")
const DB := preload("res://core/card_db.gd")
const Story := preload("res://core/story.gd")
const Settings := preload("res://ui/settings.gd")
const Tuning := preload("res://net/tuning.gd")
const Admin := preload("res://ui/admin.gd")
var bad := 0
var shots := ""
var main


func _initialize() -> void:
	root.unfocusable = true
	for a in OS.get_cmdline_user_args():
		if not a.begins_with("--"):
			shots = a
	create_timer(75.0).timeout.connect(func():
		print("FALLITO  tempo scaduto")
		quit(1))
	_run()


func ok(good: bool, what: String) -> void:
	print(("OK       " if good else "FALLITO  ") + what)
	if not good:
		bad += 1


func until(cond: Callable, secs := 12.0) -> bool:
	var t0 := Time.get_ticks_msec()
	while not cond.call():
		if Time.get_ticks_msec() - t0 > secs * 1000:
			return false
		await process_frame
	return true


func shot(name: String) -> void:
	if shots != "":
		await create_timer(0.4).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s%s.png" % [shots, "touch_" if Style.touch() else "pc_", name])


func button(text: String) -> Button:
	var found: Button = null   # l'ultimo: le finestre aperte dopo stanno sopra
	for b in main.find_children("*", "Button", true, false):
		if b.text == text and b.is_visible_in_tree() and not b.is_queued_for_deletion():
			found = b
	return found


func press(text: String) -> void:
	if await until(func(): return button(text) != null):
		button(text).pressed.emit()
		await process_frame
		await process_frame
	else:
		ok(false, "manca il pulsante " + text)


func shows(text: String, secs := 12.0) -> bool:
	return await until(func(): return main.find_children("*", "Label", true, false).any(func(l): return text in l.text and l.is_visible_in_tree()), secs)


func write(text: String) -> void:
	for f in main.screen.find_children("*", "LineEdit", true, false):
		if f.secret and f.is_visible_in_tree():
			f.text = text


## Tutto cio' che si vede deve stare dentro la finestra (gli elenchi scorrono, quindi non contano).
func inside(where: String) -> void:
	var out := []
	for b in main.screen.find_children("*", "Button", true, false):
		if not b.is_visible_in_tree():
			continue
		var p: Node = b.get_parent()
		while p != null and not p is ScrollContainer:
			p = p.get_parent()
		if p == null and not Rect2(-Style.margin.x, -Style.margin.y, 1920 + 2 * Style.margin.x, 1080 + 2 * Style.margin.y).grow(1).encloses(b.get_global_rect()):
			out.append(b.text)
	ok(out.is_empty(), "tutto dentro la finestra: %s %s" % [where, out])


func _run() -> void:
	var who := "touch" if Style.touch() else "pc"
	var dir := "user://prova_admin_%s" % who
	DirAccess.make_dir_recursive_absolute(dir)
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DB.user_file = dir + "/mazzi.json"
	Story.file = dir + "/storia.json"
	Settings.file = dir + "/impostazioni.cfg"
	Tuning.folder = dir
	load("res://net/account.gd").file = dir + "/account.cfg"
	load("res://net/story_sync.gd").file = dir + "/sync.cfg"
	load("res://ui/updater.gd").source = "no"
	Admin.salt = "00112233445566778899aabbccddeeff"
	Admin.mark = Admin.stamp("gioco-prova")
	load("res://ui/main.gd").profile = dir + "/profilo.cfg"
	main = load("res://ui/main.tscn").instantiate()
	await load("res://tests/window.gd").fit(root, Vector2i(1600, 740 if Style.touch() else 900))
	root.add_child(main)
	await process_frame
	main.show_menu()
	await create_timer(0.5).timeout

	# si entra dalle Opzioni
	await press("Opzioni")
	await shot("opzioni")
	await press("Amministratore")
	ok(main.screen is Admin, "dalle Opzioni si apre il pannello")
	ok(button("Spegni tutti gli effetti") == null, "la finestra Opzioni si chiude")
	ok(button("Entra") != null and button("Usa solo qui") == null, "prima serve la password")
	write("sbagliata")
	await press("Entra")
	ok(await shows("Password sbagliata"), "password sbagliata rifiutata")
	await shot("accesso")
	write("gioco-prova")
	await press("Entra")
	ok(await until(func(): return button("Usa solo qui") != null), "la password del gioco apre il pannello")
	ok(main.admin.token == "", "ma non da' la chiave del server")

	# sfide
	await shot("sfide")
	inside("sfide")
	var a = main.screen
	a.steppers.goal.step(1)
	a.steppers.tokens.step(1)
	ok(Story.stages()[0].goal == int(Story.data().stages[0].goal) + 1 and Story.rules(0).tokens == 11, "passi e Token cambiati")
	a.steppers.tokens.step(-1)
	ok(not a.state.draft.stages["0"].has("tokens"), "tornato normale: non resta segnato")
	ok(await shows("modifiche non ancora attive"), "avviso: non ancora attive")
	a.state.stage = 4
	a._open(0)
	a.steppers.foe_tokens.step(1)
	await process_frame
	await press("Prova questa sfida")
	await create_timer(0.6).timeout
	ok(main.screen.get("decks") != null and main.screen.rules.has("foe_tokens"), "si gioca la sfida 5 modificata")
	ok(not FileAccess.file_exists(Story.file), "nessuna Storia salvata")
	ok(Story.tuning.stages.is_empty(), "fuori dal pannello valgono i valori veri")
	await shot("prova")
	main.screen.quit_to_menu.emit()
	await process_frame
	await process_frame
	a = main.screen
	ok(a is Admin and a.state.stage == 4 and Story.tuning.stages["4"].has("foe_tokens"), "dopo la prova si torna alle modifiche")

	# testi
	await press("Testuale")
	a.words.name.text = "Il Custode"
	a.words.name.text_changed.emit("Il Custode")
	a.words.before.text = "Prova di testo. ".repeat(24)
	a.words.before.text_changed.emit()
	ok(Story.stages()[4].name == "Il Custode" and Story.stages()[4].before.begins_with("Prova di") and Story.stages()[4].has("foe_tokens"), "nome e testo della sfida")
	await press("Cambia carta")
	await shot("testi_carta")
	a.find_children("*", "ColorRect", true, false).filter(func(x): return x.has_method("shut"))[-1].picked.emit("05_BLUE", null)
	await process_frame
	ok(Story.stages()[4].face == "05_BLUE" and a.words.name.text == "Il Custode", "carta della sfida cambiata")
	await create_timer(0.3).timeout
	await shot("testi")
	inside("testi")
	# come li vede il giocatore, anche con un testo lungo
	var tale = load("res://ui/story.gd").new()
	a.add_child(tale)
	tale.main = main
	tale.story = Story.new()
	tale.story.begin()
	tale.story.phase = "ladder"
	tale.story.step = 4
	tale._show_ladder()
	await process_frame
	var long: Label = tale.find_children("*", "Label", true, false).filter(func(l): return l.text.begins_with("Prova di"))[0]
	ok(long.get_line_count() * long.get_line_height() <= 306, "il testo lungo sta nel suo spazio: %d" % (long.get_line_count() * long.get_line_height()))
	await shot("testi_gioco")
	tale.queue_free()
	await process_frame
	await press("Testi originali")
	ok(Story.stages()[4].name == Story.data().stages[4].name and not Story.tuning.stages["4"].has("face") and Story.tuning.stages["4"].has("foe_tokens"), "testi originali, i numeri restano")
	a.state.stage = Story.stages().size()
	a._open(0)
	a.words[1].text = "Seconda schermata"
	a.words[1].text_changed.emit()
	ok(Story.tale("intro")[1] == "Seconda schermata" and Story.tale("intro")[0] == Story.data().intro[0], "inizio della Storia")
	await shot("testi_inizio")
	await press("Testi originali")
	ok(Story.tuning.tales.is_empty(), "inizio originale")
	a.state.stage = 4
	a.state.words = false
	a._open(0)

	# bustine
	await press("Bustine")
	await shot("bustine")
	inside("bustine")
	a.steppers["Segreta"].step(1)
	ok(Story.odds(0)["Segreta"] == Story.normal_odds(0)["Segreta"] + 1, "peso delle Segrete cambiato")
	await press("Apri una bustina")
	await shot("bustina")
	await press("Chiudi")
	await press("Aprine 2000")
	ok(await until(func(): return a.report.get_parsed_text().contains("Più rare"), 30.0), "resoconto delle 2000 bustine")
	await shot("resoconto")
	await press("Copia sulle fasi dopo")
	await press("Copia")
	ok(await until(func(): return Story.odds(20)["Segreta"] == Story.odds(0)["Segreta"]), "copiato fino all'ultima fase")

	# carte
	await press("Carte")
	await shot("carte")
	inside("carte")
	a.search = "judas"
	a._fill()
	await process_frame
	ok(a.rows.get_children().filter(func(r): return r.visible).size() == 1, "ricerca per nome")
	var st = a.steppers["23_BLUE"]
	while st.value > 0:
		st.step(-1)
	ok(Story.chance("23_BLUE", 0) == 0 and Story.chance("23_BLUE", 20) == 0 and await shows("mai"), "Judas non esce piu'")
	a.state.scope = 5
	a._fill()
	ok(a.steppers["23_BLUE"].value == 0, "in una fase sola si parte dal valore generale")
	a.steppers["23_BLUE"].step(1)
	ok(Story.chance("23_BLUE", 5) == 10 and Story.chance("23_BLUE", 6) == 0, "eccezione per una fase")
	a.search = "blu rara"
	a._fill()
	await shot("carte_ricerca")

	# premi
	await press("Premi")
	a.state.prize = a.Awards.ALL.keys().find("packs5")
	a._open(a.PRIZES)
	for x in [["name", "Dita Veloci"], ["goal", "7"]]:
		a.words[x[0]].text = x[1]
		a.words[x[0]].text_changed.emit(x[1])
	ok(Story.tuning.prizes == {"packs5": {"name": "Dita Veloci", "goal": 7}} and a.Awards.info("packs5").text == "Hai aperto 7 bustine nella Scalata.", "premio cambiato: %s" % [Story.tuning.prizes])
	a._open(a.PRIZES)
	await shot("premi")
	inside("premi")
	await press("Torna al premio originale")
	ok(Story.tuning.prizes.is_empty(), "premio originale")

	# musica
	await press("Musica")
	a.words.scalata_losing.select(2)
	a.words.scalata_losing.item_selected.emit(2)
	a.words.scalata_slow.button_pressed = true
	a.words.storia_slow.button_pressed = false
	ok(Story.tuning.music == {"scalata": {"losing": "presto", "slow": true}, "storia": {"slow": false}}, "musica cambiata: %s" % [Story.tuning.music])
	var List = load("res://ui/playlist.gd")
	ok(List.when("scalata", "losing") == "presto" and List.usual("scalata", "slow") and not List.usual("storia", "slow") and List.usual("libero", "slow"), "e il gioco la segue")
	ok(Story.clean({"music": {"scalata": {"losing": "boh", "slow": 1, "x": 2}, "altro": {"slow": true}, "storia": 3}}).music.is_empty(), "valori strani ignorati")
	a.words.master.button_pressed = true
	ok(Story.tuning.music.all == {"master": true} and List.master(), "Master Rule accesa")
	await shot("musica")
	inside("musica")
	await press("Torna alla musica originale")
	ok(Story.tuning.music.is_empty() and a.words.scalata_slow.text == "No", "musica originale")
	await press("Carte")

	# solo qui
	await press("Usa solo qui")
	ok(Tuning.only_here and await shows("su questo dispositivo"), "solo su questo dispositivo")
	await press("Menu")
	ok(Story.chance("23_BLUE", 0) == 0, "valgono anche fuori dal pannello")
	main.show_admin()
	await process_frame

	# per tutti: serve la password del server, quella del gioco non basta
	await press("Pubblica per tutti")
	write("gioco-prova")
	await press("Entra")
	ok(await shows("Password sbagliata"), "per pubblicare la password del gioco non vale")
	write("password-del-server")
	await press("Entra")
	ok(await until(func(): return button("Pubblica") != null), "chiede conferma")
	await shot("pubblica")
	await press("Pubblica")
	ok(await shows("vale per tutti"), "pubblicato")
	ok(not Tuning.only_here and Tuning.shared.cards["all"]["23_BLUE"] == 0, "i valori di tutti sono i nuovi")
	Tuning.shared = {}
	await Tuning.fetch(main.account)
	ok(Tuning.shared.get("cards", {}).get("all", {}).get("23_BLUE", -1) == 0, "un altro dispositivo li riceve")
	await press("Annulla pubblicazione")
	await press("Torna indietro")
	ok(await shows("Tornati i valori"), "pubblicazione annullata")
	ok(not Tuning.shared.cards.has("all"), "tornati i valori di prima")
	await press("Valori originali")
	ok(Story.tuning == Story.clean({}), "valori originali")
	# Scalata: regole sul server, ban list e Card Ban Phase
	await press("Scalata")
	a = main.screen
	ok(await until(func(): return a.body.get_child_count() > 0 and a.body.get_child(-1).get("boxes") != null and a.body.get_child(-1).boxes.size() > 100), "linguetta Scalata")
	var lad = a.body.get_child(-1)
	ok(a.story_btns.all(func(b): return b.disabled) and a._same_ladder(), "qui si puo' solo pubblicare")
	ok(lad.banned("01_WHITE") and lad.out_row.get_child_count() == 1, "Olam'Akhel bannata in partenza")
	lad.boxes["05_BLUE"].ban.button_pressed = false
	lad.boxes["05_BLUE"].never.button_pressed = true
	ok(lad.boxes["05_BLUE"].ban.disabled and "2" in lad.out_text.text, "bannata: le altre scelte si spengono")
	lad.ban("01_WHITE", false)
	ok(lad.value("01_WHITE", "limit") == 1 and lad.boxes["01_WHITE"].limit.value == 1, "riammessa")
	lad.ban("01_WHITE", true)
	lad.boxes["01_BLUE"].ban.button_pressed = true
	lad.boxes["01_BLUE"].shop.button_pressed = false
	lad.steppers.pack.step(2)
	lad.steppers["odds Segreta"].step(5)
	await shot("scalata")
	inside("scalata")
	ok(await shows("non ancora pubblicate") and lad.value("05_BLUE", "limit") == 0, "modifiche in attesa")
	lad.show_only = 1
	lad._fill()
	ok(lad.boxes.size() == 2 and lad.boxes.has("05_BLUE") and lad.boxes.has("01_WHITE"), "filtro delle carte bannate")
	await press("Pubblica per tutti")
	await press("Pubblica")
	ok(await shows("usa queste regole"), "regole della Scalata pubblicate")
	var r: Dictionary = await main.account.ask("admin_ladder", {"admin": a.state.token})
	ok(r.rules.numbers == {"pack": 8.0, "odds Segreta": 20.0} and r.rules.cards["05_BLUE"] == {"limit": 0.0, "ban": false} and r.rules.cards["01_BLUE"] == {"ban": true, "shop": false}, "sul server: %s" % r.get("rules"))
	lad = a.body.get_child(-1)
	lad.steppers.pack.step(-2)
	lad.steppers.pack.step(2)
	ok(a._same_ladder(), "tornare al valore di prima non e' una modifica")
	await press("Annulla pubblicazione")
	await press("Torna indietro")
	ok(await shows("Tornate le regole") and a.state.ladder.rules.cards.is_empty(), "pubblicazione annullata")
	await press("Ricette più forti per ogni rank")
	var rec = a.get_child(-1)
	ok(await shows("Ancora nessun duello registrato a Bronzo") and rec.copy.disabled, "ricette: ancora nessuna")
	var decks: Array = DB.builtin_decks().values()
	var none := {"players": [], "bots": []}
	var one := {"deck": decks[0], "won": 9.0, "lost": 1.0, "drawn": 0.0, "human": 3.0, "human_won": 2.0, "variants": 2.0, "names": ["Mario", "Luigi"]}
	rec.take([none, none, {"players": [one, one.merged({"deck": decks[1], "won": 1.0, "lost": 0.0, "human": 0.0, "variants": 1.0, "names": ["Peach"]}, true)], "bots": [one.merged({"names": []}, true)]}, none, none])
	ok(rec.rank == 2 and await shows("Oro n. 1") and rec.cards.get_child_count() > 8 and "90%" in rec.list.get_child(-2).text and "pochi duelli" in rec.list.get_child(-1).text, "ricette del rank più alto che ne ha")
	await create_timer(0.3).timeout
	await shot("ricette")
	inside("ricette")
	rec.list.get_child(-1).pressed.emit()
	var had := DB.user_decks().size()
	await press("Salva nei miei mazzi")
	ok(DB.user_decks().size() == had + 1 and DB.user_decks().get("Oro n. 2") == decks[1], "ricetta salvata tra i propri mazzi")
	var left_ := DB.user_decks()   # altrimenti passa all'account registrato piu' avanti
	left_.erase("Oro n. 2")
	DB.save_user_decks(left_)
	await press("Chiudi")
	await press("Carte")
	ok(not a.story_btns[0].disabled, "le altre linguette restano della Storia")
	# Giocatori: registrati, ospiti e storico
	var made: Dictionary = await main.account.ask("register", {"username": "Mario_%s" % who, "email": "m%s@x.it" % who, "password": "password1"})
	ok(made.has("me"), "registrato un giocatore di prova")
	main.account.played("Storia", "Il Corsaro", 0, 7, 290)
	await create_timer(0.5).timeout
	await main.account.leave()
	main.account.played("Duello Libero", "Computer Normale", 1, 12, 400)
	await create_timer(0.5).timeout
	await press("Giocatori")
	a = main.screen
	ok(await until(func(): return a.body.get_child_count() > 0 and a.body.get_child(-1).get("games") != null and a.body.get_child(-1).games.size() == 2), "storico di tutte le partite")
	var pe = a.body.get_child(-1)
	ok(a.edit_btns.all(func(b): return b.disabled), "qui si guarda e basta")
	ok(await shows("1 registrati, 1 ospiti"), "quanti sono")
	await shot("giocatori")
	inside("giocatori")
	ok(pe.people.get_child(-1).text.begins_with("Mario_") and pe.people.get_child(-1).text.contains("computer e bot 1"), "il registrato, con le sue partite")
	main.get_children().filter(func(x): return x.get_script() == load("res://net/pulse.gd"))[0].beat()
	await create_timer(0.4).timeout
	pe._look()
	ok(await until(func(): return "1   (0 con account, 1 ospiti)" in pe.live_btn.text and "non risponde" in pe.live_btn.text), "online adesso: un ospite, e qui non c'e' un server di gioco: %s" % pe.live_btn.text)
	pe.live_btn.pressed.emit()
	ok(pe.pick.selected == 3 and await shows("Ospiti senza account") and await shows("Pannello"), "e dove si trova")
	await create_timer(0.3).timeout
	await shot("online")
	inside("online")
	pe._show(0)
	pe.people.get_child(-1).pressed.emit()
	ok(await until(func(): return pe.games.size() == 1), "le partite di uno solo")
	ok(pe.games.size() == 1 and pe.games[0].b == "Il Corsaro", "quella giusta")
	await shot("giocatore")
	await press("Modifica")
	var cl = a.get_child(-1)
	ok(await until(func(): return cl.state.get("started") == false), "scheda di chi non ha iniziato la Scalata")
	await press("Mazzo Rosso")
	ok(await until(func(): return cl.state.get("started") == true) and cl.numbers.tokens == 10 and not cl.dirty(), "Scalata iniziata dal pannello")
	cl.rank.item_selected.emit(7)
	cl.fields.tokens.text = "5"
	cl.fields.tokens.text_changed.emit("5")
	ok(cl.numbers.tokens == 10 and await shows("da 10 a 9999"), "Token fuori misura rifiutati")
	cl.fields.tokens.text = "77"
	cl.fields.tokens.text_changed.emit("77")
	cl.steppers["01_WHITE"].step(1)
	cl.prizes.dark = true
	ok(cl.changes() == {"set": {"points": 700, "tokens": 77}, "pool": {"01_WHITE": 1}, "awards": {"dark": true}}, "si manda solo cio' che cambia: %s" % cl.changes())
	await create_timer(0.3).timeout
	await shot("scheda")
	inside("scheda")
	await press("Salva")
	for b in cl.find_children("*", "Button", true, false):   # la conferma e' l'ultima finestra aperta
		if b.text == "Salva" and b.is_visible_in_tree() and b.get_parent().get_child_count() == 2:
			b.pressed.emit()
	ok(await until(func(): return int(cl.state.points) == 700 and int(cl.state.pool.get("01_WHITE", 0)) == 1), "salvato sul server")
	ok(pe.people.get_child(-1).text.contains("Oro II"), "il rank nell'elenco si aggiorna")
	await press("Annulla l'ultima modifica")
	await press("Torna indietro")
	ok(await until(func(): return int(cl.state.points) == 0 and not cl.state.pool.has("01_WHITE")), "annullato")
	await press("Azzera Scalata e premi")
	await create_timer(0.3).timeout
	await shot("azzera")
	await press("Azzera")
	ok(await until(func(): return cl.state.started == false) and pe.data.users[0].points == null, "Scalata e premi azzerati")
	await shot("azzerata")
	inside("azzerata")
	await press("Azzera Storia")
	await press("Azzera")
	ok(await shows("Non c'è niente da azzerare"), "Storia mai giocata: niente da azzerare")
	await press("Annulla l'ultima modifica")
	await press("Torna indietro")
	ok(await until(func(): return cl.state.started == true), "azzeramento annullato")
	await press("Chiudi")
	await process_frame
	# Il suo profilo, poi nei suoi panni
	await press("Vedi profilo")
	var card = a.get_child(-1)
	ok(await until(func(): return card.ready_) and await shows("Email: m%s@x.it" % who), "profilo completo")
	await create_timer(0.4).timeout
	await shot("profilo")
	inside("profilo")
	card.close()
	await create_timer(0.3).timeout
	DB.save_user_decks({"Solo mio": DB.builtin_decks().values()[0]}, false)
	var file_: String = DB.user_file
	await press("Impersona")
	for b in a.find_children("*", "Button", true, false):
		if b.text == "Impersona" and b.is_visible_in_tree() and b.get_parent().get_child_count() == 2:
			b.pressed.emit()
	ok(await until(func(): return main.account.acting()) and main.account.known == "Mario_" + who and not main.screen is Admin, "nei panni del giocatore")
	await main.deck_sync.run()
	ok(DB.user_file != file_ and DB.user_decks().is_empty() and (await main.account.ask("decks")).decks.is_empty(), "i mazzi dell'amministratore non finiscono a lui")
	await create_timer(0.4).timeout
	await shot("impersona")
	inside("impersona")
	main.show_account()
	await create_timer(0.8).timeout
	await shot("impersona_account")
	await main.show_ladder()
	await create_timer(1.2).timeout
	await shot("impersona_scalata")
	ok((await main.account.ask("delete", {"old": "password1"})).has("error"), "l'account non si elimina")
	var cfg := ConfigFile.new()
	cfg.load(load("res://net/account.gd").file)
	ok(str(cfg.get_value("account", "chiave", "")) == "", "la chiave del giocatore non si salva")
	await main.stop_acting()
	ok(not main.account.acting() and not main.account.inside() and DB.user_file == file_ and DB.user_decks().has("Solo mio") and main.screen is Admin and main.badge == null, "tornato amministratore, con i suoi mazzi")
	a = main.screen
	ok(await until(func(): return a.body.get_child_count() > 0 and not a.body.get_child(-1).data.is_empty()), "di nuovo nel pannello")
	ok(await shows("Copie del database: "), "si vede quando e' stata fatta la copia")
	pe = a.body.get_child(-1)
	pe.show_only = 2
	pe._fill()
	await pe._word("add", "mario*")
	ok("mario*" in pe.words and await shows("Aggiunta: mario*"), "parola vietata aggiunta")
	await shot("parole")
	inside("parole")
	await pe._load()
	pe.show_only = 0
	pe._fill()
	ok(pe.people.get_child(-1).text.begins_with("DA CONTROLLARE (nome utente, nome)"), "chi ha gia' un nome vietato viene segnalato")
	await pe._word("remove", "mario*")
	await pe._load()
	pe._fill()
	pe.people.get_child(-1).pressed.emit()
	ok(pe.delete_btn.visible, "si puo' eliminare")
	await press("Elimina account")
	await press("Elimina")
	ok(await shows("Account eliminato: Mario_"), "account eliminato dal pannello")
	ok(pe.data.users.is_empty() and not pe.delete_btn.visible, "non c'e' piu'")
	pe.show_only = 1
	pe._fill()
	ok(pe.people.get_child(-1).text.begins_with("127.0.0.1"), "l'ospite, con il suo IP")
	await shot("ospiti")
	pe.search = "zzz"
	pe._fill()
	ok(await shows("Nessuno."), "ricerca")
	await press("Carte")
	ok(not a.edit_btns.any(func(b): return b.disabled), "nelle altre linguette si pubblica ancora")
	await press("Menu")
	print("pannello: %s" % ("tutto OK" if bad == 0 else "%d FALLITI" % bad))
	quit(1 if bad else 0)
