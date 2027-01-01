## Prova account e partite: schermate, biglietti, risultati salvati. Servono i due server locali (vedi deploy/test.sh).
## godot --path . --script res://tests/account_ui.gd -- --server=ws://127.0.0.1:8791 --account=http://127.0.0.1:8792/api --mail=<cartella> [--touch] [<immagini>]
extends SceneTree

const Net := preload("res://net/client.gd")
const DB := preload("res://core/card_db.gd")
const Prize := preload("res://ui/prize.gd")
const PlayerCard := preload("res://ui/player_card.gd")

var bad := 0
var shots := ""
var mails := ""
var fake := ""                  # finto Google
var main
var tag := "%d" % (OS.get_process_id() % 100000)


func _initialize() -> void:
	root.unfocusable = true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--mail="):
			mails = a.trim_prefix("--mail=")
		elif a.begins_with("--google="):
			fake = a.trim_prefix("--google=")
		elif not a.begins_with("--"):
			shots = a
	_run()


func popup() -> Control:
	for c in main.screen.get_children():
		if c is PlayerCard and not c.is_queued_for_deletion():
			return c
	return null


func words(c: Control) -> String:
	return "\n".join(c.find_children("*", "Label", true, false).map(func(l): return l.text))


func tap(at: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = at
		e.global_position = at
		root.push_input(e, true)
		await process_frame


## Un tocco vero sull'immagine apre il profilo giusto; un tocco fuori lo chiude.
func card(face: Control, who: String, name: String) -> void:
	await tap(face.get_child(0).get_global_rect().get_center())
	ok(await until(func(): return popup() != null and popup().ready_), "profilo aperto: " + name)
	await create_timer(0.3).timeout
	var p = popup()
	ok(who in words(p) and "Iscritto dal" in words(p) and not "Token" in words(p), "e' quello di %s, senza Token" % who)
	ok(Rect2(0, 0, 1920, 1080).encloses(p.panel.get_global_rect()), "sta nello schermo")
	await shot("profilo_" + name)
	await tap(p.panel.get_global_rect().get_center())
	ok(popup() == p and not p.closing, "toccando dentro resta aperto")
	for i in 30:   # la rotellina oltre la fine non deve chiuderlo
		for down in [true, false]:
			var e := InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_WHEEL_DOWN
			e.pressed = down
			e.position = Vector2(40, 540) if i % 2 == 0 else p.panel.get_global_rect().get_center()
			e.global_position = e.position
			root.push_input(e)
	await create_timer(0.3).timeout
	ok(popup() == p and not p.closing, "la rotellina non lo chiude")
	await tap(Vector2(40, 540))
	ok(await until(func(): return popup() == null), "toccando fuori si chiude")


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
		await create_timer(0.3).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s.png" % [shots, name])


func press(text: String) -> void:
	for b in main.screen.find_children("*", "Button", true, false):
		if b.text == text and b.is_visible_in_tree() and not b.is_queued_for_deletion():
			b.pressed.emit()
			return
	ok(false, "manca il pulsante " + text)


func fill(v: Dictionary) -> void:
	for k in v:
		main.screen.f[k].text = v[k]


func done() -> bool:
	return await until(func(): return not main.screen.busy)


func code(mail: String) -> String:
	return FileAccess.get_file_as_string("%s/%s.txt" % [mails, mail]).split("è:")[1].strip_edges().left(6)


func fits(what: String) -> void:
	await process_frame
	await process_frame
	var r: Rect2 = main.screen.get_children().filter(func(c): return c is PanelContainer)[0].get_global_rect()
	ok(Rect2(0, 0, 1920, 1080).encloses(r), "%s sta nello schermo %s" % [what, r])


func _run() -> void:
	await process_frame
	var Main = load("res://ui/main.gd")
	Main.profile = "user://online_test_account_%s.cfg" % tag
	load("res://ui/settings.gd").file = "user://impostazioni_test_%s.cfg" % tag
	load("res://ui/updater.gd").source = "no"
	load("res://net/account.gd").file = "user://account_test_%s.cfg" % tag
	DB.user_file = "user://mazzi_test_%s.json" % tag
	await load("res://tests/window.gd").fit(root, Vector2i(1600, 900))  # 16:9: nessun margine ai lati
	main = load("res://ui/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await fits("menu")
	await shot("menu")
	var acc = main.account
	var user := "Gio" + tag
	var mail := "g%s@prova.it" % tag
	press("Gioca online")
	await process_frame
	ok(main.screen.page == "login" and "serve un account" in main.screen.status.text, "senza account si va all'accesso")
	await fits("accesso")
	await shot("accesso")
	press("Crea un account")
	fill({"username": user, "email": mail, "password": "segretissima", "again": "diversa"})
	press("Crea l'account")
	ok("diverse" in main.screen.status.text, "password ripetuta male")
	await shot("registrazione")
	fill({"again": "segretissima"})
	press("Crea l'account")
	ok("accettare i termini" in main.screen.status.text, "senza accettare i termini non si crea")
	main.screen.f.terms.button_pressed = true
	press("Crea l'account")
	ok(await until(func(): return main.in_lobby and "lobby" in main.screen), "registrato, si passa subito al gioco online")
	ok(acc.inside() and main.screen.who.text == user and not main.screen.who.editable, "in partita vale il nome dell'account")

	# Il secondo giocatore, senza grafica
	var acc2 = load("res://net/account.gd").new()
	acc2.url = load("res://net/account.gd").server_url()
	var other := await _login(acc2, "Altro" + tag)
	ok(other, "secondo account")
	var foe := Net.new()
	foe.url = Net.server_url()
	root.add_child(foe)
	var deck: Array = DB.all_decks().values()[0]
	var state := {"error": "", "started": false}
	foe.failed.connect(func(t): state.error = t)
	foe.started.connect(func(_i): state.started = true)
	foe.enter({"t": "create", "name": "Furbo", "deck": deck, "rules": {}, "vis": "hidden"})
	await until(func(): return state.error != "")
	ok("serve un account" in state.error, "il server rifiuta chi non ha un account: " + state.error)
	state.error = ""
	foe.enter({"t": "create", "name": "Furbo", "deck": deck, "rules": {}, "vis": "hidden", "ticket": "inventato"})
	await until(func(): return state.error != "")
	ok("Accesso non valido" in state.error, "biglietto falso")
	# Premi e immagine: il secondo giocatore ha vinto le due Storie
	var lease: String = (await acc2.ask("story_open", {"device": "x", "label": "x"})).lease
	await acc2.ask("story_save", {"lease": lease, "data": {"phase": "end", "best": 21, "dark_best": 10}})
	await acc2.ask("avatar", {"avatar": "32_BLUE"})
	ok((await acc2.ask("me")).me.awards.size() == 2, "premi assegnati dal salvataggio della Storia")
	foe.enter({"t": "create", "name": "x", "deck": deck, "rules": {}, "vis": "open", "ticket": (await acc2.ask("ticket")).ticket})
	var lobby = main.screen
	var mine := func(): return lobby.rows.values().filter(func(w): return "Altro" + tag in w.name.text)
	ok(await until(func(): return mine.call().size() == 1), "la stanza dell'altro e' nell'elenco")
	var faces: Control = mine.call()[0].faces
	ok(faces.get_child_count() == 1 and faces.get_child(0).get_child_count() == 4 and faces.get_child(0).get_child(1).tooltip_text.begins_with("Stella Nera") and faces.get_child(0).get_child(3).text == mine.call()[0].name.text, "nell'elenco immagine, un premio solo e nome")
	await fits("elenco")
	await shot("elenco")
	await card(faces.get_child(0), "Altro" + tag, "elenco")
	lobby._ask(lobby.lobby.rooms.filter(func(r): return r.names[0] == "Altro" + tag)[0].id)
	ok(await until(func(): return foe.knocks.size() == 1 and lobby.page == "wait"), "richiesta mandata")
	ok(foe.knocks[0].look == {"avatar": "", "awards": [], "user": user, "badge": ""}, "l'host vede chi chiede: %s" % [foe.knocks[0].look])
	await fits("attesa")
	await shot("attesa")
	lobby._cancel()
	foe.leave()
	await until(func(): return mine.call().is_empty())
	main.screen.show_page("create")
	main.screen._create()
	ok(await until(func(): return main.screen.page == "room"), "stanza creata")
	var room: String = main.screen.code_label.text
	state.error = ""
	foe.enter({"t": "join", "code": room, "deck": deck, "ticket": (await acc.ask("ticket")).ticket})
	await until(func(): return state.error != "")
	ok("è tua" in state.error, "non si gioca contro se stessi")
	foe.enter({"t": "join", "code": room, "name": "Furbo", "deck": deck, "ticket": (await acc2.ask("ticket")).ticket})
	ok(await until(func(): return state.started and "duel" in main.screen), "partita iniziata")
	ok(main.screen.foe_name == "Altro" + tag, "il nome lo decide l'account: " + str(main.screen.foe_name))
	ok(main.screen.badge != null and main.screen.badge.get_child(1).tooltip_text.begins_with("Stella Nera"), "il premio dell'avversario sul tavolo")
	await create_timer(1.0).timeout
	await shot("duello")
	await card(main.screen.badge, "Altro" + tag, "avversario")
	await card(main.screen.my_badge, user, "mio")
	foe.say("ma che c4zzo, bella mossa")
	ok(await until(func(): return not main.net.chat.is_empty()), "messaggio arrivato")
	ok(str(main.net.chat).contains("ma che *****, bella mossa"), "parola vietata coperta nella chat: %s" % [main.net.chat])
	foe.leave()
	var won := false
	for i in 20:
		var r: Dictionary = await acc.ask("matches")
		won = r.matches.size() == 1 and r.matches[0].result == "vinta" and r.matches[0].reason == "abbandono" and r.matches[0].foe == "Altro" + tag
		if won:
			break
		await create_timer(0.3).timeout
	ok(won, "risultato salvato nell'account")

	main.show_account()
	ok(await until(func(): return main.screen.page == "profile"), "profilo")
	ok(acc.me.stats.won == 1, "statistiche")
	await press("Come ti vedono gli altri")
	ok(await until(func(): return popup() != null and popup().ready_), "il proprio profilo come lo vedono gli altri")
	ok("1 partita, 1 vinta, 0 perse" in words(popup()) and "Stanze online" in words(popup()), "con le vittorie")
	await shot("profilo_mio")
	main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	ok(await until(func(): return popup() == null) and main.screen.page == "profile", "Indietro chiude solo il profilo")
	await fits("profilo")
	await shot("profilo")
	fill({"code": code(mail)})
	press("Conferma")
	await until(func(): return acc.me.verified)
	ok(acc.me.verified, "email confermata")
	await press("Scegli dall'elenco")
	var picker = main.screen.get_child(-1)
	picker.picked.emit("23_BLUE", [])
	ok(main.screen.f.favorite.text == DB.cards()["23_BLUE"].nome and main.screen.f.show_favorite.button_pressed, "carta preferita presa dall'elenco")
	fill({"name": "Il Grande Gio", "place": "Verona", "favorite": DB.cards()["23_BLUE"].nome, "bio": "Gioco solo Blu.\nSfidatemi!"})
	main.screen.f.bio.text_changed.emit()   # come scrivendo
	ok(await until(func(): return acc.me.name == "Il Grande Gio" and acc.me.bio.contains("\n")), "il profilo si salva da solo")
	ok(await until(func(): return main.screen.status.text == "Profilo salvato."), "e lo dice")
	fill({"place": "Padova"})
	press("Bacheca")   # cambiando pagina subito
	press("Profilo")
	ok(main.screen.f.place.text == "Padova", "tornando subito si vede la modifica")
	ok(await until(func(): return acc.me.place == "Padova"), "si salva cambiando pagina")
	await create_timer(0.5).timeout
	ok(acc.me.place == "Padova", "una risposta vecchia non lo annulla")
	fill({"place": "Verona"})
	main.show_menu()
	ok(await until(func(): return acc.me.place == "Verona"), "si salva tornando al menu")
	main.show_account()
	ok(await until(func(): return main.screen.page == "profile"), "di nuovo il profilo")
	fill({"name": "merda"})
	main.screen.f.name.text_changed.emit("")
	ok(await until(func(): return main.screen.status.text.begins_with("Profilo non salvato")) and acc.me.name == "Il Grande Gio", "nome vietato rifiutato: " + main.screen.status.text)
	fill({"name": "Il Grande Gio"})
	main.screen.f.name.text_changed.emit("")
	ok(await until(func(): return main.screen.status.text == "Profilo salvato."), "corretto, si salva")
	await fits("profilo salvato da solo")
	await shot("profilo_salvato")
	await press("Come ti vedono gli altri")
	ok(await until(func(): return popup() != null and popup().ready_), "profilo dopo le modifiche")
	ok(popup().find_children("*", "", true, false).any(func(n): return n.get_meta("preferita", "") == "23_BLUE"), "la carta preferita si vede")
	await create_timer(0.3).timeout
	await shot("profilo_preferita")
	popup().close()
	await until(func(): return popup() == null)
	press("Bacheca")
	await done()
	await fits("bacheca vuota")
	await shot("bacheca_vuota")
	lease = (await acc.ask("story_open", {"device": "x", "label": "x"})).lease
	await acc.ask("story_save", {"lease": lease, "data": {"phase": "end", "best": 21}})
	await acc.ask("story_close", {"lease": lease})
	var prize := func(): return main.get_children().filter(func(c): return c is Prize and not c.is_queued_for_deletion())
	ok(await until(func(): return prize.call().size() == 1) and prize.call()[0].keys == ["story"], "il premio nuovo viene annunciato")
	await create_timer(0.8).timeout
	await shot("premio")
	prize.call()[0].close()
	await create_timer(0.8).timeout
	ok(prize.call().is_empty() and not (await acc.ask("me")).has("news"), "una volta sola")
	press("Bacheca")
	await done()
	await process_frame
	var pick: Callable = func(): return main.screen.find_children("*", "OptionButton", true, false).filter(func(b): return b.has_meta("scelta") and not b.is_queued_for_deletion())[0]
	ok(pick.call().get_meta("scelta") == ["", "none", "story"] and acc.me.face.badge == "story", "si sceglie fra i propri premi")
	pick.call().item_selected.emit(1)
	ok(await until(func(): return acc.me.badge == "none" and acc.me.face.badge == ""), "nessun premio accanto al nome")
	await done()
	pick.call().item_selected.emit(2)
	ok(await until(func(): return acc.me.badge == "story"), "premio scelto")
	await done()
	var star: Control = main.screen.find_children("*", "ColorRect", true, false).filter(func(n): return n.is_visible_in_tree() and n.size.x > 200 and "Hai vinto la Scalata del Forte" in n.tooltip_text)[0]
	if tag == "touch":
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = true
		e.position = star.get_global_rect().get_center()
		e.global_position = e.position
		root.push_input(e)
		await create_timer(0.6).timeout
		ok(star.get_child_count() == 1 and "Hai vinto" in star.get_child(0).text, "tenendo premuto si legge la spiegazione")
		await shot("spiegazione")
		e = e.duplicate()
		e.pressed = false
		root.push_input(e)
		await create_timer(0.1).timeout
		ok(star.get_child_count() == 0, "e lasciando sparisce")
	ok(acc.me.awards.keys() == ["story"] and main.screen.find_children("*", "Label", true, false).any(func(l): return l.text == "???"), "una stella vinta, l'altra resta un mistero")
	await fits("bacheca")
	await shot("bacheca")
	press("Profilo")
	ok(main.screen.find_children("*", "VBoxContainer", true, false).any(func(n): return n.get_meta("premio", "") == "story"), "il premio scelto si vede nel proprio account")
	press("Cambia immagine")
	await fits("immagini")
	await shot("immagini")
	var voids: Array = main.screen.find_children("*", "Button", true, false).filter(func(b): return b.get_meta("avatar", "").ends_with("_VOID"))
	ok(voids.size() == 8, "ci sono anche le Carte Vuoto")
	for sc in main.screen.find_children("*", "ScrollContainer", true, false):
		sc.scroll_vertical = 100000
	await create_timer(0.3).timeout
	await shot("immagini_vuoto")
	var voids_id: String = voids[2].get_meta("avatar")
	voids[2].pressed.emit()
	ok(await until(func(): return main.screen.page == "profile" and acc.me.avatar == voids_id), "una Carta Vuoto come immagine")
	press("Cambia immagine")
	main.screen.find_children("*", "Button", true, false).filter(func(b): return b.get_meta("avatar", "") == "23_BLUE")[0].pressed.emit()
	ok(await until(func(): return main.screen.page == "profile" and acc.me.avatar == "23_BLUE"), "immagine scelta")
	await shot("profilo_immagine")
	press("Partite")
	await done()
	await fits("partite")
	await shot("partite")
	fill({"search": "Altro" + tag})
	press("Vedi il profilo")
	await done()
	ok(main.screen.page == "other", "profilo pubblico")
	await shot("pubblico")

	DB.save_user_decks({"Mio": deck})
	press("Sicurezza e dati")
	await fits("sicurezza")
	await shot("sicurezza")
	press("Aggiorna adesso")
	ok(await until(func(): return "Mazzi aggiornati: 1" in main.screen.status.text), "mazzi mandati all'account: " + main.screen.status.text)
	DirAccess.remove_absolute(DB.user_file)   # come su un dispositivo nuovo
	main.show_free()
	await main.deck_sync.run()
	ok(DB.user_decks().get("Mio") == deck, "mazzi ripresi dall'account")
	var box: OptionButton = main.deck_boxes[-2][0]
	ok(box.is_item_separator(0) and box.get_item_text(1) == "Mio" and box.get_item_icon(1) != null and box.is_item_separator(2), "i tuoi mazzi per primi")
	ok(main.deck_names()[main.opts.foe] == DB.builtin_decks().keys()[0], "l'avversario resta su un mazzo di base")
	box.show_popup()
	await shot("tendina")
	box.get_popup().hide()
	main.show_account()
	await until(func(): return main.screen.page == "profile")
	press("Sicurezza e dati")
	var dump: Dictionary = (await acc.ask("export")).dump
	ok(dump.mazzi.has("Mio") and dump.partite.size() == 1, "esportazione")

	await acc.leave()
	main.show_account()
	press("Ho dimenticato la password")
	fill({"email": mail})
	press("Mandami un codice")
	await until(func(): return main.screen.page == "reset")
	await create_timer(0.3).timeout
	fill({"code": code(mail), "password": "tuttanuova"})
	press("Cambia password ed entra")
	ok(await until(func(): return main.screen.page == "profile"), "password recuperata con l'email")
	press("Sicurezza e dati")
	fill({"old": "tuttanuova"})
	main.screen._delete()
	await process_frame
	press("Elimina")
	ok(await until(func(): return main.screen.page == "login"), "account eliminato")
	ok(not acc.inside(), "e uscito")
	if fake != "":
		await _google(acc)
	for x in [Main.profile, load("res://ui/settings.gd").file, load("res://net/account.gd").file, DB.user_file, main.deck_sync._file()]:
		DirAccess.remove_absolute(x)
	print("account: ", "tutto OK" if bad == 0 else "%d ERRORI" % bad)
	quit(1 if bad > 0 else 0)


## Accesso con il finto Google di account/fake_google.py, che fa anche la parte del browser.
func _google(acc) -> void:
	var opened := []
	main.screen.launch = func(u): opened.append(u)
	var them := "goo%s@gmail.com" % tag
	await _fetch("/who?set=" + JSON.stringify({"email": them, "sub": tag}).uri_encode())
	ok(await until(func(): return main.screen.google), "il tasto di Google compare")
	main.screen.show_page("login")
	await fits("accesso con Google")
	await shot("accesso_google")
	press("Crea un account")
	await fits("registrazione con Google")
	await shot("registrazione_google")
	press("Registrati con Google")
	ok(opened.size() == 1 and main.screen.page == "google", "si apre il browser")
	await fits("attesa di Google")
	await shot("google")
	var html := await _fetch("/browse?url=" + opened[0].uri_encode())
	ok('"pin">%s<' % acc.google_pin(main.screen.g_key) in html, "stesso codice nel gioco e nella pagina")
	ok(await until(func(): return main.screen.page == "google_name"), "manca solo il nome utente")
	await fits("nome utente")
	await shot("google_nome")
	fill({"username": "Goo" + tag})
	press("Crea l'account")
	ok("accettare i termini" in main.screen.status.text, "anche qui servono i termini")
	main.screen.f.terms.button_pressed = true
	press("Crea l'account")
	ok(await until(func(): return main.screen.page == "profile") and acc.me.username == "Goo" + tag and acc.me.verified, "account creato con Google")
	press("Sicurezza e dati")
	ok(not main.screen.f.has("old"), "niente password da scrivere")
	await shot("google_sicurezza")
	await acc.leave()
	main.screen.show_page("login")
	press("Entra con Google")
	await _fetch("/browse?url=" + opened[1].uri_encode())
	ok(await until(func(): return main.screen.page == "profile") and acc.me.username == "Goo" + tag, "la seconda volta si entra subito")
	press("Sicurezza e dati")
	main.screen._delete()
	await process_frame
	press("Elimina")
	ok(await until(func(): return main.screen.page == "login"), "eliminato senza password")
	press("Entra con Google")
	await _fetch("/browse?ok=0&url=" + opened[2].uri_encode())
	ok(await until(func(): return main.screen.page == "login") and "annullato" in main.screen.status.text, "annullato dalla pagina")


func _fetch(path: String) -> String:
	var h := HTTPRequest.new()
	root.add_child(h)
	h.request(fake + path)
	var r: Array = await h.request_completed
	h.queue_free()
	return r[3].get_string_from_utf8()


func _login(a, name: String) -> bool:
	root.add_child(a)
	a.token = ""
	a.file = "user://account_test_%s.cfg" % tag
	var keep := FileAccess.get_file_as_string(a.file)
	var r: Dictionary = await a.ask("register", {"username": name, "email": name + "@prova.it", "password": "password2"})
	FileAccess.open(a.file, FileAccess.WRITE).store_string(keep)
	return not r.has("error")
