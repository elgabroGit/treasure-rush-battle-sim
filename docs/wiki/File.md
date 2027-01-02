# Indice dei file

A cosa serve ogni file. Quelli non elencati sono immagini, suoni o file creati da Godot (`.import`, `.uid`).

## Radice

| File | Compito |
|---|---|
| `README.md` | Presentazione e guida breve |
| `CLAUDE.md` | Istruzioni per l'assistente che aiuta a sviluppare |
| `project.godot` | Impostazioni del progetto: finestra, schermata iniziale, grafica |
| `export_presets.cfg` | Come si esportano Windows, Android, Web e server |
| `icon.png` | Icona |

## `core/`: le regole

| File | Compito | Pagina |
|---|---|---|
| `duel.gd` | L'arbitro: turni, Token, scontri, segnalino | [Motore](Motore.md) |
| `card.gd` | Una copia di una carta e il suo stato | [Motore](Motore.md) |
| `effects.gd` | Cosa fa ogni carta | [Effetti](Effetti.md) |
| `ai_agent.gd` | Il computer che gioca | [Agenti](Agenti-e-IA.md) |
| `thinker.gd` | L'IA che ragiona: Spietata e Cheater | [Agenti](Agenti-e-IA.md) |
| `card_db.gd` | Catalogo, mazzi, codici da condividere | [Carte e mazzi](Carte-e-mazzi.md) |
| `replay_agent.gd` | Ripete le risposte salvate per riprendere un duello | [Storia](Storia.md) |
| `story.gd` | Modalità Storia: bustine, collezione, scala, salvataggio | [Storia](Storia.md) |
| `checker.gd` | Controlli e partite casuali | [Controlli](Controlli.md) |

## `data/`: i dati

| File | Compito |
|---|---|
| `cards.json` | Tutte le carte |
| `decks.json` | I 15 mazzi di base: 4 provvisori e 11 a tema |
| `ladder.json` | Scalata: mazzi di partenza, mazzi dei bot, carte bannabili |
| `story.json` | Modalità Storia: testi, avversari e i loro mazzi |
| `server.json` | Indirizzi del server di gioco e degli account |
| `version.json` | Numero di versione e repository degli aggiornamenti |

## `ui/`: ciò che si vede e si sente

| File | Compito | Pagina |
|---|---|---|
| `main.tscn`, `main.gd` | Radice del gioco, menu, navigazione | [Schermate](Schermate.md) |
| `duel_screen.gd` | Il tavolo | [Tavolo](Tavolo.md) |
| `chat.gd` | Chat della partita online | [Online](Online.md) |
| `card_view.gd` | Una carta sullo schermo | [Carte e 3D](Carte-e-3D.md) |
| `fx.gd` | Particelle, raggi, esplosioni | [Carte e 3D](Carte-e-3D.md) |
| `table3d.gd` | Vista 3D e traduzione dei clic | [Carte e 3D](Carte-e-3D.md) |
| `flow.gd` | Verso degli scontri: frecce e scia | [Schermate](Schermate.md) |
| `token_bar.gd` | I Token come gemme | [Schermate](Schermate.md) |
| `inspector.gd` | Carta in grande, domande di conferma | [Schermate](Schermate.md) |
| `intro.gd` | Animazione d'avvio | [Schermate](Schermate.md) |
| `online.gd` | Stanze e richieste | [Schermate](Schermate.md) |
| `account.gd` | Accesso, profilo, storico, dati | [Account](Account.md) |
| `unpack.gd` | Apertura di una bustina, per Storia e Scalata | [Storia](Storia.md) |
| `player_card.gd` | Il profilo di un giocatore in una finestra | [Account](Account.md) |
| `deck_editor.gd` | Editor dei mazzi | [Schermate](Schermate.md) |
| `story_deck.gd` | Lo stesso editor per la Storia: solo le carte trovate, 25 carte | [Storia](Storia.md) |
| `gallery.gd` | "Tutte le carte": lo stesso elenco, solo da guardare | [Schermate](Schermate.md) |
| `deck_stats.gd` | Statistiche di un mazzo | [Schermate](Schermate.md) |
| `story.gd` | Schermate della Storia | [Storia](Storia.md) |
| `admin.gd` | Pannello amministratore | [Amministratore](Amministratore.md) |
| `free_duel.gd` | Duello Libero: regole e modalità salvate | [Schermate](Schermate.md) |
| `ladder.gd` | Scalata: pagina principale, mazzi, negozio, classifica | [Scalata](Scalata.md) |
| `ladder_deck.gd` | Scalata: editor con le sole carte possedute | [Scalata](Scalata.md) |
| `ladder_forge.gd` | Scalata: Officina | [Scalata](Scalata.md) |
| `ladder_prep.gd` | Scalata: Card Ban Phase | [Scalata](Scalata.md) |
| `admin_ladder.gd` | Scalata: regole nel pannello amministratore | [Scalata](Scalata.md) |
| `admin_climber.gd` | Scheda di un giocatore nel pannello amministratore: rank, Token, carte, premi | [Amministratore](Amministratore.md) |
| `admin_recipes.gd` | Ricette più forti di ogni rank della Scalata, da copiare o salvare | [Amministratore](Amministratore.md) |
| `admin_people.gd` | Giocatori e partite nel pannello amministratore | [Amministratore](Amministratore.md) |
| `expert.gd` | Modalità esperto | [Schermate](Schermate.md) |
| `debug_panel.gd` | Pannello di debug | [Schermate](Schermate.md) |
| `discard_view.gd` | Elenco degli scarti di un giocatore | [Schermate](Schermate.md) |
| `card_picker.gd` | Scelta di una carta da aggiungere in debug | [Schermate](Schermate.md) |
| `stepper.gd` | Numero con - e + | [Schermate](Schermate.md) |
| `options.gd` | Finestra delle Opzioni | [Schermate](Schermate.md) |
| `tutorial.gd` | Partita guidata con i fumetti | [Schermate](Schermate.md) |
| `rules.gd` | Pagina "Come si gioca" | [Schermate](Schermate.md) |
| `credits.gd` | Pagina "Crediti", dal menu e dalle Opzioni | [Schermate](Schermate.md) |
| `settings.gd` | Volumi, effetti grafici e "Clicca e conferma" | [Shader](Shader.md) |
| `audio.gd` | Suoni e dissolvenze | [Audio](Audio.md) |
| `playlist.gd` | Quali canzoni e quando (valori di base in `core/moods.gd`) | [Audio](Audio.md) |
| `songs.gd` | Pagina per ascoltarle e spegnerle | [Audio](Audio.md) |
| `web_deck.gd` | Musica nel browser | [Browser](Browser.md) |
| `updater.gd` | Nuove versioni | [Aggiornamenti](Aggiornamenti.md) |
| `style.gd` | Colori, caratteri, misure | [Schermate](Schermate.md) |

## `net/` e `account/`: l'online

| File | Compito | Pagina |
|---|---|---|
| `net/protocol.gd` | Versione, limiti, `View` e `Mirror` | [Online](Online.md) |
| `net/client.gd` | Collegamento di chi gioca | [Online](Online.md) |
| `net/lobby.gd` | Collegamento per l'elenco delle stanze | [Online](Online.md) |
| `net/server.tscn`, `net/server.gd` | Server di gioco | [Server](Server.md) |
| `net/account.gd` | Richieste agli account | [Account](Account.md) |
| `ui/awards.gd` | Immagine e premi dei giocatori | [Account](Account.md#immagine-e-premi) |
| `core/prizes.gd` | Nomi, testi e soglie dei premi | [Account](Account.md#i-premi) |
| `ui/prize.gd` | Finestra "Premio ottenuto!" | [Account](Account.md#i-premi) |
| `net/deck_sync.gd` | I mazzi nell'account, uguali su ogni dispositivo | [Account](Account.md#i-mazzi-su-tutti-i-dispositivi) |
| `net/pulse.gd` | Dice al server che il gioco è aperto, per "Online adesso" | [Amministratore](Amministratore.md#la-linguetta-giocatori) |
| `net/story_sync.gd` | La Storia nell'account, un dispositivo alla volta | [Storia](Storia.md) |
| `net/tuning.gd` | Valori della Storia pubblicati per tutti o solo sul dispositivo | [Amministratore](Amministratore.md) |
| `account/server.py` | Servizio degli account | [Account](Account.md) |
| `account/test_server.py` | Le sue prove | [Test](Test.md) |
| `account/ladder.py` | La Scalata: tutti i conti | [Scalata](Scalata.md) |
| `account/test_ladder.py` | Le sue prove | [Test](Test.md) |
| `account/people.py` | Utenti, ospiti e storico per l'amministratore | [Amministratore](Amministratore.md) |
| `account/test_people.py` | Le sue prove | [Test](Test.md) |
| `account/gauth.py` | Entra con Google | [Account](Account.md#entra-con-google) |
| `account/fake_google.py`, `account/test_google.py` | Un Google finto per le prove, e le prove | [Test](Test.md) |
| `account/words.py` | Parole vietate in nomi e chat | [Account](Account.md#parole-vietate) |
| `account/test_words.py` | Le sue prove | [Test](Test.md) |

## `web/`

| File | Compito |
|---|---|
| `index.html` | Pagina che ospita il gioco |
| `privacy.html` | Quali dati si conservano |
| `termini.html` | Termini di servizio |
| `crediti.html` | Chi ha fatto cosa, e con quale IA |

## `shaders/`

Uno per effetto, descritti nella pagina [Shader](Shader.md): `nebula`, `table`, `slot`, `track`, `card`, `card_back`, `beam`, `impact`, `shield`, `shockwave`, `cosmic`, `rays`, `title`, `intro`, `intro_title`, `table3d`, `star`, `singularity`, `portrait`, `letters`. Versioni leggere: `nebula_lite`, `table_lite`, `card_lite`, `card_back_lite`.

## `tests/`

Descritti nella pagina [Test](Test.md): `run_tests.gd`, `simulate.gd`, `brain_test.gd`, `thinker_duel.gd`, `net_test.gd`, `play_ui.gd`, `flow_ui.gd`, `hover_ui.gd`, `drag_ui.gd`, `dolphin_ui.gd`, `attacks_ui.gd`, `deck_ui.gd`, `expert_ui.gd`, `story_test.gd`, `story_ui.gd`, `songs_ui.gd`, `intro_ui.gd`, `rules_ui.gd`, `confirm_ui.gd`, `window.gd`, `update_ui.gd`, `lobby_ui.gd`, `online_ui.gd`, `account_ui.gd`, `admin_ui.gd`, `gallery_ui.gd`.

## `tools/`: script da lanciare a mano

| File | Compito |
|---|---|
| `make_audio.py` | Sintetizza gli effetti sonori |
| `make_web_images.py` | Crea l'anteprima dei link e la favicon del sito |
| `story_texts.py` | Porta i testi della Storia in un file semplice da modificare, e li riporta in `data/story.json` |
| `make_small_cards.py` | Crea le immagini a metà misura |
| `make_decks.mjs` | Ha creato i primi 4 mazzi. Riscrive `decks.json`: non rilanciarlo, cancella gli 11 a tema |
| `make_wiki_cards.py` | Crea la pagina [Catalogo](Catalogo.md) leggendo dati ed effetti |
| `make_ladder.py` | Rifà `data/ladder.json` dai mazzi di base e dalla Storia |
| `import_cards.mjs` | Vecchia importazione dei dati delle carte, non più usata |

## `docs/`

| File | Compito |
|---|---|
| `REGOLE.md` | Regole applicate e interpretazioni |
| `AUDIO.md` | Elenco dei suoni |
| `CONTESTO.md` | Decisioni prese e cose in sospeso |
| `LEGGIMI.txt` | Istruzioni per chi riceve lo zip |
| `wiki/` | Il testo di questa wiki |

## `assets/`

| Cartella | Contenuto |
|---|---|
| `cards/`, `cards_small/` | Illustrazioni intere e a metà misura |
| `fonts/` | Metal Mania per i titoli, Chakra Petch per i testi |
| `audio/sfx/` | Effetti definitivi, che hanno la precedenza |
| `audio/placeholder/` | Effetti sintetizzati |
| `audio/songs/` | Le canzoni |

La pubblicazione (chiavi, server, script) sta in una cartella `deploy/` che resta solo sul PC di chi pubblica.
