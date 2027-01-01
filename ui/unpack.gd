## L'apertura di una bustina, uguale nella Storia e nella Scalata: la bustina trema e si carica, scoppia, e le carte
## si scoprono una per volta. Piu' una carta e' rara, piu' lo spettacolo e' grande.
## Chi la usa decide le carte, ascolta "done" per mettere il pulsante e "look" per mostrare una carta in grande.
extends Control

signal done
signal look(id, view)

const DB := preload("res://core/card_db.gd")
const Style := preload("res://ui/style.gd")
const Audio := preload("res://ui/audio.gd")
const CardView := preload("res://ui/card_view.gd")
const Fx := preload("res://ui/fx.gd")
const BY_RARITY := {"Comune": Color("c9d3ee"), "Non Comune": Style.CYAN, "Rara": Style.GOLD, "Segreta": Style.PINK}
const WIDE := 335.0
const STEP := 368.0

var ids: Array
var had: Dictionary           # quante se ne avevano gia': le altre sono "Nuova!"
var tint: Color               # dorso della bustina e delle carte
var middle: Vector2
var table := Control.new()    # tutto cio' che trema
var fx := Fx.new()
var hint: Label
var views: Array = []


func _init(cards: Array, owned: Dictionary, back: Color, y: float) -> void:
	ids = cards
	had = owned.duplicate()
	tint = back
	middle = Vector2(960, y)
	size = Style.SIZE
	for n in [self, table]:
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE


static func kind(id: String) -> String:
	var r: String = DB.cards()[id].rarita
	return "Comune" if r.begins_with("Comune") else r


## Scritta con il colore della rarita'; le Segrete cambiano colore.
static func rarity(r: String, text: String, px: float, big := false) -> Label:
	var l := Style.fancy(text, int(px), BY_RARITY[r], big)
	l.material.set_shader_parameter("rainbow", 0.8 if r == "Segreta" else 0.0)
	return l


func _ready() -> void:
	add_to_group("bustina")   # finche' c'e', gli avvisi dei premi aspettano (ui/main.gd)
	add_child(table)
	add_child(fx)
	fx.shaken = [table]
	hint = Style.label("Tieni premuto per andare più veloce", int(Style.px(28, 34)), Color("dfe8ff"))
	hint.size = Vector2(1000, 50)
	hint.position = Vector2(460, 985)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(hint)
	_run()


## Tenendo premuto lo schermo (o il mouse) tutto va al doppio: attese, carte ed effetti insieme.
func _process(_delta: float) -> void:
	Engine.time_scale = 2.0 if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) else 1.0


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func _pause(time: float) -> void:
	await get_tree().create_timer(time).timeout


## Se la pagina viene chiusa a meta' il nodo sparisce, e con lui le attese: non serve controllare.
func _run() -> void:
	# La luce ha il colore della carta piu' rara: chi guarda bene lo capisce prima
	var top := 0
	for id in ids:
		top = maxi(top, BY_RARITY.keys().find(kind(id)))
	var light: Color = BY_RARITY.values()[top]
	var rays := fx.rays(middle, light, 0.5 + top * 0.12, 0.9)
	table.add_child(rays)
	var pack := CardView.new(WIDE)
	pack.show_back(tint)
	pack.outline(light, 5)
	pack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pack.place(middle, 1.0)
	table.add_child(pack)
	pack.charge(1.18, 0.95)
	fx.gather(middle, light, 70 + top * 25, 420.0, 0.9)
	Audio.play("pack_charge", "", 0.0)
	pack.create_tween().tween_method(func(t: float): pack.position = middle - pack.size / 2.0 + Vector2(randf_range(-1, 1), randf_range(-1, 1)) * 15.0 * t * t, 0.0, 1.0, 0.95)
	await _pause(0.95)
	pack.burn(light, 0.45)
	Audio.play("pack_open_rare" if top >= 2 else "pack_open", "", 0.0)
	fx.shake = 6.0 + top * 5.0
	fx.shockwave(middle, 0.03 + top * 0.01)
	fx.impact(middle, light, 900.0 + top * 250.0)
	fx.burst(middle, light, 110 + top * 50, 900.0)
	fx.burst(middle, tint, 60, 600.0)
	rays.create_tween().tween_method(func(x: float): rays.material.set_shader_parameter("power", x), 0.5 + top * 0.12, 0.2 + top * 0.05, 0.8)
	for i in ids.size():
		var v := CardView.new(WIDE)
		v.show_back(tint)
		v.holdable = true
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE   # si leggono alla fine: adesso tenere premuto accelera
		v.place(middle, 0.6)
		table.add_child(v)
		v.go(Vector2(960 + (i - (ids.size() - 1) / 2.0) * STEP, middle.y), 1.0, 0.45)
		for s in [v.clicked, v.inspected]:
			s.connect(func(): look.emit(ids[i], v))
		views.append(v)
	await _pause(0.6)
	for i in ids.size():
		var r := kind(ids[i])
		await _reveal(views[i], ids[i], r)
		views[i].drift(8.0)
		var under: Vector2 = views[i].goal_pos + Vector2(WIDE / 2.0, views[i].size.y)
		_pop(rarity(r, r, 46, true), under + Vector2(0, 40))
		if had.get(ids[i], 0) == 0:
			_pop(Style.fancy("Nuova!", 34, Color("7df09a")), under + Vector2(0, 88))
		had[ids[i]] = had.get(ids[i], 0) + 1
		await _pause(0.3)
	set_process(false)
	Engine.time_scale = 1.0
	hint.hide()
	for v in views:
		v.mouse_filter = Control.MOUSE_FILTER_STOP
	done.emit()


func _pop(l: Label, at: Vector2) -> void:
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	table.add_child(l)
	l.size = l.get_combined_minimum_size()
	l.position = at - l.size / 2.0
	l.pivot_offset = l.size / 2.0
	l.create_tween().tween_property(l, "scale", Vector2.ONE, 0.4).from(Vector2.ONE * 1.9).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _reveal(v: CardView, id: String, r: String) -> void:
	var c: Color = BY_RARITY[r]
	var at := v.goal_pos + v.size / 2.0
	match r:
		"Comune":
			v.flip_to(id, 0.3)
			v.outline(c, 3)
			Audio.play("card_flip")
			await _pause(0.14)
			fx.impact(at, Color(c, 0.6), 420.0)
		"Non Comune":
			fx.gather(at, c, 30, 240.0, 0.3)
			await _pause(0.3)
			v.flip_to(id, 0.32)
			v.outline(c, 4)
			Audio.play("card_flip")
			Audio.play("advantage")
			await _pause(0.15)
			v.flash(c, 0.5)
			fx.impact(at, c, 720.0)
			fx.burst(at, c, 50, 420.0)
			fx.embers(at + Vector2(0, 200), Vector2(160, 10), c)
		"Rara":
			# Buio, energia che si raccoglie, poi una colonna d'oro dal cielo
			v.z_index = 61
			fx.dim(0.6, 0.3, 1.2)
			Audio.play("attack_charge")
			v.charge(1.12, 0.8)
			fx.gather(at, c, 90, 320.0, 0.85)
			await _pause(0.85)
			fx.beam(at + Vector2(0, 260), Vector2(at.x, -80), 420.0, c, 0.7, 0.4)
			v.flip_to(id, 0.4)
			v.outline(c, 6)
			Audio.play("card_flip")
			Audio.play("attack_medium", "effect")
			await _pause(0.18)
			aura(at, c, 0.0, table, 1)   # dietro le carte, davanti ai raggi
			v.flash(c, 0.8)
			fx.shake = 14.0
			fx.shockwave(at, 0.04)
			fx.impact(at, c, 1100.0)
			fx.burst(at, c, 150, 760.0)
			await _pause(0.8)
			v.z_index = 0
		"Segreta":
			# Buco nero e supernova: la carta si gira nel mezzo dell'esplosione
			Audio.play("attack_cosmic_charge")
			v.charge(1.18, 1.7)
			fx.gather(at, c, 130, 420.0, 1.6)
			fx.cosmic(at, 3.2)
			await _pause(1.76)
			v.flip_to(id, 0.4)
			v.outline(c, 7)
			Audio.play("attack_cosmic")
			fx.shake = 26.0
			aura(at, c, 1.0, table, 1)
			v.flash(Color.WHITE, 1.2)
			for k in 3:
				fx.burst(at, [Style.GOLD, Style.CYAN, Style.PINK][k], 90, 600.0 + k * 200.0)
			await _pause(1.2)
			fx.banner("Carta Segreta!", c, 1.0)
			await _pause(1.0)


## Luce che resta a girare dietro la carta.
static func aura(at: Vector2, c: Color, rainbow: float, where: Control, place: int) -> void:
	var a := Style.shader_rect("aura", Rect2(at - Vector2(480, 480), Vector2(960, 960)))
	a.material.set_shader_parameter("tint", c)
	a.material.set_shader_parameter("rainbow", rainbow)
	where.add_child(a)
	where.move_child(a, place)
	a.create_tween().tween_method(func(x: float): a.material.set_shader_parameter("power", x), 0.0, 0.9, 0.6)
