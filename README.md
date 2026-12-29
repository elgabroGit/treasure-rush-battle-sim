# Treasure Rush

Duelli di carte contro il computer e online, tra Windows, Android e browser.

- **Gioca subito nel browser:** https://treasurerushgame.elgabroweb.it
- **Scarica per Windows o Android:** [ultima versione](https://github.com/elgabroGit/treasure-rush-battle-sim/releases/latest)

Contro il computer si gioca senza account. Per l'online ne serve uno, gratuito: vale su tutti i dispositivi e conserva profilo, mazzi e partite.

Dal gioco scaricato gli aggiornamenti si installano dal menu; nel browser c'è sempre l'ultima versione.

## Per chi guarda il codice
Godot 4.8. Apri la cartella nell'editor e premi F5.

- `core/` motore delle regole, effetti e IA, senza grafica
- `net/` online: `server.gd` (stanze e partite), `client.gd`, `protocol.gd` (cosa vede ogni giocatore)
- `account/` account dei giocatori (Python, senza dipendenze)
- `web/` pagina del gioco nel browser
- `ui/` menu, tavolo, editor dei mazzi
- `data/` carte e mazzi di base (i mazzi dei giocatori stanno in `user://mazzi.json`)
- `shaders/` sfondo, tavolo, carte, segnalino, impatti
- `assets/audio/` suoni e musica, vedi `docs/AUDIO.md`
- `docs/CONTESTO.md` storia, decisioni e cose in sospeso
- `docs/REGOLE.md` regole applicate e interpretazioni

Aggiornare le carte dal companion: `node tools/import_cards.mjs <cartella treasure-rush-companion>`

### Test
    godot --headless --path . --script res://tests/run_tests.gd
    godot --headless --path . --script res://tests/run_tests.gd -- fuzz 0 500
    godot --headless --path . --script res://tests/simulate.gd -- 100
    godot --path . --script res://tests/play_ui.gd -- <cartella schermate>
    godot --path . --audio-driver Dummy --script res://tests/hover_ui.gd
    godot --path . --audio-driver Dummy --script res://tests/drag_ui.gd -- [--touch] <cartella schermate>
    godot --path . --audio-driver Dummy --script res://tests/deck_ui.gd -- <cartella schermate>
    godot --path . --audio-driver Dummy --script res://tests/attacks_ui.gd -- <cartella schermate>

### Online
Il gioco si collega all'indirizzo in `data/server.json`. Se cambiano regole, effetti o messaggi, aumenta `PROTOCOL` in `net/protocol.gd`.

Prova in locale, server e poi due finestre:

    godot --headless --path . res://net/server.tscn
    godot --path . -- --server=ws://127.0.0.1:8787

Così gli account non servono. Per provare anche quelli vedi `deploy/test.sh` e `tests/account_ui.gd`.

### Prossimi passi
1. Liste ufficiali dei mazzi archetipo
2. Potenziamenti (Ricarica del Vuoto, Mano del Mercante, Bombardamento, Contrattacco Sfumato)
3. Sostituire i suoni provvisori (elenco in `docs/AUDIO.md`)

### Android e pubblicazione
Vedi `deploy/DEPLOY.md` (cartella solo locale).

### Build per Windows
    godot --headless --path . --export-release Windows build/TreasureRush/TreasureRush.exe

Poi comprimi `build/TreasureRush` (con `docs/LEGGIMI.txt` e la cartella `licenze`).
