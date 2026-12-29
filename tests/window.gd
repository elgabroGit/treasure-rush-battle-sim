## Finestra delle prove, della misura voluta. Il gioco si avvia a schermo intero e Windows
## ci mette qualche istante a lasciarlo: finche' succede la misura chiesta viene ignorata.
extends RefCounted


static func fit(root: Window, wanted: Vector2i) -> void:
	for i in 20:
		root.mode = Window.MODE_WINDOWED
		root.size = wanted
		await Engine.get_main_loop().create_timer(0.1).timeout
		if i > 1 and root.size == wanted and root.mode == Window.MODE_WINDOWED:
			return
	print("FALLITO: finestra di prova %s invece di %s" % [root.size, wanted])
