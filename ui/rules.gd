## Pagina "Come si gioca": le regole in breve, una carta spiegata e il video del regolamento.
## Si apre dal menu e dalle Opzioni, quindi anche durante un duello.
extends "res://ui/options.gd"

const DB := preload("res://core/card_db.gd")
const CardView := preload("res://ui/card_view.gd")
const VIDEO := "https://youtu.be/CLL1CvJ3qtE?t=120"   # le regole vanno da 2:00 a 5:05
const EXAMPLE := "12_RED"      # la carta mostrata come esempio

static var launch := func(url: String) -> void: OS.shell_open(url)   # i test non aprono il browser

const TEXT := [
	["Lo scopo", "Porta la [color=#ffc64d]sfera dorata[/color] fino al lato [color=#29d9ff]VINCI TU[/color]. Ogni volta che sconfiggi una carta avversaria la sfera viene verso di te; quando ne perdi una, va verso l'altro."],
	["1. Pesca", "All'inizio di ogni turno torni ad avere 6 carte in mano. Decidi tu quante sono [color=#b79bff]Carte Vuoto[/color]: le altre arrivano dal mazzo. Se il mazzo finisce, si rimescolano gli scarti."],
	["2. Posiziona", "A turno mettete carte [b]coperte[/b] nei vostri tre slot. Trascina la carta, oppure sceglila e poi scegli lo slot. Finché non premi \"Conferma\" puoi annullare; se preferisci giocare con un clic solo, spegni \"Clicca e conferma\" nelle Opzioni. Ogni carta si paga subito in Token. Quando hai finito premi \"Fine posizionamento\"."],
	["3. Rivelazione e scontri", "Le carte si girano e partono i loro effetti. Poi ognuna combatte quella che ha di fronte: vince il [b]Valore più alto[/b]. In parità sono sconfitte entrambe. Chi vince resta in campo, scoperto, per il turno dopo.\nGli scontri vanno da sinistra a destra in un turno, da destra a sinistra in quello successivo: lo indicano le frecce dorate tra gli slot."],
	["Slot vuoti", "Una carta che non ha nessuno di fronte muove la sfera lo stesso: non lasciare slot scoperti!"],
	["Carte Vuoto", "Sono 5 scudi gratuiti. Valgono zero, quindi di solito perdono, ma la sfera non si muove. Una volta usate sono perse per tutta la partita."],
	["Colori", "[color=#ff5a2e]Rosso[/color] batte [color=#3be05a]Verde[/color], [color=#3be05a]Verde[/color] batte [color=#2fa8ff]Blu[/color], [color=#2fa8ff]Blu[/color] batte [color=#ff5a2e]Rosso[/color]. Il [color=#fff3c4]Bianco[/color] ha vantaggio su tutti, tranne che su un altro Bianco.\nChi ha il vantaggio [b]aggiunge il proprio costo al Valore[/b]: non vince in automatico."],
	["Token", "Quelli spesi non tornano da soli. Li recuperi [b]tutti insieme[/b] all'inizio del turno, se sei arrivato a zero esatto oppure se nel turno prima non ne hai speso nessuno."],
	["Il passo cresce", "Ogni 10 turni la sfera si muove di un passo in più, così le partite lunghe si decidono."],
	["Parole chiave", "[b]Supremazia[/b]: vince a prescindere dal Valore.\n[b]Vendetta[/b]: se perde, porta con sé chi l'ha battuta e la sfera resta ferma.\n[b]Effimera[/b]: quando lascia il campo esce dalla partita, non va negli scarti.\n[b]Blocco[/b]: nel turno dopo quello slot non si può usare.\n[b]Adiacente[/b]: la carta subito a destra o a sinistra."],
	["La Scalata", "È la modalità classificata, da Bronzo a Maestro: serve un account. Rank, punti, Token e Card Ban Phase sono spiegati nella linguetta \"Guida\" della Scalata."],
	["Si possono cambiare", "Passi per vincere, Token, vantaggio di colore e altre regole si scelgono in \"Duello Libero\" e quando crei una stanza online. Qui trovi quelle normali."],
]

var video_btn := Button.new()
var scroll := ScrollContainer.new()


static func show_in(parent: Control) -> Control:
	var me: Control = load("res://ui/rules.gd").new()
	parent.add_child(me)
	me.fill()
	return me


func fill() -> void:
	var panel := PanelContainer.new()
	var box := Style.box(Color(0.04, 0.045, 0.13, 0.99), Style.GOLD, 2, 14, 16)
	box.set_content_margin_all(26)
	panel.add_theme_stylebox_override("panel", box)
	panel.position = Vector2(60, 40)
	panel.custom_minimum_size = Vector2(1800, 1000)
	add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	panel.add_child(col)
	var title := Style.label("Come si gioca", int(Style.px(56, 50)), Color.WHITE, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	var pages := HBoxContainer.new()
	pages.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pages.add_theme_constant_override("separation", 40)
	col.add_child(pages)
	_card(pages)
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pages.add_child(scroll)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_constant_override("separation", 6)
	scroll.add_child(text)
	for part in TEXT:
		_head(text, part[0])
		var l := RichTextLabel.new()
		l.bbcode_enabled = true
		l.fit_content = true
		l.scroll_active = false
		l.mouse_filter = Control.MOUSE_FILTER_PASS  # si scorre anche trascinando sul testo
		for n in ["normal_font_size", "bold_font_size"]:
			l.add_theme_font_size_override(n, int(Style.px(21, 36)))
		l.text = part[1]
		if part[0] == "Colori" and DB.has_colour("PURPLE"):
			l.text += "\nIl [color=#c044ff]Viola[/color] resta fuori da questo giro: non dà e non subisce vantaggi, nemmeno contro il Bianco, e non cambia mai colore."
		if part[0] == "Colori" and DB.has_colour("BLACK"):
			l.text += "\nCon una carta [color=#8a879c]Nera[/color] in campo i colori non contano più: [b]nessuna carta[/b] ha vantaggi o svantaggi."
		text.add_child(l)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	_button(row, video_btn, func(): launch.call(VIDEO)).text = "Guarda il video delle regole (da 2:00 a 5:05)"
	var home := get_parent()
	if home.has_method("start_tutorial"):   # dal menu, non a duello in corso
		_button(row, Button.new(), func():
			close()
			home.start_tutorial()).text = "Gioca il tutorial"
	var back := _button(row, Button.new(), close)
	back.text = "Indietro"
	Style.back_glow(back)
	col.add_child(row)


## La carta di esempio, con costo e Valore spiegati.
func _card(pages: Control) -> void:
	var side := VBoxContainer.new()
	side.add_theme_constant_override("separation", 14)
	pages.add_child(side)
	var v := CardView.new(Style.px(400, 360))
	v.show_face(EXAMPLE)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	side.add_child(v)
	var c: Dictionary = DB.cards()[EXAMPLE]
	for line in [["In alto a destra: il costo, %d Token" % c.costo, Color("ff6b8a")], ["In basso a destra: il Valore, %d" % c.valore, Style.GOLD],
			["Al centro: l'effetto o una descrizione", Color("dfe8ff")]]:
		side.add_child(Style.label(line[0], int(Style.px(20, 24)), line[1]))
