## Pagina "Crediti": chi ha fatto cosa, compreso cio' che e' stato creato con l'intelligenza artificiale.
## Si apre dal menu e dalle Opzioni. Gli stessi contenuti stanno in web/crediti.html, README.md e LICENZA-MATERIALI.md: vanno tenuti uguali.
extends "res://ui/options.gd"

const TEXT := [
	["elgabro", "Il progetto, nato da una caccia al tesoro dal vivo. Le regole, le meccaniche, le idee delle carte e dei loro effetti, i loro nomi e testi, l'impaginazione delle carte, i testi della Storia. Ogni decisione sul gioco."],
	["GPT, di OpenAI (IA generativa)", "Le illustrazioni delle carte."],
	["Suno (IA generativa)", "Le canzoni."],
	["Claude, di Anthropic (IA generativa)", "Il codice del gioco e dei server, gli effetti grafici, gli effetti sonori e la documentazione, seguendo le idee e le prove di elgabro."],
	["Strumenti liberi", "Motore di gioco Godot. Caratteri Chakra Petch e Metal Mania."],
]


func fill() -> void:
	var col := window("Crediti")
	for part in TEXT:
		_head(col, part[0])
		var l := Style.label(part[1], int(Style.px(22, 34)), Color("dfe8ff"))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = Style.px(840, 1690)
		col.add_child(l)
	var back := _button(col, Button.new(), close)
	back.text = "Indietro"
	Style.back_glow(back)
