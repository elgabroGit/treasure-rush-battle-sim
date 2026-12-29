## I Token come gemme: accese quelle disponibili, spente quelle spese.
## Oltre 10 in totale diventa compatta: "30 x gemma".
extends Control

const Style := preload("res://ui/style.gd")
const MAX_GEMS := 10

var avail := 0
var spent := 0
var tint := Style.CYAN


func update(a: int, s: int) -> void:
	avail = a
	spent = s
	queue_redraw()


func _draw() -> void:
	if avail + spent > MAX_GEMS:
		var number := "%d ×" % avail
		var w := Style.BOLD_FONT.get_string_size(number, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
		_text(Vector2(4, 25), number, 30, tint.lightened(0.4))
		_gem(Vector2(w + 22, 14), avail > 0)
		if spent > 0:
			_text(Vector2(w + 48, 22), "spesi %d" % spent, 18, Color(1, 1, 1, 0.6))
		return
	for i in avail + spent:
		_gem(Vector2(12 + i * 21, 14), i < avail)
	_text(Vector2(18 + (avail + spent) * 21, 23), str(avail), 22, tint.lightened(0.4))


func _text(at: Vector2, text: String, font_size: int, c: Color) -> void:
	draw_string(Style.BOLD_FONT, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, c)


func _gem(c: Vector2, on: bool) -> void:
	var pts := PackedVector2Array([c + Vector2(0, -13), c + Vector2(9, -5), c + Vector2(7, 9), c + Vector2(0, 14), c + Vector2(-8, 7), c + Vector2(-8, -6)])
	if on:
		draw_circle(c, 15.0, Color(tint, 0.16))
	draw_colored_polygon(pts, tint.darkened(0.15) if on else Color(0.12, 0.13, 0.24))
	if on:
		draw_colored_polygon(PackedVector2Array([pts[0], pts[1], c, pts[5]]), tint.lightened(0.5))
	pts.append(pts[0])
	draw_polyline(pts, Color.WHITE if on else Color(1, 1, 1, 0.2), 1.2, true)
