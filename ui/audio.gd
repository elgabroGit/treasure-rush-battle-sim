## Suoni e musica. Cerca i file per nome in assets/audio; se mancano usa quelli provvisori
## in assets/audio/placeholder (generati da tools/make_audio.py).
## Varianti: clash.ogg, clash_1.ogg, clash_2.ogg... vengono scelte a caso. Elenco in docs/AUDIO.md.
extends Node

const SETTINGS := "user://impostazioni.cfg"
const EXT := ["ogg", "wav", "mp3"]
## Nomi dei file del giocatore in assets/audio/music (con _1 ... _5 per averne diversi).
const TRACKS := {"music_menu": "MainMenu", "music_duel": "Battle", "music_deck": "Deck_selection"}
## Correzione di volume in dB, per portare i brani tutti a circa -17 LUFS.
const GAIN := {"Battle_1": -5.6, "Battle_2": -1.5, "Battle_3": -1.5, "MainMenu": -3.9, "Deck_selection": -2.7}

static var me: Node = null

var cache := {}
var voices: Array = []
var decks: Array = []      # due lettori, per le dissolvenze tra tracce
var live := 0
var track := ""
var last := {}             # ultimo brano suonato per ogni traccia
var fade: Tween
var volume := {"Musica": 0.6, "Effetti": 0.8}


func _ready() -> void:
	me = self
	for bus in volume:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS)
	for bus in volume:
		_apply(bus, float(cfg.get_value("volume", bus, volume[bus])))
	for i in 14:
		var v := AudioStreamPlayer.new()
		v.bus = "Effetti"
		add_child(v)
		voices.append(v)
	for i in 2:
		var d := AudioStreamPlayer.new()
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
	AudioServer.set_bus_mute(i, v <= 0.001)


func set_volume(bus: String, v: float) -> void:
	_apply(bus, v)
	var cfg := ConfigFile.new()
	for b in volume:
		cfg.set_value("volume", b, volume[b])
	cfg.save(SETTINGS)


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


## Passa a una traccia in dissolvenza. Se il file manca, continua quella attuale.
static func music(sound: String) -> void:
	if me != null:
		me._music(sound)


static func stop_music() -> void:
	if me != null and me.track != "":
		me.track = ""
		me._crossfade(null)


## File di una traccia: prima quelli del giocatore, poi i provvisori.
func _tracks(sound: String) -> Array:
	for path in [["music", TRACKS.get(sound, sound)], ["music", sound], ["placeholder/music", sound]]:
		var found := find(path[0], path[1])
		if not found.is_empty():
			return found
	return []


func _music(sound: String) -> void:
	if sound == track or _tracks(sound).is_empty():
		return
	track = sound
	_crossfade(_next())


## Una traccia a caso tra quelle disponibili, mai due volte di fila la stessa.
func _next() -> AudioStream:
	var found := _tracks(track)
	var fresh := found.filter(func(x): return x != last.get(track))
	var pick: AudioStream = (fresh if not fresh.is_empty() else found).pick_random()
	last[track] = pick
	_loop(pick, found.size() == 1)  # con piu' tracce, a fine brano si passa a un'altra
	return pick


func _finished(deck: int) -> void:
	if deck == live and track != "":
		_crossfade(_next())


static func _loop(stream: AudioStream, on: bool) -> void:
	if stream is AudioStreamWAV:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD if on else AudioStreamWAV.LOOP_DISABLED
		stream.loop_begin = 0
		stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
	elif "loop" in stream:
		stream.loop = on


func _gain(stream: AudioStream) -> float:
	return GAIN.get(stream.resource_path.get_file().get_basename(), 0.0) if stream != null else 0.0


func _crossfade(stream: AudioStream) -> void:
	if fade != null:
		fade.kill()
	var old: AudioStreamPlayer = decks[live]
	live = 1 - live
	var new: AudioStreamPlayer = decks[live]
	new.stop()
	fade = create_tween().set_parallel()
	if stream != null:
		new.stream = stream
		new.volume_db = -30.0
		new.play()
		fade.tween_property(new, "volume_db", _gain(stream), 1.2)
	fade.tween_property(old, "volume_db", -50.0, 1.4)
	fade.chain().tween_callback(old.stop)


## Abbassa la musica per qualche secondo, per lasciare spazio a un effetto enorme.
static func duck(time: float) -> void:
	if me == null or me.track == "" or (me.fade != null and me.fade.is_running()):
		return
	var deck: AudioStreamPlayer = me.decks[me.live]
	me.fade = me.create_tween()
	me.fade.tween_property(deck, "volume_db", me._gain(deck.stream) - 16.0, 0.3)
	me.fade.tween_interval(time)
	me.fade.tween_property(deck, "volume_db", me._gain(deck.stream), 1.5)
