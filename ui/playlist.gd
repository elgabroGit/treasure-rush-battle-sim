## Le canzoni del gioco: quando suonano e quali sono accese. I file stanno in assets/audio/songs.
extends RefCounted

const Settings := preload("res://ui/settings.gd")

## Momento -> [nome, quando suona, canzoni]
## Canzone (nome del file) -> [nome, tema, correzione in dB per portarle tutte a -17 LUFS]
## Due canzoni con lo stesso tema non suonano mai una dopo l'altra, se ce n'e' un'altra accesa.
const GROUPS := {
	"battle": ["Battaglia", "Durante il duello", {
		"Battle_1": ["Battaglia 1", 1, -2.6], "Battle_1_var": ["Battaglia 1, variante", 1, -2.6],
		"Battle_2": ["Battaglia 2", 2, -2.6], "Battle_2_var": ["Battaglia 2, variante", 2, -1.9],
		"Battle_3": ["Boss", 3, -2.7], "Battle_3_var": ["Boss, variante", 3, -3.3]}],
	"winning": ["Stai per vincere", "Quando ti avvicini alla vittoria, finché non rischi di perdere", {
		"Winning_1": ["Quasi vittoria 1", 1, -0.3], "Winning_2": ["Quasi vittoria 2", 2, -0.7]}],
	"losing": ["Stai per perdere", "Quando l'avversario si avvicina alla vittoria, finché non lo superi tu", {
		"Losing_1": ["Pericolo 1", 1, -2.6], "Losing_2": ["Pericolo 2", 2, -3.1]}],
	"menu": ["Menu", "Menu, stanze online e Modalità esperto", {
		"MainMenu_1": ["Menu 1", 1, -1.1], "MainMenu_2": ["Menu 2", 2, -0.1]}],
	"deck": ["Editor dei mazzi", "Mentre prepari i mazzi", {
		"DeckBuild_1": ["Mazzi 1", 1, -0.8], "DeckBuild_2": ["Mazzi 2", 2, -1.0]}],
	"victory": ["Vittoria", "Alla fine, se vinci", {
		"Victory_1": ["Fanfara 1", 1, -0.7], "Victory_2": ["Fanfara 2", 2, -1.0]}],
	"gameover": ["Sconfitta", "Alla fine, se perdi o pareggi", {
		"GameOver_1": ["Game over 1", 1, -0.1], "GameOver_2": ["Game over 2", 2, -0.9]}],
}


static func info(song: String) -> Array:
	for g in GROUPS:
		if GROUPS[g][2].has(song):
			return GROUPS[g][2][song]
	return ["", 0, 0.0]


static func stream(song: String) -> AudioStream:
	return load("res://assets/audio/songs/%s.mp3" % song)


static func is_on(song: String) -> bool:
	var cfg := ConfigFile.new()
	cfg.load(Settings.file)
	return cfg.get_value("canzoni", song, true) != false


static func set_on(song: String, on: bool) -> void:
	Settings.save("canzoni", song, on)


## Canzoni accese per un momento del gioco.
static func active(group: String) -> Array:
	return GROUPS[group][2].keys().filter(is_on)


## La prossima canzone, a caso. Evita il tema appena sentito; se resta solo quello, evita la stessa canzone.
static func next(group: String, last: String) -> String:
	var songs := active(group)
	if songs.is_empty():
		return ""
	var other := songs.filter(func(s): return last == "" or info(s)[1] != info(last)[1])
	if other.is_empty():
		other = songs.filter(func(s): return s != last)
	return (songs if other.is_empty() else other).pick_random()


## Che musica ci vuole nel duello. marker va da -goal (perdi) a goal (vinci): i passi che mancano si
## confrontano con tutto il tracciato. Sotto TENSION, o a un solo passo dalla fine, la musica cambia.
## now e' il momento che si sta sentendo: resta quello finche' non scatta l'altro, anche se il segnalino torna indietro.
const TENSION := 0.35

static func duel_group(marker: int, goal: int, now := "battle") -> String:
	var left := goal - absi(marker)
	if marker != 0 and (left == 1 or left < 2 * goal * TENSION):
		now = "winning" if marker > 0 else "losing"
	# Con le sue canzoni tutte spente resterebbe silenzio fino a fine partita: meglio la battaglia.
	return "battle" if active(now).is_empty() else now
