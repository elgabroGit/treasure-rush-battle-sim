## La Storia nell'account: passaggio dal dispositivo, due dispositivi insieme, assenza di connessione.
## Serve il servizio degli account in locale (vedi deploy/test.sh). L'altro dispositivo e' finto: manda solo richieste.
## godot --path . --script res://tests/story_sync_ui.gd -- --server=... --account=http://127.0.0.1:8792/api [--touch] [<immagini>]
extends SceneTree

const Story := preload("res://core/story.gd")
const Account := preload("res://net/account.gd")
const Sync := preload("res://net/story_sync.gd")
const DB := preload("res://core/card_db.gd")
var bad := 0
var shots := ""
var main
var tag := "%d" % (OS.get_process_id() % 100000)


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
		root.get_texture().get_image().save_png("%s/%s.png" % [shots, name])


func button(text: String) -> Button:
	for b in main.screen.find_children("*", "Button", true, false):
		if b.text == text and b.is_visible_in_tree() and not b.is_queued_for_deletion():
			return b
	return null


## Aspetta il pulsante e lo preme.
func press(text: String) -> void:
	if await until(func(): return button(text) != null):
		button(text).pressed.emit()
		await process_frame
	else:
		ok(false, "manca il pulsante " + text)


func shows(text: String) -> bool:
	return await until(func(): return main.screen.find_children("*", "Label", true, false).any(func(l): return text in l.text and l.is_visible_in_tree()))


func at_rest() -> bool:
	return await until(func(): return not main.sync.sending and main.sync.waiting == null)


## Una caccia arrivata alla scala.
func ready_story() -> Story:
	var s := Story.new()
	s.begin()
	while not s.open_pack().is_empty():
		pass
	s.packs_done()
	s.draft(s.draft_cards().slice(0, 10))
	return s


func _run() -> void:
	await process_frame
	load("res://ui/main.gd").profile = "user://online_test_sync_%s.cfg" % tag
	load("res://ui/settings.gd").file = "user://impostazioni_test_%s.cfg" % tag
	load("res://ui/updater.gd").source = "no"
	Account.file = "user://account_test_%s.cfg" % tag
	Sync.file = "user://storia_account_test_%s.cfg" % tag
	Story.file = "user://storia_test_%s.json" % tag
	DB.user_file = "user://mazzi_test_%s.json" % tag
	await load("res://tests/window.gd").fit(root, Vector2i(1600, 900))
	main = load("res://ui/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var acc = main.account
	var user := "Sto" + tag

	# Senza account: tutto resta qui
	ready_story()
	main.show_story(true)
	ok(await shows("Salvata su questo dispositivo") and Story.path() == Story.file, "senza account la Storia resta sul dispositivo")
	main.show_menu()

	# Con l'account: la storia fatta prima si puo' portare dentro
	await acc.ask("register", {"username": user, "email": "%s@prova.it" % user, "password": "segretissima"})
	ok(acc.inside() and acc.known == user, "account di prova")
	var other = Account.new()   # lo stesso giocatore su un altro dispositivo
	other.url = acc.url
	root.add_child(other)
	other.token = acc.token
	main.show_story(true)
	ok(await shows("cominciata senza account"), "propone di portare la storia nell'account")
	await shot("porta")
	await press("Portala nell'account")
	ok(await shows("Salvata nel tuo account") and not FileAccess.file_exists(Story.file), "la storia e' passata all'account")
	await shot("scala")
	await at_rest()

	# Un altro dispositivo prova ad aprirla, poi conferma
	var busy: Dictionary = await other.ask("story_open", {"device": "altro", "label": "un telefono Android"})
	ok(busy.get("busy", false) == true, "di la' arriva l'avviso")
	var there: Dictionary = await other.ask("story_open", {"device": "altro", "label": "un telefono Android", "take": true})
	ok(there.has("lease") and there.data.phase == "ladder", "di la' si riparte dallo stesso punto")
	main.screen.story.fight()   # qui si prova a salvare
	ok(await shows("Hai aperto la Storia su un telefono Android"), "qui si interrompe, con la spiegazione")
	await shot("interrotta")
	var next: Dictionary = there.data
	next.tries = 7
	ok((await other.ask("story_save", {"lease": there.lease, "data": next})).has("rev"), "di la' si salva")

	# Si torna qui: avviso anche da questa parte, e si riparte dai progressi dell'altro
	main.show_menu()
	main.show_story(true)
	ok(await shows("Stai già giocando la Storia su un telefono Android"), "qui arriva l'avviso")
	await shot("aperta_altrove")
	await press("Continua qui")
	ok(await shows("Caccia n. 7") and main.screen.story.duel.is_empty(), "valgono i progressi dell'altro dispositivo")
	ok((await other.ask("story_save", {"lease": there.lease, "data": next})).has("lost"), "di la' non si puo' piu' scrivere")

	# Perdere il posto a meta' duello
	await press("Combatti")
	ok(await until(func(): return main.screen.get("story") is bool and main.screen.duel != null), "duello aperto")
	await at_rest()
	there = await other.ask("story_open", {"device": "altro", "label": "un browser", "take": true})
	ok(there.data.duel.has("seed"), "il duello in corso segue il giocatore")
	main.sync.beat()
	ok(await shows("Hai aperto la Storia su un browser"), "il duello qui si chiude")
	await press("Continua qui")
	ok(await shows("Duello in pausa"), "e si riprende da dove era")

	# Uscire libera il posto
	main.show_menu()
	await until(func(): return not main.sync.active())
	await create_timer(0.5).timeout
	there = await other.ask("story_open", {"device": "altro", "label": "un browser"})
	ok(there.has("lease"), "dopo l'uscita si apre altrove senza avviso")
	await other.ask("story_close", {"lease": there.lease})

	# Senza connessione: si gioca con la copia e poi si manda
	var url: String = acc.url
	acc.url = "http://127.0.0.1:1/api"
	main.show_story(true)
	ok(await shows("Account irraggiungibile"), "senza connessione lo dice")
	await shot("senza_connessione")
	await press("Gioca senza connessione")
	ok(await shows("da mandare all'account"), "si gioca con la copia")
	main.screen.story.tries = 8
	main.screen.story.save()
	main.show_menu()
	acc.url = url
	main.show_story(true)
	ok(await shows("Caccia n. 8") and await shows("Salvata nel tuo account"), "tornata la connessione, i progressi vanno nell'account")
	await at_rest()
	main.show_menu()
	await create_timer(0.5).timeout

	# Progressi diversi su due dispositivi: decide il giocatore
	acc.url = "http://127.0.0.1:1/api"
	main.show_story(true)
	await press("Gioca senza connessione")
	main.screen.story.tries = 9
	main.screen.story.save()
	main.show_menu()
	acc.url = url
	there = await other.ask("story_open", {"device": "altro", "label": "un browser"})
	ok(int(there.data.tries) == 8, "di la' c'erano i progressi mandati")
	next = there.data
	next.tries = 20
	await other.ask("story_save", {"lease": there.lease, "data": next})
	await other.ask("story_close", {"lease": there.lease})
	main.show_story(true)
	ok(await shows("Quale vuoi tenere?"), "due storie diverse: si sceglie")
	await shot("due_storie")
	await press("Quella dell'account")
	ok(await shows("Caccia n. 20"), "vale quella scelta")
	await at_rest()
	main.show_menu()
	await create_timer(0.5).timeout

	# Azzerata dal pannello amministratore: sul server c'e' una Storia vuota, e qui sparisce la copia vecchia
	there = await other.ask("story_open", {"device": "altro", "label": "un browser"})
	var blank := FileAccess.get_file_as_string("res://account/ladder.py").get_slice("NO_STORY = ", 1).get_slice("   #", 0).replace("'", "\"").replace("False", "false")
	await other.ask("story_save", {"lease": there.lease, "data": JSON.parse_string(blank)})
	await other.ask("story_close", {"lease": there.lease})
	ok(Story.saved(), "qui c'e' ancora la copia vecchia")
	load("res://ui/settings.gd").save("storia", "segreta", true)   # l'interruttore di prova del pannello
	main.show_story(true)
	ok(await until(func(): return main.sync.active()) and main.screen.story.phase == "intro" and main.screen.story.tries == 0 and main.screen.story.best == 0 and main.screen.story.owned.is_empty(), "Storia azzerata: si riparte da zero (%s, caccia %d, record %d)" % [main.screen.story.phase, main.screen.story.tries, main.screen.story.best])
	main.screen.show_campaigns()
	await process_frame
	ok(main.screen.page.find_child("Campagna_segreta", true, false).disabled and await shows("???"), "e la Discesa torna nascosta, anche con l'interruttore del pannello acceso")
	await shot("azzerata")
	# Accesa di nuovo, cominciata e poi spenta: non resta aperta
	main.show_menu()
	await create_timer(0.5).timeout
	load("res://ui/settings.gd").save("storia", "segreta", true)
	main.show_story()
	ok(await until(func(): return main.screen.page.find_child("Campagna_segreta", true, false) != null) and await shows("interruttore del pannello") and main.screen.story.select("segreta"), "riaccesa, si prova")
	await at_rest()
	main.show_menu()
	await create_timer(0.5).timeout
	load("res://ui/settings.gd").save("storia", "segreta", false)
	main.show_story()
	ok(await until(func(): return main.screen.page.find_child("Campagna_segreta", true, false) != null) and main.screen.page.find_child("Campagna_segreta", true, false).disabled and main.screen.story.campaign == "forte", "spenta, si richiude anche se era cominciata")
	await at_rest()
	main.show_menu()
	await create_timer(0.5).timeout

	# Uscito dall'account, la Storia dell'account non si vede
	await acc.leave()
	main.show_story(true)
	ok(await until(func(): return main.screen.story.phase == "intro") and Story.path() == Story.file, "senza accesso si torna alla storia del dispositivo")
	print("storia-account: ", "tutto OK" if bad == 0 else "%d ERRORI" % bad)
	quit(1 if bad else 0)
