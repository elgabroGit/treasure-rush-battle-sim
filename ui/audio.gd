## Suoni e musica. Gli effetti si cercano per nome in assets/audio/sfx; se mancano usa quelli sintetizzati
## in assets/audio/placeholder/sfx (tools/make_audio.py). Le canzoni sono in ui/playlist.gd.
## Varianti: clash.ogg, clash_1.ogg, clash_2.ogg... vengono scelte a caso. Elenco in docs/AUDIO.md.
extends Node

const Settings := preload("res://ui/settings.gd")
const Playlist := preload("res://ui/playlist.gd")
const WebDeck := preload("res://ui/web_deck.gd")
const EXT := ["ogg", "wav", "mp3"]

signal preview_changed

static var me: Node = null

var cache := {}
var voices: Array = []
var decks: Array = []      # due lettori, per le dissolvenze tra tracce
var live := 0
var track := ""            # momento del gioco: "menu", "battle"...
var now := ""              # canzone che si sente
var once := false          # fine partita: la canzone non si ripete
var last := {}             # ultima canzone suonata per ogni momento
var previewing := ""       # canzone in anteprima dalle Opzioni
var held: Array = ["", 0.0]   # canzone interrotta dall'anteprima e punto in cui era
var fade: Tween
var pace := 1.0             # velocita' della musica: con una Nera in campo va piu' lenta, e quindi piu' bassa di tono
var pacing: Tween
var volume := {"Musica": 0.6, "Effetti": 0.8}
var muted := {"Musica": false, "Effetti": false}   # spenti senza perdere il volume scelto


func _ready() -> void:
	me = self
	for bus in volume:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	var cfg := ConfigFile.new()
	cfg.load(Settings.file)
	for bus in volume:
		muted[bus] = cfg.get_value("muto", bus, false) == true
		_apply(bus, float(cfg.get_value("volume", bus, volume[bus])))
	for i in 14:
		var v := AudioStreamPlayer.new()
		v.bus = "Effetti"
		add_child(v)
		voices.append(v)
	for i in 2:
		var d: Node = WebDeck.new(i) if OS.has_feature("web") else AudioStreamPlayer.new()
		if d is AudioStreamPlayer:
			d.bus = "Musica"
		d.volume_db = -60.0
		d.finished.connect(_finished.bind(i))
		add_child(d)
		decks.append(d)


func _exit_tree() -> void:
	if me == self:
		me = null


func _apply(bus: String, v: float) -> void:
	volume[bus] = v
	var i := AudioServer.get_bus_index(bus)
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.0001)))
	AudioServer.set_bus_mute(i, v <= 0.001 or muted[bus])
	for d in decks:
		if d is WebDeck:
			d.refresh()


func set_volume(bus: String, v: float) -> void:
	_apply(bus, v)
	Settings.save("volume", bus, v)


func set_muted(bus: String, on: bool) -> void:
	muted[bus] = on
	_apply(bus, volume[bus])
	Settings.save("muto", bus, on)


func find(folder: String, sound: String) -> Array:
	var key := folder + "/" + sound
	if not cache.has(key):
		var out: Array = []
		for suffix in ["", "_1", "_2", "_3", "_4", "_5"]:
			for e in EXT:
				var path := "res://assets/audio/%s%s.%s" % [key, suffix, e]
				if ResourceLoader.exists(path):
					out.append(load(path))
					break
		cache[key] = out
	return cache[key]


## Suona un effetto. Se manca prova "fallback".
static func play(sound: String, fallback := "", pitch := 0.05) -> void:
	if me == null:
		return
	# Prima i file veri, anche di ripiego, poi i provvisori.
	var found: Array = []
	for folder in ["sfx", "placeholder/sfx"]:
		for n in [sound, fallback]:
			if found.is_empty() and n != "":
				found = me.find(folder, n)
	if found.is_empty():
		return
	for v in me.voices:
		if not v.playing:
			v.stream = found.pick_random()
			v.pitch_scale = randf_range(1.0 - pitch, 1.0 + pitch)
			v.play()
			return


## Passa alla musica di un momento del gioco (vedi ui/playlist.gd). Se le sue canzoni sono tutte spente c'e' silenzio.
static func music(group: String) -> void:
	if me != null and group != me.track:
		me.track = group
		me.once = false
		if me.previewing == "":
			me._next()


## Fine partita: una sola canzone, senza ripetere. Se non si puo' sentire suona l'effetto sintetizzato.
static func finale(group: String, fallback: String) -> void:
	if me == null:
		return
	me.track = group
	me.once = true
	tempo(1.0, 0.05)
	if me.previewing != "":
		return
	if me.silent() or Playlist.active(group).is_empty():
		me._start("")
		play(fallback, "", 0.0)
	else:
		me._next(0.05)


## Porta la musica a un'altra velocita', un po' alla volta. Cambia anche il tono, come un disco che rallenta.
static func tempo(to: float, time := 1.6) -> void:
	if me == null:
		return
	if me.pacing != null:
		me.pacing.kill()
	me.pacing = me.create_tween()
	me.pacing.tween_method(func(x: float):
		me.pace = x
		me._set_pace(), me.pace, to, time)


## Le anteprime si sentono sempre alla velocita' giusta.
func _set_pace() -> void:
	for d in decks:
		d.pitch_scale = pace if previewing == "" else 1.0


## Un motivo breve sopra la musica di adesso: suona una volta, poi la musica riprende.
## Restituisce false se non si puo' sentire.
static func jingle(group: String) -> bool:
	if me == null or me.silent() or me.previewing != "" or Playlist.active(group).is_empty():
		return false
	var song := Playlist.next(group, me.last.get(group, ""))
	me.last[group] = song
	me._start(song, 0.05)
	return true


func silent() -> bool:
	return muted.Musica or volume.Musica <= 0.001


func _next(time := 1.2) -> void:
	var song := Playlist.next(track, last.get(track, "")) if track != "" else ""
	if song != "":
		last[track] = song
	_start(song, time)


func _finished(deck: int) -> void:
	if deck != live:
		return
	if previewing != "":
		preview("")
	elif not once:
		_next()


## Accende o spegne una canzone. Se e' quella che si sente si passa subito a un'altra.
func set_song(song: String, on: bool) -> void:
	Playlist.set_on(song, on)
	if previewing != "" or once or track == "":
		return
	if song == now and not on or now == "" and on and song in Playlist.active(track):
		_next()


## Fa sentire una canzone; con "" si torna alla musica di prima, dal punto in cui era.
func preview(song: String) -> void:
	if song == previewing:
		return
	if previewing == "":
		held = [now, decks[live].get_playback_position()]
	previewing = song
	if song != "":
		_start(song, 0.3)
	elif held[0] != "" and held[0] in Playlist.active(track) and not once:
		_start(held[0], 0.8, held[1])
	elif once:
		_start("")
	else:
		_next()
	preview_changed.emit()


## Dissolvenza verso una canzone ("" = silenzio).
func _start(song: String, time := 1.2, from := 0.0) -> void:
	if fade != null:
		fade.kill()
	now = song
	var old: Node = decks[live]
	live = 1 - live
	var new: Node = decks[live]
	new.stop()
	fade = create_tween().set_parallel()
	if song != "":
		if new is WebDeck:
			new.song = song
		else:
			new.stream = Playlist.stream(song)
		new.volume_db = -30.0
		_set_pace()
		new.play(from)
		fade.tween_property(new, "volume_db", _gain(), time)
	fade.tween_property(old, "volume_db", -50.0, minf(time + 0.2, 1.4))
	fade.chain().tween_callback(old.stop)


func _gain() -> float:
	return Playlist.info(now)[2]


## Abbassa la musica per qualche secondo, per lasciare spazio a un effetto enorme.
static func duck(time: float) -> void:
	if me == null or me.now == "" or (me.fade != null and me.fade.is_running()):
		return
	var deck: Node = me.decks[me.live]
	me.fade = me.create_tween()
	me.fade.tween_property(deck, "volume_db", me._gain() - 16.0, 0.3)
	me.fade.tween_interval(time)
	me.fade.tween_property(deck, "volume_db", me._gain(), 1.5)
