## I premi della Bacheca: nomi, testi e quanto serve per averli. Li usano la grafica (ui/awards.gd) e il pannello amministratore.
## Chi li ha vinti lo decide il server: AWARDS in account/server.py (Storia) e PRIZE e SETS in account/ladder.py (Scalata).
## "winner" va a chi ha tutto il resto: si conta da solo (crown in account/ladder.py), anche con i premi aggiunti dopo.
## Un premio nuovo va aggiunto qui e in uno di quei due posti, con lo stesso nome.
extends RefCounted

## "secret": finche' non e' conquistato, in bacheca non si dice che cos'e'. "goal": il numero che prende il posto di {n}; deve
## essere uguale a quello di account/ladder.py. "icon" e "tier": disegno e metallo in shaders/badge.gdshader.
const ALL := {
	"winner": {"part": "all", "name": "The Winner Takes it All", "text": "Hai conquistato tutti gli altri premi della Bacheca.", "how": "Conquista tutto il resto della Bacheca: premi della Storia, medaglie e stemmi fino a Maestro."},
	"story": {"part": "story", "name": "Stella del Tesoro", "text": "Hai vinto la Scalata del Forte, nella Storia.", "how": "Vinci la Scalata del Forte, nella Storia."},
	"dark": {"part": "story", "name": "Stella Nera", "text": "Hai vinto la Discesa sotto il Forte.", "how": "Qualcosa che non si trova alla luce.", "secret": true},
	"cards100": {"part": "ladder", "name": "Raccoglitore", "text": "Hai ottenuto {n} carte nella Scalata.", "how": "Ottieni {n} carte nella Scalata.", "goal": 100, "icon": 0, "tier": 0},
	"cards200": {"part": "ladder", "name": "Collezionista", "text": "Hai ottenuto {n} carte nella Scalata.", "how": "Ottieni {n} carte nella Scalata.", "goal": 200, "icon": 0, "tier": 1},
	"cards300": {"part": "ladder", "name": "Custode dell'Archivio", "text": "Hai ottenuto {n} carte nella Scalata.", "how": "Ottieni {n} carte nella Scalata.", "goal": 300, "icon": 0, "tier": 2},
	"set2": {"part": "ladder", "name": "Inventario Completo", "text": "Hai avuto insieme tutte le carte Comuni e Non Comuni.", "how": "Possiedi tutte le carte Comuni e Non Comuni.", "icon": 1, "tier": 1},
	"set3": {"part": "ladder", "name": "Vetrina d'Oro", "text": "Hai avuto insieme tutte le carte fino alle Rare.", "how": "Possiedi tutte le carte, fino alle Rare.", "icon": 1, "tier": 2},
	"set4": {"part": "ladder", "name": "Nessun Segreto", "text": "Hai avuto insieme tutte le carte del gioco, Segrete comprese.", "how": "Possiedi tutte le carte del gioco, Segrete comprese.", "icon": 1, "tier": 4},
	"packs5": {"part": "ladder", "name": "Primo Strappo", "text": "Hai aperto {n} bustine nella Scalata.", "how": "Apri {n} bustine nella Scalata.", "goal": 5, "icon": 2, "tier": 0},
	"packs10": {"part": "ladder", "name": "Mani Veloci", "text": "Hai aperto {n} bustine nella Scalata.", "how": "Apri {n} bustine nella Scalata.", "goal": 10, "icon": 2, "tier": 1},
	"packs25": {"part": "ladder", "name": "Profumo di Carta", "text": "Hai aperto {n} bustine nella Scalata.", "how": "Apri {n} bustine nella Scalata.", "goal": 25, "icon": 2, "tier": 2},
	"packs60": {"part": "ladder", "name": "Ancora Una...", "text": "Hai aperto {n} bustine nella Scalata.", "how": "Apri {n} bustine nella Scalata.", "goal": 60, "icon": 2, "tier": 3},
	"packs100": {"part": "ladder", "name": "Re delle Bustine", "text": "Hai aperto {n} bustine nella Scalata.", "how": "Apri {n} bustine nella Scalata.", "goal": 100, "icon": 2, "tier": 4},
	"gems30": {"part": "ladder", "name": "Salvadanaio", "text": "Hai ottenuto {n} Token nella Scalata.", "how": "Ottieni {n} Token nella Scalata, anche se poi li spendi.", "goal": 30, "icon": 3, "tier": 0},
	"gems100": {"part": "ladder", "name": "Forziere Pieno", "text": "Hai ottenuto {n} Token nella Scalata.", "how": "Ottieni {n} Token nella Scalata, anche se poi li spendi.", "goal": 100, "icon": 3, "tier": 2},
	"gems1000": {"part": "ladder", "name": "Drago sul Tesoro", "text": "Hai ottenuto {n} Token nella Scalata.", "how": "Ottieni {n} Token nella Scalata, anche se poi li spendi.", "goal": 1000, "icon": 3, "tier": 4},
	"crush5": {"part": "ladder", "name": "Briciole", "text": "Hai sbriciolato {n} carte.", "how": "Sbriciola {n} carte nell'Officina.", "goal": 5, "icon": 4, "tier": 0},
	"crush10": {"part": "ladder", "name": "Pugno di Ferro", "text": "Hai sbriciolato {n} carte.", "how": "Sbriciola {n} carte nell'Officina.", "goal": 10, "icon": 4, "tier": 1},
	"crush25": {"part": "ladder", "name": "Tritacarte", "text": "Hai sbriciolato {n} carte.", "how": "Sbriciola {n} carte nell'Officina.", "goal": 25, "icon": 4, "tier": 2},
	"crush100": {"part": "ladder", "name": "Polvere di Stelle", "text": "Hai sbriciolato {n} carte.", "how": "Sbriciola {n} carte nell'Officina.", "goal": 100, "icon": 4, "tier": 4},
	"wins10": {"part": "ladder", "name": "Dieci Tacche", "text": "Hai vinto {n} partite nella Scalata.", "how": "Vinci {n} partite nella Scalata.", "goal": 10, "icon": 5, "tier": 2},
	"quick1": {"part": "ladder", "name": "Colpo di Fulmine", "text": "Hai vinto una partita della Scalata entro il turno {n}.", "how": "Vinci una partita della Scalata entro il turno {n}.", "goal": 1, "icon": 6, "tier": 3},
}
## Cosa si cambia dal pannello: nome, lunghezza massima.
const TEXTS := {"name": 32, "text": 160, "how": 160}
const MOST := 100000


## Solo le differenze dai valori qui sopra, ripulite. "tidy" e' Story.clean_text.
static func clean(t: Variant, tidy: Callable) -> Dictionary:
	var out := {}
	for k in ALL:
		var from: Variant = t.get(k) if t is Dictionary else null
		if not from is Dictionary:
			continue
		var mine := {}
		for x in TEXTS:
			var words: String = tidy.call(from.get(x), TEXTS[x], false)
			if words != "" and words != ALL[k][x]:
				mine[x] = words
		var n: Variant = from.get("goal")
		if ALL[k].has("goal") and (n is int or (n is float and is_finite(n))) and clampi(int(n), 1, MOST) != ALL[k].goal:
			mine.goal = clampi(int(n), 1, MOST)
		if not mine.is_empty():
			out[k] = mine
	return out
