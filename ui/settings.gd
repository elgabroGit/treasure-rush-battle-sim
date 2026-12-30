## Impostazioni di questo dispositivo: volumi ed effetti grafici, in user://impostazioni.cfg.
## Gli effetti si cambiano dalle Opzioni e valgono subito, anche a duello in corso.
extends RefCounted

static var file := "user://impostazioni.cfg"   # i test usano un altro file

## Chiave -> [nome, spiegazione]
const EFFECTS := {
	"sfondo": ["Sfondo animato", "Nebulosa, stelle e griglia del tavolo"],
	"riflessi": ["Riflessi sulle carte", "Luce che scorre su carte e dorsi"],
	"particelle": ["Particelle ed esplosioni", "Scintille, braci, supernova"],
	"scosse": ["Scosse e onde d'urto", "Tremolio e deformazione dello schermo"],
}
## Shader con una versione leggera (<nome>_lite) e l'effetto da cui dipendono.
const LITE := {"nebula": "sfondo", "table": "sfondo", "card": "riflessi", "card_back": "riflessi"}

## "Clicca e conferma": una mossa vale solo dopo averla confermata, fino ad allora si puo' annullare.
static var confirm := true

## Velocita' delle animazioni nei duelli: 1, 2 o 4. Si cambia durante il duello e resta per i prossimi.
static var speed := 1.0

static var _on := {}
static var _shaders := {}      # nome -> [shader condiviso, codice pieno, codice leggero]


static func on(effect: String) -> bool:
	return _on.get(effect, true)


static func load_all() -> void:
	var cfg := ConfigFile.new()
	cfg.load(file)
	for e in EFFECTS:
		_on[e] = cfg.get_value("grafica", e, true) != false
	confirm = cfg.get_value("gioco", "conferma", true) != false
	var pace: Variant = cfg.get_value("gioco", "velocita", 1.0)
	speed = float(pace) if pace in [1.0, 2.0, 4.0] else 1.0
	_apply()


static func set_speed(value: float) -> void:
	speed = value
	save("gioco", "velocita", value)


static func set_confirm(value: bool) -> void:
	confirm = value
	save("gioco", "conferma", value)


static func set_effect(effect: String, value: bool) -> void:
	_on[effect] = value
	save("grafica", effect, value)
	_apply()


static func save(section: String, key: String, value: Variant) -> void:
	var cfg := ConfigFile.new()
	cfg.load(file)  # per non perdere le altre voci
	cfg.set_value(section, key, value)
	cfg.save(file)


## Ogni shader e' una risorsa sola, condivisa da tutti i nodi che la usano: cambiandone il codice
## cambiano tutti insieme, anche quelli gia' sullo schermo, e i loro parametri restano.
static func _apply() -> void:
	for n in LITE:
		if not _shaders.has(n):
			var s: Shader = load("res://shaders/%s.gdshader" % n)
			_shaders[n] = [s, s.code, load("res://shaders/%s_lite.gdshader" % n).code]
		var code: String = _shaders[n][1 if on(LITE[n]) else 2]
		if _shaders[n][0].code != code:
			_shaders[n][0].code = code
	Engine.get_main_loop().set_group("sfondo", "visible", on("sfondo"))
