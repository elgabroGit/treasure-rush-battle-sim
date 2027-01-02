# Treasure Rush - Simulatore di duelli

Gioco di carte in Godot 4.8 (GDScript, GL Compatibility): duelli contro l'IA e online, su Windows, Android e browser.
Rispondi in **italiano**, con parole semplici: l'utente conosce bene il gioco e sta imparando come è fatto il codice.

Prima di lavorare leggi quello che serve:
- `docs/CONTESTO.md`: storia, decisioni prese, cose in sospeso (caricato qui sotto)
- `README.md`: architettura spiegata per esteso, pubblica su GitHub. Da aggiornare quando cambia
- `docs/wiki/`: ogni parte e ogni file nel dettaglio, pubblicata anche sulla wiki di GitHub. Da aggiornare insieme al codice; `Catalogo.md` si rifà con `python tools/make_wiki_cards.py`
- `docs/REGOLE.md`: regole applicate e interpretazioni delle singole carte
- `deploy/DEPLOY.md`: test, server, build Windows e Android. **Da leggere prima di pubblicare**
- `docs/AUDIO.md`: elenco dei suoni. `docs/LEGGIMI.txt`: istruzioni per tutti i giocatori, dentro lo zip

@docs/CONTESTO.md

## Com'è fatto
- `core/duel.gd` è l'arbitro: turni, Token, scontri, segnalino. Non conosce la grafica.
- `core/effects.gd` dice cosa fa ogni carta, cercandola per id (es. `"23_BLUE"`). Il motore lo interroga in momenti precisi: `value`, `cost`, `colour`, `on_pay`, `on_reveal`, `supremacy`, `substitute`, `after_fight`, `revenge`...
- `core/ai_agent.gd`: l'IA. Umano, IA e giocatore online sono "agenti" con le stesse quattro domande: `choose_voids`, `choose_play`, `choose`, `arrange`. `core/thinker.gd`: i livelli Spietata e Cheater, che provano le mosse su `d.copy()`. Un nuovo stato in `core/duel.gd` o `core/card.gd` va aggiunto anche a `copy()`.
- Il motore avvisa la grafica con `emit()`, che chiama `on_event` del watcher (`ui/duel_screen.gd`).
- I Valori non vengono mai salvati: si ricalcolano a ogni richiesta.
- `net/server.gd` fa girare la partita sulla VPS e manda a ciascuno solo ciò che può vedere (`net/protocol.gd`: `View` sul server, `Mirror` nel client). `net/lobby.gd` riceve l'elenco delle partite.
- `ui/style.gd`: `Style.touch()` e `Style.px(mouse, dito)` per le differenze tra PC e telefono. Un'altra schermata: `ui/online.gd`.
- Il gioco è disegnato su 1920x1080. Sui telefoni lo spazio in più sta in `Style.margin`: sfondi con `Style.bleed`, finestre con `Style.cover`, bordi con `Style.left/right`.
- `ui/duel_screen.gd`: "Clicca e conferma" usa `selected`, `pick`, `passing`; il motore riceve la mossa solo da `_confirm()`. `ui/chat.gd` è la chat online.
- `ui/table3d.gd` e `shaders/table3d.gdshader`: la vista 3D. I nodi restano in coordinate "tavolo"; in `ui/duel_screen.gd` gli effetti a schermo passano da `_at()` e `_c()`.
- `ui/intro.gd` (avvio al posto del logo di Godot; le formule di `shaders/intro.gdshader` vanno tenute uguali a `nebula`), `ui/options.gd` (finestra Opzioni) e `ui/settings.gd` (volumi ed effetti grafici in `user://impostazioni.cfg`). Un effetto spento usa lo shader `*_lite` con gli stessi parametri.
- `ui/rules.gd`: pagina "Come si gioca" (menu e Opzioni). Se cambiano le regole vanno aggiornati anche i suoi testi, `docs/REGOLE.md` e `docs/LEGGIMI.txt`.
- `ui/tutorial.gd`: partita guidata. Sta tra motore e tavolo (agente di entrambi e watcher). Se cambiano costo, Valore o effetto delle carte in `MY_PLAY` e `FOE_PLAYS`, vanno rivisti mosse e fumetti: `bash deploy/test.sh tutorial`.
- `ui/playlist.gd`: le canzoni e quando suonano. `core/moods.gd`: quando cambia la musica del duello e dove le Nere la rallentano, di base; l'amministratore li cambia per tutti (voce `music`, linguetta "Musica"). `ui/audio.gd` le fa partire, `ui/songs.gd` è la pagina delle Opzioni per ascoltarle e spegnerle.
- `ui/updater.gd`: cerca la versione nuova nelle Release di GitHub. Numero di versione e repository stanno in `data/version.json`.
- `account/server.py`: registrazione, accesso, profili, mazzi e storico (Python senza dipendenze, SQLite). `net/account.gd` ci parla dal gioco, `ui/account.gd` è la schermata. Il server di gioco riceve un biglietto usa e getta e registra i risultati.
- `web/index.html`: pagina del gioco nel browser. Lì la musica passa da `ui/web_deck.gd` e le canzoni non stanno nel pacchetto.
- `core/story.gd`, `ui/story.gd`, `data/story.json`: modalità Storia (regole e salvataggio, schermate, testi e mazzi). I test deviano `Story.file`. `core/replay_agent.gd` riprende un duello ripetendo le risposte: per questo nel motore e nell'IA ogni scelta a caso deve usare `d.rng`.
- `net/story_sync.gd`: la Storia nell'account, un dispositivo alla volta. Il server degli account va pubblicato prima delle build.
- `core/prizes.gd` (nomi e testi dei premi), `ui/awards.gd`, `shaders/star.gdshader`, `shaders/badge.gdshader`: immagine e premi dei giocatori. Un premio nuovo va aggiunto in `ALL` di `core/prizes.gd` e, con lo stesso nome, in `AWARDS` di `account/server.py` (Storia) o in `PRIZE` di `account/ladder.py` (Scalata). `ui/prize.gd` è l'annuncio: lo apre `_announce` di `ui/main.gd`. Il premio `winner` (chi li ha tutti) conta da solo anche quelli nuovi della Scalata; quelli della Storia vanno anche in `STORY` di `account/ladder.py`. Se cambia il numero di sfide della Storia vanno aggiornate le condizioni in `account/server.py`.
- `ui/unpack.gd`: apertura delle bustine, per Storia e Scalata insieme. Ha anche nomi e colori delle rarità (`BY_RARITY`, `kind`, `rarity`).
- `ui/player_card.gd`: il profilo di un giocatore in una finestra. Un'immagine diventa toccabile con `PlayerCard.link`; il nome utente arriva in `look.user` (`P.clean_look`).
- `net/deck_sync.gd`: i mazzi nell'account, uguali su tutti i dispositivi. Parte da `DB.on_decks` a ogni `DB.save_user_decks`. Le tendine dei mazzi si fanno con `_deck_option` di `ui/main.gd`; gli indici di `opts.mine` e `opts.foe` si leggono con `deck_names()`.
- `ui/admin.gd` e `net/tuning.gd`: pannello amministratore. `core/story.gd` applica le differenze dai valori originali (`Story.use`, `clean`). Le password non vanno mai scritte nel codice, nei test o nei documenti: solo l'impronta. I test deviano `Tuning.folder`.
- **Scalata** (`docs/wiki/Scalata.md`): conti in `account/ladder.py`, coda, ban e bot in `net/server.gd`, schermate in `ui/ladder*.gd`, `ui/admin_ladder.gd`, `ui/admin_recipes.gd` (mazzi più forti, contati in `ladder_decks`). Rank e mazzi validi in `net/protocol.gd`. Accanto a `ladder.py` sulla VPS servono `cards.json` e `ladder.json`: **ogni volta che cambiano le carte vanno copiati anche lì** e va rilanciato `tools/make_ladder.py`.
- `account/people.py`, `ui/admin_people.gd`, `ui/admin_climber.gd` (modifica di un giocatore, conti in `ladder.py`): utenti, ospiti (IP, cancellati dopo 90 giorni), storico e chi è online adesso (`net/pulse.gd`; una schermata nuova va in `where()` di `ui/main.gd`) per l'amministratore. "Impersona": `impersonate` di `ui/main.gd` e `act` di `net/account.gd`; un nuovo file del giocatore legato all'account va deviato anche lì. Copie del database: `copy_db` in `account/server.py`. Un nuovo tipo di partita va aggiunto in `MODES` lì e passato a `_open_table` di `ui/main.gd`.
- `account/gauth.py` (Entra con Google) e `account/words.py` (parole vietate; `net/server.gd` le chiede ogni 5 minuti). Il segreto di Google sta solo sulla VPS (`sudo treasure-google`): mai nel repository né in chat. `account/fake_google.py` serve solo alle prove.
- `ui/free_duel.gd`: schermata "Duello Libero". Regole e modalità salvate stanno in `free` e `modes` di `ui/main.gd`; `opts` ha solo mazzi, avversario e regole delle stanze online.
- `ui/expert.gd` (Modalità esperto), `ui/debug_panel.gd` e `core/checker.gd` (controlli automatici).
- `ui/deck_editor.gd` è anche la base di `ui/story_deck.gd` (Storia) e `ui/gallery.gd` (bacheca "Tutte le carte").
- `expansions/`: carte nuove dell'utente non ancora nel gioco. Formato in `expansions/LEGGIMI.md`. Non pubblicarne il contenuto e non modificarlo: si copia in `data/` e `assets/` quando l'utente lo chiede.
- Il testo della carta (`data/cards.json`) e il suo effetto (`core/effects.gd`) non sono collegati: vanno cambiati entrambi.

## Regole di lavoro
- Dopo una modifica prova solo le parti toccate: `bash deploy/test.sh tavolo conferma` (da Git Bash; i nomi dei gruppi sono nel file). La serie completa, senza nomi, solo se cambiano parti usate da tutto il gioco: motore, `ui/duel_screen.gd` in profondità, `ui/main.gd`, `ui/style.gd`, rete (scelta dell'utente).
- Cambi a regole, effetti o messaggi già esistenti: `PROTOCOL` +1 in `net/protocol.gd`, poi server e build insieme. I messaggi nuovi che le versioni vecchie possono ignorare non lo richiedono.
- Pubblicare il server interrompe le partite: prima controlla che nessuno sia collegato.
- Nuovi script usati dal server: aggiungili a `export_files` del preset "Server".
- A ogni nuova versione aumenta codice e nome in `data/version.json` e nei due preset Android: devono essere uguali.
- Mai `free()` su pulsanti o carte mentre gestiscono un clic: usa `hide()` e `queue_free()`. Ha già causato un crash.
- Le lambda di GDScript copiano le variabili locali: per modificarle da dentro usa un Dictionary.
- I test aprono finestre vere: se l'utente cambia finestra possono perdere un clic. Usa `--audio-driver Dummy`.
- I test non devono scrivere nei file dell'utente: `DB.user_file`, `profile` di `ui/main.gd` e `file` di `ui/settings.gd` si possono deviare. `file` di `net/account.gd`, `net/story_sync.gd` e `core/story.gd` pure (una prova che apre la Storia senza deviarli userebbe l'account vero). `source = "no"` in `ui/updater.gd` spegne la ricerca di aggiornamenti.
- Le prove dell'interfaccia usano `tests/window.gd` per la misura della finestra; se provano il gioco senza conferma mettono `Settings.confirm = false`.
- L'utente può avere l'editor di Godot aperto: non chiuderlo.
- Non mostrare mai le password in `deploy/android/` e non mettere `ControlMaster` in `~/.ssh/config`.
