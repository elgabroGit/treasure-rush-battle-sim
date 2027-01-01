## Schermate della Scalata: inizio, mazzi, bustine, negozio, Officina, classifica, ban, duello con un bot, risultato, pannello.
## godot --path . --script res://tests/ladder_ui.gd -- --server=ws://127.0.0.1:8795 --account=http://127.0.0.1:8792/api --db=<account.db> [--touch] [<immagini>]
extends SceneTree

const DB := preload("res://core/card_db.gd")
const Style := preload("res://ui/style.gd")
const DuelScreen := preload("res://ui/duel_screen.gd")
const Awards := preload("res://ui/awards.gd")
const Ladder := preload("res://ui/ladder.gd")
const Prep := preload("res://ui/ladder_prep.gd")
const PlayerCard := preload("res://ui/player_card.gd")

var bad := 0
var shots := ""
var base := ""
var main
var tag := "%d" % (OS.get_process_id() % 100000)


func _initialize() -> void:
	root.unfocusable = true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--db="):
			base = a.trim_prefix("--db=")
		elif not a.begins_with("--"):
			shots = a
	create_timer(150.0).timeout.connect(func():
		print("FALLITO  tempo scaduto")
		quit(1))
	_run()


func ok(good: bool, what: String) -> void:
	print(("OK       " if good else "FALLITO  ") + what)
	if not good:
		bad += 1
		await shot("errore")
		quit(1)   # il resto dipende da questo: inutile aspettare


func until(cond: Callable, secs := 12.0) -> bool:
	var t0 := Time.get_ticks_msec()
	while not cond.call():
		if Time.get_ticks_msec() - t0 > secs * 1000:
			return false
		await process_frame
	return true


func shot(name: String) -> void:
	if shots != "":
		await create_timer(0.35).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s%s.png" % [shots, "t_" if Style.touch() else "", name])


func find(text: String) -> Button:
	for b in root.find_children("*", "Button", true, false):
		if b.text == text and b.is_visible_in_tree() and not b.is_queued_for_deletion():
			return b
	return null


func press(text: String) -> void:
	var b := find(text)
	if b == null or b.disabled:
		await ok(false, "pulsante %s %s" % [text, "spento" if b != null else "assente"])
		return
	b.pressed.emit()
	await process_frame


## Un tocco vero apre il profilo; un altro fuori lo chiude.
func card(face: Control, want: String, name: String) -> void:
	for at in [face.get_global_rect().get_center(), Vector2(30, 540)]:
		for down in [true, false]:
			var e := InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_LEFT
			e.pressed = down
			e.position = at
			e.global_position = at
			root.push_input(e, true)
			await process_frame
		if at.x != 30.0:
			await ok(await until(func(): return popup() != null and popup().ready_), "profilo aperto: " + name)
			await create_timer(0.3).timeout
			var said := "\n".join(popup().find_children("*", "Label", true, false).map(func(l): return l.text))
			await ok(want in said and not "Token" in said, "con scritto %s, senza Token" % want)
			await shot("profilo_" + name)
	await ok(await until(func(): return popup() == null), "toccando fuori si chiude")


func popup() -> Control:
	for c in main.screen.get_children():
		if c is PlayerCard and not c.is_queued_for_deletion():
			return c
	return null


## Nessun testo o pulsante della schermata esce dai bordi.
func fits(what: String) -> void:
	await process_frame
	await process_frame
	var out: Array = []
	for c in main.screen.find_children("*", "Button", true, false) + main.screen.find_children("*", "Label", true, false):
		var p: Node = c.get_parent()
		while p != null and not p is ScrollContainer:
			p = p.get_parent()
		if p == null and c.is_visible_in_tree() and not Rect2(-2, -2, 1924, 1084).encloses(c.get_global_rect()) and c.text != "":
			out.append("%s %s" % [c.text.left(30), c.get_global_rect()])
	await ok(out.is_empty(), "%s sta nello schermo %s" % [what, out])


func give(user: String, what: String) -> void:
	OS.execute("python", ["-c", "import sqlite3,sys;c=sqlite3.connect(sys.argv[1],timeout=10);c.execute('update ladder set '+bytes.fromhex(sys.argv[3]).decode()+' where user=(select id from users where username=?)',(sys.argv[2],));c.commit()", base, user, what.to_utf8_buffer().hex_encode()])


func _run() -> void:
	await process_frame
	var Main = load("res://ui/main.gd")
	Main.profile = "user://online_test_scalata_%s.cfg" % tag
	load("res://ui/settings.gd").file = "user://impostazioni_test_%s.cfg" % tag
	load("res://ui/updater.gd").source = "no"
	load("res://net/account.gd").file = "user://account_test_%s.cfg" % tag
	DB.user_file = "user://mazzi_test_%s.json" % tag
	await load("res://tests/window.gd").fit(root, Vector2i(1600, 900))
	main = load("res://ui/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await fits("menu")
	await shot("00_menu")
	await press("Scalata")
	await ok(main.screen.page == "login" and "serve un account" in main.screen.status.text, "senza account si va all'accesso")
	var user := "Sca" + tag
	await main.account.ask("register", {"username": user, "email": "s%s@prova.it" % tag, "password": "password1"})
	main.show_ladder()
	await ok(await until(func(): return main.screen.get("page") == "start"), "prima volta: si sceglie il mazzo")
	await fits("scelta del mazzo")
	await shot("01_inizio")
	await press("Come funziona la Scalata?")
	await ok(main.screen.find_child("Rank", true, false).get_child_count() == 5, "guida prima di cominciare")
	await fits("guida, prima volta")
	main.screen.back()
	await process_frame
	await ok(main.screen.page == "start", "dalla guida si torna alla scelta del mazzo")
	main.screen.find_child("InizioRED", true, false).pressed.emit()
	await process_frame
	await press("Comincia")
	if main.screen.page == "start":
		for b in root.find_children("*", "Button", true, false):   # la conferma e' l'ultima finestra aperta
			if b.text == "Comincia" and b.is_visible_in_tree() and not b.name.begins_with("Inizio"):
				b.pressed.emit()
	await ok(await until(func(): return main.screen.page == "home") and main.climb.tokens == 10, "iniziata con 10 Token")
	await fits("pagina iniziale")
	await shot("02_casa")
	await press("Guida")
	await fits("guida")
	await shot("02_guida")
	var long: ScrollContainer = main.screen.body.find_children("*", "ScrollContainer", true, false).filter(func(x): return x.is_visible_in_tree())[0]
	long.scroll_vertical = 9999
	await shot("02_guida_fondo")
	# Bustine e negozio
	await press("Bustine e negozio")
	await ok(main.screen.find_child("Apri", true, false).disabled, "con 10 Token non si apre niente")
	give(user, "tokens=60,points=%d,shards=300" % (320 if Style.touch() else 640))   # lontane: le due prove insieme non devono trovarsi
	await main.show_ladder("shop")
	await until(func(): return main.climb.tokens == 60)
	await process_frame
	await fits("negozio")
	# Gli stemmi nella Bacheca del profilo: Argento per il telefono, Oro per il PC
	give(user, "best=points")
	main.show_account()
	await until(func(): return main.account.me.get("ladder") is Dictionary and int(main.account.me.ladder.best) > 0)
	await create_timer(0.3).timeout
	main.screen.show_page("awards")
	await create_timer(0.6).timeout
	await fits("stemmi in bacheca")
	var marks: Node = main.screen.find_children("*", "HBoxContainer", true, false).filter(func(x): return x.has_meta("stemmi") and not x.is_queued_for_deletion())[-1]
	await ok(marks.get_children().map(func(m): return m.get_child(1).text) == (["Bronzo III", "Argento I", "Oro", "Platino", "Maestro"] if Style.touch() else ["Bronzo III", "Argento III", "Oro I", "Platino", "Maestro"]), "stemmi raggiunti e mancanti")
	await shot("03_bacheca")
	marks.get_parent().get_parent().scroll_vertical = 9999
	await shot("03_bacheca_fondo")
	# Il premio finale: prima la sagoma con quanti ne mancano, poi il buco nero
	var last := func(): return main.screen.find_children("*", "HBoxContainer", true, false).filter(func(x): return x.has_meta("finale") and not x.is_queued_for_deletion())[-1]
	await ok(last.call().get_child(1).get_child(2).text == "%d su 27" % main.account.me.progress.winner[0] and main.account.me.progress.winner[0] >= 2, "premio finale: %s" % last.call().get_child(1).get_child(2).text)
	OS.execute("python", ["-c", "import sqlite3,sys;c=sqlite3.connect(sys.argv[1],timeout=10);c.execute('update users set awards=? where username=?',(chr(123)+chr(34)+'winner'+chr(34)+':1798800000'+chr(125),sys.argv[2]));c.commit()", base, user])
	main.screen.show_page("awards")
	await ok(await until(func(): return main.account.me.awards.has("winner") and "Conquistato" in last.call().get_child(1).get_child(2).text), "premio finale conquistato")
	last.call().get_parent().get_parent().scroll_vertical = 0
	await create_timer(0.5).timeout
	await fits("premio finale")
	await shot("03_finale")
	var popup: GDScript = load("res://ui/prize.gd")
	popup.show_all(main, ["winner"])
	await create_timer(1.2).timeout
	await shot("03_finale_annuncio")
	main.get_children().filter(func(c): return c.get_script() == popup)[0].close()
	OS.execute("python", ["-c", "import sqlite3,sys;c=sqlite3.connect(sys.argv[1],timeout=10);c.execute('update users set awards=? where username=?',(chr(123)+chr(125),sys.argv[2]));c.commit()", base, user])
	await main.show_ladder("shop")
	await until(func(): return main.screen.get("page") == "shop")
	await shot("03_negozio")
	main.screen.find_child("Apri", true, false).pressed.emit()
	await until(func(): return main.screen.shade != null)
	await create_timer(0.35).timeout
	await shot("04_bustina_carica")
	await create_timer(0.1).timeout
	await shot("04_bustina_scoppio")
	await ok(await until(func(): return find("Continua") != null, 30.0), "bustina aperta")
	await ok(main.climb.tokens == 54 and main.climb.pool.values().reduce(func(a, b): return a + b) == 35, "pagata 6 Token, 5 carte in piu'")
	await shot("04_bustina")
	await press("Continua")
	# Officina
	await press("Officina")
	await create_timer(0.8).timeout
	var f = main.screen
	var have: Dictionary = main.climb.pool.duplicate()
	var cheap: String = DB.cards().keys().filter(func(id): return f.views.has(id) and f.kind(id) == "Comune" and not have.has(id))[0]
	f._pick(cheap)
	await shot("05_officina")
	f.plus_btn.pressed.emit()
	await ok(await until(func(): return main.climb.pool.get(cheap, 0) == 1) and main.climb.shards == 275, "carta creata con 25 Frammenti")
	await until(func(): return not f.busy)
	await create_timer(1.2).timeout
	f.minus_btn.pressed.emit()
	await until(func(): return f.fx.get_child_count() > 6, 3.0)
	await shot("05_sbriciola")
	await ok(await until(func(): return not main.climb.pool.has(cheap)) and main.climb.shards == 280, "carta sbriciolata")
	await until(func(): return not f.busy)
	var used: String = main.climb.decks[main.climb.chosen][0]
	f._pick(used)
	await ok(f.minus_btn.disabled == (f.spare(used) < 1), "le carte dei mazzi non si sbriciolano")
	var stuck: Array = main.climb.pool.keys().filter(func(id): return f.spare(id) < 1)
	await ok(not stuck.is_empty() and main.climb.pool.keys().all(func(id): return (f.views[id].note != null and f.views[id].note.visible) == (id in stuck)), "etichetta solo sulle %d non sbriciolabili" % stuck.size())
	f._pick(stuck[0])
	await ok(f.preview.note.visible and f.preview.note.text == "Non sbriciolabile:\n" + main.climb.chosen, "con il nome del mazzo: " + f.preview.note.text.replace("\n", " "))
	await shot("05_bloccate")
	var rare: String = DB.cards().keys().filter(func(id): return f.kind(id) == "Rara")[0]
	await ok([f.grade([cheap], 5), f.grade([cheap], 50), f.grade([rare], 30), f.grade([cheap], 150), f.grade([cheap], 500)] == [0, 1, 2, 2, 3], "suoni piu' belli per carte rare o tanti Frammenti")
	for i in 4:   # creare: uno spettacolo per ogni rarita'
		var made: String = DB.cards().keys().filter(func(id): return f.views.has(id) and f.kind(id) == f.TINT.keys()[i])[0]
		f._pick(made)
		await create_timer(0.5).timeout
		f._forge(made)
		await create_timer(0.75).timeout
		await ok(get_nodes_in_group("portale").size() == 1, "il portale si apre")
		await shot("05_portale%d" % i)
		await create_timer(0.55).timeout
		await ok(load("res://ui/audio.gd").me.voices.any(func(v): return v.playing and v.stream.resource_path.get_file().begins_with(f.FORGE[i][1])), "creando si sente " + f.FORGE[i][1])
		await shot("05_crea%d" % i)
		await create_timer(1.0 + i * 0.45).timeout
	await ok(not f.fx.get_children().any(func(n): return n.get_script() == load("res://ui/card_view.gd")), "finito l'effetto la copia sparisce")
	for two in f.SOUNDS + f.FORGE:
		for x in two:
			await ok(not (load("res://ui/audio.gd").me.find("sfx", x) + load("res://ui/audio.gd").me.find("placeholder/sfx", x)).is_empty(), "suono " + x)
	await press("Indietro")
	# Mazzi
	await ok(await until(func(): return main.screen.get("page") == "home"), "tornato alla Scalata")
	await until(func(): return not main.screen.busy)
	await press("Mazzi")
	await shot("06_mazzi")
	await press("Nuovo mazzo")
	var e = main.screen
	e.title.text = "Prova"
	e.show_list(true)
	e._add(used)
	e._add(DB.cards().keys().filter(func(id): return not main.climb.pool.has(id) and not id.ends_with("VOID"))[0])
	await ok(e.deck.size() == 1, "nel mazzo solo le carte che si hanno")
	await create_timer(0.5).timeout
	await shot("07_editor")
	await press("Salva")
	await ok(await until(func(): return main.climb.decks.has("Prova")) and await until(func(): return main.screen.get("page") == "decks"), "mazzo nuovo salvato")
	await until(func(): return not main.screen.busy and find("Classifica") != null and not find("Classifica").disabled)
	await shot("08_mazzi")
	# I nomi restano in colonna, con o senza un premio accanto
	var mine := func(): return main.screen.find_children("*", "HBoxContainer", true, false).filter(func(n): return n.is_visible_in_tree() and n.get_meta("profilo", "") == user)[0]
	await press("Classifica")
	await until(func(): return not main.screen.busy)
	var bare: Control = mine.call()
	var x: float = bare.get_child(4).global_position.x
	await ok(bare.get_child(3).get_child_count() == 1, "senza premi solo l'immagine")
	OS.execute("python", ["-c", "import sqlite3,sys;c=sqlite3.connect(sys.argv[1],timeout=10);c.execute('update users set awards=? where username=?',(chr(123)+chr(34)+'packs5'+chr(34)+':1'+chr(125),sys.argv[2]));c.commit()", base, user])
	await main.account.ask("badge", {"badge": "packs5"})
	await press("Classifica")
	await until(func(): return not main.screen.busy)
	await ok(mine.call().get_child(3).get_child_count() == 2 and is_equal_approx(mine.call().get_child(4).global_position.x, x), "con il premio il nome non si sposta")
	await shot("09_classifica")
	await card(main.screen.find_children("*", "HBoxContainer", true, false).filter(func(n): return n.get_meta("profilo", "") == user)[0], "Iscritto dal", "classifica")
	await press("Gioca")
	await shot("10_casa")
	# Una carta bannata nel mazzo: sostituita, con l'avviso
	var pool: Dictionary = main.climb.pool.duplicate()
	pool["01_WHITE"] = 1
	var cards: Array = main.climb.decks[main.climb.chosen].duplicate()
	var gone: String = cards[0]
	cards[0] = "01_WHITE"
	var decks: Dictionary = main.climb.decks.duplicate()
	decks[main.climb.chosen] = cards
	give(user, "pool='%s',decks='%s'" % [JSON.stringify(pool), JSON.stringify(decks).replace("'", "''")])
	main.show_ladder()
	await ok(await until(func(): return find("Ho capito") != null), "avviso: carta bannata sostituita (era %s)" % gone)
	await ok(main.climb.pool["01_WHITE"] == 1 and main.climb.decks[main.climb.chosen].size() == cards.size() and not "01_WHITE" in main.climb.decks[main.climb.chosen], "resta nella raccolta, non nel mazzo")
	await fits("avviso dei ban")
	await shot("10_bannate")
	await press("Ho capito")
	await until(func(): return not main.screen.busy)
	await ok(main.screen.shade == null and main.climb.fixed.values()[0].seen, "avviso letto")
	await press("Mazzi")
	await fits("mazzi con avviso")
	await shot("10_mazzi")
	main.edit_ladder(main.climb.chosen)
	await shot("10_editor")
	var subs: Callable = func(e): return e.tiles.keys().filter(func(id): return e.tiles[id].card.body.has_node("Sub"))
	var came: Array = subs.call(main.screen)
	await ok(came.size() == 1 and came[0] in main.screen.subs and main.screen.subs.size() == 1, "SUB sulla carta entrata: %s" % [came])
	main.screen.deck_scroll.ensure_control_visible(main.screen.tiles[came[0]].box)
	await create_timer(0.3).timeout
	await shot("10_sub")
	main.edit_ladder(main.climb.chosen)
	await ok(subs.call(main.screen) == came, "riaprendo il mazzo SUB resta")
	await main.show_ladder()
	await until(func(): return main.screen.get("page") == "home" and not main.screen.busy and main.climb.fixed.is_empty())
	await create_timer(0.3).timeout
	# 25 carte in tutto, una delle quali verra' bannata: serve un prestito
	var exact: Array = main.climb.decks[main.climb.chosen].slice(0, 25)
	if not "05_BLUE" in exact:
		exact[0] = "05_BLUE"
	var only := {}
	for id in exact:
		only[id] = only.get(id, 0) + 1
	give(user, "pool='%s',decks='%s',chosen='Esatto'" % [JSON.stringify(only), JSON.stringify({"Esatto": exact}).replace("'", "''")])
	await main.show_ladder()
	await until(func(): return main.climb.decks.has("Esatto") and main.screen.get("page") == "home" and not main.screen.busy)
	await create_timer(0.3).timeout
	# Cerca: arriva un bot
	await press("Cerca un avversario")
	await until(func(): return main.screen.seek_note != null and "Cerco" in main.screen.seek_note.text)
	await shot("11_ricerca")
	await ok(await until(func(): return main.screen is Prep), "si passa ai ban")
	await ok(load("res://ui/audio.gd").me.track == "ranked_ban", "musica dei ban: " + load("res://ui/audio.gd").me.now)
	var prep = main.screen
	await fits("ban")
	await ok(prep.views.size() == 23, "23 carte tra cui scegliere")
	await card(prep.find_children("*", "TextureRect", true, false).filter(func(n): return n.has_meta("profilo"))[0], "controllato dal computer", "bot")
	prep._pick("05_BLUE")
	await shot("12_ban")
	prep.go.pressed.emit()
	await ok(await until(func(): return main.net.prep.t == "bans"), "ban rivelati")
	await create_timer(0.5).timeout
	await shot("13_ban_rivelati")
	await ok(await until(func(): return prep.editor != null and prep.editor.is_inside_tree()), "si ritocca il mazzo")
	await ok(prep.editor.limit("05_BLUE") == 0 and prep.editor.deck.size() >= 25, "la carta bannata non si puo' usare")
	await ok(not prep.editor.subs.is_empty() and prep.editor.loans.all(func(id): return id in prep.editor.subs) and prep.editor.tiles.keys().all(func(id): return prep.editor.tiles[id].card.body.has_node("Sub") == (id in prep.editor.subs)), "SUB sulle sostitute dopo i ban: %s" % [prep.editor.subs])
	await ok(prep.editor.loans.size() >= 1 and prep.editor.deck.size() == 25 and prep.editor.loans.all(func(id): return id in prep.editor.deck), "carte in prestito: %s" % [prep.editor.loans])
	await ok(prep.find_child("Prestiti", true, false).find_children("*", "Label", true, false).any(func(x): return "non hai abbastanza carte" in x.text), "avviso dei prestiti")
	await fits("avviso dei prestiti")
	await shot("13_prestiti")
	await press("Ho capito")
	await ok(find("Ho capito") == null and prep.clock == null, "avviso chiuso")
	await create_timer(0.3).timeout
	prep.editor.deck_scroll.ensure_control_visible(prep.editor.tiles[prep.editor.subs[-1]].box)
	await create_timer(0.3).timeout
	await shot("14_ritocco")
	await press("Pronto")
	await ok(await until(func(): return main.screen is DuelScreen), "duello iniziato")
	var d = main.screen
	await ok(d.info.ladder.bot and d.duel.rules.goal == 5, "contro un bot, regole della Scalata")
	d.speed = 8.0
	await create_timer(1.0).timeout
	await ok(d.theme_song == "ranked_" + load("res://net/protocol.gd").rank_name(main.climb.points).get_slice(" ", 0).to_lower() and load("res://ui/audio.gd").me.now.begins_with("Ranked_"), "musica del rank (%d punti): " % main.climb.points + load("res://ui/audio.gd").me.now)
	await shot("15_duello")
	await ok(d.my_badge != null and d.badge != null and d.my_badge.get_global_rect().position.x > d.badge.get_global_rect().end.x and int(d.info.ladder.mine) == main.climb.points, "nel duello ci sono tutti e due i profili")
	await ok(await until(func(): return d.clock >= 0.0) and d.turn_left > 290.0 and d.turn_whole == 300.0 and d.clocks[0].text in ["5:00", "4:59", "4:58", "4:57"], "orologio del turno: %s %s" % [d.turn_left, d.clocks[0].text])
	d.step_label.text = "PASSO x2"
	d._foe_time(80.0, 245.0)
	await create_timer(0.3).timeout
	await ok(d.clocks[1].text in ["4:05", "4:04"] and d.clocks[1].global_position.y > d.badge.get_global_rect().get_center().y and d.clocks[0].global_position.y == d.clocks[1].global_position.y and d.clocks[0].size.y <= 45.0, "il tempo sta sotto i ritratti: %s %s %s %s" % [d.clocks[1].text, d.clocks[1].global_position, d.badge.get_global_rect(), d.my_badge.get_global_rect()])
	await shot("15_tempo")
	d.set_view(true)
	await create_timer(0.4).timeout
	await shot("15_tempo3d")
	d.set_view(false)
	d._foe_time(8.0, 200.0)
	await create_timer(0.1).timeout
	await ok(d.clocks[1].text == "8 s", "negli ultimi secondi: " + d.clocks[1].text)
	d._foe_time(-1.0, -1.0)
	await ok(d.clocks[1].text == "", "fermo quando non tocca a lui")
	# Scheda del browser nascosta: il gioco si ferma, il tempo no
	var was: Array = [d.turn_left, d.clock]
	d._foe_time(80.0, 245.0)
	d.set_process(false)
	await create_timer(3.0).timeout
	d.set_process(true)
	await create_timer(0.2).timeout
	await ok(was[0] - d.turn_left > 2.9 and was[0] - d.turn_left < 4.5 and was[1] - d.clock > 2.9 and d.foe_left < 242.1, "il tempo scorre anche a gioco fermo: %s -> %s" % [was, [d.turn_left, d.clock, d.foe_left]])
	d._foe_time(-1.0, -1.0)
	d.turn_left = 150.2
	await ok(await until(func(): return d.warned == 1, 2.0) and root.find_children("*", "Label", true, false).any(func(x): return x.text.begins_with("Ti restano 2 minuti e 30 secondi")), "avviso a meta' del tempo")
	await create_timer(0.4).timeout
	await shot("15_avviso")
	d.turn_left = 75.2
	await ok(await until(func(): return d.warned == 2, 2.0) and root.find_children("*", "Label", true, false).any(func(x): return x.text.begins_with("Ti restano 1 minuto e 15 secondi")), "avviso a un quarto")
	await create_timer(0.4).timeout
	await shot("15_avviso2")
	d.step_label.text = "PASSO x2"
	for i in 5:
		Awards.sky(d.sky.material, i * 300)
		await shot("15_sfondo%d" % i)
	var shown := {"end": false}
	var t0 := Time.get_ticks_msec()
	while main.screen == d and Time.get_ticks_msec() - t0 < 40000:   # passa sempre: il bot vince
		if d.clock >= 0.0:
			d.answered.emit(null)
		for b in root.find_children("*", "Button", true, false):
			if b.text == "Continua" and b.is_visible_in_tree():
				shown.end = true
				b.pressed.emit()
				break
		await process_frame
	await ok(shown.end and main.screen is Ladder, "finito il duello si torna alla Scalata")
	await ok(await until(func(): return main.screen.shade != null, 8.0) and main.climb.lost + main.climb.won == 1, "risultato mostrato")
	await ok(main.climb.pool.values().reduce(func(a, b): return a + b) == 25, "i prestiti non restano nella raccolta")
	await create_timer(1.2).timeout
	await shot("16_risultato")
	await press("Continua")
	# Una vittoria che fa salire di rank, e una a Maestro: solo lo spettacolo
	var l = main.screen
	var real: Dictionary = main.climb.duplicate(true)
	l.climb.log[0].merge({"result": 1, "points": 24, "tokens": 4}, true)
	l.climb.points = 910
	l._show_result()
	await create_timer(0.35).timeout
	await shot("16_vittoria")
	await until(func(): return l.shade.find_children("*", "Label", true, false).any(func(x): return x.text == "Sali a Platino I!"), 4.0)
	await create_timer(0.3).timeout
	await shot("16_sale")
	await ok(load("res://ui/audio.gd").me.now.begins_with("Ranked_UP") and load("res://ui/audio.gd").me.track == "ranked_lobby", "motivo della nuova divisione: " + load("res://ui/audio.gd").me.now)
	await press("Continua")
	l.climb.points = 1390
	l.show_page("home")
	await shot("16_maestro")
	l._take(real)
	l.show_page("home")
	await fits("pagina iniziale dopo un duello")
	await shot("17_casa")
	# Abbandono durante i ban
	await press("Cerca un avversario")
	await until(func(): return main.screen is Prep)
	main.screen.back()
	await process_frame
	await press("Resta")
	await ok(main.screen is Prep, "si puo' restare")
	main.screen.back()
	await process_frame
	for b in root.find_children("*", "Button", true, false):
		if b.text == "Abbandona" and b.is_visible_in_tree() and b.get_parent() != main.screen.layer:
			b.pressed.emit()
			break
	await ok(await until(func(): return main.screen is Ladder and main.screen.shade != null, 8.0) and main.climb.log.size() == 2 and int(main.climb.log[0].result) == -1, "abbandonare e' una sconfitta")
	# Gli stemmi, tutti insieme, e il profilo
	main.show_account()
	await until(func(): return not main.screen.busy)
	await shot("18_profilo")
	var all := ColorRect.new()
	all.color = Color("0a0a1c")
	all.size = Vector2(1920, 1080)
	all.z_index = 400
	root.add_child(all)
	for i in 15:
		var r := Awards.rank(i * 100, 360 if i % 3 == 2 else 210)
		r.position = Vector2(20 + i / 3 * 378 + (0 if i % 3 == 2 else (i % 3) * 185), 20 if i % 3 == 2 else 400)
		all.add_child(r)
		var s := Awards.rank(i * 100, 62)
		s.position = Vector2(30 + i * 124, 660)
		all.add_child(s)
	await shot("19_stemmi")
	print("scalata: %d errori" % bad)
	quit(1 if bad else 0)
