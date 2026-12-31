## Statistiche di un mazzo: medie, colori e distribuzione dei costi.
extends Control

const DB := preload("res://core/card_db.gd")
const Style := preload("res://ui/style.gd")
const COLOURS := [["BLUE", "Blu"], ["RED", "Rosso"], ["GREEN", "Verde"], ["WHITE", "Bianco"], ["PURPLE", "Viola"], ["BLACK", "Nero"]]
const LAST := 10            # l'ultima colonna raccoglie i costi da 10 in su
const DIM := Color(0.87, 0.91, 1.0, 0.7)
const BAR_Y := 98.0
const BASE_Y := 238.0
const CURVE_H := 66.0

var total := 0
var cost := 0.0
var value := 0.0
var colours := {}
var curve: Array = []


func _init() -> void:
	custom_minimum_size = Vector2(500, 262)
	tooltip_text = " "  # attiva _get_tooltip


static func number(x: float) -> String:
	return ("%.1f" % x).replace(".", ",")


func update(deck: Array) -> void:
	total = deck.size()
	cost = 0.0
	value = 0.0
	colours = {}
	curve = []
	curve.resize(LAST + 1)
	curve.fill(0)
	for id in deck:
		var c: Dictionary = DB.cards()[id]
		cost += c.costo
		value += c.valore
		colours[c.colore] = colours.get(c.colore, 0) + 1
		curve[mini(int(c.costo), LAST)] += 1
	if total > 0:
		cost /= total
		value /= total
	queue_redraw()


## "Prevale il Blu (60%)", oppure quali colori sono alla pari.
func prevailing() -> String:
	if total == 0:
		return "Aggiungi qualche carta"
	var best: int = colours.values().max()
	var top := COLOURS.filter(func(c): return colours.get(c[0], 0) == best).map(func(c): return c[1])
	if top.size() > 1:
		return "Alla pari: " + ", ".join(top)
	return "Solo %s" % top[0] if best == total else "Prevale il %s (%d%%)" % [top[0], roundi(100.0 * best / total)]


func _draw() -> void:
	_text(Vector2(0, 18), "Costo medio (Token)", 16, DIM)
	_text(Vector2(0, 54), number(cost), 34, Color.WHITE, true)
	_text(Vector2(190, 18), "Valore medio", 16, DIM)
	_text(Vector2(190, 54), number(value), 34, Color.WHITE, true)
	_text(Vector2(0, 88), prevailing(), 17, Color.WHITE)
	# Colori: una barra sola, divisa in proporzione.
	draw_rect(Rect2(0, BAR_Y, size.x, 12), Color(1, 1, 1, 0.08))
	var x := 0.0
	var at := 0.0
	var shown := COLOURS.filter(func(c): return not c[0] in ["PURPLE", "BLACK"] or colours.has(c[0]))
	for c in shown:
		var n: int = colours.get(c[0], 0)
		if n > 0:
			var w := size.x * n / total
			draw_rect(Rect2(x, BAR_Y, maxf(2.0, w - 2.0), 12), Style.BY_COLOUR[c[0]])
			x += w
		draw_rect(Rect2(at, BAR_Y + 23, 10, 10), Style.BY_COLOUR[c[0]])
		_text(Vector2(at + 16, BAR_Y + 33), "%s %d" % [c[1], n], 15, Color.WHITE if n > 0 else DIM)
		at += 500.0 / shown.size()
	# Curva dei costi
	_text(Vector2(0, BASE_Y - CURVE_H - 18), "Carte per costo", 16, DIM)
	var most: int = maxi(1, curve.max() if not curve.is_empty() else 1)
	var step := size.x / (LAST + 1)
	draw_line(Vector2(0, BASE_Y), Vector2(size.x, BASE_Y), Color(1, 1, 1, 0.2), 1.0)
	for i in curve.size():
		var h: float = CURVE_H * curve[i] / most
		if curve[i] > 0:
			var bar := StyleBoxFlat.new()
			bar.bg_color = Style.CYAN.darkened(0.15)
			bar.corner_radius_top_left = 4
			bar.corner_radius_top_right = 4
			draw_style_box(bar, Rect2(i * step + step / 2 - 12, BASE_Y - h, 24, h))
			_centered(Vector2(i * step, BASE_Y - h - 4), step, str(curve[i]), 14, Color.WHITE)
		_centered(Vector2(i * step, BASE_Y + 18), step, str(i) if i < LAST else "%d+" % LAST, 14, DIM)


func _get_tooltip(at: Vector2) -> String:
	if total == 0:
		return ""
	if at.y > BASE_Y - CURVE_H - 14:
		var i := clampi(int(at.x / (size.x / (LAST + 1))), 0, LAST)
		return "%d carte con costo %s" % [curve[i], str(i) if i < LAST else "%d o piu'" % LAST]
	if at.y > BAR_Y - 6 and at.y < BAR_Y + 40:
		return "\n".join(COLOURS.filter(func(c): return not c[0] in ["PURPLE", "BLACK"] or colours.has(c[0])).map(func(c): return "%s: %d carte (%d%%)" % [c[1], colours.get(c[0], 0), roundi(100.0 * colours.get(c[0], 0) / total)]))
	return ""


func _text(at: Vector2, text: String, font_size: int, c: Color, bold := false) -> void:
	draw_string(Style.BOLD_FONT if bold else Style.TEXT_FONT, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, c)


func _centered(at: Vector2, w: float, text: String, font_size: int, c: Color) -> void:
	draw_string(Style.TEXT_FONT, at, text, HORIZONTAL_ALIGNMENT_CENTER, w, font_size, c)
