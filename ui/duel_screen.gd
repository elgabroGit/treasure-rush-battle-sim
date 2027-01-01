## Il tavolo. Fa da "watcher" del duello e da agente per il giocatore umano (lato 0, in basso).
extends Control

signal quit_to_menu
signal rematch
signal answered(what)
signal view_changed(three)
signal ended(winner)       # appena la partita finisce, prima di "Vittoria" o "Sconfitta"

const WHERE := ["a sinistra", "al centro", "a destra"]
const Duel := preload("res://core/duel.gd")
const AI := preload("res://core/ai_agent.gd")
const Awards := preload("res://ui/awards.gd")
const PlayerCard := preload("res://ui/player_card.gd")
const Thinker := preload("res://core/thinker.gd")
const Effects := preload("res://core/effects.gd")
const Replay := preload("res://core/replay_agent.gd")
const CardView := preload("res://ui/card_view.gd")
const Style := preload("res://ui/style.gd")
const Fx := preload("res://ui/fx.gd")
const Flow := preload("res://ui/flow.gd")
const Audio := preload("res://ui/audio.gd")
const Playlist := preload("res://ui/playlist.gd")
const TokenBar := preload("res://ui/token_bar.gd")
const P := preload("res://net/protocol.gd")
const Inspector := preload("res://ui/inspector.gd")
const DiscardView := preload("res://ui/discard_view.gd")
const Table3D := preload("res://ui/table3d.gd")
const DebugPanel := preload("res://ui/debug_panel.gd")
const Checker := preload("res://core/checker.gd")
const Options := preload("res://ui/options.gd")
const Settings := preload("res://ui/settings.gd")
const Chat := preload("res://ui/chat.gd")
const GOLD := Style.GOLD
const MID := 960.0
# Sul telefono le carte sono piu' grandi: registro, chat e comandi stanno in pannelli che si aprono.
static var CARD_W := Style.px(190, 250)
static var SLOT_SCALE := Style.px(0.92, 0.824)
static var SLOT_GAP := Style.px(228, 246)
static var HAND_Y := Style.px(908, 893)
const PENDING_Z := 20
## Dove stanno le cose: vista normale e vista 3D (li' sono coordinate "tavolo", vedi ui/table3d.gd).
## Le coppie sono: tu, avversario. "bar" (i Token) si misura dalla fila. "foe_hand" e' sempre sullo schermo.
const FLAT := {"row": [548.0, 180.0], "track": 364.0, "deck": [Vector2(455, 548), Vector2(455, 180)],
	"pile": [Vector2(1465, 548), Vector2(1465, 180)], "bar": Vector2(396, 98), "foe_hand": Vector2(1425, 72), "table": Rect2(372, 8, 1176, 712)}
const DEEP := {"row": [752.0, 328.0], "track": 540.0, "deck": [Vector2(455, 752), Vector2(455, 328)],
	"pile": [Vector2(1465, 752), Vector2(1465, 328)], "bar": Vector2(446, 142), "foe_hand": Vector2(960, 50), "table": Rect2(372, 140, 1176, 800)}

const FLAT_TOUCH := {"row": [545.0, 155.0], "track": 350.0, "deck": [Vector2(300, 545), Vector2(300, 155)],
	"pile": [Vector2(1470, 545), Vector2(1470, 155)], "bar": Vector2(244, 110), "foe_hand": Vector2(1520, 32), "table": Rect2(230, 0, 1360, 706)}
const DEEP_TOUCH := {"row": [752.0, 328.0], "track": 540.0, "deck": [Vector2(400, 752), Vector2(400, 328)],
	"pile": [Vector2(1520, 752), Vector2(1520, 328)], "bar": Vector2(346, 108), "foe_hand": Vector2(960, 36), "table": Rect2(320, 140, 1280, 830)}

var decks: Array
var rules: Dictionary
var brain := Thinker.NORMAL       # bravura dell'IA (vedi LEVELS in core/thinker.gd)
var declared := false             # il livello dell'IA si legge sul tavolo. Nella Storia no
var foe_moves: Array = []         # Storia: mosse gia' fatte dall'IA che ragiona, per non ripensarle quando si riprende
var thinker: Thinker = null
var badge: Control = null         # livello dell'IA, o immagine e premi dell'avversario online
var peeks := 0                    # quante volte il Cheater ha guardato le carte
var duel: Duel

# Partita online: "duel" e' una copia allineata al server, gia' vista dal nostro lato.
var net: Node = null
var info := {}             # messaggio "start" del server
var mirror: P.Mirror
var my_badge: Control = null      # immagine, premi e rank propri, online
var foe_name := "Avversario"
var flip := false          # sul server siamo il giocatore 1: sinistra e destra invertite
var clock := -1.0          # secondi rimasti per la mossa, -1 fermo
var late := false
var lates := 0             # mosse scadute di fila: alla terza il server chiude la partita
var turn_left := -1.0      # online: secondi rimasti per il turno intero, -1 senza limite
var turn_whole := 0.0      # quanti erano all'inizio
var turn_seen := -1        # a quale turno si riferiscono
var warned := 0            # avvisi gia' dati in questo turno
var net_line := Style.label("", 20, Color("ff9f6b"))
var foe_clock := -1.0      # lo stesso per l'avversario: glielo dice il server
var foe_left := -1.0
var tick := 0              # online: millisecondi dell'ultimo fotogramma
var clocks: Array = []     # le scritte sul tavolo, sotto i due ritratti: io, avversario

var sky: ColorRect
var evil := 0.0                # quanto le Nere in campo incupiscono lo sfondo
var evil_tween: Tween
var motes: CPUParticles2D        # pulviscolo dorato quando stai vincendo
var stage := Control.new()         # tutto cio' che trema
var cards := Control.new()
var piles := Control.new()
var heaps: Array = []        # aree cliccabili sopra gli scarti: fisse, mentre i mazzetti si rifanno a ogni mossa
var heap_view: DiscardView   # l'elenco degli scarti, se aperto
var fx := Fx.new()
var flow := Flow.new()             # frecce del verso degli scontri
var track: ColorRect
var slot_views := [[], []]
var token_bars := []
var modal := PanelContainer.new()
var modal_y := 730.0      # dove sta la finestra delle scelte, se ci entra
var prompt := Style.label("", 22, GOLD)
var step_label := Style.label("", 20, Style.PINK)
var turn_label := Style.label("", int(Style.px(22, 30)), GOLD)   # sul tavolo, sopra VINCI TU
var pass_btn := Button.new()
var speed_btn := Button.new()
var log_box := RichTextLabel.new()
var zoom := CardView.new(330)
var zoom_text := Label.new()
var views := {}
var dragged = null         # carta che si sta trascinando
var selected = null
var placing := false
var pick := -1             # "Clicca e conferma": slot scelto ma non ancora confermato
var passing := false       # ha premuto "Fine posizionamento" e deve confermare
var confirm_btn := Button.new()
var undo_btn := Button.new()
# Pannelli del telefono: scorrono dentro e fuori
var log_btn := Button.new()
var menu_btn := Button.new()
var menu_box := VBoxContainer.new()
var chat: Chat = null
var chat_btn := Button.new()
var unread := 0
var open_panels := {}      # pannello -> aperto?
var arranging := -1        # lato che si sta riordinando (Delfino), -1 nessuno
var arrange_pick := -1     # slot scelto per lo scambio
var arrange_orders: Array = []
var swap_pairs: Array = []  # scambi possibili da scegliere sul tavolo (Formicidae, Fisk, Canguro), vuoto = nessuna scelta in corso
var swap_first = null       # prima carta scelta
var spots: Array = []       # slot tra cui scegliere sul tavolo (Guardiano, Contabile, Master K, Serpente): [lato, slot] per ogni opzione
var spot := -1              # quello illuminato, indice in spots
var modal_acts: Array = []  # cosa fa ogni opzione della finestra aperta: serve a sceglierla anche dal tavolo
var swap_done := -1         # scambio mostrato in anteprima, indice in swap_pairs
var hide_foe_tokens := false
var speed := 1.0
var resume := 0.0          # durante un attacco forte, che va sempre a x1: la velocita' a cui tornare
var shown_marker := 0.0

# Vista 3D
var three := false
var lay: Dictionary = FLAT
var deep: Table3D = null
var hand := Control.new()          # la tua mano, che in 3D resta piatta davanti al tavolo
var fan := Control.new()           # la mano avversaria
var table: ColorRect
var ends: Array = []               # scritte ai lati del tracciato
var view_btn := Button.new()

# Modalita' debug, solo contro l'IA
var debug := false
var guide = null                   # partita guidata: ui/tutorial.gd
var story := false                 # sfida della Storia: "Pausa" al posto di "Abbandona", e a fine partita solo "Continua"
var dark := false                  # Storia Segreta: sfondo e musica piu' cupi
var moves: Array = []              # Storia: risposte gia' date, per riprendere un duello lasciato a meta'
var theme_song := "battle"         # musica normale di questo duello (vedi ui/playlist.gd)
var slips := 0.0                   # Storia: quanto si distrae l'avversario
signal moved                       # Storia: c'e' una risposta nuova da salvare
var seed_number := -1              # numero della partita: uguale numero, uguali mazzi mescolati
var panel: DebugPanel = null
var peek := false                  # carte avversarie visibili
var want := {}                     # totali attesi di carte e Token (vedi core/checker.gd)
var problems := {}
var tested := 0
var mood := "battle"             # momento musicale del duello (vedi ui/playlist.gd)


func _ready() -> void:
	add_to_group("duello")
	_static_ui()
	if info.has("ladder"):   # la musica del proprio rank, come lo sfondo
		theme_song = "ranked_" + P.DIVISIONS[P.rank_index(_my_points()) / 3].to_lower()
	theme_song = Playlist.or_else(theme_song, "battle")
	mood = theme_song
	Audio.music(theme_song)
	if net != null:
		_start_online()
		return
	if seed_number < 0:
		seed_number = randi() % 1000000
	duel = Duel.new(decks[0], decks[1], rules, seed_number)
	var foe := Thinker.make(brain)
	foe.slips = slips
	if foe is Thinker:
		thinker = foe
		foe.breath = _breathe
		if declared:
			foe.peeked = _peeked
	if declared:
		_badge()
	if story:
		track.material.set_shader_parameter("goal", float(duel.rules.goal))
		_run_story(foe)
		return
	foe.delay = func(): await _wait(0.45)
	duel.agents = [self, foe]
	duel.watcher = self
	track.material.set_shader_parameter("goal", float(duel.rules.goal))
	if debug:
		want = Checker.totals(duel)
		_log("[color=#b79bff]Debug: partita n. %d[/color]" % seed_number)
		panel = DebugPanel.new()
		panel.setup(self)
		add_child(panel)
	_refresh()
	if guide != null:
		guide.begin(self)
	duel.run()


## Il duello della Storia si salva a ogni risposta. Riprendendolo, le mosse gia' fatte si ripetono in un attimo
## senza grafica, poi il motore torna ad avvisare lo schermo.
func _run_story(foe: AI) -> void:
	var me := Replay.new(self, moves)
	me.noted = func(): moved.emit()
	me.live = func():
		duel.watcher = self
		foe.delay = func(): await _wait(0.45)
		shown_marker = duel.marker / float(duel.rules.goal)
		track.material.set_shader_parameter("pos", shown_marker)
		_set_mood(shown_marker)
		if duel.turn > 0:
			var step := duel.step_value()
			step_label.text = "" if step == 1 else "PASSO x%d" % step
			_pick_mood(mood)
			Audio.music(mood)
			_log("[b]— Duello ripreso dal turno %d —[/b]" % duel.turn)
		_refresh()
	var other: Object = foe
	if foe is Thinker:
		other = Replay.new(foe, foe_moves)
		other.noted = func(): moved.emit()
	duel.agents = [me, other]
	if moves.is_empty():
		me.start()
	await duel.run()
	if not me.playing and not duel.aborted:   # le mosse salvate arrivavano gia' alla fine
		me.live.call()
		_finish(duel.winner)


## L'IA che ragiona si ferma spesso, cosi' lo schermo continua a muoversi. Con i duelli veloci pensa meno.
func _breathe() -> void:
	thinker.budget = int(1100.0 / sqrt(speed))
	await get_tree().process_frame


## Contro l'IA si legge sempre che livello ha. Il Cheater lo ammette.
func _badge() -> void:
	var level := Style.label("IA " + Thinker.LEVELS[brain], int(Style.px(20, 28)), Style.PINK if brain >= 2 else Color("9aa4c8"))
	level.size = Vector2(220, Style.px(28, 38))
	level.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge = level
	stage.add_child(badge)
	_put_badge()
	if brain >= 2:
		foe_name = Thinker.LEVELS[brain]
		_log("[color=#ff5fa8]%s[/color]" % ("IA Cheater: vede la tua mano e le tue carte coperte. L'ordine dei mazzi no." if brain == 3 else "IA Spietata: prova ogni mossa in anticipo, ma non vede le tue carte."))


## Sul tavolo, sotto VINCE LUI: dall'altra parte del numero del turno.
func _put_badge() -> void:
	badge.position = Vector2(MID - 600.0, lay.track + (Style.px(12, 10) if net != null else Style.px(14, 20)))
	if my_badge != null:   # dall'altra parte, sotto "VINCI TU"
		my_badge.position = Vector2(MID + 380.0, badge.position.y)


## Online, sotto i ritratti c'e' il tempo di chi sta scegliendo: il passo sale sopra il numero del turno.
func _put_clocks() -> void:
	var y: float = lay.track + Style.px(14, 16)
	if badge != null:
		for b in [badge, my_badge]:   # la misura vera: quella sullo schermo si aggiorna un attimo dopo
			if b != null:
				y = maxf(y, b.position.y + maxf(b.size.y, b.get_combined_minimum_size().y))
	if not three:   # qui sotto c'e' subito il mazzo: la scritta non deve finirci dietro
		y = minf(y, lay.track + Style.px(70, 67))
	clocks[0].position = Vector2(MID + 380.0, y)
	clocks[1].position = Vector2(MID - 600.0, y)
	step_label.position.y = turn_label.position.y - 26.0


func _profile(look: Dictionary, who: String, points: int, bot := false) -> Control:
	var row := Awards.face(look, who, Style.px(52, 56), points < 0)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.size = Vector2(220, Style.px(52, 56))
	if points >= 0:
		row.add_child(Awards.rank(points, Style.px(62, 66)))
	if bot:
		row.add_child(Awards.bot(int(Style.px(15, 20))))
	stage.add_child(row)
	PlayerCard.link(row, self, look, who, points, bot)
	return row


const PEEKS := ["sbircia la tua mano.", "guarda sotto le tue carte coperte.", "ha già letto quello che hai in mano.", "fa finta di niente. Ma ha visto tutto."]

## Il Cheater guarda a ogni mossa: lo dice una volta a turno.
func _peeked() -> void:
	if peeks == duel.turn:
		return
	peeks = duel.turn
	_log("[color=#ff5fa8]%s %s[/color]" % [foe_name, PEEKS[(peeks - 1) % PEEKS.size()]])
	badge.create_tween().tween_property(badge, "modulate", Color.WHITE, 0.9).from(Color(2.2, 1.8, 2.2))


## Dalle Opzioni e' cambiato quando parte la musica di tensione: vale subito.
func retune() -> void:
	if duel != null and duel.turn > 0 and duel.winner == -2 and Audio.me != null and not Audio.me.once:
		_pick_mood(mood)
		Audio.music(mood)


func _exit_tree() -> void:
	if slowed:
		Audio.tempo(1.0, 0.3)


func _pick_mood(now: String) -> void:
	var goal := int(duel.rules.goal)
	if story:
		mood = Playlist.story_group(duel.marker, goal, now, theme_song)
	else:
		mood = Playlist.duel_group(duel.marker, goal, now, theme_song, "ranked_" if info.has("ladder") else "")


## Scalata: i propri punti (il server vecchio non li mandava).
func _my_points() -> int:
	return int(info.ladder.get("mine", info.ladder.points))


func _start_online() -> void:
	foe_name = info.foe
	flip = info.flip
	rules = info.rules
	duel = Duel.new([], [], rules)
	mirror = P.Mirror.new(duel)
	mirror.apply(info.snap)
	track.material.set_shader_parameter("goal", float(rules.goal))
	net.line.connect(func(t): net_line.text = t)
	net.got.connect(_net_wake)
	net.timed.connect(_on_time)
	_log("Avversario: [b]%s[/b]" % foe_name)
	var pace: String = rules.get("pace", "normale")
	if pace != "normale" and P.PACES.has(pace):   # chi e' entrato col codice non lo sa ancora
		var limit: int = P.PACES[pace][1]
		_log("Tempo per ogni turno: [b]%s[/b]" % ("senza limiti" if limit < 0 else spell(limit)))
		var note := create_tween()   # dopo la scritta del primo turno
		note.tween_interval(2.2)
		note.tween_callback(func(): _warn("Partita senza limiti di tempo." if limit < 0 else "Hai %s per ogni turno.\nSe finiscono, perdi." % spell(limit)))
	var look := P.clean_look(info.get("look"))
	if not look.is_empty():
		var climb: Dictionary = info.get("ladder", {})
		badge = _profile(look, foe_name, int(climb.get("points", -1)), climb.get("bot", false))
		var mine := P.clean_look(info.get("mine"))
		if not mine.is_empty():
			my_badge = _profile(mine, str(info.get("me", "")), int(climb.get("mine", -1)))
		_put_badge()
	_put_clocks()
	if info.has("ladder"):
		_log("Scalata: %s è [b]%s[/b]. Token: tu %d, %s %d." % [foe_name, P.rank_name(info.ladder.points), info.ladder.tokens[0], foe_name, info.ladder.tokens[1]])
		if not info.ladder.bans.is_empty():
			_log("Bannate: [b]%s[/b]" % ", ".join(info.ladder.bans.map(func(id): return P.DB.cards()[id].nome)))
	_refresh()
	if not (info.has("ladder") and info.ladder.bot):   # un bot non risponde
		chat = Chat.new()
		add_child(chat)
		chat.arrived.connect(_on_chat)
		chat.closing.connect(_toggle_chat)
		chat.setup(net, foe_name, info.get("chat", false))
	fit()
	_net_loop()


## Se la partita viene chiusa mentre si sta scegliendo, la domanda non serve piu'.
func _net_wake() -> void:
	if not net.gone.is_empty() and clock >= 0.0:
		clock = -1.0
		answered.emit(null)


func _net_loop() -> void:
	while true:
		if not net.gone.is_empty():
			await _net_gone()
			return
		if net.queue.is_empty():
			if duel.winner == -2:
				prompt.text = "Tocca a %s..." % foe_name
			await net.got
			continue
		prompt.text = ""
		var m: Dictionary = net.queue.pop_front()
		if m.t == "clock":
			var old: float = (Time.get_ticks_msec() - m.at) / 1000.0 if m.get("sure", false) else 0.0   # e' rimasto in coda durante le animazioni
			_foe_time(maxf(m.secs - old, 0.0) if m.secs >= 0.0 else -1.0, maxf(m.left - old, 0.0) if m.left >= 0.0 else -1.0)
			continue
		mirror.apply(m.snap)
		if m.t == "ev":
			await on_event(m.type, mirror.event(m.e))
			continue
		_foe_time(-1.0, -1.0)
		clock = float(net.secs)
		late = false
		_turn_time(m.get("left", -1.0))
		net.seen(m.n)
		var what: Variant = null
		match m.kind:
			"voids":
				what = await choose_voids(duel, 0, m.info.max, m.info.need)
			"play":
				var play: Variant = await choose_play(duel, 0)
				if play != null:
					what = {"card": mirror.known.find_key(play.card), "slot": play.slot}
			"choose":
				what = await choose(duel, 0, mirror.request(m.info))
			"arrange":
				what = await arrange(duel, 0, mirror.request(m.info))
		clock = -1.0
		clocks[0].text = ""
		if net.gone.is_empty():
			net.answer(m.n, what, late, turn_left == 0.0)
			lates = lates + 1 if late else 0
			if lates in [1, 2] and turn_left != 0.0:
				_warn("Tempo scaduto per questa mossa.\n%s perdi la partita a tavolino." % ("Alla terza di fila" if lates == 1 else "Se scade anche la prossima"))


## Il server dice quanto resta davvero: vale se e' meno di quello che si vede.
func _on_time(m: Dictionary) -> void:
	if clock >= 0.0 and m.n == net.thinking:
		clock = minf(clock, m.secs)
		if turn_left >= 0.0 and m.left >= 0.0:
			turn_left = minf(turn_left, m.left)


## Tempo che resta all'avversario, per la mossa e per il turno. -1: non sta scegliendo.
func _foe_time(secs: float, left: float) -> void:
	foe_clock = secs
	foe_left = left
	if secs < 0.0:
		clocks[1].text = ""


## Il tempo del turno, oppure i secondi quando sta per scadere la mossa o il turno.
func _show_time(l: Label, move: float, turn: float) -> void:
	var left := minf(move, turn) if turn >= 0.0 else move
	l.text = "%d s" % ceili(maxf(left, 0.0)) if left < 30.0 else ("" if turn < 0.0 else "%d:%02d" % [ceili(turn) / 60, ceili(turn) % 60])
	l.add_theme_color_override("font_color", Color("ff7b6b") if left <= 10.0 else GOLD)


## Il tempo del turno intero, mandato dal server a ogni domanda. Conta quello che si vede qui: le animazioni non lo consumano.
func _turn_time(left: float) -> void:
	if left < 0.0 or turn_seen != duel.turn:
		turn_left = left
		turn_whole = left
		turn_seen = duel.turn
		warned = 0
	else:
		turn_left = minf(turn_left, left)


## Avvisa a meta' e a un quarto del tempo del turno.
func _turn_tick(dt: float) -> void:
	turn_left = maxf(turn_left - dt, 0.0)
	var now := 2 if turn_left <= turn_whole * 0.25 else (1 if turn_left <= turn_whole * 0.5 else 0)
	if turn_whole < 60.0:   # partita lampo: l'avviso coprirebbe il tavolo, basta l'orologio che diventa rosso
		now = 0
	if now > warned and turn_left > 0.0:
		warned = now
		_warn("Ti restano %s per finire il turno.\nPoi perdi la partita a tavolino." % spell(ceili(turn_left)), now == 2)
	if turn_left == 0.0:
		clock = 0.0


static func spell(s: int) -> String:
	var out: Array = []
	if s >= 60:
		out.append("1 minuto" if s < 120 else "%d minuti" % (s / 60))
	if s % 60 > 0:
		out.append("1 secondo" if s % 60 == 1 else "%d secondi" % (s % 60))
	return " e ".join(out)


## Un avviso in mezzo al tavolo che svanisce da solo e non ferma i clic.
func _warn(text: String, hard := false) -> void:
	for old in get_tree().get_nodes_in_group("avviso"):
		old.queue_free()
	var c := Color("ff7b6b") if hard else GOLD
	var box := PanelContainer.new()
	box.add_to_group("avviso")
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.z_index = 95
	box.add_theme_stylebox_override("panel", Style.box(Color(0.04, 0.045, 0.13, 0.96), c, 3, 14, 26))
	var l := Style.label(text, int(Style.px(32, 42)), c)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(l)
	add_child(box)
	box.size = box.get_combined_minimum_size()
	box.position = (Style.SIZE - box.size) / 2.0 - Vector2(0, 120)
	box.pivot_offset = box.size / 2.0
	Audio.play("ui_click")
	var t := box.create_tween()
	t.tween_property(box, "scale", Vector2.ONE, 0.25).from(Vector2.ONE * 0.8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(box, "modulate:a", 1.0, 0.2).from(0.0)
	t.tween_interval(4.5)
	t.tween_property(box, "modulate:a", 0.0, 0.8)
	t.tween_callback(box.queue_free)


func _process(dt: float) -> void:
	motes.visible = Settings.on("particelle")   # si puo' spegnere a duello in corso
	if net != null:
		# Tempo vero, non quello dei fotogrammi: cambiando scheda il browser ferma il gioco, e anche l'orologio resterebbe fermo.
		var now := Time.get_ticks_msec()
		if tick > 0:
			dt = (now - tick) / 1000.0
		tick = now
		if dt > 2.0:
			net.ask_time()
	if foe_clock >= 0.0:
		foe_clock = maxf(foe_clock - dt, 0.0)
		foe_left = maxf(foe_left - dt, 0.0) if foe_left >= 0.0 else -1.0
		_show_time(clocks[1], foe_clock, foe_left)
	if clock < 0.0:
		return
	clock -= dt
	if turn_left >= 0.0:
		_turn_tick(dt)
	_show_time(clocks[0], clock, turn_left)
	if clock < 0.0:
		late = true
		clocks[0].text = ""
		answered.emit(null)


func _net_gone() -> void:
	prompt.text = ""
	net_line.text = ""
	_foe_time(-1.0, -1.0)
	if duel.winner == -2:  # partita interrotta
		_log(net.gone.text)
		await _finish(0 if net.gone.win else 1, net.gone.text)
	else:
		await _modal(net.gone.text, [{"label": "Menu"}])
		quit_to_menu.emit()


func _static_ui() -> void:
	sky = Style.bleed(Style.shader_rect("nebula", Style.full()))
	sky.material.set_shader_parameter("dark", 1.0 if dark else 0.0)
	if info.has("ladder"):   # il colore del proprio rank
		Awards.sky(sky.material, _my_points())
	add_child(sky)
	motes = Fx.motes(GOLD)
	sky.add_child(motes)
	stage.size = Vector2(1920, 1080)
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(stage)
	stage.theme = Style.theme()  # nella vista 3D il tema della finestra non arriva fin qui
	table = Style.shader_rect("table", FLAT.table)
	stage.add_child(table)
	track = Style.shader_rect("track", Rect2(0, 0, 900, 100))
	stage.add_child(track)
	for side in [[-1, "VINCE LUI", Style.PINK], [1, "VINCI TU", Style.CYAN]]:
		var l := Style.label(side[1], 17, side[2])
		l.size = Vector2(120, 24)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.position.x = MID + side[0] * 490.0 - 60.0
		ends.append(l)
		stage.add_child(l)
	step_label.size = Vector2(130, 26)
	step_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stage.add_child(step_label)
	turn_label.size = Vector2(170, Style.px(30, 40))
	turn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stage.add_child(turn_label)
	for i in 2:
		var l := Style.label("", int(Style.px(28, 34)), GOLD)
		l.size = Vector2(220, Style.px(34, 38))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		clocks.append(l)
		stage.add_child(l)
	for p in 2:
		for i in 3:
			_make_slot(p, i)
		var bar := TokenBar.new()
		bar.tint = Style.CYAN if p == 0 else Style.PINK
		stage.add_child(bar)
		token_bars.append(bar)
	stage.add_child(flow)
	for n in [piles, cards]:
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stage.add_child(n)
	for p in 2:
		_make_heap(p)
	for n in [fan, hand]:
		n.size = Vector2(1920, 1080)
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(n)
	fx.shaken = [stage, cards]
	add_child(fx)
	zoom.position = Vector2(20, 20)
	zoom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	zoom.hide()
	add_child(zoom)
	var desc := PanelContainer.new()
	desc.position = Vector2(20, 515)
	desc.custom_minimum_size = Vector2(330, 0)
	desc.add_theme_stylebox_override("panel", Style.box(Style.INK, Color(Style.CYAN, 0.35), 2, 12))
	desc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	zoom_text.custom_minimum_size = Vector2(306, 0)
	zoom_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	zoom_text.add_theme_font_size_override("font_size", 18)
	zoom_text.text = "Passa il mouse su una carta per leggerla." if not Style.touch() else "Tieni premuta una carta per leggerla in grande."
	desc.add_child(zoom_text)
	add_child(desc)
	prompt.position = Vector2(860, 684)
	add_child(prompt)
	_button(pass_btn, "Fine posizionamento", Rect2(1300, 676, 236, 46), _pass)
	_button(confirm_btn, "Conferma", Rect2(1300, 676, 130, 46), _confirm)
	_button(undo_btn, "Annulla", Rect2(1440, 676, 110, 46), _undo)
	confirm_btn.add_theme_stylebox_override("normal", Style.box(Color(0.25, 0.18, 0.08, 0.95), GOLD, 3, 10, 12))
	for b in [pass_btn, confirm_btn, undo_btn]:
		b.hide()
	net_line.position = Vector2(560, 724)
	add_child(net_line)
	_button(speed_btn, "", Rect2(1570, 1015, 160, 44), _toggle_speed)
	_set_speed(Settings.speed)   # quella scelta l'ultima volta
	_button(view_btn, "", Rect2(1570, 961, 160, 44), func(): set_view(not three))
	_button(Button.new(), "Opzioni", Rect2(1740, 961, 160, 44), func(): Options.open(self, three, set_view, net != null))
	if debug:
		_button(Button.new(), "Debug", Rect2(1570, 907, 330, 44), func(): panel.visible = not panel.visible)
	_button(Button.new(), "Pausa" if story else "Abbandona", Rect2(1740, 1015, 160, 44), _give_up)
	log_box.position = Vector2(1570, 20)
	log_box.size = Vector2(330, 926 - (54 if debug else 0))
	log_box.bbcode_enabled = true
	log_box.scroll_following = true
	for k in ["normal_font_size", "bold_font_size"]:
		log_box.add_theme_font_size_override(k, int(Style.px(16, 30)))
	log_box.add_theme_stylebox_override("normal", Style.box(Style.INK, Color(Style.CYAN, 0.35), 2, 12))
	add_child(log_box)
	modal.position = Vector2(380, 730)
	modal.custom_minimum_size = Vector2(1160, 340)
	modal.z_index = 100
	modal.add_theme_stylebox_override("panel", Style.box(Color(0.04, 0.045, 0.13, 0.96), GOLD, 2, 14, 16))
	modal.hide()
	add_child(modal)
	if Style.touch():
		zoom.hide()
		desc.hide()
		_touch_ui()
	fit()
	_arrange_view()


## Sul telefono: registro a sinistra, menu e chat a destra, tutti chiusi finche' non servono.
func _touch_ui() -> void:
	log_box.add_theme_stylebox_override("normal", Style.box(Color(0.03, 0.035, 0.09, 0.97), Color(Style.CYAN, 0.6), 2, 12))
	log_box.gui_input.connect(_on_log_input)
	_button(log_btn, "Registro", Rect2(0, 8, 540, 62), _toggle_log)
	log_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	log_btn.clip_text = true
	log_btn.add_theme_font_size_override("font_size", 25)
	_button(menu_btn, "Menu", Rect2(0, 10, 220, 88), _toggle_menu)
	_button(chat_btn, "Chat", Rect2(0, 110, 220, 88), _toggle_chat)
	chat_btn.hide()
	menu_box.add_theme_constant_override("separation", 14)
	for b in get_children().filter(func(c): return c is Button and c.text in ["Opzioni", "Debug", "Abbandona", "Pausa"] or c in [view_btn, speed_btn]):
		b.custom_minimum_size = Vector2(380, 104)
		b.reparent(menu_box, false)
		b.pressed.connect(func(): if b != speed_btn: _slide(menu_box, false))
	add_child(menu_box)
	menu_box.move_child(speed_btn, 0)
	for l in [prompt, net_line]:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size = Vector2(250, 0)
		l.add_theme_font_size_override("font_size", 27)
	for b in [pass_btn, confirm_btn]:
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	confirm_btn.add_theme_font_size_override("font_size", 38)
	pass_btn.add_theme_font_size_override("font_size", 25)
	for l in ends + [step_label]:
		l.add_theme_font_size_override("font_size", 22)
	modal.minimum_size_changed.connect(_fit_modal, CONNECT_DEFERRED)
	for p in [log_box, menu_box, chat_btn]:
		p.z_index = 90
	log_box.hide()
	menu_box.hide()


## Mette al loro posto le cose attaccate ai bordi. Sul telefono lo schermo puo' cambiare misura.
func fit() -> void:
	motes.position = Style.full().size / 2.0
	motes.emission_rect_extents = motes.position
	if not Style.touch():
		if chat != null:  # registro sopra, chat sotto
			log_box.size.y = 520
			chat.position = Vector2(1570, 552)
			chat.size = Vector2(330, 394)
		return
	log_btn.position.x = Style.left(16)
	log_box.position = Vector2(Style.left(16), 10)
	log_box.size = Vector2(760, 1060)
	for l in [prompt, net_line]:
		l.position.x = Style.left(16)
	prompt.position.y = 770
	net_line.position.y = 930
	for b in [menu_btn, chat_btn]:
		b.position.x = Style.right(236)
	menu_box.position = Vector2(Style.right(396), 112)
	for r in [[pass_btn, 880, 180], [confirm_btn, 730, 190], [undo_btn, 940, 120]]:
		r[0].position = Vector2(Style.right(236), r[1])
		r[0].size = Vector2(220, r[2])
	if chat != null:
		chat_btn.show()
		chat.position = Vector2(Style.right(966), 10)
		chat.size = Vector2(950, 1060)
		chat.z_index = 95
		chat.visible = open_panels.get(chat, false)
	if duel != null:
		_refresh()


## Apre o chiude un pannello facendolo scorrere dal bordo.
func _slide(panel: Control, on: bool) -> void:
	if open_panels.get(panel, false) == on:
		return
	open_panels[panel] = on
	if panel.has_meta("tw"):
		panel.get_meta("tw").kill()
	fit()  # posizione da aperto
	var home := panel.position.x
	var away := home + (panel.size.x + 60.0) * (-1.0 if panel == log_box else 1.0)
	panel.show()
	panel.position.x = away if on else home
	var tw := panel.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT if on else Tween.EASE_IN)
	tw.tween_property(panel, "position:x", home if on else away, 0.25)
	if not on:
		tw.tween_callback(panel.hide)
	panel.set_meta("tw", tw)


func _toggle(panel: Control) -> void:
	for other in open_panels:
		if other != panel:
			_slide(other, false)
	_slide(panel, not open_panels.get(panel, false))


func _toggle_log() -> void:
	_toggle(log_box)


func _toggle_menu() -> void:
	_toggle(menu_box)


func _toggle_chat() -> void:
	_toggle(chat)
	unread = 0
	chat_btn.text = "Chat"
	if not open_panels.get(chat, false):
		chat.field.release_focus()


## Un tocco sul registro lo richiude; trascinando invece si scorre.
var _log_from := Vector2.INF
func _on_log_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_log_from = e.position
		elif e.position.distance_to(_log_from) < 20.0:
			_slide(log_box, false)
	elif e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT:
		log_box.get_v_scroll_bar().value -= e.relative.y


func _on_chat(text: String) -> void:
	if not is_node_ready():  # messaggi della partita precedente
		return
	Audio.play("ui_click")
	if Style.touch() and not open_panels.get(chat, false):
		unread += 1
		chat_btn.text = "Chat (%d)" % unread
		fx.popup(text if text.length() < 34 else text.left(32) + "...", Vector2(Style.right(620), 150), Style.PINK, 32)


## Tasto Indietro: chiude i pannelli o annulla la mossa. Falso se non c'era nulla da fare.
func back() -> bool:
	for panel in open_panels:
		if open_panels[panel]:
			_slide(panel, false)
			return true
	if undo_btn.visible:
		_undo()
		return true
	return false


## Passa dalla vista normale a quella 3D e viceversa, anche a partita in corso.
func set_view(on: bool) -> void:
	if dragged != null or on == three:
		return
	three = on
	# Le carte in mano cambiano contenitore: si rifanno. Quelle in campo restano, un'animazione puo' usarle.
	for card in views.keys():
		if card in duel.sides[0].hand:
			views[card].hide()
			views[card].queue_free()
			views.erase(card)
	_arrange_view()
	_refresh()
	view_changed.emit(three)


func _arrange_view() -> void:
	lay = (DEEP_TOUCH if three else FLAT_TOUCH) if Style.touch() else (DEEP if three else FLAT)
	view_btn.text = "Vista 2D" if three else "Vista 3D"
	if three and deep == null:
		deep = Table3D.new()
		add_child(deep)
		move_child(deep, sky.get_index() + 1)
		stage.reparent(deep.ground, false)
		cards.reparent(deep.top, false)
	elif not three and deep != null:
		stage.reparent(self, false)
		move_child(stage, sky.get_index() + 1)
		cards.reparent(stage, false)
		deep.hide()
		deep.queue_free()
		deep = null
	table.position = lay.table.position
	table.size = lay.table.size
	table.material.set_shader_parameter("size", lay.table.size if three or Style.touch() else Vector2(1180, 660))
	track.position = Vector2(MID - 450, lay.track - 50)
	for l in ends:
		l.position.y = lay.track - 13
	step_label.position = Vector2(MID + 425.0, lay.track + 14)
	turn_label.position = Vector2(MID + 405.0, lay.track - Style.px(46, 58))
	if badge != null:
		_put_badge()
	if net != null:
		_put_clocks()
	flow.place([MID - SLOT_GAP, MID, MID + SLOT_GAP], lay.row, lay.track)
	for p in 2:
		token_bars[p].position = Vector2(lay.bar.x, lay.row[p] + lay.bar.y)
		heaps[p].position = lay.pile[p] - Vector2(heaps[p].size.x / 2.0, Style.px(72, 86))
		token_bars[p].scale = Vector2.ONE * (1.3 if Style.touch() and not three else 1.0)
		for i in 3:
			slot_views[p][i][0].position = _slot_pos(p, i) - slot_views[p][i][0].size / 2.0


## Punto del tavolo -> punto dello schermo (nella vista normale sono la stessa cosa).
func _at(p: Vector2) -> Vector2:
	return deep.project(p) if deep != null else p


## Centro di una carta sullo schermo.
func _c(v: CardView) -> Vector2:
	return _at(v.center()) if v.get_parent() == cards else v.center()


func _make_slot(p: int, i: int) -> void:
	var sz := Vector2(CARD_W, CARD_W * CardView.RATIO) * SLOT_SCALE + Vector2(14, 14)
	var b := Button.new()
	b.size = sz
	b.add_theme_font_size_override("font_size", 18)
	for n in ["normal", "disabled", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(n, StyleBoxEmpty.new())
	var art := Style.shader_rect("slot", Rect2(Vector2.ZERO, sz))
	art.show_behind_parent = true
	art.material.set_shader_parameter("tint", Style.CYAN if p == 0 else Style.PINK)
	b.add_child(art)
	b.pressed.connect(_on_slot_pressed.bind(p, i))
	stage.add_child(b)
	slot_views[p].append([b, art.material])


func _button(b: Button, text: String, r: Rect2, action: Callable) -> void:
	b.text = text
	b.position = r.position
	b.size = r.size
	b.pressed.connect(func():
		Audio.play("ui_click")
		action.call())
	add_child(b)
	Style.back_glow(b)


func _give_up() -> void:
	var closed: bool = net != null and not net.gone.is_empty()
	if story and duel.winner == -2:   # e' gia' tutto salvato
		quit_to_menu.emit()
		return
	if closed or duel.winner != -2 or await Inspector.confirm(self, "Vuoi abbandonare la partita?" if guide == null else "Vuoi uscire dal tutorial? Lo ritrovi nel menu.", "Abbandona" if guide == null else "Esci", "Continua"):
		quit_to_menu.emit()


func _toggle_speed() -> void:
	var now := resume if resume > 0.0 else speed
	Settings.set_speed(1.0 if now >= 4.0 else now * 2.0)
	_set_speed(Settings.speed)


func _set_speed(value: float) -> void:
	speed_btn.text = "Velocità x%d" % int(value)
	if resume > 0.0:
		resume = value
		return
	speed = value
	fx.speed = speed


func _wait(t: float) -> void:
	await get_tree().create_timer(t / speed).timeout


# ---------------------------------------------------------------- agente umano

func choose_voids(_d, _p: int, max_void: int, need: int) -> int:
	var options: Array = []
	for n in max_void + 1:
		options.append({"label": "%d Vuoto + %d dal mazzo" % [n, need - n]})
	_refresh()
	return await _modal("Pesca: quante Carte Vuoto prendi? (te ne restano %d)" % duel.sides[0].voids.size(), options, -1.0, true)


func choose_play(_d, _p: int) -> Variant:
	placing = true
	_clear_pick()
	if panel != null:
		panel.update()
	_refresh()
	var play: Variant = await answered
	placing = false
	_clear_pick()
	_stop_drag()
	_update_actions()
	prompt.text = ""
	if panel != null:
		panel.update()
	return play


func _clear_pick() -> void:
	selected = null
	pick = -1
	passing = false


## Pulsanti e suggerimento durante il posizionamento.
func _update_actions() -> void:
	var busy: bool = placing and (passing or pick >= 0 or (Settings.confirm and selected != null))
	pass_btn.visible = placing and not busy
	confirm_btn.visible = busy
	undo_btn.visible = busy
	confirm_btn.disabled = not (passing or (selected != null and pick >= 0))
	if not placing:
		return
	var verb := "toccala" if Style.touch() else "cliccala"
	if passing:
		prompt.text = "Finire il posizionamento?"
	elif selected != null and pick >= 0:
		prompt.text = "Giocare questa carta?"
	elif selected != null and Settings.confirm:
		prompt.text = "Ora scegli lo slot."
	elif pick >= 0:
		prompt.text = "Ora scegli la carta."
	else:
		prompt.text = "Trascina una carta in uno slot, o %s." % verb


func _confirm() -> void:
	if passing:
		answered.emit(null)
	elif selected != null and pick >= 0 and duel.can_play(0, selected, pick):
		answered.emit({"card": selected, "slot": pick})


func _undo() -> void:
	_clear_pick()
	Audio.play("card_draw")
	_refresh()


## Finire per sbaglio costa il turno: si chiede conferma, se c'e' ancora qualcosa da giocare.
func _pass() -> void:
	if Settings.confirm and [0, 1, 2].any(_can_fill):
		passing = true
		_refresh()
	else:
		answered.emit(null)


## C'e' una carta in mano giocabile in questo slot?
func _can_fill(i: int) -> bool:
	return duel.sides[0].hand.any(func(c): return duel.can_play(0, c, i))


## Sceglie lo slot, prima o dopo la carta. Vale solo dopo "Conferma".
func _pick_slot(i: int) -> void:
	passing = false
	pick = -1 if pick == i and selected == null else i
	Audio.play("card_select")
	_refresh()


func choose(_d, _p: int, req: Dictionary) -> int:
	_refresh()
	_show_zoom(req.card.id)
	if req.has("pairs"):
		return await _choose_swap(req)
	if req.options.any(func(o): return o.has("card") and duel.side_of(o.card) >= 0):  # carte in campo (Serpente): si scelgono li'
		req = req.duplicate()
		req.options = req.options.map(func(o): return {"label": "Slot %d %s (%s)" % [duel.where(o.card)[1] + 1, ["tuo", "avversario"][duel.side_of(o.card)], o.card.data.nome], "quiet": true} if o.has("card") else o)
	if req.options.any(func(o): return o.label.begins_with("Slot ")):
		return await _choose_slot(req)
	return await _modal(req.title, req.options, 740.0, true)  # sotto il tavolo: i Valori restano visibili


## Riordino sul tavolo: si cliccano due posizioni e le carte si scambiano subito.
func arrange(_d, _p: int, req: Dictionary) -> int:
	var slots: Array = duel.sides[req.side].slots
	var start := slots.duplicate()
	arranging = req.side
	arrange_orders = req.orders
	while true:
		arrange_pick = -1
		_refresh()
		var k := await _modal("Riordina %s: clicca una carta, poi la posizione con cui scambiarla." % ("le tue carte" if req.side == 0 else "le carte avversarie"),
			[{"label": "Conferma"}, {"label": "Ricomincia"}], 740.0)
		if k == 0:
			break
		for i in 3:
			slots[i] = start[i]
	arranging = -1
	arrange_pick = -1
	_stop_drag()
	_refresh()
	for n in req.orders.size():
		if req.orders[n].slots == slots:
			return n
	return 0


## Uno slot, da cliccare sul tavolo o dai pulsanti. Il motore li numera da sinistra a destra, ma sul tavolo
## i numeri seguono il verso degli scontri: qui si dice sinistra, centro, destra.
func _choose_slot(req: Dictionary) -> int:
	# Un'opzione senza slot ("Nessuna") resta solo tra i pulsanti.
	spots = req.options.map(func(o): return [1 if "avversario" in o.label else 0, int(o.label[5]) - 1] if o.label.begins_with("Slot ") else [-1, -1])
	var what := "la" if req.options[0].label == "Nessuna" else "lo"
	spot = -1
	_refresh()
	var quiet: bool = req.options.any(func(o): return o.has("quiet"))   # solo sul tavolo: niente elenco di pulsanti
	var k := await _modal("%s %s%s sul tavolo%s." % [req.title, "Tocca" if Style.touch() else "Clicca", what, "" if quiet else " o scegli qui"],
		req.options.map(func(o): return {"label": _slot_name(o.label), "quiet": o.has("quiet")}), 740.0, true)
	spots = []
	spot = -1
	_refresh()
	return k


## "Slot 1 avversario (occupato)" -> "Avversario a sinistra (occupato)". Tra parentesi puo' esserci il nome della carta.
static func _slot_name(label: String) -> String:
	if not label.begins_with("Slot "):
		return label
	var side := "Avversario" if "avversario" in label else ("Tuo" if "tuo" in label else "Slot")
	return "%s %s%s" % [side, WHERE[int(label[5]) - 1], label.substr(label.find(" (")) if " (" in label else ""]


func _spot_click(p: int, i: int) -> void:
	var n := spots.find([p, i])
	if n >= 0 and n < modal_acts.size():
		modal_acts[n].call()


func _show_spot(n: int) -> void:
	if not spots.is_empty() and spot != n:
		spot = n
		_refresh()


## Scambio sul tavolo (Formicidae, Fisk, Canguro): si cliccano due carte e si vede subito come verrebbe.
## Risponde 0 per nessuno scambio, altrimenti 1 + la posizione in req.pairs.
func _choose_swap(req: Dictionary) -> int:
	swap_pairs = req.pairs
	var k := 1
	while k == 1:
		_undo_swap()
		_refresh()
		k = await _modal("%s. %s le due carte sul tavolo." % [req.title, "Tocca" if Style.touch() else "Clicca"],
			[{"label": "Conferma"}, {"label": "Ricomincia"}, {"label": "Nessuno scambio"}], 740.0)
	var picked := swap_done + 1 if k == 0 else 0
	_undo_swap()  # lo scambio vero lo fa il motore
	swap_pairs = []
	_stop_drag()
	return picked


func _undo_swap() -> void:
	if swap_done >= 0:
		Duel.Effects._swap(duel, swap_pairs[swap_done][0], swap_pairs[swap_done][1])
	swap_done = -1
	swap_first = null


## La carta si puo' scegliere adesso? Dopo la prima, solo quelle con cui puo' scambiarsi.
func _can_swap(card) -> bool:
	return swap_pairs.any(func(pair): return card in pair and (swap_first == null or swap_first in pair))


func _swap_click(card) -> void:
	if swap_done >= 0:  # ne aveva gia' scelte due: ricomincia da questa
		_undo_swap()
	if swap_first == null:
		if _can_swap(card):
			swap_first = card
			Audio.play("card_select")
	elif swap_first == card:
		swap_first = null
	else:
		for n in swap_pairs.size():
			if card in swap_pairs[n] and swap_first in swap_pairs[n]:
				swap_done = n
		if swap_done >= 0:
			Duel.Effects._swap(duel, card, swap_first)
			Audio.play("card_place")
			swap_first = null
		else:  # queste due non si possono scambiare: la prima resta scelta
			Audio.play("ui_error")
	_refresh()


func _arrange_click(i: int) -> void:
	var slots: Array = duel.sides[arranging].slots
	if arrange_pick == -1:
		if slots[i] == null:
			return
		arrange_pick = i
		Audio.play("card_select")
	elif arrange_pick == i:
		arrange_pick = -1
	else:
		var next := slots.duplicate()
		next[i] = slots[arrange_pick]
		next[arrange_pick] = slots[i]
		if arrange_orders.any(func(o): return o.slots == next):
			for n in 3:
				slots[n] = next[n]
			Audio.play("card_place")
		else:
			Audio.play("ui_error")
			fx.popup("Slot bloccato", _at(_slot_pos(arranging, i)), Color("ff6b6b"), 24)
		arrange_pick = -1
	_refresh()


## Trascinamento: vale per giocare dalla mano e per riordinare le carte (Delfino).
func _on_drag(at: Vector2, card) -> void:
	var v: CardView = views[card]
	if dragged == null:
		if placing and card in duel.sides[0].hand:
			if duel.cheapest(0, card) > duel.sides[0].avail:
				v.dragging = false
				v.press_at = Vector2.INF
				_no_tokens(card)
				return
			selected = card
			pick = -1
			passing = false
		elif arranging >= 0 and card in duel.sides[arranging].slots:
			arrange_pick = duel.sides[arranging].slots.find(card)
		elif not swap_pairs.is_empty() and v.draggable:
			_undo_swap()
			swap_first = card
		else:
			return
		dragged = card
		Audio.play("card_select")
		_refresh()
		v.settle()
		v.z_index = 60
	if dragged == card:
		# Col dito la carta sta un po' piu' su, altrimenti la mano la copre.
		v.hold_at(v.get_parent().get_global_transform().affine_inverse() * at - Vector2(0, Style.px(0, 110)), SLOT_SCALE)


func _on_drop(_at: Vector2, card) -> void:
	if dragged != card:
		return
	var v: CardView = views[card]
	var at := v.center()
	if deep != null and v.get_parent() == hand:
		at = deep.unproject(at)
	_stop_drag()
	if not swap_pairs.is_empty():
		var target = null
		for other in duel.field():
			if other != card and Rect2(_slot_pos(duel.side_of(other), duel.where(other)[1]) - v.size / 2.0, v.size).has_point(at):
				target = other
		if target != null:
			_swap_click(target)
		else:
			swap_first = null
			_refresh()
		return
	var p := 0 if placing else arranging
	var i := -1
	for k in 3:
		var sz := Vector2(CARD_W, CARD_W * CardView.RATIO) + Vector2(30, 60)
		if p >= 0 and Rect2(_slot_pos(p, k) - sz / 2.0, sz).has_point(at):
			i = k
	if placing:
		if i >= 0 and duel.can_play(0, card, i):
			if Settings.confirm:
				_pick_slot(i)
			else:
				answered.emit({"card": card, "slot": i})
			return
		selected = null
		if i >= 0:
			Audio.play("ui_error")
			fx.popup("Slot occupato" if duel.sides[0].slots[i] != null else ("Token insufficienti" if duel.slot_free(0, i) else "Slot bloccato"), _at(_slot_pos(0, i)), Color("ff6b6b"), 24)
	elif arranging >= 0:
		if i >= 0:
			_arrange_click(i)
			return
		arrange_pick = -1
	_refresh()


## Lascia la carta: al prossimo _refresh torna al suo posto.
func _stop_drag() -> void:
	if dragged != null and views.has(dragged):
		var v: CardView = views[dragged]
		v.dragging = false
		v.press_at = Vector2.INF
		v.goal_pos = Vector2.INF
		v.z_index = 0
	dragged = null


func _no_tokens(card) -> void:
	Audio.play("ui_error")
	fx.popup("Token insufficienti", _c(views[card]) + Vector2(0, -150), Color("ff6b6b"), 24)


func _on_slot_pressed(p: int, i: int) -> void:
	if not spots.is_empty():
		_spot_click(p, i)
	elif arranging == p:
		_arrange_click(i)
	elif placing and Settings.confirm:
		_pick_slot(i)
	elif placing and selected != null:
		answered.emit({"card": selected, "slot": i})


## Appena creato, il titolo non conosce la sua larghezza e chiede un'altezza enorme: la finestra va
## ristretta quando la misura si assesta, altrimenti esce dallo schermo e l'elenco non scorre.
func _fit_modal() -> void:
	modal.size = modal.custom_minimum_size
	modal.position.y = minf(modal_y, 1070.0 - modal.size.y)  # tante scelte: sale


## "sure": con "Clicca e conferma" la scelta si illumina e vale solo dopo "Conferma".
func _modal(title: String, options: Array, at_y := -1.0, sure := false) -> int:
	sure = sure and Settings.confirm and options.size() > 1
	# Mai free(): puo' essere il pulsante che sta ancora elaborando il clic, e il gioco crolla.
	for c in modal.get_children():
		c.hide()
		c.queue_free()
	var col := VBoxContainer.new()
	var head := Label.new()
	head.text = title
	head.add_theme_color_override("font_color", GOLD)
	head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	head.size.x = 900.0  # larghezza provvisoria
	head.resized.connect(_fit_modal, CONNECT_DEFERRED)
	var top := HBoxContainer.new()
	top.add_child(head)
	col.add_child(top)
	var chosen := {"i": -1, "views": []}
	modal_acts = []
	var ok_btn := Button.new()
	if sure:
		ok_btn.text = "Conferma"
		ok_btn.disabled = true
		ok_btn.custom_minimum_size = Vector2(Style.px(150, 260), Style.px(46, 84))
		ok_btn.pressed.connect(func():
			Audio.play("ui_click")
			answered.emit(chosen.i))
		top.add_child(ok_btn)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var flow := HFlowContainer.new()
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.add_theme_constant_override("h_separation", 10)
	flow.add_theme_constant_override("v_separation", 10)
	scroll.add_child(flow)
	col.add_child(scroll)
	for i in options.size():
		var o: Dictionary = options[i]
		var act := func():
			Audio.play("ui_click")
			if not sure:
				answered.emit(i)
				return
			chosen.i = i
			ok_btn.disabled = false
			_show_spot(i)
			for n in chosen.views.size():
				var w: Control = chosen.views[n]
				if w is CardView:
					w.outline(GOLD if n == i else Color.TRANSPARENT, 6)
				elif n == i:
					w.add_theme_stylebox_override("normal", Style.box(Color(0.25, 0.18, 0.08, 0.95), GOLD, 3, 10, 12))
				else:
					w.remove_theme_stylebox_override("normal")
		modal_acts.append(act)
		if o.has("card"):
			var v := CardView.new(Style.px(140, 200))
			v.show_face(o.card.id)
			v.show_tag("" if o.label == o.card.data.nome else ("TUA" if "(tua)" in o.label else "AVVERSARIA"))
			v.clicked.connect(act)
			v.hovered.connect(_show_zoom.bind(o.card.id))
			v.inspected.connect(func(): Inspector.open(self, o.card.id))
			v.slides(scroll)
			flow.add_child(v)
			chosen.views.append(v)
		else:
			var b := Button.new()
			b.text = o.label
			b.custom_minimum_size = Vector2(Style.px(110, 150), Style.px(52, 96))
			b.visible = not o.get("quiet", false)   # si clicca la carta sul tavolo
			b.pressed.connect(act)
			b.mouse_entered.connect(func(): if chosen.i < 0: _show_spot(i))
			flow.add_child(b)
			chosen.views.append(b)
	modal.add_child(col)
	# Con poche scelte testuali resta sopra la mano, che cosi' si vede.
	var small: bool = options.size() <= 7 and not options.any(func(o): return o.has("card"))
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED if small else ScrollContainer.SCROLL_MODE_AUTO
	modal.custom_minimum_size.y = 0.0 if small else Style.px(340, 450)  # almeno una fila intera
	modal_y = (at_y if at_y > 0.0 else (652.0 if small else 730.0)) if not Style.touch() else 712.0
	_fit_modal()
	modal.show()
	modal.modulate.a = 0.0
	create_tween().tween_property(modal, "modulate:a", 1.0, 0.15)
	var k: Variant = await answered
	modal.hide()
	return 0 if k == null else int(k)


# ---------------------------------------------------------------- eventi del duello

func on_event(type: String, e: Dictionary) -> void:
	if debug:
		_check(type)
	match type:
		"turn":
			_log("[b]— Turno %d —[/b]  (scontri da %s)" % [e.turn, "sinistra" if _way() > 0 else "destra"])
			_refresh()
			Audio.play("turn_start")
			_pick_mood(theme_song if e.turn == 1 else mood)
			Audio.music(mood)
			var step := duel.step_value()
			var grows: bool = e.turn > 1 and int(duel.rules.escalate) > 0 and (e.turn - 1) % int(duel.rules.escalate) == 0
			if grows:
				_log("[color=#ff409e]Da ora ogni passo vale %d![/color]" % step)
				Audio.play("supremacy", "effect")
				fx.shockwave(_at(Vector2(MID, lay.track)), 0.04)
				fx.shake = 10.0
			step_label.text = "" if step == 1 else "PASSO x%d" % step
			fx.banner("Turno %d" % e.turn if not grows else "Il passo ora vale %d" % step, GOLD if not grows else Style.PINK, 0.45 if not grows else 1.0)
			await _wait(0.9 if not grows else 1.5)
		"recover":
			_log("%s: tutti i Token recuperati." % _who(e.p))
			_refresh()
			Audio.play("token_recover")
			fx.burst(_at(token_bars[e.p].position + Vector2(130, 16)), token_bars[e.p].tint, 50, 260.0)
			await _wait(0.4)
		"draw":
			_refresh()
			Audio.play("card_draw")
			if e.voids > 0:
				_log("%s: Carte Vuoto pescate: %d." % [_who(e.p), e.voids])
			await _wait(0.35)
		"place":
			hide_foe_tokens = true
			_refresh()
			Audio.play("card_place")
			if e.p == 0:
				var c = duel.sides[0].slots[e.slot]
				_log("Tu: giochi %s." % c.data.nome)
				if not c.is_void:
					Audio.play("token_spend")
			else:
				_log("%s: carta coperta nello slot %s." % [foe_name, WHERE[e.slot]])
			await _wait(0.3)
			fx.burst(_at(_slot_pos(e.p, e.slot)), Style.CYAN if e.p == 0 else Style.PINK, 24, 220.0)
		"pass":
			_log("%s: posizionamento finito." % _who(e.p))
		"reveal":
			hide_foe_tokens = false
			if not duel.field().is_empty():
				await _show_way()
			_log("[b]Rivelazione[/b]")
			fx.banner("Rivelazione", Style.VOID, 0.3)
			await _wait(0.7)
			_refresh()
			Audio.play("card_flip")
			await _wait(1.0)
		"summon":
			_refresh()
			Audio.play("summon")
			fx.impact(_at(_slot_pos(e.p, e.slot)), _tint(e.card), 420.0)
			_log("%s: evoca %s." % [_who(e.p), e.card.data.nome])
			await _wait(0.8)
		"effect":
			_refresh()
			Audio.play("effect")
			if views.has(e.card):
				var v: CardView = views[e.card]
				v.flash(_tint(e.card), 0.6 / speed)
				fx.impact(_c(v), _tint(e.card), 380.0)
				fx.popup(String(e.card.data.nome).to_upper(), _c(v) + Vector2(0, -60), _tint(e.card), 24)
			if Effects.id_of(e.card) == "37_BLUE":  # Commodoro Pomodoro: vale per tutti, meglio dirlo
				_log("%s · Commodoro Pomodoro: in questo turno tutte le Blu hanno Supremazia, anche le avversarie." % _who(e.p))
				if views.has(e.card):
					fx.popup("SUPREMAZIA ALLE BLU", _c(views[e.card]) + Vector2(0, 5), _tint(e.card).lightened(0.3), 30)
				await _wait(0.5)
			if Effects.id_of(e.card) == "04_RED":  # Piparguta: di' cosa ha ripreso, anche quando e' niente
				var n: int = Effects.refill(duel.sides[e.p])
				_log("%s · Piparguta: %s" % [_who(e.p), "Carte Vuoto riprese: %d." % n if n > 0 else "nessuna Carta Vuoto usata da riprendere."])
				if views.has(e.card):
					fx.popup("+%d VUOTO" % n if n > 0 else "NESSUN VUOTO USATO", _c(views[e.card]) + Vector2(0, 5), Style.VOID.lightened(0.4), 30)
				await _wait(0.5)
			await _wait(0.7)
		"choice":
			if e.p == 0 or (e.card.face_up and e.card.id != "17_GREEN"):
				_log("%s · %s: %s" % [_who(e.p), e.card.data.nome, _slot_name(e.label if e.p == 0 else _from_my_side(e.label))])
				_refresh()
				await _wait(0.4)
		"clash":
			await _clash(e)
		"open_hit":
			_log("%s colpisce uno slot scoperto." % e.card.data.nome)
			await _open_hit(e.card)
		"revenge":
			_log("Vendetta di %s: entrambe scartate." % e.card.data.nome)
			Audio.play("vendetta", "clash")
			if views.has(e.card):
				fx.popup("VENDETTA!", _c(views[e.card]), Color("ff4d4d"), 40)
				fx.shockwave(_c(views[e.card]), 0.045)
			await _wait(0.6)
		"marker":
			await _marker(e)
		"state":
			_refresh()
			await _wait(0.25)
		"cleanup":
			if views.values().any(func(v): return v.doomed):
				Audio.play("card_burn")
			_refresh()
			await _wait(0.6)
		"end":
			_refresh()
			_finish(e.winner)


## Posizionamenti finiti: mostra in che ordine combatteranno gli slot.
func _show_way() -> void:
	flow.aim(_way())
	flow.sweep(0.75 / speed)
	Audio.play("flow", "", 0.0)
	var side := SLOT_GAP + 150.0
	fx.bolt(_at(Vector2(MID - _way() * side, lay.track)), _at(Vector2(MID + _way() * side, lay.track)), GOLD, 0.75 / speed)
	await _wait(1.2)


func _clash(e: Dictionary) -> void:
	_refresh()
	_log("%s [b]%d[/b] contro [b]%d[/b] %s" % [e.a.data.nome, e.va, e.vb, e.b.data.nome])
	var va: CardView = views.get(e.a)
	var vb: CardView = views.get(e.b)
	if va == null or vb == null:
		return
	va.show_value(e.va, e.a.data.valore, true)
	vb.show_value(e.vb, e.b.data.valore, true)
	for pair in [[e.a, e.b, va], [e.b, e.a, vb]]:
		if Duel.Effects.supremacy(duel, pair[0], pair[1]):
			fx.popup("SUPREMAZIA", _c(pair[2]), Color.WHITE, 28)
			Audio.play("supremacy", "effect")
		elif duel.has_advantage(pair[0], pair[1]):
			fx.popup("VANTAGGIO", _c(pair[2]), _tint(pair[0]), 28)
			Audio.play("advantage")
	await _wait(0.65)
	# Rincorsa e scontro a meta' strada.
	var hit := (va.center() + vb.center()) / 2.0
	for v in [va, vb]:
		v.z_index = 30
		v.lunge((hit - v.center()).normalized(), 62.0, speed)
	await _wait(0.26)
	var win = e.a if e.result > 0 else (e.b if e.result < 0 else null)
	var c := _tint(win) if win != null else Color.WHITE
	var force := clampf(absf(e.va - e.vb) / 20.0, 0.2, 1.0)
	hit = _at(hit)
	fx.impact(hit, c, 420.0 + 260.0 * force)
	fx.burst(hit, c, 70 + int(70 * force), 380.0 + 380.0 * force)
	fx.shockwave(hit, 0.018 + 0.03 * force)
	fx.shake = 7.0 + 13.0 * force
	if win == null:
		Audio.play("clash_draw", "clash")
	else:
		var lose = e.b if win == e.a else e.a
		if lose.voidlike():
			Audio.play("void_shield", "clash")
			fx.shield(_c(views[lose]))
		else:
			Audio.play("clash_" + duel.colour(win).to_lower(), "clash")
		views[win].outline(GOLD, 5)
		views[lose].outline(Color("ff4d4d"), 5)
		views[lose].flash(c, 0.4)
	await _wait(0.75)
	for v in [va, vb]:
		v.z_index = 0


## Colpo su uno slot vuoto: l'effetto cresce col Valore (fino a 10, 11-20, 21-98, 99 e oltre).
## I due piu' forti vanno sempre a x1, per goderseli anche quando il duello e' veloce.
func _open_hit(card) -> void:
	_refresh()
	if not views.has(card):
		return
	var v: CardView = views[card]
	var dir := Vector2.UP if duel.side_of(card) == 0 else Vector2.DOWN
	var power: int = duel.value(card)
	if power >= 21:
		resume = speed
		speed = 1.0
		fx.speed = 1.0
	if power >= 99:
		await _cosmic_hit(v, dir, _tint(card))
	elif power >= 21:
		await _big_hit(v, dir, _tint(card))
	elif power >= 11:
		await _medium_hit(v, dir, _tint(card))
	else:
		await _small_hit(v, dir, _tint(card))
	if resume > 0.0:
		speed = resume
		fx.speed = speed
		resume = 0.0
	v.z_index = 0


func _small_hit(v: CardView, dir: Vector2, c: Color) -> void:
	v.lunge(dir, 40.0, speed)
	await _wait(0.25)
	Audio.play("open_hit", "clash")
	var to := _at(v.center() + dir * 300.0)
	fx.bolt(_at(v.center() + dir * 90.0), to, c, 0.16 / speed)
	await _wait(0.18)
	fx.impact(to, c, 360.0)
	fx.shake = 6.0
	await _wait(0.2)


func _medium_hit(v: CardView, dir: Vector2, c: Color) -> void:
	var from := _at(v.center() + dir * 100.0)
	var to := _at(v.center() + dir * 330.0)
	fx.gather(_c(v), c, 50, 190.0, 0.4 / speed)
	v.flash(c, 0.5 / speed)
	await _wait(0.4)
	v.lunge(dir, 55.0, speed)
	await _wait(0.22)
	Audio.play("attack_medium", "open_hit")
	fx.beam(from, to, 150.0, c, 0.55 / speed, 0.5)
	await _wait(0.1)
	fx.impact(to, c, 620.0)
	fx.burst(to, c, 110, 560.0)
	fx.shockwave(to, 0.03)
	fx.shake = 13.0
	await _wait(0.55)


func _big_hit(v: CardView, dir: Vector2, c: Color) -> void:
	var from := _at(v.center() + dir * 95.0)
	var to := _at(v.center() + dir * 340.0)
	v.z_index = 61  # la carta resta in luce mentre il tavolo si oscura
	fx.dim(0.62, 0.35 / speed, 1.05 / speed)
	Audio.play("attack_charge")
	fx.gather(_c(v), c, 130, 330.0, 0.75 / speed)
	v.charge(1.16, 0.75 / speed)
	v.outline(c, 5)
	await _wait(0.8)
	v.flash(Color.WHITE, 0.4 / speed)
	v.lunge(dir, 70.0, speed)
	await _wait(0.2)
	Audio.play("attack_big", "open_hit")
	# Il raggio attraversa lo slot e prosegue oltre il bordo.
	fx.beam(from, to + (to - from).normalized() * 420.0, 380.0, c, 0.95 / speed, 1.0)
	await _wait(0.1)
	fx.impact(to, c, 1150.0)
	fx.impact(to, Color.WHITE, 620.0)
	fx.burst(to, c, 260, 980.0)
	fx.shockwave(to, 0.07)
	fx.shake = 24.0
	await _wait(0.2)
	for side in [-1.0, 1.0]:
		fx.impact(to + Vector2(side * 190.0, dir.y * 30.0), c, 520.0)
		fx.burst(to + Vector2(side * 190.0, 0), c, 70, 520.0)
	await _wait(0.18)
	fx.embers(to, Vector2(330, 110), c)
	fx.shake = maxf(fx.shake, 12.0)
	await _wait(0.65)


func _cosmic_hit(v: CardView, dir: Vector2, c: Color) -> void:
	var from := _at(v.center() + dir * 90.0)
	var to := _at(v.center() + dir * 360.0)
	var total := 5.0 / speed
	v.z_index = 61
	v.outline(Color.WHITE, 6)
	Audio.duck(total)
	Audio.play("attack_cosmic_charge", "attack_charge", 0.0)
	fx.cosmic(to, total)
	fx.gather(_c(v), Style.VOID, 240, 520.0, 2.0 / speed)
	v.charge(1.3, 2.0 / speed)
	for i in 8:  # il tavolo trema sempre di piu'
		fx.shake = 2.0 + i * 1.7
		await _wait(0.25)
	v.flash(Color.WHITE, 0.7 / speed)
	v.lunge(dir, 90.0, speed)
	await _wait(0.22)
	fx.beam(from, to, 520.0, Style.VOID, 1.1 / speed, 1.0)
	fx.beam(from, to, 240.0, c, 1.0 / speed, 1.0)
	fx.shake = 20.0
	await _wait(0.5)
	# Collasso e supernova: istante 0.55 dello shader.
	Audio.play("attack_cosmic", "attack_big", 0.0)
	fx.shake = 46.0
	for spark in [[GOLD, 1500.0], [Style.CYAN, 1200.0], [Style.PINK, 900.0], [Color.WHITE, 600.0]]:
		fx.burst(to, spark[0], 170, spark[1])
	await _wait(0.45)
	for i in 6:
		var at := Vector2(randf_range(420, 1500), randf_range(90, 650))
		var tint: Color = [GOLD, Style.CYAN, Style.PINK, Style.VOID].pick_random()
		fx.impact(at, tint, randf_range(420, 800))
		fx.burst(at, tint, 60, 520.0)
		fx.shake = maxf(fx.shake, 16.0)
		await _wait(0.16)
	await _wait(0.8)


## Lo sfondo racconta la partita: da -1 (stai per perdere: rosso e buio) a 1 (stai per vincere: oro e luce).
func _set_mood(x: float) -> void:
	sky.material.set_shader_parameter("mood", clampf(x, -1.0, 1.0))
	motes.modulate.a = smoothstep(0.0, 0.6, x)
	motes.emitting = x > 0.05


## Con una Nera scoperta in campo lo sfondo si fa nero e malvagio; nella Scalata appena un po', per lasciare il colore
## del rank. Quando uno dei due sta per vincere no: li' parla il segnalino.
const SLOW := 0.84   # circa tre semitoni sotto
var slowed := false   # una Nera sta rallentando la musica

func _shadow() -> void:
	var to := 0.0
	if duel.field().any(func(c): return c.data.colore == "BLACK" and not c.voidlike()) and not Playlist.tense(duel.marker, int(duel.rules.goal)):
		to = 0.35 if info.has("ladder") else 1.0
	if to == evil:
		return
	evil = to
	# In certe modalita' rallenta anche la musica: di base non nella Scalata (core/moods.gd)
	var slow := to > 0.0 and bool(Playlist.usual("storia" if story else ("scalata" if info.has("ladder") else "libero"), "slow"))
	if slow != slowed and duel.winner == -2:
		slowed = slow
		Audio.tempo(SLOW if slow else 1.0)
	if evil_tween != null:
		evil_tween.kill()
	evil_tween = create_tween()
	var from: Variant = sky.material.get_shader_parameter("evil")
	evil_tween.tween_method(func(x: float): sky.material.set_shader_parameter("evil", x), 0.0 if from == null else float(from), to, 1.6)


func _marker(e: Dictionary) -> void:
	_log("[color=#ffc64d]Segnalino +%d per %s[/color]" % [e.steps, "te" if e.p == 0 else foe_name])
	Audio.play("marker_good" if e.p == 0 else "marker_bad", "marker_good")
	var goal := float(duel.rules.goal)
	var to: float = duel.marker / goal
	var m: ShaderMaterial = track.material
	var tw := create_tween().set_parallel()
	tw.tween_method(func(x: float): m.set_shader_parameter("pos", x), shown_marker, to, 0.45 / speed).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(x: float): m.set_shader_parameter("charge", x), 1.0, 0.0, 0.8 / speed)
	tw.tween_method(_set_mood, shown_marker, to, 1.4 / speed)
	shown_marker = to
	await _wait(0.4)
	fx.burst(_at(Vector2(MID + to * 400.0, lay.track)), Style.CYAN if e.p == 0 else Style.PINK, 40, 260.0)
	await _wait(0.25)


func _finish(winner: int, why := "") -> void:
	ended.emit(winner)
	var text := "Patta" if winner == -1 else ("Vittoria" if winner == 0 else "Sconfitta")
	var c := GOLD if winner == 0 else (Color("ff3355") if winner == 1 else Style.VOID)
	_log("[b]%s[/b]" % text)
	Audio.finale("victory" if winner == 0 else "gameover", "victory" if winner == 0 else "defeat")
	var rays := Style.bleed(Style.shader_rect("rays", Style.full()))
	rays.material.set_shader_parameter("tint", c)
	fx.add_child(rays)
	create_tween().tween_method(func(x: float): rays.material.set_shader_parameter("power", x), 0.0, 1.0, 0.8)
	var l := Style.label(text, 170, c, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.size = Vector2(1920, 220)
	l.position = Vector2(0, 250)
	l.pivot_offset = l.size / 2.0
	l.scale = Vector2.ONE * 2.4
	fx.add_child(l)
	var tw := create_tween()
	tw.tween_property(l, "scale", Vector2.ONE, 0.45).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_EXPO)
	await tw.finished
	fx.shake = 16.0
	if winner == 0:
		for i in 5:
			fx.burst(Vector2(560 + i * 200, 360), [GOLD, Style.CYAN, Style.VOID][i % 3], 90, 700.0)
		if info.has("ladder"):
			fx.confetti(fx)
	if why != "":
		await _modal(why, [{"label": "Menu"}])
		quit_to_menu.emit()
		return
	if (story or info.has("ladder")) and (winner >= 0 or not story):
		await _modal("Duello %s al turno %d" % [["vinto", "perso", "finito in patta"][winner], duel.turn], [{"label": "Continua"}])
		quit_to_menu.emit()
		return
	if guide != null:
		var last: Array = guide.goodbye(winner)
		if await _modal(last[0], [{"label": last[1]}, {"label": "Menu"}]) == 0:
			rematch.emit()
		else:
			quit_to_menu.emit()
		return
	var k := await _modal("%s al turno %d" % [text, duel.turn], [{"label": "Riprova" if story else "Rivincita"},
		{"label": "Torna alla storia" if story else "Menu"}])
	if k == 0 and net != null:
		net.rematch()
		prompt.text = "Aspetto che %s accetti..." % foe_name
	elif k == 0:
		rematch.emit()
	else:
		quit_to_menu.emit()


func _who(p: int) -> String:
	return "Tu" if p == 0 else foe_name


## Le scelte dell'avversario sono scritte dal suo punto di vista: qui diventano dal nostro.
func _from_my_side(label: String) -> String:
	if label.begins_with("nuovo ordine: "):
		var names := Array(label.trim_prefix("nuovo ordine: ").split(" · "))
		names.reverse()
		return "nuovo ordine: " + " · ".join(names)
	if label.begins_with("Slot "):
		label = "Slot %d" % (4 - int(label[5])) + label.substr(6)
		return label.replace("avversario", "#").replace("tuo", "avversario").replace("#", "tuo")
	return label.replace("(avversaria)", "#").replace("(tua)", "(avversaria)").replace("#", "(tua)")


func _log(t: String) -> void:
	log_box.append_text(t + "\n")
	if Style.touch():  # il pulsante mostra l'ultima cosa successa
		var lines := log_box.get_parsed_text().strip_edges().split("\n")
		log_btn.text = "Registro:  " + lines[-1]


func _tint(card) -> Color:
	return Style.BY_COLOUR[duel.colour(card)]


# ---------------------------------------------------------------- disegno

## Allinea lo schermo allo stato del duello. Le carte restano gli stessi nodi e si spostano da sole.
func _refresh() -> void:
	turn_label.text = "TURNO %d" % duel.turn if duel.turn > 0 else ""
	flow.aim(_way())
	_shadow()
	var seen := {}
	for p in 2:
		for i in 3:
			var card = duel.sides[p].slots[i]
			_update_slot(p, i, card)
			if card != null:
				seen[card] = true
				_update_field_card(p, i, card)
	var hand: Array = duel.sides[0].hand
	var room := 1150.0
	var big := 1.0
	if Style.touch():  # tra il suggerimento a sinistra e i pulsanti a destra
		room = 2.0 * (minf(Style.right(256), 1920.0 - Style.left(276)) - MID)
		big = clampf(room / maxf(1.0, hand.size()) / (CARD_W + 4.0), 0.84, 1.0)
	var gap: float = minf(CARD_W * big + 4.0, (room - CARD_W * big) / maxf(1.0, hand.size() - 1.0) if Style.touch() else room / maxf(1.0, hand.size()))
	for i in hand.size():
		seen[hand[i]] = true
		_update_hand_card(hand[i], Vector2(MID + gap * (i - (hand.size() - 1) / 2.0), HAND_Y), big)
	for card in views.keys():
		if not seen.has(card):
			_retire(card)
	_update_piles()
	_update_actions()


## Verso degli scontri di questo turno per chi guarda: 1 da sinistra, -1 da destra. Vedi _combat_phase in core/duel.gd.
func _way() -> int:
	return 1 if (maxi(1, duel.turn) % 2 == 1) != flip else -1


func _slot_pos(p: int, i: int) -> Vector2:
	return Vector2(MID + (i - 1) * SLOT_GAP, lay.row[p])


func _view(card, spawn: Vector2, s: float, in_hand := false) -> CardView:
	var home := hand if three and in_hand else cards
	var old: CardView = views.get(card)
	if old != null and old.get_parent() == home:
		return old
	var v := CardView.new(CARD_W)
	home.add_child(v)
	if old != null:  # in 3D, dalla mano al tavolo o viceversa: riparte da dove si vedeva la vecchia
		var from := old.center()
		spawn = deep.project(from) if in_hand else deep.unproject(from)
		s = old.scale.x * deep.size_at(from) if in_hand else old.scale.x / deep.size_at(spawn)
		old.hide()
		old.queue_free()
	v.place(spawn, s)
	v.show_back(Style.CYAN if card.owner == 0 else Style.PINK)
	if old != null and old.face:
		v.show_face(old.card_id)
	v.hovered.connect(func(): if v.face: _show_zoom(v.card_id, card))
	v.clicked.connect(_on_card_clicked.bind(card))
	v.inspected.connect(func(): _read(v.card_id, card))
	v.drag_moved.connect(_on_drag.bind(card))
	v.drag_dropped.connect(_on_drop.bind(card))
	views[card] = v
	return v


func _update_slot(p: int, i: int, card) -> void:
	var usable: bool = p == 0 and placing and selected != null and duel.can_play(0, selected, i)
	# Con la conferma si puo' partire anche dallo slot e scegliere la carta dopo.
	var first: bool = p == 0 and placing and Settings.confirm and selected == null and card == null and _can_fill(i)
	var is_blocked: bool = [p, i] in duel.blocked
	var b: Button = slot_views[p][i][0]
	var m: ShaderMaterial = slot_views[p][i][1]
	var target: bool = arranging == p and arrange_pick >= 0 and card == null and not is_blocked
	var offer := card == null and [p, i] in spots
	var lit := offer and spots.find([p, i]) == spot
	usable = usable or target or offer
	b.disabled = not (usable or first)
	b.mouse_filter = Control.MOUSE_FILTER_STOP if usable or first else Control.MOUSE_FILTER_IGNORE
	b.text = "BLOCCATO" if is_blocked else ("SPOSTA QUI" if target else (("QUESTO" if lit else WHERE[i].to_upper()) if offer else ("GIOCA QUI" if usable else ("QUI" if first and pick == i else ""))))
	m.set_shader_parameter("active", (1.0 if usable or (first and pick == i) else 0.0) if not offer or lit or spot < 0 else 0.0)
	m.set_shader_parameter("blocked", 1.0 if is_blocked and card == null else 0.0)


func _update_field_card(p: int, i: int, card) -> void:
	var v := _view(card, _foe_spawn() if p == 1 and not card.face_up else lay.deck[p], 0.3)
	var movable: bool = arranging == p or _can_swap(card)
	var chosen: bool = (arranging == p and arrange_pick == i) or (movable and (card == swap_first or (swap_done >= 0 and card in swap_pairs[swap_done])))
	v.draggable = movable
	if card != dragged:
		v.settle()
		v.go(_slot_pos(p, i), SLOT_SCALE, 0.35 / speed)
	if [p, i] in spots:
		movable = true
		chosen = spots.find([p, i]) == spot
	v.outline(Color.TRANSPARENT if not movable else (GOLD if chosen else Color(1, 1, 1, 0.75)), 6 if chosen else 3)
	if not card.face_up:
		if p == 0 or peek:
			if not v.face:
				v.show_face(card.id)
			v.set_look(0.35, 0.7)
			v.show_tag("COPERTA")
		elif v.face:  # il debug ha smesso di sbirciare
			v.show_back(Style.PINK)
		return
	if not v.face:
		v.flip_to(card.id, 0.45 / speed)
	v.show_state(duel, card)
	if p == 0 and placing and selected != null and duel.can_play(0, selected, i):
		v.outline(GOLD if pick == i else Color(1, 1, 1, 0.75), 6 if pick == i else 3)
		v.show_tag("GIOCA QUI SOPRA")


## Da dove arrivano le carte coperte dell'avversario.
func _foe_spawn() -> Vector2:
	return Vector2(MID, lay.row[1] - 260.0) if three else lay.foe_hand


func _update_hand_card(card, at: Vector2, big := 1.0) -> void:
	var v := _view(card, _at(lay.deck[0]), 0.45, true)
	var picked: bool = card == selected
	if picked and pick >= 0 and card != dragged:  # gia' nello slot, ma non ancora giocata
		var there := _slot_pos(0, pick)
		v.settle()
		v.z_index = PENDING_Z
		v.draggable = true
		v.go(_at(there), SLOT_SCALE * (deep.size_at(there) if deep != null else 1.0), 0.25 / speed)
		v.outline(GOLD, 6)
		v.show_tag("DA CONFERMARE")
		return
	if v.z_index == PENDING_Z:
		v.z_index = 0
	v.lift = 34.0
	v.doomed = false
	v.draggable = placing
	if card != dragged:
		v.go(at - Vector2(0, 26 if picked else 0), big, 0.35 / speed)
	if not v.face:
		v.flip_to(card.id, 0.4 / speed)
	v.badge.hide()
	v.show_tag("")
	v.outline(GOLD if picked else Color.TRANSPARENT, 5)
	var usable: bool = not placing or duel.cheapest(0, card) <= duel.sides[0].avail
	v.set_look(0.0 if usable else 0.8, 1.0 if usable else 0.45)


func _on_card_clicked(card) -> void:
	if not spots.is_empty():
		if duel.side_of(card) >= 0:
			_spot_click(duel.side_of(card), duel.where(card)[1])
		return
	if not swap_pairs.is_empty():
		if duel.side_of(card) >= 0:
			_swap_click(card)
		return
	if arranging >= 0:
		var at: int = duel.sides[arranging].slots.find(card)
		if at >= 0:
			_arrange_click(at)
		return
	var over: int = duel.sides[0].slots.find(card)
	if placing and selected != null and over >= 0 and duel.can_play(0, selected, over):   # Francone sopra Franchino
		_on_slot_pressed(0, over)
		return
	if not placing or not card in duel.sides[0].hand:
		return
	if duel.cheapest(0, card) > duel.sides[0].avail:
		_no_tokens(card)
		return
	if selected == card:
		_undo()
		return
	Audio.play("card_select")
	selected = card
	passing = false
	if pick >= 0 and not duel.can_play(0, card, pick):
		pick = -1
	_refresh()


func _retire(card) -> void:
	var v: CardView = views[card]
	views.erase(card)
	var c: Color = Style.BY_COLOUR[card.data.colore]
	v.burn(c, 0.75 / speed)
	fx.embers(_c(v), Vector2(80, 115), c)


func _update_piles() -> void:
	var fan_home := fan if three else piles
	for c in piles.get_children() + fan.get_children():
		c.queue_free()
	for p in 2:
		var s = duel.sides[p]
		if not (p == 1 and hide_foe_tokens and not peek):
			token_bars[p].update(s.avail, s.spent)
		_pile(lay.deck[p], s.deck.size(), "Mazzo", null, Style.CYAN if p == 0 else Style.PINK)
		_pile(lay.deck[p] + Vector2(Style.px(112, 132), 0), s.voids.size(), "Vuoto", null, Style.VOID)
		_pile(lay.pile[p], s.discard.size(), "Scarti", s.discard.back() if not s.discard.is_empty() else null, Color.WHITE)
	if is_instance_valid(heap_view) and not heap_view.is_queued_for_deletion():
		heap_view.fill(duel.sides[heap_view.who].discard)
	var n: int = duel.sides[1].hand.size()
	for i in n:
		var off := i - (n - 1) / 2.0
		var v := CardView.new(62 if peek else 44)
		if peek:
			var id: String = duel.sides[1].hand[i].id
			v.show_face(id)
			v.hovered.connect(_show_zoom.bind(id))
		else:
			v.show_back(Style.PINK)
			v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.rotation = off * (0.03 if peek else 0.1)
		var gap := minf(46.0 if peek else 26.0, (270.0 if not three else 700.0) / maxf(1.0, n))
		v.place(lay.foe_hand + Vector2(off * gap, absf(off) * 3.0), 1.0)
		fan_home.add_child(v)


## Gli scarti sono pubblici: un clic mostra quali carte ci sono. I mazzi no, quindi non si cliccano.
func _make_heap(p: int) -> void:
	var b := Button.new()
	b.size = Vector2(Style.px(112, 132), Style.px(168, 200))
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for k in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		b.add_theme_stylebox_override(k, StyleBoxEmpty.new())
	if not Style.touch():
		b.add_theme_stylebox_override("hover", Style.box(Color.TRANSPARENT, GOLD, 2, 10))
	b.mouse_entered.connect(func():
		if not duel.sides[p].discard.is_empty():
			_show_zoom(duel.sides[p].discard.back().id))
	b.pressed.connect(func(): _open_heap(p))
	stage.add_child(b)
	heaps.append(b)


func _open_heap(p: int) -> void:
	if is_instance_valid(heap_view) and not heap_view.is_queued_for_deletion():
		return
	Audio.play("ui_click")
	heap_view = DiscardView.new(p)
	add_child(heap_view)
	heap_view.fill(duel.sides[p].discard)


func _pile(at: Vector2, n: int, text: String, top, accent: Color) -> void:
	for k in mini(3, ceili(n / 8.0)):
		var v := CardView.new(Style.px(92, 112))
		if top != null:
			v.show_face(top.id)
			v.set_look(0.5, 0.75)
		else:
			v.show_back(accent)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE   # agli scarti pensano le aree di _make_heap
		v.place(at - Vector2(k, k) * 4.0, 1.0)
		piles.add_child(v)
	var l := Style.label("%s %d" % [text, n], int(Style.px(16, 22)), accent.lightened(0.4))
	l.size = Vector2(120, 22)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.position = at + Vector2(-60, Style.px(70, 80))
	piles.add_child(l)


## Tenuta premuta: carta a tutto schermo. In campo dice anche quanto vale adesso.
func _read(id: String, card = null) -> void:
	var extra := ""
	if card != null and card.face_up and duel.side_of(card) >= 0:
		var vs = duel.facing(card)
		extra = _explain(card) if debug else "In campo ora vale %d." % duel.value(card, vs if vs != null and vs.face_up else null)
	Inspector.open(self, id, extra)


func _show_zoom(id: String, card = null) -> void:
	var c: Dictionary = Duel.DB.cards()[id]
	if not Style.touch():
		zoom.show()
		zoom.show_face(id)
	var t := "%s\nCosto %d   Valore %d\n\n%s" % [c.nome, c.costo, c.valore, c.effetto]
	if not c.keywords.is_empty():
		t += "\n\nParole chiave: " + ", ".join(c.keywords)
	if c.note != "":
		t += "\n\nNota: " + c.note
	if debug and card != null and card.face_up and duel.side_of(card) >= 0:
		t += "\n\n" + _explain(card)
	zoom_text.text = t


## Debug: da dove viene il Valore attuale di una carta in campo.
func _explain(card) -> String:
	var vs = duel.facing(card)
	if vs != null and not vs.face_up:
		vs = null
	var why: Array = []
	var total: int = duel.value(card, vs, why)
	var lines: Array = why.map(func(w): return "%+d  %s" % [w[1], w[0]])
	return "VALORE ORA: %d\n%s" % [total, "\n".join(lines)]


## Debug: controlla che il tavolo sia in ordine e segnala ogni problema una volta sola.
func _check(moment: String) -> void:
	if not moment in Checker.MOMENTS:
		return
	tested += 1
	for e in Checker.duel_errors(duel, want, moment):
		if not problems.has(e):
			problems[e] = true
			_log("[color=#ff4d4d]ERRORE (turno %d, %s): %s[/color]" % [duel.turn, moment, e])
	panel.update()
