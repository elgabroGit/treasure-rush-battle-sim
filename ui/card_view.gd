## Una carta sullo schermo. Il nodo radice e' l'area cliccabile e la posizione sul tavolo;
## "body" si muove da solo per salti, scatti e rotazioni.
extends Control

signal clicked
signal hovered
signal unhovered
signal inspected            # tenuta premuta col dito: mostrala in grande
signal drag_moved(at)       # trascinamento, coordinate dello schermo
signal drag_dropped(at)

const DB := preload("res://core/card_db.gd")
const Style := preload("res://ui/style.gd")
const Audio := preload("res://ui/audio.gd")
const RATIO := 1016.0 / 697.0
const CLICK_WITHIN := 32.0   # lasciata cosi' vicino a dove e' stata presa, vale come clic
const DRAG_FROM := 14.0      # pixel oltre i quali un tocco diventa trascinamento
const HOLD_S := 0.4
const FOIL := {"Non Comune": 0.12, "Rara": 0.32, "Segreta": 0.55}

var body := Control.new()
var glow := Panel.new()
var art := TextureRect.new()
var back := ColorRect.new()
var frame := Panel.new()
var badge := Label.new()
var tag := Label.new()
var note: Label = null      # seconda etichetta, su due righe: nasce quando serve

var card_id := ""          # la carta che e' (o sta per essere) scoperta
var shown_id := ""         # l'immagine gia' caricata
var face := true
var lift := 0.0            # quanto si alza la carta sotto il mouse
var over := false
var goal_pos := Vector2.INF
var goal_scale := 0.0
var doomed := false        # era sconfitta: quando lascia il campo brucia
var move_tween: Tween
var body_tween: Tween
var mat: ShaderMaterial
var small := false           # immagine a meta' misura, per gli elenchi lunghi
var draggable := false
var holdable := false         # si apre in grande tenendola premuta anche col mouse
var dragging := false
var floats := 0.0              # di quanto sale e scende da sola: vedi drift()
var phase := 0.0
var press_at := Vector2.INF   # dove e' iniziato il tocco, INF se non e' premuta
var press_id := 0


func _init(width: float) -> void:
	custom_minimum_size = Vector2(width, width * RATIO)
	size = custom_minimum_size
	pivot_offset = size / 2.0
	mouse_filter = Control.MOUSE_FILTER_STOP
	body.size = size
	body.pivot_offset = size / 2.0
	mat = Style.shader("card")
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.material = mat
	back.material = Style.shader("card_back")
	back.hide()
	badge.add_theme_font_override("font", Style.BOLD_FONT)
	badge.add_theme_font_size_override("font_size", int(width * 0.2))
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tag.add_theme_font_override("font", Style.BOLD_FONT)
	tag.add_theme_font_size_override("font_size", maxi(12, int(width * 0.085)))
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var tag_box := Style.box(Color(0.02, 0.02, 0.07, 0.88), Color(Style.GOLD, 0.7), 1, 0)
	tag_box.set_content_margin_all(2)
	tag.add_theme_stylebox_override("normal", tag_box)
	add_child(body)
	for n in [glow, art, back, frame, badge, tag]:
		n.size = size
		body.add_child(n)
	badge.size = Vector2(width * 0.36, width * 0.27)
	badge.position = size - badge.size * Vector2(1.0, 1.0)
	badge.pivot_offset = badge.size / 2.0
	tag.size = Vector2(width, width * 0.15)
	tag.position = Vector2(0, size.y * 0.44)
	for n in [body, glow, art, back, frame, badge, tag]:
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.hide()
	tag.hide()
	outline(Color.TRANSPARENT)
	mouse_entered.connect(_enter)
	mouse_exited.connect(_exit)
	set_process(false)


static func art_path(id: String, half: bool) -> String:
	return "res://assets/%s/%s.webp" % ["cards_small" if half else "cards", id]


func show_face(id: String) -> void:
	face = true
	card_id = id
	if shown_id != id:
		shown_id = id
		art.texture = load(art_path(id, small))
		mat.set_shader_parameter("foil", FOIL.get(DB.cards()[id].rarita, 0.0))
	art.show()
	back.hide()


func show_back(accent := Style.PINK) -> void:
	face = false
	back.material.set_shader_parameter("accent", accent)
	art.hide()
	back.show()
	badge.hide()
	tag.hide()


## Gira la carta mostrando la faccia a meta' rotazione.
func flip_to(id: String, time: float) -> void:
	_new_body_tween()
	face = true
	card_id = id
	body_tween.tween_property(body, "scale", Vector2(0.02, 1.12), time * 0.45).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	body_tween.tween_callback(show_face.bind(id))
	body_tween.tween_property(body, "scale", Vector2.ONE, time * 0.55).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)


func _new_body_tween() -> void:
	if body_tween != null:
		body_tween.kill()
	if face and back.visible:  # interrompe una rotazione: la faccia va mostrata comunque
		show_face(card_id)
	body.scale = Vector2.ONE
	body_tween = create_tween()


## Sposta il centro della carta in "at".
func go(at: Vector2, scale_to: float, time: float) -> void:
	var p := at - size / 2.0
	if p == goal_pos and scale_to == goal_scale:
		return
	goal_pos = p
	goal_scale = scale_to
	if move_tween != null:
		move_tween.kill()
	move_tween = create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	move_tween.tween_property(self, "position", p, time)
	move_tween.tween_property(self, "scale", Vector2.ONE * scale_to, time)


## Segue il puntatore, senza animazioni.
func hold_at(at: Vector2, scale_to: float) -> void:
	if move_tween != null:
		move_tween.kill()
	place(at, scale_to)


func place(at: Vector2, scale_to: float) -> void:
	position = at - size / 2.0
	scale = Vector2.ONE * scale_to


func center() -> Vector2:
	return position + size / 2.0


func outline(c: Color, width := 4) -> void:
	var s := Style.box(Color.TRANSPARENT, c, width, 8)
	s.corner_detail = 8
	frame.add_theme_stylebox_override("panel", s)
	var g := Style.box(Color(0, 0, 0, 0.55), Color.TRANSPARENT, 0, 8)
	g.shadow_color = Color(c, 0.55) if c.a > 0.0 else Color(0, 0, 0, 0.5)
	g.shadow_size = 18 if c.a > 0.0 else 9
	glow.add_theme_stylebox_override("panel", g)


func set_look(gray: float, dim: float) -> void:
	mat.set_shader_parameter("gray", gray)
	mat.set_shader_parameter("dim", dim)


func flash(c: Color, time: float) -> void:
	var tw := create_tween()
	tw.tween_method(func(a: float): mat.set_shader_parameter("flash", Color(c, a)), 0.85, 0.0, time)


func burn(c: Color, time: float) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for n in [glow, frame, badge, tag]:
		n.hide()
	mat.set_shader_parameter("burn", c)
	var tw := create_tween()
	tw.tween_method(func(v: float):
		mat.set_shader_parameter("dissolve", v)
		back.material.set_shader_parameter("dissolve", v), 0.0, 1.0, time)
	tw.tween_callback(queue_free)


func show_value(now: int, printed: int, force := false) -> void:
	var was := badge.text
	badge.text = str(now)
	badge.visible = face and (force or now != printed)
	var c := Color("1f8f4d") if now > printed else (Color("b3262e") if now < printed else Color("2a3170"))
	var s := Style.box(c, Color.WHITE, 2, 10, 6)
	s.set_content_margin_all(0)
	badge.add_theme_stylebox_override("normal", s)
	if badge.visible and was != badge.text:
		badge.scale = Vector2.ONE * 1.6
		create_tween().tween_property(badge, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Stato di una carta scoperta sul campo.
func show_state(duel, card) -> void:
	var vs = duel.facing(card)
	show_value(duel.value(card, vs if vs != null and vs.face_up else null), card.data.valore)
	doomed = card.defeated and not card.stay
	set_look(1.0 if card.defeated else 0.0, 0.5 if card.defeated else 1.0)
	body.rotation = 0.13 if doomed else 0.0
	var t := ""
	if card.defeated:
		t = "RESTA" if card.stay else "SCONFITTA"
	elif card.as_void:
		t = "VUOTO"
	elif duel.silenced(card) or duel.hushed(card):
		t = "ANNULLATA"
	elif not duel.where(card).is_empty() and duel.where(card)[1] in duel.cancelled:
		t = "NON COMBATTE"
	show_tag(t)


## Fluttua piano, come sospesa. Scende e basta: negli elenchi il bordo in alto la taglierebbe.
func drift(amount: float) -> void:
	floats = amount
	phase = randf() * TAU
	set_process(amount > 0.0)
	if amount == 0.0:
		body.position = Vector2.ZERO
		body.rotation = 0.0


## Passando dalla mano al campo la carta smette di sollevarsi sotto il mouse.
func settle() -> void:
	if lift != 0.0:
		lift = 0.0
		z_index = 0
		body.rotation = 0.0
		_new_body_tween()
		body_tween.tween_property(body, "position", Vector2.ZERO, 0.15)


## Si gonfia mentre accumula energia; lo scatto successivo la riporta a misura.
func charge(to: float, time: float) -> void:
	_new_body_tween()
	body_tween.tween_property(body, "scale", Vector2.ONE * to, time).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)


## Scatto: rincorsa, colpo, ritorno.
func lunge(dir: Vector2, dist: float, speed: float) -> void:
	_new_body_tween()
	body_tween.tween_property(body, "position", -dir * dist * 0.4, 0.16 / speed).set_ease(Tween.EASE_OUT)
	body_tween.tween_property(body, "position", dir * dist, 0.1 / speed).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_EXPO)
	body_tween.tween_property(body, "position", Vector2.ZERO, 0.35 / speed).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)


func show_tag(text: String) -> void:
	tag.text = text
	tag.visible = text != ""


## Avviso sotto l'etichetta: i nomi troppo lunghi finiscono con i puntini.
func show_note(text: String) -> void:
	if note == null:
		if text == "":
			return
		note = tag.duplicate()
		note.add_theme_font_size_override("font_size", maxi(11, int(size.x * 0.08)))
		var b := Style.box(Color(0.16, 0.02, 0.07, 0.92), Color(Style.PINK, 0.8), 1, 0)
		b.set_content_margin_all(2)
		note.add_theme_stylebox_override("normal", b)
		note.add_theme_constant_override("line_spacing", 0)
		note.clip_text = true
		note.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		body.add_child(note)
		note.size = Vector2(size.x, size.x * 0.27)
		note.position = tag.position + Vector2(0, tag.size.y + 3)
	note.text = text
	note.visible = text != ""


func _enter() -> void:
	over = true
	set_process(true)
	hovered.emit()
	if lift != 0.0:
		Audio.play("card_hover")
		_raise(-lift, 1.12)


func _exit() -> void:
	over = false
	unhovered.emit()
	if lift != 0.0:
		_raise(0.0, 1.0)


func _raise(y: float, s: float) -> void:
	z_index = 40 if y < 0.0 else 0
	_new_body_tween()
	body_tween.set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	body_tween.tween_property(body, "position:y", y, 0.2)
	body_tween.tween_property(body, "scale", Vector2.ONE * s, 0.2)


func _process(delta: float) -> void:
	var h: float = move_toward(mat.get_shader_parameter("hover") if mat.get_shader_parameter("hover") != null else 0.0, 1.0 if over else 0.0, delta * 5.0)
	mat.set_shader_parameter("hover", h)
	var t := (get_local_mouse_position() / size).clamp(Vector2.ZERO, Vector2.ONE)
	if over:
		mat.set_shader_parameter("tilt", t)
	body.rotation = lerp_angle(body.rotation, (t.x - 0.5) * 0.07 if over and lift != 0.0 else 0.0, minf(1.0, delta * 10.0)) if lift != 0.0 else body.rotation
	if floats > 0.0:
		phase += delta
		body.position.y = floats * (0.5 + 0.5 * sin(phase * 1.7))
		body.rotation = sin(phase * 1.1) * floats * 0.0018
	elif h == 0.0 and absf(body.rotation) < 0.002:
		set_process(false)


## Un clic vale al rilascio, se non e' diventato un trascinamento, uno scorrimento o una lettura.
func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		var at: Vector2 = get_global_transform() * e.position
		if e.pressed:
			press_at = at
			press_id += 1
			if Style.touch() or holdable:
				_hold(press_id)
			return
		var was_pressed := press_at != Vector2.INF
		var slid := at.distance_to(press_at) if was_pressed else INF
		press_at = Vector2.INF
		if Style.touch():
			_exit()
		if dragging:
			dragging = false
			drag_dropped.emit(at)
			if slid < CLICK_WITHIN:  # la mano e' solo scivolata un po'
				clicked.emit()
		elif was_pressed and Rect2(Vector2.ZERO, size).has_point(e.position):
			clicked.emit()
	elif e is InputEventMouseMotion and press_at != Vector2.INF:
		var at: Vector2 = get_global_transform() * e.position
		if not dragging and at.distance_to(press_at) > DRAG_FROM:
			if draggable:
				dragging = true
			elif Style.touch():
				press_at = Vector2.INF
		if dragging:
			drag_moved.emit(at)


## La carta sta in un elenco: trascinandola si scorre l'elenco. Col dito ci pensa gia' ScrollContainer,
## purche' la carta non si tenga il tocco per se'; col mouse va fatto a mano.
func slides(scroll: ScrollContainer) -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	if Style.touch():
		return
	draggable = true
	var last := {"y": INF}
	drag_moved.connect(func(at: Vector2):
		if last.y == INF:
			last.y = press_at.y
		scroll.scroll_vertical += int((last.y - at.y) / scroll.get_global_transform().get_scale().y)
		last.y = at.y)
	drag_dropped.connect(func(_at): last.y = INF)


func _hold(id: int) -> void:
	await get_tree().create_timer(HOLD_S).timeout
	if id == press_id and press_at != Vector2.INF and not dragging and face:
		press_at = Vector2.INF
		inspected.emit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_SCROLL_BEGIN:  # il dito sta scorrendo l'elenco
		press_at = Vector2.INF
