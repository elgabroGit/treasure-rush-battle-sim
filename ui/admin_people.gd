## Pannello amministratore, linguetta "Giocatori": chi si e' registrato, chi gioca senza account (si conosce solo
## l'indirizzo IP, che il server cancella dopo 90 giorni) e lo storico delle partite. I dati stanno solo sul server:
## account/people.py. Da qui si elimina anche un account e si scelgono le parole vietate (account/words.py).
extends Control

const Style := preload("res://ui/style.gd")
const Audio := preload("res://ui/audio.gd")
const P := preload("res://net/protocol.gd")
const Inspector := preload("res://ui/inspector.gd")
const PlayerCard := preload("res://ui/player_card.gd")
const Climber := preload("res://ui/admin_climber.gd")
const SHOW := ["Registrati", "Ospiti (IP)", "Parole vietate", "Online adesso"]
const LIVE := 3                # la voce "Online adesso"
const EVERY_S := 10.0          # ogni quanto si aggiorna

var panel                      # ui/admin.gd
var data := {}                 # users, guests, games: cio' che manda il server
var show_only := 0
var search := ""
var who := {}                  # di chi si guardano le partite: {} tutti, {user: id} oppure {guest: ip}
var games: Array = []
var asked := 0                 # solo l'ultima richiesta conta, se si clicca in fretta
var live := {}                 # chi c'e' adesso: cio' che manda admin_live
var live_btn: Button
var pick: OptionButton
var people: VBoxContainer
var log_: VBoxContainer
var head: Label
var more_btn: Button
var delete_btn: Button
var edit_btn: Button            # apre ui/admin_climber.gd
var see_btn: Button             # il suo profilo completo
var act_btn: Button             # entra nel gioco al suo posto
var veil_btn: Button           # copre le parole vietate che ha scritto
var rude_in: Array = []        # dove le ha scritte, chi si sta guardando
var words: Array = []          # parole vietate nei nomi e nella chat
var chosen := ""                # nome utente di chi si sta guardando


func setup(p) -> void:
	panel = p
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var left: VBoxContainer = p._box(self, Rect2(60, 120, 800, Style.px(800, 780)))
	live_btn = Style.glow(p._button(left, "Online adesso: ...", func(): _show(LIVE)), Style.ADD)
	live_btn.clip_text = true
	live_btn.custom_minimum_size.y = Style.px(74, 104)
	live_btn.add_theme_font_size_override("font_size", int(Style.px(20, 26)))
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	left.add_child(top)
	var find := LineEdit.new()
	find.placeholder_text = "Cerca per nome, email o IP"
	find.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	find.custom_minimum_size.y = Style.px(46, 74)
	find.text_changed.connect(func(t):
		search = t.strip_edges().to_lower()
		_fill())
	top.add_child(find)
	pick = OptionButton.new()
	pick.custom_minimum_size.x = Style.px(230, 300)
	for t in SHOW:
		pick.add_item(t)
	pick.item_selected.connect(func(i):
		show_only = i
		_fill())
	top.add_child(pick)
	people = _scroll(left)
	var right: VBoxContainer = p._box(self, Rect2(890, 120, 970, Style.px(800, 780)))
	var line := HBoxContainer.new()
	right.add_child(line)
	head = Style.label("Tutte le partite", int(Style.px(28, 34)), Style.GOLD)
	head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.clip_text = true
	line.add_child(head)
	p._button(line, "Mostra tutte", func(): _choose({}, "Tutte le partite"))
	var tools := HFlowContainer.new()
	tools.add_theme_constant_override("h_separation", 10)
	right.add_child(tools)
	see_btn = p._button(tools, "Vedi profilo", _see)
	act_btn = Style.glow(p._button(tools, "Impersona", _act))
	edit_btn = Style.glow(p._button(tools, "Modifica", _edit), Style.ADD)
	veil_btn = p._button(tools, "Copri le parole", _veil)
	delete_btn = Style.glow(p._button(tools, "Elimina account", _delete), Style.DANGER)
	for b in [see_btn, act_btn, edit_btn, veil_btn, delete_btn]:
		b.hide()
	log_ = _scroll(right)
	_load()
	var t := Timer.new()
	t.wait_time = EVERY_S
	t.timeout.connect(_look)
	add_child(t)
	t.start()
	_look()


func _show(i: int) -> void:
	show_only = i
	pick.select(i)
	_fill()


## Chi sta giocando adesso. Un errore non copre i messaggi del pannello: si riprova al giro dopo.
func _look() -> void:
	var r: Dictionary = await panel.main.account.ask("admin_live", {"admin": panel.state.token}, 8.0)
	if not is_inside_tree():
		return
	if r.has("error"):
		live_btn.text = "Online adesso: non riesco a saperlo"
		return
	var same: bool = r == live
	live = r
	var guests := 0
	for k in r.guests:
		guests += int(r.guests[k])
	live_btn.text = "Online adesso: %d   (%d con account, %d ospiti)\n%s" % [int(r.online), r.users.size(), guests,
		"Scalata: %d in duello, %d in ricerca   ·   Stanze: %d in duello" % [int(r.ranked), int(r.seeking), int(r.rooms)] if r.known else "Il server di gioco non risponde: Scalata e stanze non si vedono"]
	if show_only == LIVE and not same:
		_fill()


func _fill_live() -> void:
	if live.is_empty():
		people.add_child(panel._wrapped("Carico..."))
		return
	if live.known:
		people.add_child(panel._wrapped("Scalata: %d in duello (%d partite, di cui %d contro un BOT), %d in ricerca.\nStanze online: %d in duello (%d partite), %d stanze in attesa. Guardano l'elenco: %d." % [int(live.ranked), int(live.ranked_duels), int(live.ranked_bots), int(live.seeking),
			int(live.rooms), int(live.room_duels), int(live.waiting), int(live.lobby)]))
	people.add_child(Style.label("Con account: %d" % live.users.size(), int(Style.px(22, 28)), Style.GOLD))
	for u in live.users:
		if search != "" and not u.username.to_lower().contains(search):
			continue
		var b := Button.new()
		b.text = "%s\n%s" % [u.username, u.where]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		b.mouse_filter = Control.MOUSE_FILTER_PASS
		b.add_theme_font_size_override("font_size", int(Style.px(18, 25)))
		b.pressed.connect(func():
			Audio.play("ui_click")
			chosen = u.username
			rude_in = []
			_choose({"user": u.id}, u.username))
		people.add_child(b)
	people.add_child(Style.label("Ospiti senza account", int(Style.px(22, 28)), Style.GOLD))
	for k in live.guests:
		panel._row(people, k, Style.label(str(int(live.guests[k])), int(Style.px(22, 28)), Color.WHITE))
	if live.guests.is_empty():
		people.add_child(panel._wrapped("Nessuno."))
	people.add_child(panel._wrapped("Si aggiorna da solo ogni 10 secondi. Chi chiude il gioco sparisce entro un minuto e mezzo. Chi ha una versione prima della 3.4.0 si vede solo in Scalata e nelle stanze. Ci sei anche tu."))


func _scroll(col: Control) -> VBoxContainer:
	var s := ScrollContainer.new()
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(s)
	var out := VBoxContainer.new()
	out.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	out.add_theme_constant_override("separation", int(Style.px(6, 12)))
	s.add_child(out)
	return out


func _ask(what: String, d := {}) -> Dictionary:
	var r: Dictionary = await panel.main.account.ask(what, {"admin": panel.state.token}.merged(d))
	if not is_inside_tree():
		return {"error": ""}
	if r.has("error"):
		if r.error.contains("scaduto"):
			panel.state.token = ""
		panel._tell(r.error)
	return r


## Il profilo come lo vede lui: anche cio' che nasconde agli altri.
func _see() -> void:
	var id: float = who.user
	PlayerCard.show_player(panel, {"user": chosen}, chosen, -1, false, func(_what, _d): return await _ask("admin_profile", {"user": id}))


func _act() -> void:
	var id: float = who.user
	var name_ := chosen
	if name_ == panel.main.account.known:
		panel._tell("Questo account è già il tuo: esci dal pannello e usalo.")
		return
	if not await Inspector.confirm(panel, "Entro nel gioco come %s?\nQuello che fai vale davvero: partite, acquisti, mazzi e Storia restano suoi. Dura al massimo 2 ore." % name_, "Impersona", "Annulla"):
		return
	var r := await _ask("admin_act", {"user": id})
	if not r.has("error"):
		panel.main.impersonate(r.as_token, r.as_me)


## Rank, Token, carte e premi del giocatore scelto.
func _edit() -> void:
	var c := Climber.new()
	panel.add_child(c)
	c.setup(self, int(who.user))


## La scheda ha salvato: si aggiorna il rank nell'elenco.
func changed(id: int, points: Variant) -> void:
	for u in data.users:
		if int(u.id) == id:
			u.points = points
	_fill()


func _delete() -> void:
	var w := who.duplicate()
	var name_ := chosen
	if not await Inspector.confirm(panel, "Eliminare per sempre l'account di %s?\nSpariscono profilo, mazzi, Storia, Scalata e premi. Non si può annullare." % name_, "Elimina", "Annulla"):
		return
	var r := await _ask("admin_delete", {"user": w.user, "username": name_})
	if not r.has("error"):
		await _load()
		panel._tell(r.text)


## Aggiunge o toglie una parola. Vale subito per i nomi, entro 5 minuti per la chat.
func _word(what: String, word: String) -> void:
	var r := await _ask("admin_words", {what: word})
	if r.has("error"):
		return
	words = r.words
	_fill()
	panel._tell("%s: %s. Nella chat vale entro 5 minuti." % ["Aggiunta" if what == "add" else "Tolta", word])


func _fill_words() -> void:
	people.add_child(panel._wrapped("Nei nomi e nei profili si rifiutano, nella chat diventano asterischi. Numeri al posto delle lettere, lettere ripetute e punti in mezzo si riconoscono da soli.\nparola = solo quella. parola* = anche come inizio. *parola* = anche dentro altre parole."))
	var row := HBoxContainer.new()
	people.add_child(row)
	var e := LineEdit.new()
	e.placeholder_text = "Nuova parola"
	e.max_length = 32
	e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(e)
	var add := func(): _word("add", e.text)
	e.text_submitted.connect(func(_t): add.call())
	Style.glow(panel._button(row, "Aggiungi", add), Style.ADD)
	for w in words:
		if search != "" and not w.contains(search):
			continue
		var b := Button.new()
		b.text = "Togli"
		b.mouse_filter = Control.MOUSE_FILTER_PASS
		b.custom_minimum_size = Vector2(Style.px(110, 150), Style.px(36, 70))
		b.pressed.connect(func():
			Audio.play("ui_click")
			_word("remove", w))
		panel._row(people, w, b)


func _load() -> void:
	var r := await _ask("admin_people")
	if r.has("error"):
		return
	data = r
	var l := await _ask("admin_words")
	words = l.get("words", [])
	var saved: Array = r.get("copies", [])
	var copy: String = "" if saved.is_empty() else " Copie del database: %d, l'ultima %s." % [saved.size(), when(saved[0])]
	if r.get("copy_failed", false):
		copy = " ATTENZIONE: l'ultima copia del database non è riuscita."
	panel._tell("%d registrati, %d ospiti negli ultimi 90 giorni, %d partite in tutto.%s" % [r.users.size(), r.guests.size(), int(r.games), copy])
	_fill()
	_choose({}, "Tutte le partite")


static func when(at: float) -> String:
	var d := Time.get_datetime_dict_from_unix_time(int(at) + int(Time.get_time_zone_from_system().bias) * 60)
	return "%d/%d/%02d %02d:%02d" % [d.day, d.month, d.year % 100, d.hour, d.minute]


func _clear(col: Control) -> void:
	for c in col.get_children():
		c.hide()
		c.queue_free()


func _fill() -> void:
	_clear(people)
	if show_only == 2:
		_fill_words()
		return
	if show_only == LIVE:
		_fill_live()
		return
	var any := false
	for u in data.get(["users", "guests"][show_only], []):
		var name_: String = u.username if show_only == 0 else u.ip
		if search != "" and not (name_ + " " + str(u.get("name", "")) + " " + str(u.get("email", ""))).to_lower().contains(search):
			continue
		any = true
		var text := ""
		if show_only == 0:
			text = "%s%s\n%s%s\nIscritto %s, visto %s\nOnline %d (%d vinte), computer e bot %d" % [name_, "" if u.get("points") == null else "   " + P.rank_name(int(u.points)),
				u.email, "" if u.verified else " (da confermare)", when(u.created), when(u.seen), int(u.online), int(u.won), int(u.solo)]
		else:
			text = "%s\nPrima volta %s, ultima %s\n%s" % [name_, when(u.created), when(u.seen), "Ha solo aperto il gioco" if u.solo == 0 else "Contro il computer %d (%d vinte)" % [int(u.solo), int(u.won)]]
		var b := Button.new()
		b.text = text
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		b.mouse_filter = Control.MOUSE_FILTER_PASS
		b.add_theme_font_size_override("font_size", int(Style.px(18, 25)))
		if u.get("rude") == true:
			b.text = "DA CONTROLLARE (%s)\n%s" % [", ".join(u.get("rude_in", ["nome"])), text]
			b.add_theme_color_override("font_color", Color("ff9b8a"))
		b.pressed.connect(func():
			Audio.play("ui_click")
			chosen = name_
			rude_in = u.get("rude_in", []) if show_only == 0 else []
			_choose({"user": u.id} if show_only == 0 else {"guest": u.ip}, name_))
		people.add_child(b)
	if not any:
		people.add_child(panel._wrapped("Nessuno."))


func _choose(w: Dictionary, title: String) -> void:
	who = w
	for b in [see_btn, act_btn, edit_btn, delete_btn]:
		b.visible = w.has("user")
	veil_btn.visible = w.has("user") and rude_in.any(func(x): return x != "nome utente")   # quello serve per entrare
	head.text = title
	games = []
	_clear(log_)
	_more()


func _veil() -> void:
	if not await Inspector.confirm(panel, "Copro con gli asterischi le parole vietate di %s?\nDove: %s." % [chosen, ", ".join(rude_in)], "Copri", "Annulla"):
		return
	var r := await _ask("admin_veil", {"user": who.user})
	if not r.has("error"):
		_choose({}, "Tutte le partite")
		_load()


func _more() -> void:
	asked += 1
	var mine := asked
	var r := await _ask("admin_games", who.merged({"skip": games.size()}))
	if r.has("error") or mine != asked:
		return
	if games.is_empty() and r.games.is_empty():
		log_.add_child(panel._wrapped("Nessuna partita."))
	if more_btn != null and is_instance_valid(more_btn):
		more_btn.hide()
		more_btn.queue_free()
	games.append_array(r.games)
	for g in r.games:
		log_.add_child(_game(g))
	if r.more:
		more_btn = panel._button(log_, "Mostra altre", _more)


func _game(g: Dictionary) -> Label:
	var a := str(g.a) if g.a != null else (str(g.ip) if g.ip != "" else "Giocatore eliminato")
	var b := str(g.b) if g.b != null else "Giocatore eliminato"
	var won: String = "patta" if g.winner < 0 else "vince " + (a if g.winner == 0 else b)
	var long := "" if g.turns == 0 else ", %d turni, %d min" % [int(g.turns), ceili(g.secs / 60.0)]
	var l: Label = panel._wrapped("%s   %s\n%s contro %s: %s%s" % [when(g.at), g.mode, a, b, won, long])
	l.add_theme_font_size_override("font_size", int(Style.px(18, 25)))
	return l
