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
	"winning": ["Stai per vincere", "Quando ti avvicini alla vittoria: scegli in alto da che momento", {
		"Winning_1": ["Quasi vittoria 1", 1, -0.3], "Winning_2": ["Quasi vittoria 2", 2, -0.7]}],
	"losing": ["Stai per perdere", "Quando l'avversario si avvicina alla vittoria: scegli in alto da che momento", {
		"Losing_1": ["Pericolo 1", 1, -2.6], "Losing_2": ["Pericolo 2", 2, -3.1]}],
	"menu": ["Menu", "Menu, stanze online e Modalità esperto", {
		"MainMenu_1": ["Menu 1", 1, -1.1], "MainMenu_2": ["Menu 2", 2, -0.1]}],
	"deck": ["Editor dei mazzi", "Mentre prepari i mazzi", {
		"DeckBuild_1": ["Mazzi 1", 1, -0.8], "DeckBuild_2": ["Mazzi 2", 2, -1.0]}],
	"victory": ["Vittoria", "Alla fine, se vinci", {
		"Victory_1": ["Fanfara 1", 1, -0.7], "Victory_2": ["Fanfara 2", 2, -1.0]}],
	"gameover": ["Sconfitta", "Alla fine, se perdi o pareggi", {
		"GameOver_1": ["Game over 1", 1, -0.1], "GameOver_2": ["Game over 2", 2, -0.9]}],
	"story_intro": ["Storia: presentazione", "Quando la caccia comincia", {"Story_Intro": ["La busta", 1, -1.6]}],
	"story_map": ["Storia: la scala", "Tra una sfida e l'altra", {"Story_Map": ["La mappa", 1, -2.9]}],
	"story_packs": ["Storia: bustine", "Bustine e scelta delle carte", {"Story_Packs": ["Le bustine", 1, 0.0]}],
	"story_battle_a": ["Storia: sfide 1-7", "Durante il duello", {"Story_Battle_A": ["Sfida A", 1, -1.3]}],
	"story_battle_b": ["Storia: sfide 8-15", "Durante il duello", {"Story_Battle_B": ["Sfida B", 1, -1.9]}],
	"story_boss": ["Storia: boss", "Sfide 16-20, per tutto il duello", {
		"Story_Boss": ["Boss 1", 1, -2.0], "Story_Boss2": ["Boss 2", 2, -2.0]}],
	"story_final": ["Storia: boss finale", "Sfida 21, per tutto il duello", {"Story_FinalBoss": ["Olam'Akhel", 1, -2.2]}],
	"story_ending": ["Storia: finale", "Quando trovi il tesoro", {"Story_Ending": ["Il tesoro", 1, -2.1]}],
	# Storia Segreta. File gia' portati a -17 LUFS: gli originali erano troppo bassi, e nel browser il volume si puo' solo abbassare.
	"dark_intro": ["Storia Segreta: presentazione", "Quando si scende", {"Dark_Intro_1": ["La carta nera 1", 1, 0.0], "Dark_Intro_2": ["La carta nera 2", 1, 0.0]}],
	"dark_map": ["Storia Segreta: la discesa", "Tra un'ombra e l'altra", {"Dark_Map_1": ["La mappa rovesciata 1", 1, 0.0], "Dark_Map_2": ["La mappa rovesciata 2", 1, 0.0]}],
	"dark_packs": ["Storia Segreta: bustine", "Bustine e scelta delle carte", {"Dark_Packs_1": ["Il dono 1", 1, 0.0], "Dark_Packs_2": ["Il dono 2", 1, 0.0]}],
	"dark_battle": ["Storia Segreta: sfide", "Durante il duello", {"Dark_Battle_1": ["Ombra 1", 1, 0.0], "Dark_Battle_2": ["Ombra 2", 1, 0.0]}],
	"dark_boss": ["Storia Segreta: ombre", "Per tutto il duello", {
		"Dark_Boss_1": ["Ombra antica 1", 1, 0.0], "Dark_Boss_2": ["Ombra antica 2", 1, 0.0],
		"Dark_Boss2_1": ["Valzer funebre 1", 2, 0.0], "Dark_Boss2_2": ["Valzer funebre 2", 2, 0.0]}],
	"dark_final": ["Storia Segreta: ultima ombra", "Per tutto il duello", {"Dark_Final_1": ["Zjerdonich 1", 1, 0.0], "Dark_Final_2": ["Zjerdonich 2", 1, 0.0]}],
	"dark_ending": ["Storia Segreta: finale", "Quando si riaccendono le candele", {"Dark_Ending_1": ["Le candele 1", 1, 0.0], "Dark_Ending_2": ["Le candele 2", 1, 0.0]}],
	# Scalata. Anche questi file sono gia' a -17 LUFS. I nomi dei rank sono quelli di DIVISIONS in net/protocol.gd.
	"ranked_lobby": ["Scalata: menu", "Nelle pagine della Scalata e mentre si cerca un avversario", {"Ranked_Lobby_1": ["Scalata 1", 1, 0.0], "Ranked_Lobby_2": ["Scalata 2", 1, 0.0]}],
	"ranked_ban": ["Scalata: Card Ban Phase", "Mentre si banna e si ritocca il mazzo", {"Ranked_Ban_1": ["Ban 1", 1, 0.0], "Ranked_Ban_2": ["Ban 2", 1, 0.0]}],
	"ranked_bronzo": ["Scalata: Bronzo", "Durante il duello, secondo il tuo rank", {"Ranked_Bronzo_1": ["Bronzo 1", 1, 0.0], "Ranked_Bronzo_2": ["Bronzo 2", 1, 0.0]}],
	"ranked_argento": ["Scalata: Argento", "Durante il duello, secondo il tuo rank", {"Ranked_Argento_1": ["Argento 1", 1, 0.0], "Ranked_Argento_2": ["Argento 2", 1, 0.0]}],
	"ranked_oro": ["Scalata: Oro", "Durante il duello, secondo il tuo rank", {"Ranked_Oro_1": ["Oro 1", 1, 0.0], "Ranked_Oro_2": ["Oro 2", 1, 0.0]}],
	"ranked_platino": ["Scalata: Platino", "Durante il duello, secondo il tuo rank", {"Ranked_Platino_1": ["Platino 1", 1, 0.0], "Ranked_Platino_2": ["Platino 2", 1, 0.0]}],
	"ranked_maestro": ["Scalata: Maestro", "Durante il duello, secondo il tuo rank", {
		"Ranked_MaestroA_1": ["Maestro A 1", 1, 0.0], "Ranked_MaestroA_2": ["Maestro A 2", 1, 0.0],
		"Ranked_MaestroB_1": ["Maestro B 1", 2, 0.0], "Ranked_MaestroB_2": ["Maestro B 2", 2, 0.0]}],
	"ranked_winning": ["Scalata: stai per vincere", "Quando ti avvicini alla vittoria: scegli in alto da che momento", {"Ranked_Winning_1": ["Quasi vittoria 1", 1, 0.0], "Ranked_Winning_2": ["Quasi vittoria 2", 1, 0.0]}],
	"ranked_losing": ["Scalata: stai per perdere", "Quando l'avversario si avvicina alla vittoria: scegli in alto da che momento", {"Ranked_Losing_1": ["Pericolo 1", 1, 0.0], "Ranked_Losing_2": ["Pericolo 2", 1, 0.0]}],
	"ranked_up": ["Scalata: nuova divisione", "Una volta sola, quando arrivi ad Argento, Oro, Platino o Maestro", {"Ranked_UP_1": ["Promozione 1", 1, 0.0], "Ranked_UP_2": ["Promozione 2", 1, 0.0]}],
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


## Il momento in cui la tensione si sente gia' con "presto": al traguardo manca meno di questa parte del tracciato.
const TENSION := 0.35

## Quando parte la musica di tensione: di base lo dice core/moods.gd, o l'amministratore; il giocatore puo' scegliere la sua.
const Moods := preload("res://core/moods.gd")
const Story := preload("res://core/story.gd")
const WHEN := Moods.WHEN
const MODES := Moods.MODES


## Il valore che vale per tutti. what: "winning", "losing" o "slow" (le Nere rallentano la musica).
static func usual(mode: String, what: String) -> Variant:
	return Story.tuning.get("music", {}).get(mode, {}).get(what, MODES[mode][what])


## Master Rule dell'amministratore: le scelte dei giocatori non contano. Restano salvate, per quando la toglie.
static func master() -> bool:
	return Story.tuning.get("music", {}).get("all", {}).get("master", false)


## what: "winning" o "losing".
static func when(mode: String, what: String) -> String:
	if master():
		return usual(mode, what)
	var cfg := ConfigFile.new()
	cfg.load(Settings.file)
	var v: Variant = cfg.get_value("tensione", mode + "_" + what, "")
	return v if v is String and WHEN.has(v) else usual(mode, what)


## Scegliere il valore di tutti vuol dire seguirlo, anche se poi l'amministratore lo cambia.
static func set_when(mode: String, what: String, v: String) -> void:
	Settings.save("tensione", mode + "_" + what, null if v == usual(mode, what) else v)


## Uno dei due sta per vincere.
static func tense(marker: int, goal: int) -> bool:
	var left := goal - absi(marker)
	return marker != 0 and (left == 1 or left < 2 * goal * TENSION)


## Che musica ci vuole nel duello. marker va da -goal (perdi) a goal (vinci).
## base e' la musica normale di questo duello, now il momento che si sta sentendo.
## "presto" resta finche' non scatta l'altra; "ultimo" parte a un passo dalla fine e smette quando il segnalino torna al centro.
static func group_for(mode: String, marker: int, goal: int, now: String, base: String) -> String:
	var kind := "ranked_" if mode == "scalata" else ""
	var side := "winning" if marker > 0 else "losing"
	var rule := when(mode, side)
	if rule == "presto" and tense(marker, goal) or rule == "ultimo" and marker != 0 and absi(marker) >= goal - 1:
		now = kind + side
	elif now in [kind + "winning", kind + "losing"]:
		var was := now.trim_prefix(kind)
		var held := when(mode, was)
		if held == "mai" or held == "ultimo" and (marker <= 0 if was == "winning" else marker >= 0):
			now = base
	else:
		now = base
	# Con le sue canzoni tutte spente resterebbe silenzio fino a fine partita: meglio la musica normale.
	return base if active(now).is_empty() else now


static func duel_group(marker: int, goal: int, now := "battle", base := "battle", kind := "") -> String:
	return group_for("scalata" if kind == "ranked_" else "libero", marker, goal, now, base)


static func story_group(marker: int, goal: int, now: String, base: String) -> String:
	return group_for("storia", marker, goal, now, base)


## Il momento "group", o "other" se le sue canzoni sono tutte spente.
static func or_else(group: String, other: String) -> String:
	return other if active(group).is_empty() else group
