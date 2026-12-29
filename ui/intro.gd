## Avvio del gioco, al posto del logo di Godot: il titolo arriva con uno swoosh sul vuoto cosmico blu,
## un'onda lo fa diventare viola, poi il titolo va al suo posto nel menu. Un clic o un tasto la salta.
extends Control

const Style := preload("res://ui/style.gd")
const Audio := preload("res://ui/audio.gd")
const Settings := preload("res://ui/settings.gd")
const BIG := 230             # grandezza del titolo; nel menu e' 124
const ZOOM := BIG / 124.0

static var forced := false   # i test partono dal menu, tranne quello dell'intro

signal reveal    # il menu comincia a vedersi

var back: ColorRect
var title: Label
var target: Vector2          # posizione del titolo nel menu
var play: Tween
var leaving := false


## Nei test (avviati con --script) l'albero ha uno script suo.
static func wanted(tree: SceneTree) -> bool:
	return forced or tree.get_script() == null


func _init(menu_title: Vector2) -> void:
	target = menu_title


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	back = Style.bleed(Style.shader_rect("intro", Style.full()))
	back.material.set_shader_parameter("rich", Settings.on("sfondo"))
	add_child(back)
	title = Style.label("Treasure Rush", BIG, Color.WHITE, true)
	title.add_theme_constant_override("outline_size", 0)
	title.material = Style.shader("intro_title")
	title.material.set_shader_parameter("zoom", ZOOM)
	add_child(title)
	title.size = title.get_minimum_size()
	title.pivot_offset = title.size / 2.0
	title.position = Vector2(960, 520) - title.size / 2.0
	title.scale = Vector2.ONE * 1.22
	for i in 3:   # il primo fotogramma e' lento: si parte quando tutto e' caricato
		await get_tree().process_frame
	if leaving:
		return
	play = create_tween()
	play.tween_method(_back.bind("light"), 0.0, 1.0, 0.45)
	play.tween_callback(Audio.play.bind("intro_swoosh", "", 0.0))
	play.tween_method(_title.bind("reveal"), 0.0, 1.0, 0.75).set_trans(Tween.TRANS_SINE)
	play.parallel().tween_property(title, "scale", Vector2.ONE, 1.1).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	play.tween_method(_wave, -0.4, 1.7, 2.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	play.tween_callback(leave)


func _back(v: float, key: String) -> void:
	back.material.set_shader_parameter(key, v)


func _title(v: float, key: String) -> void:
	title.material.set_shader_parameter(key, v)


func _wave(v: float) -> void:
	_back(v, "wave")
	_title(v, "wave")


## Il titolo vola al suo posto e sotto compare il menu.
func leave() -> void:
	if leaving:
		return
	leaving = true
	if play != null:
		play.kill()
	_back(1.0, "light")
	_title(1.0, "reveal")
	_wave(1.7)
	reveal.emit()
	title.position += title.pivot_offset * (Vector2.ONE - title.scale)  # stesso posto, ma con il perno in alto a sinistra
	title.pivot_offset = Vector2.ZERO
	var t := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(title, "position", target, 0.7)
	t.tween_property(title, "scale", Vector2.ONE / ZOOM, 0.7)
	t.tween_method(_title.bind("gold"), 0.0, 1.0, 0.7)
	t.tween_property(back, "modulate:a", 0.0, 0.7)
	t.chain().tween_callback(queue_free)


func _input(e: InputEvent) -> void:
	if (e is InputEventMouseButton or e is InputEventKey or e is InputEventScreenTouch) and e.is_pressed() and not leaving:
		get_viewport().set_input_as_handled()
		leave()
