## Mazzi nell'account: due dispositivi (due file diversi) che si aggiornano a vicenda. Serve il servizio degli account.
## godot --headless --path . --script res://tests/deck_sync_test.gd -- --account=http://127.0.0.1:8792/api
extends SceneTree

const DB := preload("res://core/card_db.gd")
const Account := preload("res://net/account.gd")
const Sync := preload("res://net/deck_sync.gd")

var bad := 0
var n := 0
var tag := "%d" % (OS.get_process_id() % 100000)
var files := {}
var acc
var sync


func _initialize() -> void:
	_run()


func ok(good: bool, what: String) -> void:
	n += 1
	if not good:
		bad += 1
		print("FALLITO  " + what)


## Da qui in poi si e' su questo dispositivo.
func on(device: String) -> void:
	DB.user_file = "user://mazzi_test_%s_%s.json" % [device, tag]
	files[device] = DB.user_file


func put(decks: Dictionary) -> void:
	DB.save_user_decks(decks, false)


func go() -> Dictionary:
	var err: String = await sync.run()
	ok(err == "", "errore: " + err)
	return DB.user_decks()


func _run() -> void:
	var A := ["01_BLUE", "02_BLUE"]
	var B := ["01_RED"]
	var C := ["01_GREEN"]
	# Il confronto, senza rete
	ok(Sync.merge({}, {"x": A}, {"y": B}) == {"x": A, "y": B}, "si uniscono")
	ok(Sync.merge({"x": A}, {}, {"x": A}) == {}, "eliminato qui")
	ok(Sync.merge({"x": A}, {"x": A}, {}) == {}, "eliminato la'")
	ok(Sync.merge({"x": A}, {"x": B}, {"x": A}) == {"x": B}, "cambiato qui")
	ok(Sync.merge({"x": A}, {"x": A}, {"x": B}) == {"x": B}, "cambiato la'")
	ok(Sync.merge({"x": A}, {"x": B}, {}) == {"x": B} and Sync.merge({"x": A}, {}, {"x": B}) == {"x": B}, "una modifica vince su un'eliminazione")
	ok(Sync.merge({"x": A}, {"x": B}, {"x": C}) == {"x": C, "x 2": B}, "cambiato da entrambe le parti: si tengono tutti e due")
	ok(Sync.merge({}, {"x": A}, {}, ["x"]) == {"x 2": A}, "nome gia' preso")

	Account.file = "user://account_test_mazzi_%s.cfg" % tag
	on("pc")
	put({"Mio": A})
	acc = Account.new()
	root.add_child(acc)
	sync = Sync.new(acc)
	root.add_child(sync)
	await process_frame
	ok(DB.user_decks() == {"Mio": A} and not DB.shared, "senza account non cambia nulla")
	await acc.ask("register", {"username": "Maz" + tag, "email": "m%s@prova.it" % tag, "password": "segretissima"})
	var key: String = acc.token
	await go()
	ok((await acc.ask("decks")).decks == {"Mio": A} and DB.shared, "dopo l'accesso i mazzi vanno nell'account")
	on("telefono")
	put({"Dal telefono": B})
	ok(await go() == {"Dal telefono": B, "Mio": A}, "il telefono li riceve e aggiunge i suoi")
	on("pc")
	ok((await go()).size() == 2, "e il PC riceve quelli del telefono")
	DB.save_user_decks({"Mio": C})   # come fa l'editor: parte da solo
	await process_frame
	while sync.running:
		await process_frame
	ok((await acc.ask("decks")).decks == {"Mio": C}, "modifica ed eliminazione mandate subito")
	on("telefono")
	ok(await go() == {"Mio": C}, "valgono anche sul telefono")
	DirAccess.remove_absolute(DB.user_file)
	ok(await go() == {"Mio": C}, "un file perso non elimina i mazzi dell'account")
	var f := FileAccess.open(DB.user_file, FileAccess.WRITE)
	f.store_string("{rovinato")
	f.close()
	ok(await go() == {"Mio": C}, "nemmeno un file rovinato")

	# Un mazzo con una carta che questa versione non conosce
	await acc.ask("save_decks", {"decks": {"Mio": C, "Futuro": ["99_BLUE"]}})
	put({"Mio": A})
	ok(await go() == {"Mio": A}, "il mazzo sconosciuto non si vede")
	ok((await acc.ask("decks")).decks == {"Mio": A, "Futuro": ["99_BLUE"]}, "ma nell'account resta")

	# Senza connessione
	var url: String = acc.url
	acc.url = "http://127.0.0.1:9/api"
	put({"Mio": A, "Fuori rete": B})
	ok(await sync.run() != "" and DB.user_decks().has("Fuori rete"), "senza rete restano qui")
	acc.url = url
	await go()
	ok((await acc.ask("decks")).decks.has("Fuori rete"), "e partono quando torna")

	# Mazzi chiamati male prima di avere un account: entrando i nomi vengono coperti, qui e nell'account
	var was: Dictionary = DB.user_decks()
	acc._keep("")
	await process_frame
	on("ospite")
	put({"Mazzo del cazzo": A, "Draghi": B})
	ok(DB.user_decks().has("Mazzo del cazzo"), "senza account il nome resta")
	await acc.ask("register", {"username": "Osp" + tag, "email": "o%s@prova.it" % tag, "password": "segretissima"})
	await go()
	var clean := {"Mazzo del *****": A, "Draghi": B}
	ok((await acc.ask("decks")).decks == clean, "nell'account arriva gia' coperto")
	ok(await go() == clean, "al controllo dopo e' coperto anche qui, con le stesse carte: %s" % [DB.user_decks()])
	acc._keep("")
	await process_frame
	acc._keep(key)
	on("telefono")
	put(was)
	await go()

	# Sullo stesso dispositivo entra un'altra persona
	acc._keep("")
	await process_frame
	ok(DB.user_decks().size() == 2 and not DB.shared, "uscendo i mazzi restano")
	await acc.ask("register", {"username": "Zeta" + tag, "email": "z%s@prova.it" % tag, "password": "segretissima"})
	ok(await go() == {} and (await acc.ask("decks")).decks == {}, "i mazzi di uno non finiscono all'altro")
	put({"Di Zeta": C})
	await go()
	acc._keep(key)
	await acc.ask("me")
	var back := await go()
	ok(back.size() == 2 and back.has("Fuori rete") and not back.has("Di Zeta"), "chi rientra ritrova i suoi")

	var dir := DirAccess.open("user://")
	for x in dir.get_files():
		if x.begins_with("mazzi_test_") and tag in x or x == "account_test_mazzi_%s.cfg" % tag:
			dir.remove(x)
	print("%s mazzi nell'account: %d controlli, %d falliti" % ["OK" if bad == 0 else "ERRORI", n, bad])
	quit(1 if bad > 0 else 0)
