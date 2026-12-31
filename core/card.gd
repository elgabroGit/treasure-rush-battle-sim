## Una copia fisica di una carta durante un duello.
extends RefCounted

const ALSO := {"03_PURPLE": "Lupo"}   # gruppi che il nome da solo non dice

var id: String
var data: Dictionary
var owner: int
var is_void: bool

# Stato in campo, azzerato quando la carta lascia il campo.
var face_up := false
var defeated := false
var fought := false
var stay := false          # sconfitta, ma resta nello slot
var exile := false         # a fine turno esce dalla partita
var discard_end := false   # scartata a fine turno anche se vince
var as_void := false       # trattata come Carta Vuoto per questo round
var bonus := 0             # bonus permanente finche' resta in campo
var fixed_value := -1      # Valore fissato all'evocazione (Roditore)
var void_value := 0        # Valore da Vuoto per questo round (Shenlong)
var copied_id := ""        # effetto copiato (Bastardo di Strada)
var copied_value := 0
var under: Array = []      # carte sotto Il Maestro


func _init(card_id: String, card_data: Dictionary, card_owner: int) -> void:
	id = card_id
	data = card_data
	owner = card_owner
	is_void = data.colore == "VOID"


func reset() -> void:
	face_up = false
	defeated = false
	fought = false
	stay = false
	exile = false
	discard_end = false
	as_void = false
	bonus = 0
	fixed_value = -1
	void_value = 0
	copied_id = ""
	copied_value = 0
	under = []


## Stessa carta, stesso stato, ma un oggetto a parte (vedi copy() in core/duel.gd).
func copy() -> RefCounted:
	var c: RefCounted = get_script().new(id, data, owner)
	for k in ["face_up", "defeated", "fought", "stay", "exile", "discard_end", "as_void", "bonus", "fixed_value", "void_value", "copied_id", "copied_value"]:
		c.set(k, get(k))
	c.under = under.map(func(u): return u.copy())
	return c


func voidlike() -> bool:
	return is_void or as_void


## La carta fa parte del gruppo "part"? Di solito basta il nome, ma Lupa Effimera conta anche come "Lupo".
func has_name(part: String) -> bool:
	return part.to_lower() in String(data.nome).to_lower() or ALSO.get(id, "") == part


func has_keyword(k: String) -> bool:
	return k in data.keywords
