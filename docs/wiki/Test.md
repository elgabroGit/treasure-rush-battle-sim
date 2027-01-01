# Test

```bash
godot --headless --path . --script res://tests/run_tests.gd                 # regole
godot --headless --path . --script res://tests/run_tests.gd -- fuzz 0 500   # partite casuali
godot --headless --path . --script res://tests/simulate.gd -- 100           # bilanciamento
godot --path . --audio-driver Dummy --script res://tests/play_ui.gd         # interfaccia
python account/test_server.py                                               # account
```

## Quattro livelli

```mermaid
flowchart TB
    A["Regole<br/>veloci, precise"] --> B["Partite casuali<br/>trovano ciò che non hai previsto"]
    B --> C["Rete<br/>due giocatori finti e un server vero"]
    C --> D["Interfaccia<br/>clic veri in finestre vere"]
```

| File | Cosa verifica |
|---|---|
| `run_tests.gd` | Scontri, colori, Token, effetti di singole carte, passo, Blocco. Con `fuzz`, centinaia di partite |
| `simulate.gd` | Non è una prova: stampa chi vince tra tutti i mazzi |
| `brain_test.gd` | IA che ragiona: copia del duello, carte segrete, ripresa nella Storia |
| `thinker_duel.gd` | Non è una prova: misura quanto vince l'IA che ragiona contro la normale |
| `net_test.gd` | Partite intere, rivincita, rientro, tempo scaduto. Controlla ogni messaggio ricevuto in cerca di segreti |
| `play_ui.gd` | Una partita completa attraverso lo schermo |
| `hover_ui.gd` | Due partite col mouse che passa di continuo sulle carte |
| `drag_ui.gd` | Trascinamenti, e gli stessi col tocco |
| `dolphin_ui.gd` | Riordino delle carte, scelta dello slot sul tavolo, elenco degli scarti |
| `attacks_ui.gd` | Fotografa i quattro livelli di attacco e controlla che i più forti vadano a x1 anche nei duelli veloci |
| `deck_ui.gd` | Editor dei mazzi e codici |
| `free_ui.gd` | Menu e Duello Libero: modalità veloci, salvate e ricordate |
| `ladder_ui.gd` | Scalata: tutte le schermate, ban, duello con un bot, risultato |
| `ladder_bots_ui.gd` | Scalata con i bot spenti e riaccesi durante la ricerca |
| `ladder_test.gd` | Scalata senza grafica: coda, ban, riconnessione, risultati |
| `expert_ui.gd` | Opzioni, Modalità esperto, debug, vista 3D |
| `story_test.gd` | Storia: 20.000 bustine contate, mazzo, salvataggio, duelli con tutti i 21 avversari |
| `story_ui.gd` | Storia dalla presentazione al finale, con clic e tocchi |
| `songs_ui.gd` | Rotazione delle canzoni, tensione, anteprime |
| `intro_ui.gd` | Avvio completo e saltato |
| `tutorial_ui.gd` | Tutto il tutorial con clic veri, provando anche a disobbedire |
| `rules_ui.gd` | Pagina "Come si gioca", dal menu e in duello |
| `confirm_ui.gd` | Conferma e annulla, pannelli del telefono, lettura, chat |
| `flow_ui.gd` | Verso degli scontri (frecce e scia, in 2D, 3D e per chi è ospite online) e sfondo che cambia se vinci o perdi |
| `window.gd` | Non è una prova: dà alla finestra la misura giusta. Con `TESTI=1 bash deploy/test.sh` segnala (`TAGLIATO`) ogni testo che perde righe o esce dal suo riquadro nelle schermate aperte dalle prove |
| `update_ui.gd` | Aggiornamento, con un finto GitHub sul PC |
| `lobby_ui.gd` | Stanze, richieste, rifiuti |
| `online_ui.gd` | Due finestre di gioco una contro l'altra |
| `deck_sync_test.gd` | Mazzi nell'account: due dispositivi, eliminazioni, conflitti, assenza di connessione |
| `story_sync_ui.gd` | Storia nell'account: due dispositivi insieme, assenza di connessione |
| `gallery_ui.gd` | Bacheca "Tutte le carte" |
| `admin_ui.gd` | Pannello amministratore: accesso, modifiche, prova di una sfida, pubblicazione |
| `account_ui.gd` | Registrazione, accesso, profilo, risultati salvati |
| `account/test_server.py` | Password, codici, biglietti, privacy, limiti |
| `account/test_ladder.py` | Scalata: Token, bustine, negozio, Officina, regole, bot |
| `account/test_people.py` | Elenco di utenti e ospiti, storico, scadenza degli IP |
| `account/test_google.py` | Accesso con un Google finto: collegamento, doppioni, risposte false, codici |
| `account/test_words.py` | Parole vietate e grafie simili, senza bloccare quelle innocue |

## Come si prova un'interfaccia

I test costruiscono eventi del mouse o del tocco e li consegnano alla finestra, come farebbe il sistema. Poi guardano lo stato del gioco. Con una cartella come argomento salvano anche immagini da controllare a occhio.

## Regole per i test

- **Mai scrivere nei file del giocatore.** Mazzi, impostazioni, account e profilo hanno un percorso che i test cambiano prima di partire.
- **Niente rete vera.** Server, account e GitHub finti girano sul PC.
- `--audio-driver Dummy` evita i suoni.
- Aprono finestre vere: cambiare finestra mentre girano può far perdere un clic.

## Scrivere un test di regole

```gdscript
var d := duel()                                # duello vuoto
var a := put(d, 0, 0, "19_BLUE", true)         # giocatore 0, slot 0, scoperta
var b := put(d, 1, 0, "14_RED", true)
await battle(d)                                # solo gli scontri
ok(d.marker == 1, "cosa deve succedere")
```

Gli aiuti `duel`, `put`, `battle` e `ok` sono in cima a [tests/run_tests.gd](../../tests/run_tests.gd).
