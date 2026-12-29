## Vista 3D del tavolo. Tavolo e carte in campo si disegnano su due superfici nascoste, come nella
## vista normale; lo shader table3d le mostra in prospettiva e qui il puntatore fa il percorso inverso.
##
## Due sistemi di coordinate: "tavolo" (dove stanno i nodi) e "schermo" (dove si vedono).
extends ColorRect

const Style := preload("res://ui/style.gd")
const SCREEN := Vector2(1920, 1080)
const MIDDLE := Vector2(960, 540)       # centro del tavolo, in coordinate tavolo
static var VIEW_CENTER := Vector2(960, Style.px(326, 322))  # lo stesso punto sullo schermo
const TILT := 0.70                      # quanto e' inclinato verso di te (radianti)
const FOCAL := 1100.0
static var ZOOM := Style.px(0.92, 1.05)
const CARD_HEIGHT := 12.0
const FAR_AWAY := Vector2(-9000, -9000)

var ground := SubViewport.new()
var top := SubViewport.new()
var turn := Basis(Vector3.RIGHT, TILT)
var sway := Vector2.ZERO
var inside := {}                 # superfici gia' avvisate che il puntatore c'e'
var holding: SubViewport = null   # superficie su cui e' iniziato il clic: riceve tutto fino al rilascio


func _init() -> void:
	size = SCREEN
	material = Style.shader("table3d")
	for v in [ground, top]:
		v.transparent_bg = true
		v.disable_3d = true
		v.size = Vector2i(SCREEN)
		v.size_2d_override = Vector2i(SCREEN)
		v.size_2d_override_stretch = true
		v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(v)
	material.set_shader_parameter("ground", ground.get_texture())
	material.set_shader_parameter("cards", top.get_texture())
	material.set_shader_parameter("view_center", VIEW_CENTER)
	material.set_shader_parameter("zoom", ZOOM)
	material.set_shader_parameter("focal", FOCAL)
	material.set_shader_parameter("card_height", CARD_HEIGHT)
	mouse_exited.connect(_leave)
	_aim()


func _ready() -> void:
	get_window().size_changed.connect(_fit)
	_fit()


## Su schermi piu' grandi di 1080p le superfici crescono, altrimenti le carte sarebbero sfocate.
func _fit() -> void:
	var k := clampf(get_window().size.y / SCREEN.y, 1.0, 2.0) if not Style.touch() else 1.0
	for v in [ground, top]:
		v.size = Vector2i(SCREEN * k)


## La camera segue appena il mouse: basta questo a far percepire la profondita'.
func _process(dt: float) -> void:
	var to := Vector2.ZERO
	if not Style.touch() and holding == null:
		to = ((get_global_mouse_position() - MIDDLE) / MIDDLE).clamp(-Vector2.ONE, Vector2.ONE)
	elif holding != null:
		to = sway
	sway = sway.lerp(to, minf(1.0, dt * 3.0))
	_aim()


func _aim() -> void:
	turn = Basis(Vector3.UP, sway.x * 0.035) * Basis(Vector3.RIGHT, TILT + sway.y * 0.02)
	material.set_shader_parameter("turn", turn)


## Da tavolo a schermo.
func project(p: Vector2) -> Vector2:
	var w := turn * Vector3(p.x - MIDDLE.x, p.y - MIDDLE.y, CARD_HEIGHT)
	return VIEW_CENTER + Vector2(w.x, w.y) * ZOOM * FOCAL / maxf(100.0, FOCAL - w.z)


## Da schermo a tavolo.
func unproject(p: Vector2) -> Vector2:
	var back := turn.transposed()
	var q := (p - VIEW_CENTER) / ZOOM
	var from := back * Vector3(0, 0, FOCAL)
	var dir := back * Vector3(q.x, q.y, -FOCAL)
	if dir.z > -1.0:
		return FAR_AWAY  # sopra l'orizzonte
	var at := from + dir * (CARD_HEIGHT - from.z) / dir.z
	return Vector2(at.x, at.y) + MIDDLE


## Quanto appare grande una carta posata in quel punto del tavolo.
func size_at(p: Vector2) -> float:
	return ZOOM * FOCAL / maxf(100.0, FOCAL - (turn * Vector3(p.x - MIDDLE.x, p.y - MIDDLE.y, CARD_HEIGHT)).z)


# ---------------------------------------------------------------- puntatore

func _gui_input(e: InputEvent) -> void:
	if not e is InputEventMouse:
		return
	var at := unproject(e.position)
	var to := holding if holding != null else (top if _on_card(at) else ground)
	if holding == null:
		_send(ground if to == top else top, _away())
	var copy: InputEventMouse = e.duplicate()
	copy.position = at
	copy.global_position = at
	copy.device = 0  # i clic nati da un tocco hanno un altro numero, e le superfici nascoste li scartano
	if e is InputEventMouseButton:
		holding = to if e.pressed else null
		if e.pressed:  # il dito arriva senza passare sopra: senza questo i pulsanti ignorano il tocco
			var over := InputEventMouseMotion.new()
			over.position = at
			over.global_position = at
			_send(to, over)
	_send(to, copy)
	accept_event()


func _on_card(at: Vector2) -> bool:
	for layer in top.get_children():
		for v in layer.get_children():
			if v is Control and v.visible and v.mouse_filter != MOUSE_FILTER_IGNORE \
					and Rect2(Vector2.ZERO, v.size).has_point(v.get_global_transform().affine_inverse() * at):
				return true
	return false


func _send(to: SubViewport, e: InputEvent) -> void:
	if not to.is_inside_tree():  # la vista si sta chiudendo
		return
	if not inside.has(to):
		inside[to] = true
		to.notify_mouse_entered()
	to.push_input(e, true)


func _away() -> InputEventMouseMotion:
	var e := InputEventMouseMotion.new()
	e.position = FAR_AWAY
	e.global_position = FAR_AWAY
	return e


func _leave() -> void:
	if holding == null:
		for v in [ground, top]:
			_send(v, _away())
