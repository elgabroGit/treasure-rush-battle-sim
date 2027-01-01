## Finestra delle prove, della misura voluta. Il gioco si avvia a schermo intero e Windows
## ci mette qualche istante a lasciarlo: finche' succede la misura chiesta viene ignorata.
extends RefCounted


static func fit(root: Window, wanted: Vector2i) -> void:
	watch()
	for i in 20:
		root.mode = Window.MODE_WINDOWED
		root.size = wanted
		await Engine.get_main_loop().create_timer(0.1).timeout
		if i > 1 and root.size == wanted and root.mode == Window.MODE_WINDOWED:
			return
	print("FALLITO: finestra di prova %s invece di %s" % [root.size, wanted])


## Con TESTI=1 nell'ambiente segnala i testi tagliati di tutte le schermate aperte dalle prove, una volta sola.
static var told := {}


static func watch() -> void:
	if OS.get_environment("TESTI") == "":
		return
	var tree: SceneTree = Engine.get_main_loop()
	while true:
		await tree.create_timer(0.4).timeout
		for n in tree.root.find_children("*", "Control", true, false):
			if (n is Label or n is Button or n is LineEdit or n is RichTextLabel) and n.is_visible_in_tree():
				var why := _cut(n)
				if why != "":   # solo se dura: un testo appena cambiato si sistema al fotogramma dopo
					told[why] = told.get(why, 0) + 1
					if told[why] == 3:
						print("TAGLIATO ", why)


## Un testo perde righe, o esce in basso dal suo contenitore.
static func _cut(n: Control) -> String:
	var text: String = n.text
	if text.strip_edges() == "":
		return ""
	var where := "%s | %s" % [str(n.get_path()).right(70), text.left(50).replace("\n", "/")]
	var low: float = n.size.y
	if n is Label:
		var f: Font = n.get_theme_font("font")
		var px: int = n.get_theme_font_size("font_size")
		if n.get_visible_line_count() < n.get_line_count():
			return "righe perse %d/%d  %s" % [n.get_visible_line_count(), n.get_line_count(), where]
		if n.size.y < f.get_height(px) - 0.5:
			return "etichetta bassa %.0f<%.0f  %s" % [n.size.y, f.get_height(px), where]
		if n.vertical_alignment == VERTICAL_ALIGNMENT_TOP:
			low = n.get_line_count() * n.get_line_height()
	elif n is RichTextLabel:
		if not n.scroll_active and n.get_content_height() > n.size.y + 1:
			return "testo lungo %d>%.0f  %s" % [n.get_content_height(), n.size.y, where]
		return ""
	else:
		var box: StyleBox = n.get_theme_stylebox("normal")
		var tall: float = n.get_theme_font("font").get_height(n.get_theme_font_size("font_size"))
		if n.size.y - box.get_margin(SIDE_TOP) - box.get_margin(SIDE_BOTTOM) < tall - 1.0:
			return "spazio %.0f<%.0f  %s" % [n.size.y - box.get_margin(SIDE_TOP) - box.get_margin(SIDE_BOTTOM), tall, where]
	var at: Transform2D = n.get_global_transform()
	var top: float = at.origin.y
	var bottom: float = (at * Vector2(0, low)).y
	var up := n.get_parent()
	while up is Control:
		var edge: float = (up.get_global_transform() * Vector2(0, up.size.y)).y
		if up is ScrollContainer:
			var bar: VScrollBar = up.get_v_scroll_bar()
			var hidden: float = bar.max_value - bar.page
			if hidden > 0.5 and hidden < 24.0:
				return "scorre di poco (%.0f)  %s" % [hidden, where]
			return ""
		if up.clip_contents and top < edge and bottom > edge + 1.0:
			return "tagliato da %s di %.0f  %s" % [up.name, bottom - edge, where]
		if (up is PanelContainer or up is Button) and top < edge and bottom > edge + 1.0:
			return "esce da %s di %.0f  %s" % [up.name, bottom - edge, where]
		up = up.get_parent()
	var end: float = n.get_viewport_rect().size.y
	if top < end and bottom > end + 1.0 and n.get_global_transform().get_rotation() == 0.0:
		return "sotto lo schermo di %.0f  %s" % [bottom - end, where]
	return ""
