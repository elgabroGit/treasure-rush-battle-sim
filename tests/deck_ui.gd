## Prova l'editor dei mazzi con clic simulati, su un file di prova (mai quello del giocatore).
## godot --path . --audio-driver Dummy --script res://tests/deck_ui.gd -- <cartella schermate>
extends SceneTree

const DB := preload("res://core/card_db.gd")
const P := preload("res://net/protocol.gd")
const DuelScreen := preload("res://ui/duel_screen.gd")
const FILE := "user://mazzi_test.json"
var fails := 0
var checks := 0

func ok(c: bool, what: String) -> void:
	checks += 1
	if not c:
		fails += 1
		print("FALLITO: ", what)

func _initialize() -> void:
	DB.user_file = FILE
	_go()

func shot(name: String) -> void:
	for i in 4:
		await process_frame
	if not OS.get_cmdline_user_args().is_empty():
		root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0] + "/" + name + ".png")

func click(at: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.position = at
		e.global_position = at
		e.button_index = button
		e.pressed = down
		root.push_input(e)
	await process_frame

func press(e: Node, text: String) -> void:
	for b in e.find_children("*", "Button", true, false):
		if b.text == text and b.is_visible_in_tree():
			b.pressed.emit()
			await process_frame
			await process_frame
			return
	ok(false, "pulsante mancante: " + text)

func _go() -> void:
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1920, 1080)
	# Mazzo della vecchia versione, con lo stesso nome di uno di base, e uno con troppe copie
	var base: Dictionary = DB.builtin_decks()
	var first: String = base.keys()[0]
	var old: Array = Array(base[first]).slice(1) + ["08_BLUE"]
	DB.save_user_decks({first: old, "Vecchio": ["01_RED", "01_RED", "01_RED", "01_RED", "sparita"]})
	ok(DB.all_decks()[first] == base[first], "mazzo di base sostituito")
	ok(DB.user_decks().get(first + " (mio)") == old, "mazzo del giocatore perso")
	ok(P.deck_error(["08_RED"].duplicate() + base[first]) == "", "mazzo valido rifiutato")
	var four: Array = base[first] + ["08_RED", "08_RED", "08_RED", "08_RED"]
	ok("copie" in P.deck_error(four), "quattro copie accettate")
	ok("1 copia" in P.deck_error(base[first] + ["01_WHITE", "01_WHITE"]), "due copie di una Bianca accettate")
	ok(P.deck_error(base[first] + ["01_WHITE", "02_WHITE", "03_WHITE"]) == "", "tre Bianche diverse rifiutate")
	ok(DB.code_to_deck(DB.deck_to_code("x", ["01_WHITE", "01_WHITE"])).has("error"), "codice con due Bianche uguali accettato")
	for n in base:
		ok(P.deck_error(base[n]) == "", "mazzo di base non in regola: " + n)
		var code := DB.deck_to_code("Caffè 🐺 " + n, base[n])
		var back := DB.code_to_deck("Ecco il mio mazzo: " + code.insert(40, "\n").to_lower() + " provalo!")
		var x: Array = Array(base[n]).duplicate()
		x.sort()
		ok(back.get("deck") == x and back.get("name") == DB.clean_deck_name("Caffè 🐺 " + n), "codice: %s" % back)
		ok(DB.code_to_deck(code.left(code.length() - 9)).has("error"), "codice tagliato accettato")
	ok(DB.code_to_deck(DB.deck_to_code("x", ["01_RED", "01_RED", "01_RED", "01_RED"])).has("error"), "codice con 4 copie accettato")
	ok(DB.code_to_deck(DB.deck_to_code("x", ["99_RED"])).has("error"), "carta inesistente accettata")
	ok(DB.code_to_deck("ciao").has("error"), "testo qualsiasi accettato")
	load("res://ui/main.gd").profile = "user://online_test_nessuno.cfg"  # non le impostazioni vere
	load("res://ui/settings.gd").file = "user://impostazioni_test_%d.cfg" % OS.get_process_id()
	load("res://ui/updater.gd").source = "no"
	var main = load("res://ui/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	ok(main.deck_names()[main.opts.mine] == first + " (mio)" and main.deck_names()[main.opts.foe] == first, "i mazzi del giocatore vengono prima")
	main.opts.mine = main.deck_names().find(first)
	main._open_editor()
	var e = main.screen
	for i in 5:
		await process_frame
	await shot("base")
	# Modificare un mazzo di base crea una copia
	ok(e.base and e.save_btn.disabled, "mazzo di base non protetto")
	var id := "08_BLUE"
	var v = e.views[id]
	e.search.text = "zzzz"
	e._apply_filter()
	ok(not v.visible, "ricerca non filtra")
	e.search.text = DB.cards()[id].nome
	e._apply_filter()
	for i in 3:
		await process_frame
	e.show_list(true)
	await create_timer(0.4).timeout
	var had: int = e.deck.count(id)
	await click(v.global_position + v.size / 2)
	ok(e.picked == id and e.deck.count(id) == had, "il primo clic sceglie soltanto")
	for i in 9:
		await click(v.global_position + v.size / 2)
	ok(e.deck.count(id) == 3, "limite di 3 copie: %d (prima %d)" % [e.deck.count(id), had])
	ok(e.tiles[id].many.text == "x3" and e.tiles[id].plus.disabled and e.plus_btn.disabled, "copie mostrate al centro")
	ok(not e.base and e.title.text == first + " (copia)", "nome della copia: " + e.title.text)
	await shot("limite")
	e._add("01_WHITE")
	e._add("01_WHITE")
	ok(e.deck.count("01_WHITE") == 1, "limite delle Bianche")
	e._remove("01_WHITE")
	await click(v.global_position + v.size / 2, MOUSE_BUTTON_RIGHT)
	ok(e.deck.count(id) == 2, "clic destro non toglie")
	e.search.text = ""
	e._apply_filter()
	await press(e, "Salva")
	ok(DB.user_decks().has(first + " (copia)") and DB.builtin_decks()[first] == base[first], "copia non salvata")
	# Nome di base rifiutato, rinomina, esporta e importa
	e.title.text = first
	e._touch(false)
	await press(e, "Salva")
	ok(e.dirty, "sovrascritto un mazzo di base")
	e.title.text = "Lupi [b]feroci"
	await press(e, "Salva")
	ok(DB.user_decks().has("Lupi bferoci") and not DB.user_decks().has(first + " (copia)"), "rinomina: %s" % [DB.user_decks().keys()])
	var code: String = DB.deck_to_code(e.current, e.deck)
	await e.import_code(code)
	ok(e.current == "Lupi bferoci 2" and e.deck.size() == DB.user_decks()["Lupi bferoci"].size(), "importazione: " + e.current)
	# Modifiche non salvate
	e._add("01_GREEN")
	e.show_menu(true)
	await create_timer(0.4).timeout
	await press(e, "Torna al menu")
	ok(e.overlay.visible, "uscita senza avviso")
	await shot("avviso")
	await press(e.overlay, "Annulla")
	ok(main.screen == e, "annulla esce lo stesso")
	await press(e, "Altro")
	await shot("altro")
	await press(e, "Elimina")
	await press(e.overlay, "Elimina")
	ok(not DB.user_decks().has("Lupi bferoci 2"), "mazzo non eliminato")
	e._open("Vecchio")
	ok(e.deck.size() == 4 and "troppe" in e.state.text, "troppe copie non segnalate: " + e.state.text)
	await shot("vecchio")
	await press(e, "Nuovo mazzo")
	ok(e.deck.is_empty() and not e.dirty and e.tiles.is_empty() and e.adding and e.picked == "", "nuovo mazzo")
	await shot("nuovo")
	e._open("Lupi bferoci")
	for i in 3:
		await process_frame
	var s = e.stats
	ok(is_equal_approx(s.cost * s.total, e.deck.reduce(func(a, x): return a + DB.cards()[x].costo, 0)) and s.curve.reduce(func(a, x): return a + x, 0) == s.total, "statistiche")
	ok(e.tiles.size() == s.total - e.deck.size() + Dictionary(e.deck.reduce(func(a, x): a[x] = 1; return a, {})).size(), "una casella per carta")
	await shot("mazzo")
	e.show_menu(true)
	await create_timer(0.4).timeout
	await press(e, "Torna al menu")
	ok(main.screen != e and DB.all_decks().keys()[main.opts.mine] == "Lupi bferoci", "il mazzo preparato non e' selezionato")
	main.opts.mine = DB.all_decks().keys().find("Vecchio")
	main.start_duel()
	await shot("blocco")
	ok(not main.screen is DuelScreen, "duello con mazzo irregolare")
	DirAccess.remove_absolute(FILE)
	print("%s mazzi: %d controlli, %d falliti" % ["OK" if fails == 0 else "ERRORI", checks, fails])
	quit(1 if fails > 0 else 0)
