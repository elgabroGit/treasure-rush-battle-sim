## Officina della Scalata: le carte che non servono diventano Frammenti, e con i Frammenti se ne creano altre.
## E' la bacheca delle carte, con due pulsanti in piu'. I conti li fa il server: qui si chiede e si mostra la risposta.
extends "res://ui/gallery.gd"

const Fx := preload("res://ui/fx.gd")
const Unpack := preload("res://ui/unpack.gd")
const TINT := Unpack.BY_RARITY
## Suoni quando la carta si rompe e quando i Frammenti arrivano nel contatore, dal piu' semplice al piu' bello.
const SOUNDS := [["card_draw", "marker_good"], ["crumble_uncommon", "shards_uncommon"], ["crumble_rare", "shards_rare"], ["crumble_secret", "shards_secret"]]

var climb := {}                # stato della Scalata: vedi clean() di ui/ladder.gd
var ask := Callable()          # fa una richiesta al server degli account e restituisce lo stato nuovo, vuoto se e' andata male
var busy := false
var fx := Fx.new()


func _ready() -> void:
	super()
	minus_btn.get_parent().show()
	preview_text.get_parent().position.y = minus_btn.get_parent().position.y + Style.px(78, 112)
	preview_text.get_parent().size.y = side.size.y - preview_text.get_parent().position.y
	minus_btn.text = "Sbriciola"
	plus_btn.text = "Crea"
	minus_btn.pressed.connect(func(): await _crush(picked))
	for b in [minus_btn, plus_btn]:
		b.add_theme_font_size_override("font_size", int(Style.px(19, 25)))
	var extra := _button(bar, "Sbriciola i doppioni", func(): await _extras_away())
	extra.custom_minimum_size.x = Style.px(230, 320)
	fx.z_index = 200
	add_child(fx)
	_pick(picked)


func _listed(id: String) -> bool:
	return DB.cards()[id].colore != "VOID"


func _tabs() -> Array:
	return [["Mie", "MINE"]] + super().filter(func(t): return t[1] != "VOID")


func _in_tab(id: String) -> bool:
	return climb.pool.has(id) if colour == "MINE" else super(id)


func _before(a: String, b: String) -> bool:
	var x: bool = climb.pool.has(a)
	return x if x != climb.pool.has(b) else super(a, b)


func _name_bar() -> void:
	super()
	bar.get_child(-1).text = "Officina"


static func kind(id: String) -> String:
	return Unpack.kind(id)


func most(id: String) -> int:
	return int(climb.limits.get(id, DB.max_copies(id)))


## Copie che si possono sbriciolare: quelle che nessun mazzo usa.
func spare(id: String) -> int:
	var used := 0
	for k in climb.decks:
		used = maxi(used, climb.decks[k].count(id))
	return climb.pool.get(id, 0) - used


## I mazzi che tengono occupate tutte le copie di una carta. Vuoto se se ne puo' sbriciolare una.
func holders(id: String) -> String:
	var have: int = climb.pool.get(id, 0)
	if have == 0 or spare(id) > 0:
		return ""
	var who: Array = climb.decks.keys().filter(func(k): return climb.decks[k].count(id) >= have)
	return who[0] + (" +%d" % (who.size() - 1) if who.size() > 1 else "")


func _lock(v: CardView, id: String) -> void:
	var who := holders(id)
	v.show_note("Non sbriciolabile:\n" + who if who != "" else "")


func _hint() -> String:
	return "Le carte che usi in un mazzo non si possono sbriciolare"


func _pick(id: String) -> void:
	super(id)
	minus_btn.get_parent().visible = id != ""
	_count()


func _count() -> void:
	if picked == "" or climb.is_empty():
		return
	var n: Dictionary = climb.numbers
	var have: int = climb.pool.get(picked, 0)
	# Si creano quante copie si vuole, anche di una bannata: il limite vale solo nei mazzi
	preview_many.text = "%s · ne hai %d" % [kind(picked) if most(picked) > 0 else "Bannata", have]
	if have >= most(picked):
		preview_many.text += " · in un mazzo %d" % most(picked)
	minus_btn.text = "Sbriciola\n+%d" % n["shard " + kind(picked)]
	plus_btn.text = "Crea\n−%d" % n["craft " + kind(picked)]
	minus_btn.disabled = busy or spare(picked) < 1
	_lock(preview, picked)
	plus_btn.disabled = busy or climb.shards < n["craft " + kind(picked)]


func _refresh() -> void:
	state.text = "%d Frammenti" % climb.shards
	if state.material == null:
		state.add_theme_font_override("font", Style.BOLD_FONT)
		state.add_theme_font_size_override("font_size", int(Style.px(30, 36)))
		state.add_theme_color_override("font_color", Color.WHITE)
		state.material = Style.shader("letters")
		state.material.set_shader_parameter("tint", Style.CYAN)
		state.material.set_shader_parameter("box", Vector2(400, Style.px(44, 54)))
	for id in views:
		var have: int = climb.pool.get(id, 0)
		views[id].show_tag("x%d" % have if have > 0 else "")
		_lock(views[id], id)
		views[id].set_look(0.0 if have > 0 else 0.9, 1.0 if have > 0 else 0.4)
		_outline(id)
	_count()


func _open(_n: String) -> void:
	colour = "MINE"
	_refresh()


func _rim(_id: String, _in_list: bool) -> Color:
	return Color.TRANSPARENT


## Nell'editor lo chiama anche il clic destro: qui sbriciolerebbe per sbaglio.
func _remove(_id: String) -> void:
	pass


func _crush(id: String) -> void:
	if busy or spare(id) < 1:
		return
	if kind(id) in ["Rara", "Segreta"] and not await Inspector.confirm(self, "Sbriciolo %s?\nÈ una carta %s." % [DB.cards()[id].nome, kind(id)], "Sbriciola", "Annulla"):
		return
	var gain: int = climb.numbers["shard " + kind(id)]
	if await _send("shard", {"cards": {id: 1}}, "Sbriciolata: +%d Frammenti" % gain):
		_crumble(id, gain)


func _mid(n: Control) -> Vector2:
	return fx.get_global_transform().affine_inverse() * n.get_global_rect().get_center()


## Quanto e' grande lo spettacolo, da 0 a 3: conta la carta piu' rara, oppure quanti Frammenti arrivano.
## Abbastanza per creare una Rara valgono come una Rara, e cosi' via.
func grade(ids: Array, gain: int) -> int:
	var out := 0
	for id in ids:
		out = maxi(out, TINT.keys().find(kind(id)))
	for i in TINT.size():
		if gain >= int(climb.numbers["craft " + TINT.keys()[i]]):
			out = maxi(out, i)
	return out


## La carta grande brucia e i suoi pezzi volano nel contatore.
func _crumble(id: String, gain: int) -> void:
	var c: Color = TINT[kind(id)]
	var at := _mid(preview)
	var copy := CardView.new(SIDE_W)
	copy.show_face(id)
	copy.place(at, 1.0)
	fx.add_child(copy)
	copy.burn(c, 0.75)
	fx.embers(at, preview.size * 0.4, c)
	_collect(at, preview.size * 0.38, c, 12 + 8 * TINT.keys().find(kind(id)), gain, grade([id], gain))


## Dove si apre il portale: sotto il contatore dei Frammenti.
func _gate() -> Vector2:
	return _mid(state) + Vector2(0, Style.px(190, 210))


func _collect(at: Vector2, spread: Vector2, c: Color, amount: int, gain: int, big: int) -> void:
	var to := _gate()
	Audio.play(SOUNDS[big][0])
	Audio.play("portal_open", "", 0.08)
	fx.portal(to, c if big > 0 else Style.CYAN, 300.0 + big * 50.0, 1.1, false, func(): Audio.play("portal_close"))
	fx.impact(at, c, 620.0 + big * 180.0)
	if big > 0:
		fx.burst(at, c, 40 * big, 380.0 + big * 140.0)
	if big > 1:
		fx.shockwave(at, 0.01 + big * 0.01)
	if big > 2:
		fx.dim(0.5, 0.1, 0.7)
		for k in 2:
			fx.burst(at, [Style.GOLD, Style.CYAN][k], 90, 800.0 + k * 200.0)
	fx.shards(at, spread, to, c, amount, func():
		Audio.play(SOUNDS[big][1], "", 0.0 if big > 0 else 0.05)
		fx.burst(to, Style.CYAN if big < 2 else c, 40 + big * 30, 320.0 + big * 120.0)
		if big > 1:
			fx.impact(to, c, 300.0 + big * 200.0)
		fx.popup("+%d" % gain, to + Vector2(0, 150), Style.CYAN, 40)
		state.pivot_offset = state.size / 2.0
		state.create_tween().tween_property(state, "scale", Vector2.ONE, 0.45).from(Vector2.ONE * 1.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))


func _add(id: String) -> void:
	if busy or climb.is_empty() or plus_btn.disabled:
		return
	if await _send("craft", {"card": id}, "Creata: %s" % DB.cards()[id].nome):
		views[id].flash(TINT[kind(id)], 0.6)
		_forge(id)


## Suoni quando si apre il portale e quando la carta prende forma.
const FORGE := [["portal_open", "forge_common"], ["portal_open", "forge_uncommon"], ["pack_charge", "forge_rare"], ["pack_charge", "forge_secret"]]

## I Frammenti escono dal portale e diventano la carta. Piu' e' rara, piu' lo spettacolo e' grande.
func _forge(id: String) -> void:
	var c: Color = TINT[kind(id)]
	var big: int = TINT.keys().find(kind(id))
	var at := _mid(preview)
	Audio.play(FORGE[big][0])
	if big > 1:
		Audio.play("portal_open")
		fx.dim(0.45 + big * 0.07, 0.2, 1.1 + big * 0.3)
	fx.portal(_gate(), c if big > 0 else Style.CYAN, 300.0 + big * 50.0, 0.95, true, func(): Audio.play("portal_close"))
	# La carta sta sopra al buio, e si accende quando i Frammenti la raggiungono
	var copy := CardView.new(SIDE_W)
	copy.show_face(id)
	copy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	copy.place(at, 1.0)
	copy.outline(c, 3 + big)
	fx.add_child(copy)
	copy.charge(1.0 + big * 0.04, 1.05)
	if big > 0:
		fx.gather(at, c, 30 + big * 35, 240.0 + big * 60.0, 1.0)
	await get_tree().create_timer(0.3).timeout   # prima si apre il portale
	if not is_inside_tree():
		return
	fx.shards(_gate(), Vector2(16, 16), at, c, 16 + big * 16, func():
		Audio.play(FORGE[big][1], "", 0.0)
		copy.charge(1.0, 0.25)
		copy.flash(c if big < 3 else Color.WHITE, 0.7 + big * 0.15)
		fx.impact(at, c, 560.0 + big * 220.0)
		fx.burst(at, c, 50 + big * 40, 480.0 + big * 130.0)
		if big > 0:
			fx.embers(at + Vector2(0, preview.size.y * 0.4), Vector2(preview.size.x * 0.4, 10), c)
		if big > 1:
			fx.shockwave(at, 0.01 + big * 0.012)
			fx.beam(at + Vector2(0, 260), Vector2(at.x, -80), 200.0 + big * 80.0, c, 0.7, 0.4)
		if big > 2:
			for k in 3:
				fx.burst(at, [Style.GOLD, Style.CYAN, Style.PINK][k], 80, 600.0 + k * 200.0)
			fx.banner("Carta Segreta creata!", c, 1.0)
		else:
			fx.popup("Creata!", at, c, 64 + big * 12, true)
		var t := copy.create_tween()
		t.tween_interval(0.7 + big * 0.4)
		t.tween_property(copy, "modulate:a", 0.0, 0.25)
		t.tween_callback(copy.queue_free))


## Le copie oltre il massimo della carta. Un limite messo dall'amministratore non conta: puo' sempre toglierlo.
func _extras_away() -> void:
	var out := {}
	var gain := 0
	var many := 0
	for id in climb.pool:
		var k := mini(spare(id), climb.pool[id] - DB.max_copies(id))
		if k > 0:
			out[id] = k
			many += k
			gain += k * int(climb.numbers["shard " + kind(id)])
	if many == 0:
		_say("Non hai copie in più del massimo.")
		return
	if await Inspector.confirm(self, "Hai %d %s in più del massimo per un mazzo.\nSbriciolandole ottieni %d Frammenti." % [many, "copia" if many == 1 else "copie", gain], "Sbriciola", "Annulla"):
		if await _send("shard", {"cards": out}, "Sbriciolate %d carte: +%d Frammenti" % [many, gain]):
			_collect(Vector2(1120, 620), Vector2(500, 260), Style.GOLD, mini(20 + many * 4, 70), gain, grade(out.keys(), gain))


func _send(what: String, data: Dictionary, good: String) -> bool:
	busy = true
	_count()
	var r: Dictionary = await ask.call("ladder_" + what, data)
	if not is_inside_tree():
		return false
	busy = false
	if r.has("error"):
		_say(r.error, true)
	else:
		climb = r
		_say(good)
	_refresh()
	return not r.has("error")
