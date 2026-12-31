## Lettore di musica per il browser: le canzoni non stanno nel pacchetto del gioco, le scarica e le suona
## il browser mentre servono. Si usa come un AudioStreamPlayer; gli elementi audio nascono in web/index.html.
extends Node

signal finished

var song := ""
var volume_db := -60.0:
	set(v):
		volume_db = v
		refresh()
var pitch_scale := 1.0:
	set(v):
		pitch_scale = v
		el.preservesPitch = false
		el.playbackRate = v
var playing: bool:
	get: return el != null and not el.paused
var el: JavaScriptObject
var _ended: JavaScriptObject   # va tenuto da parte, altrimenti il browser non puo' piu' chiamarlo


func _init(number: int) -> void:
	el = JavaScriptBridge.get_interface("trDeck%d" % number)
	_ended = JavaScriptBridge.create_callback(func(_args):
		if song != "":
			finished.emit())
	el.addEventListener("ended", _ended)


## Applica anche volume e muto del canale Musica.
func refresh() -> void:
	var bus := AudioServer.get_bus_index("Musica")
	el.muted = AudioServer.is_bus_mute(bus)
	el.volume = clampf(db_to_linear(volume_db + AudioServer.get_bus_volume_db(bus)), 0.0, 1.0)


func play(from := 0.0) -> void:
	el.src = "canzoni/%s.mp3" % song
	el.currentTime = from
	el.defaultPlaybackRate = pitch_scale   # cambiando canzone il browser torna a questa velocita'
	el.playbackRate = pitch_scale
	el.play()


func stop() -> void:
	el.pause()


func get_playback_position() -> float:
	return float(el.currentTime)
