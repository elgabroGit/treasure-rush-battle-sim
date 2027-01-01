## Quando cambia la musica di un duello e se le Nere la rallentano, modalita' per modalita': i valori di base.
## L'amministratore li cambia per tutti dalla linguetta "Musica" (voce "music" dei valori pubblicati, core/story.gd).
## Le canzoni e le scelte del giocatore stanno in ui/playlist.gd.
extends RefCounted

## "stai per vincere" e "stai per perdere": quando partono.
const WHEN := {"mai": "Mai", "ultimo": "All'ultimo passo", "presto": "Presto"}
## "slow": con una Nera in campo la musica rallenta e si abbassa di tono.
const MODES := {
	"libero": {"name": "Duello Libero e stanze online", "winning": "presto", "losing": "presto", "slow": true},
	"scalata": {"name": "Scalata", "winning": "ultimo", "losing": "ultimo", "slow": false},
	"storia": {"name": "Storia", "winning": "mai", "losing": "ultimo", "slow": true},
}


## "all": {"master": true} e' la Master Rule: questi valori valgono anche per chi ne ha scelti altri nelle Opzioni.
## Solo le differenze dai valori qui sopra, ripulite.
static func clean(t: Variant) -> Dictionary:
	var out := {}
	var all: Variant = t.get("all") if t is Dictionary else null
	if all is Dictionary and all.get("master") is bool and all.master:
		out.all = {"master": true}
	for mode in MODES:
		var from: Variant = t.get(mode) if t is Dictionary else null
		if not from is Dictionary:
			continue
		var mine := {}
		for what in ["winning", "losing", "slow"]:
			var v: Variant = from.get(what)
			if (v is bool if what == "slow" else v is String and WHEN.has(v)) and v != MODES[mode][what]:
				mine[what] = v
		if not mine.is_empty():
			out[mode] = mine
	return out
