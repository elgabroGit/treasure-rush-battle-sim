## Scalata con i bot spenti dall'amministratore: si aspettano solo persone, e chi cerca lo legge. Vale anche a ricerca iniziata.
## godot --path . --script res://tests/ladder_bots_ui.gd -- --server=ws://127.0.0.1:8799 --account=http://127.0.0.1:8798/api [--touch] [<immagini>]
## Il server di gioco va avviato con --seek=2, e il servizio account con la password di prova.
extends "res://tests/ladder_ui.gd"

const Net := preload("res://net/client.gd")


func said(text: String) -> bool:
	return main.screen.find_children("*", "Label", true, false).any(func(l): return l.is_visible_in_tree() and text in l.text)


func bots(on: bool) -> void:
	var token: String = (await main.account.ask("admin_login", {"password": "password-del-server"})).admin
	var r: Dictionary = await main.account.ask("admin_ladder_save", {"admin": token, "rules": {"numbers": {} if on else {"bots": 0}, "cards": {}}})
	await ok(not r.has("error"), "bot %s" % ("accesi" if on else "spenti"))


## Il riquadro "Online adesso" del pannello.
func online() -> Dictionary:
	var token: String = (await main.account.ask("admin_login", {"password": "password-del-server"})).admin
	return await main.account.ask("admin_live", {"admin": token})


func _run() -> void:
	await process_frame
	load("res://ui/main.gd").profile = "user://online_test_bot_%s.cfg" % tag
	load("res://ui/settings.gd").file = "user://impostazioni_test_bot_%s.cfg" % tag
	load("res://ui/updater.gd").source = "no"
	load("res://net/account.gd").file = "user://account_test_bot_%s.cfg" % tag
	DB.user_file = "user://mazzi_test_bot_%s.json" % tag
	await load("res://tests/window.gd").fit(root, Vector2i(1600, 900))
	main = load("res://ui/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	# Un altro giocatore, senza schermo: entra in coda piu' tardi
	await main.account.ask("register", {"username": "Due" + tag, "email": "d%s@prova.it" % tag, "password": "password1"})
	await main.account.ask("ladder_start", {"starter": "BLUE"})
	var ticket: String = (await main.account.ask("ticket")).ticket
	await main.account.ask("register", {"username": "Uno" + tag, "email": "u%s@prova.it" % tag, "password": "password1"})
	await main.account.ask("ladder_start", {"starter": "RED"})
	await bots(true)
	await main.show_ladder()
	await until(func(): return main.screen.get("page") == "home" and not main.screen.busy)
	# Si cerca con i bot accesi, e l'amministratore li spegne subito
	await press("Cerca un avversario")
	await ok(await until(func(): return main.screen.queued) and said("controllato dal computer"), "bot accesi: si dice che puo' arrivarne uno")
	await bots(false)
	await ok(await until(func(): return said("solo giocatori umani")), "spenti a ricerca iniziata: chi cerca lo legge")
	await create_timer(5.0).timeout
	await ok(main.screen is Ladder and said("In attesa di un giocatore umano... 7 s") or said("In attesa di un giocatore umano... 8 s") or said("In attesa di un giocatore umano... 9 s"), "nessun bot, e i secondi non ripartono: " + main.screen.seek_note.text)
	await fits("ricerca senza bot")
	await shot("20_senza_bot")
	var live := await online()
	await ok(live.known and live.seeking == 1 and live.ranked == 0 and live.users.size() == 1 and live.users[0].where == "Scalata: cerca un avversario", "il pannello vede chi cerca: %s" % live)
	# Arriva una persona
	var two := Net.new()
	two.url = Net.server_url()
	root.add_child(two)
	two.enter({"t": "ladder", "ticket": ticket})
	await ok(await until(func(): return main.screen is Prep) and main.net.prep.rival.name == "Due" + tag and not main.net.prep.rival.bot, "arriva una persona")
	await create_timer(5.5).timeout
	live = await online()
	await ok(live.seeking == 0 and live.ranked == 2 and live.ranked_duels == 1 and live.ranked_bots == 0 and live.users.size() == 2 and live.users[0].where == "Scalata: in duello", "e chi gioca: %s" % live)
	two.leave()
	main.net.leave()
	await create_timer(0.5).timeout
	# Dalla pagina iniziale si sa gia' prima di cercare
	await main.show_ladder()
	await until(func(): return main.screen.get("page") == "home" and not main.screen.busy)
	if find("Continua") != null:
		await press("Continua")
	await ok(said("BOT spenti: solo giocatori umani"), "si legge anche prima di cercare")
	await fits("pagina iniziale senza bot")
	await shot("21_casa_senza_bot")
	await press("Cerca un avversario")
	await ok(said("solo giocatori umani") and await until(func(): return main.screen.queued), "di nuovo in attesa")
	await bots(true)
	await ok(await until(func(): return main.screen is Prep) and main.net.prep.rival.bot, "riaccesi: arriva un bot senza ricominciare la ricerca")
	print("scalata senza bot: %d errori" % bad)
	quit(1 if bad else 0)
