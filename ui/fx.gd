## Effetti sopra il tavolo: particelle, impatti, onde d'urto, scritte.
extends Control

const Style := preload("res://ui/style.gd")
const Settings := preload("res://ui/settings.gd")

var shake := 0.0
var shaken: Array = []      # i nodi da far tremare
var wave: ColorRect
var speed := 1.0
static var _dot: GradientTexture2D


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 60
	wave = Style.shader_rect("shockwave", Style.full())
	Style.bleed(wave)
	wave.hide()
	add_child(wave)


func _process(delta: float) -> void:
	shake = move_toward(shake, 0.0, delta * 45.0)
	var off := Vector2(randf_range(-shake, shake), randf_range(-shake, shake)) if Settings.on("scosse") else Vector2.ZERO
	for n in shaken:
		# Un nodo dentro l'altro tremerebbe due volte.
		n.position = Vector2.ZERO if n.get_parent() in shaken else off


static func dot() -> Texture2D:
	if _dot == null:
		_dot = GradientTexture2D.new()
		_dot.width = 32
		_dot.height = 32
		_dot.fill = GradientTexture2D.FILL_RADIAL
		_dot.fill_from = Vector2(0.5, 0.5)
		_dot.fill_to = Vector2(1.0, 0.5)
		_dot.gradient = Gradient.new()
		_dot.gradient.set_color(0, Color.WHITE)
		_dot.gradient.set_color(1, Color(1, 1, 1, 0))
	return _dot


static func particles(c: Color, amount: int, life: float) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.texture = dot()
	p.amount = amount
	p.lifetime = life
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	p.material = m
	var g := Gradient.new()
	g.set_color(0, c.lerp(Color.WHITE, 0.5))
	g.add_point(0.35, c)
	g.set_color(g.get_point_count() - 1, Color(c, 0.0))
	p.color_ramp = g
	p.scale_amount_min = 0.12
	p.scale_amount_max = 0.55
	return p


## Granelli di luce che salgono piano su tutto lo sfondo. Pochi e lenti: non devono distrarre.
static func motes(c: Color) -> CPUParticles2D:
	var p := particles(c.lerp(Color.WHITE, 0.25), 46, 7.0)
	p.emitting = false
	p.position = Style.full().size / 2.0   # sta dentro lo sfondo, che copre tutto lo schermo
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = p.position
	p.direction = Vector2.UP
	p.spread = 40.0
	p.gravity = Vector2(0, -5)
	p.initial_velocity_min = 8.0
	p.initial_velocity_max = 34.0
	p.scale_amount_min = 0.16
	p.scale_amount_max = 0.6
	var g := Gradient.new()   # compaiono e svaniscono piano
	g.set_color(0, Color(c, 0.0))
	g.add_point(0.3, Color(1.0, 0.95, 0.8, 1.0))
	g.add_point(0.7, Color(c, 0.8))
	g.set_color(g.get_point_count() - 1, Color(c, 0.0))
	p.color_ramp = g
	return p


func burst(at: Vector2, c: Color, amount := 60, power := 420.0) -> void:
	if not Settings.on("particelle"):
		return
	var p := particles(c, amount, 0.9)
	p.position = at
	p.one_shot = true
	p.explosiveness = 0.95
	p.spread = 180.0
	p.gravity = Vector2(0, 260)
	p.initial_velocity_min = power * 0.15
	p.initial_velocity_max = power
	p.damping_min = 60.0
	p.damping_max = 180.0
	add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)


## Braci che salgono da una carta che brucia.
func embers(at: Vector2, extents: Vector2, c: Color) -> void:
	if not Settings.on("particelle"):
		return
	var p := particles(c, 46, 1.1)
	p.position = at
	p.one_shot = true
	p.explosiveness = 0.35
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = extents
	p.direction = Vector2.UP
	p.spread = 25.0
	p.gravity = Vector2(0, -160)
	p.initial_velocity_min = 20.0
	p.initial_velocity_max = 130.0
	add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)


func impact(at: Vector2, c: Color, diameter := 460.0) -> void:
	_timed("impact", at, diameter, 0.45, {"tint": c, "seed": randf() * 6.0})


func shield(at: Vector2) -> void:
	_timed("shield", at, 330.0, 0.8, {})


func _timed(shader: String, at: Vector2, d: float, time: float, params: Dictionary) -> void:
	var r := Style.shader_rect(shader, Rect2(at - Vector2(d, d) / 2.0, Vector2(d, d)))
	for k in params:
		r.material.set_shader_parameter(k, params[k])
	add_child(r)
	var tw := create_tween()
	tw.tween_method(func(t: float): r.material.set_shader_parameter("t", t), 0.0, 1.0, time / sqrt(speed))
	tw.tween_callback(r.queue_free)


## Punto dello schermo in proporzione, per gli shader a tutto schermo.
func _uv(at: Vector2) -> Vector2:
	return (at - Style.full().position) / Style.full().size


func shockwave(at: Vector2, strength := 0.03) -> void:
	if not Settings.on("scosse"):
		return
	var m: ShaderMaterial = wave.material
	m.set_shader_parameter("center", _uv(at))
	m.set_shader_parameter("strength", strength)
	wave.show()
	var tw := create_tween()
	tw.tween_method(func(t: float): m.set_shader_parameter("t", t), 0.0, 1.0, 0.6)
	tw.tween_callback(wave.hide)


## Scia luminosa da un punto a un altro.
func bolt(from: Vector2, to: Vector2, c: Color, time: float) -> void:
	if not Settings.on("particelle"):
		return
	var p := particles(c, 60, 0.45)
	p.position = from
	p.spread = 180.0
	p.gravity = Vector2.ZERO
	p.initial_velocity_max = 40.0
	p.local_coords = false
	add_child(p)
	var tw := create_tween()
	tw.tween_property(p, "position", to, time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func(): p.emitting = false)
	tw.tween_interval(0.5)
	tw.tween_callback(p.queue_free)


## Raggio da "from" a "to". Lo shader lo disegna verticale, verso l'alto: qui si ruota.
func beam(from: Vector2, to: Vector2, width: float, c: Color, time: float, rough: float) -> void:
	var length := from.distance_to(to)
	var r := Style.shader_rect("beam", Rect2(from - Vector2(width / 2.0, length), Vector2(width, length)))
	r.pivot_offset = Vector2(width / 2.0, length)
	r.rotation = (to - from).angle() + PI / 2.0
	var m: ShaderMaterial = r.material
	m.set_shader_parameter("tint", c)
	m.set_shader_parameter("size", r.size)
	m.set_shader_parameter("rough", rough)
	add_child(r)
	var tw := create_tween()
	tw.tween_method(func(t: float): m.set_shader_parameter("t", t), 0.0, 1.0, time)
	tw.tween_callback(r.queue_free)


## Energia che converge verso un punto.
func gather(at: Vector2, c: Color, amount: int, radius: float, time: float) -> void:
	if not Settings.on("particelle"):
		return
	var p := particles(c, amount, 0.45)
	p.position = at
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE_SURFACE
	p.emission_sphere_radius = radius
	p.gravity = Vector2.ZERO
	p.spread = 180.0
	p.radial_accel_min = -radius * 11.0
	p.radial_accel_max = -radius * 8.0
	p.tangential_accel_min = radius * 1.5
	p.tangential_accel_max = radius * 3.0
	add_child(p)
	var tw := create_tween()
	tw.tween_interval(maxf(0.05, time - 0.25))
	tw.tween_callback(func(): p.emitting = false)
	tw.tween_interval(0.6)
	tw.tween_callback(p.queue_free)


## Un portale che si apre, resta aperto "stay" secondi e si richiude. "out": ne esce qualcosa, invece di entrarci.
func portal(at: Vector2, c: Color, wide: float, stay: float, out := false, closing := Callable()) -> void:
	var r := Style.shader_rect("portal", Rect2(at - Vector2(wide, wide) / 2.0, Vector2(wide, wide)))
	r.add_to_group("portale")
	r.material.set_shader_parameter("tint", c)
	r.material.set_shader_parameter("way", -1.0 if out else 1.0)
	add_child(r)
	var size_ := func(v: float): r.material.set_shader_parameter("open", v)
	var tw := r.create_tween()
	tw.tween_method(size_, 0.0, 1.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(stay)
	if closing.is_valid():
		tw.tween_callback(closing)
	tw.tween_method(size_, 1.0, 0.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_callback(r.queue_free)


## Frammenti che saltano fuori da "from" e volano fino a "to". "hit" viene chiamata quando arriva il primo.
func shards(from: Vector2, spread: Vector2, to: Vector2, c: Color, amount: int, hit := Callable()) -> void:
	if not Settings.on("particelle"):
		amount = mini(amount, 5)
	for i in amount:
		var s := Polygon2D.new()
		var r := randf_range(7.0, 17.0)
		s.polygon = PackedVector2Array([Vector2(0, -r * 1.5), Vector2(r * 0.8, 0), Vector2(0, r * 1.5), Vector2(-r * 0.8, 0)])
		var light := c.lerp(Color.WHITE, randf_range(0.1, 0.7))
		s.vertex_colors = PackedColorArray([light.lightened(0.5), light, c.darkened(0.25), light])
		s.position = from + Vector2(randf_range(-spread.x, spread.x), randf_range(-spread.y, spread.y))
		s.rotation = randf() * TAU
		add_child(s)
		var out := s.position + (s.position - from).normalized() * randf_range(50.0, 170.0) + Vector2(0, randf_range(-70, 30))
		var wait := randf() * 0.25
		var tw := s.create_tween()
		tw.tween_property(s, "position", out, 0.35 + wait).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		if spread.length() < 40.0:   # escono da un punto: nascono piccoli
			tw.parallel().tween_property(s, "scale", Vector2.ONE, 0.3).from(Vector2.ONE * 0.15)
		tw.parallel().tween_property(s, "rotation", s.rotation + randf_range(-5.0, 5.0), 0.9)
		tw.tween_property(s, "position", to, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(s, "scale", Vector2.ONE * 0.45, 0.42)
		if i == 0 and hit.is_valid():
			tw.tween_callback(hit)
		tw.tween_callback(s.queue_free)


## Coriandoli che cadono dall'alto, sopra "where".
func confetti(where: Control, amount := 130) -> void:
	if not Settings.on("particelle"):
		return
	var p := CPUParticles2D.new()
	var paper := Image.create_empty(9, 16, false, Image.FORMAT_RGBA8)
	paper.fill(Color.WHITE)
	p.texture = ImageTexture.create_from_image(paper)
	p.amount = amount
	p.lifetime = 4.0
	p.one_shot = true
	p.explosiveness = 0.45
	p.position = Vector2(960, -40)
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(Style.full().size.x / 2.0, 30)
	p.direction = Vector2.DOWN
	p.spread = 30.0
	p.gravity = Vector2(0, 170)
	p.initial_velocity_min = 60.0
	p.initial_velocity_max = 320.0
	p.angle_max = 360.0
	p.angular_velocity_min = -260.0
	p.angular_velocity_max = 260.0
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.3
	var g := Gradient.new()
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	g.offsets = PackedFloat32Array([0.0, 0.25, 0.5, 0.75])
	g.colors = PackedColorArray([Style.GOLD, Style.CYAN, Style.PINK, Color("fff6dc")])
	p.color_initial_ramp = g
	where.add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)


## Raggi che girano dietro a qualcosa. Restano finche' non si tolgono.
func rays(at: Vector2, c: Color, power: float, time: float) -> ColorRect:
	var r: ColorRect = Style.bleed(Style.shader_rect("rays", Style.full()))
	r.material.set_shader_parameter("tint", c)
	r.material.set_shader_parameter("center", _uv(at))
	r.create_tween().tween_method(func(x: float): r.material.set_shader_parameter("power", x), 0.0, power, time)
	return r


## Oscura il tavolo per un momento.
func dim(alpha: float, time_in: float, hold: float) -> void:
	var r := ColorRect.new()
	r.color = Color(0.01, 0.0, 0.04, 0.0)
	Style.bleed(r)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(r)
	var tw := create_tween()
	tw.tween_property(r, "color:a", alpha, time_in)
	tw.tween_interval(hold)
	tw.tween_property(r, "color:a", 0.0, 0.4)
	tw.tween_callback(r.queue_free)


## Buco nero e supernova a tutto schermo. L'esplosione arriva al 55% del tempo.
func cosmic(at: Vector2, time: float) -> void:
	if not Settings.on("particelle"):  # e' l'effetto piu' pesante: restano raggi e lampi
		dim(0.6, 0.4, time * 0.7)
		return
	var r := Style.shader_rect("cosmic", Style.full())
	r.material.set_shader_parameter("center", _uv(at))
	add_child(r)
	var tw := create_tween()
	tw.tween_method(func(t: float): r.material.set_shader_parameter("t", t), 0.0, 1.0, time)
	tw.tween_callback(r.queue_free)


func popup(text: String, at: Vector2, c: Color, font_size := 30, fancy := false) -> void:
	var l := Style.fancy(text, font_size, c) if fancy else Style.label(text, font_size, c)
	if not fancy:
		l.add_theme_font_override("font", Style.BOLD_FONT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.size = Vector2(400, 50)
	l.pivot_offset = l.size / 2.0
	l.position = at - l.size / 2.0
	l.scale = Vector2.ONE * 0.4
	add_child(l)
	var tw := create_tween()
	tw.tween_property(l, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "position:y", l.position.y - 45.0, 0.9)
	tw.tween_property(l, "modulate:a", 0.0, 0.3)
	tw.tween_callback(l.queue_free)


## Scritta grande a tutto schermo.
func banner(text: String, c: Color, hold := 0.5) -> void:
	var strip := ColorRect.new()
	strip.color = Color(0.02, 0.02, 0.07, 0.78)
	strip.size = Vector2(Style.full().size.x, 130)
	strip.position = Vector2(Style.full().position.x, 293)
	strip.pivot_offset = strip.size / 2.0
	strip.scale.y = 0.0
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(strip)
	var l := Style.label(text, 84, c, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size = strip.size
	l.position.x = -160.0
	strip.add_child(l)
	var tw := create_tween()
	tw.tween_property(strip, "scale:y", 1.0, 0.16 / speed).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "position:x", 0.0, 0.3 / speed).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_interval(hold / speed)
	tw.tween_property(strip, "modulate:a", 0.0, 0.2 / speed)
	tw.tween_callback(strip.queue_free)
