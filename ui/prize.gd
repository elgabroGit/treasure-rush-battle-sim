## La finestra "Premio ottenuto!", sopra a qualunque schermata. La apre ui/main.gd quando il server degli account
## dice che c'e' un premio nuovo, e mai durante un duello. Piu' premi insieme stanno nella stessa finestra.
extends "res://ui/inspector.gd"

const Awards := preload("res://ui/awards.gd")
const Fx := preload("res://ui/fx.gd")

var keys: Array
var fx := Fx.new()


static func show_all(parent: Control, won: Array) -> void:
	var me := new()
	me.reading = true
	me.opened += 700   # un clic gia' partito non la chiude
	me.keys = won
	parent.add_child(me)
	me._build()


func _build() -> void:
	var many := keys.size()
	var mid := Vector2(960, 430)
	var wide := 330.0 if many == 1 else (240.0 if many <= 4 else 150.0)
	add_child(fx.rays(mid, Style.GOLD, 0.6 if many == 1 else 0.3, 0.8))   # dietro ai premi
	add_child(fx)
	var title := Style.fancy("Premio ottenuto!" if many == 1 else "%d premi ottenuti!" % many, 84)
	title.size = Vector2(1920, 110)
	title.position = Vector2(0, 70)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(title)
	var center := VBoxContainer.new()
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	center.position = Vector2(110, 190)
	center.size = Vector2(1700, 660)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var in_row := mini(many, 4) if many <= 8 else ceili(many / 3.0)
	var grid := HFlowContainer.new()
	grid.alignment = FlowContainer.ALIGNMENT_CENTER
	grid.last_wrap_alignment = FlowContainer.LAST_WRAP_ALIGNMENT_CENTER
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.add_theme_constant_override("h_separation", 20)
	grid.add_theme_constant_override("v_separation", 12)
	center.add_child(grid)
	var each := 900.0 if many == 1 else minf(400.0, 1660.0 / in_row - 20.0)
	for i in many:
		var a := Awards.info(keys[i])
		var col := VBoxContainer.new()
		col.custom_minimum_size.x = each
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_theme_constant_override("separation", 2)
		grid.add_child(col)
		var mark := Awards.mark(keys[i], wide)
		mark.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		mark.pivot_offset = Vector2.ONE * wide / 2.0
		col.add_child(mark)
		var lines := [[a.name, 50 if many == 1 else (34 if many <= 4 else 26), Style.GOLD]]
		if many <= 8:
			lines.append([a.text, 32 if many == 1 else Style.px(22, 25), Color("dfe8ff")])
		for t in lines:
			var l := Style.label(t[0], int(t[1]), t[2])
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			col.add_child(l)
		col.modulate.a = 0.0
		var t := create_tween()
		t.tween_interval(0.15 + i * 0.12)
		t.tween_callback(func(): Audio.play("card_draw"))
		t.tween_property(col, "modulate:a", 1.0, 0.12)
		t.parallel().tween_property(mark, "scale", Vector2.ONE, 0.45).from(Vector2.ONE * 1.9).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var b := Button.new()
	b.text = "Continua"
	b.size = Vector2(Style.px(320, 400), Style.px(66, 96))
	b.position = Vector2(960 - b.size.x / 2.0, 940)
	b.pressed.connect(func():
		Audio.play("ui_click")
		close())
	add_child(b)
	var where := Style.label("Li trovi nella Bacheca, in \"Il tuo account\"." if many > 1 else "Lo trovi nella Bacheca, in \"Il tuo account\".", int(Style.px(22, 28)), Color(1, 1, 1, 0.65))
	where.size = Vector2(1920, 40)
	where.position = Vector2(0, 880)
	where.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(where)
	create_tween().tween_property(self, "modulate:a", 1.0, 0.2).from(0.0)
	await get_tree().create_timer(0.3).timeout
	if closing:
		return
	var big := keys.any(func(k): return Awards.info(k).get("tier", 4) >= 3)
	Audio.play("pack_open_rare" if big else "marker_good")
	fx.shockwave(mid, 0.035)
	fx.burst(mid, Style.GOLD, 120, 850.0)
	fx.confetti(self)


func close() -> void:
	if closing:
		return
	closing = true
	var t := create_tween()
	t.tween_property(self, "modulate:a", 0.0, 0.16)
	t.tween_callback(queue_free)


func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		close()
