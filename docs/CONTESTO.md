# Contesto del progetto

Aggiornato al 29 dicembre 2026. Quando cambia qualcosa di importante, aggiorna questo file.

## Da dove nasce
Treasure Rush è un gioco di carte fisico, usato in una caccia al tesoro dal vivo a Forte Cavalli. L'app companion (Next.js) è in `C:\Users\gabri\Spazio\treasure-rush-companion`: da lì vengono regolamento (`app/regolamento/sections.ts`, la fonte più aggiornata), dati delle carte (`cards-data.json`) e illustrazioni. Questo progetto riproduce **solo i duelli**.

`node tools/import_cards.mjs <cartella companion>` riporta qui le carte modificate nell'app.

## Cosa c'è oggi
- 111 carte giocabili con i loro effetti, più le 8 Carte Vuoto. IA normale e facile.
- Editor dei mazzi: i mazzi di base non si modificano, quelli del giocatore stanno in `user://mazzi.json`. Codici da copiare e importare, statistiche. Massimo 3 copie per carta, **1 per le Bianche**.
- Carte giocabili con clic o trascinamento, anche per il riordino del Delfino.
- Attacchi su slot vuoto che crescono col Valore: fino a 10, 11-20, 21-98, 99 o più (effetto cosmico).
- **Canzoni dell'utente** (18, fatte con Suno, in `assets/audio/songs/`): menu, editor, battaglia, quasi vittoria, quasi sconfitta, fine partita. Dalle Opzioni si ascoltano e si spengono una per una. Elenco e regole in `ui/playlist.gd`. Gli effetti sonori sono sintetizzati (`tools/make_audio.py`) e all'utente piacciono così.
- **Vista 3D** del tavolo, con un pulsante durante il duello (anche online). La scelta viene ricordata.
- **Modalità esperto** dal menu: regole libere contro l'IA, "Controlla carte e motore" (dati delle carte e 200 partite casuali) e modalità debug: carte avversarie visibili, Token, segnalino e carte modificabili, spiegazione di ogni Valore, controlli a ogni mossa.
- **Avvio**: al posto del logo di Godot, titolo grande con uno swoosh sul vuoto cosmico che da blu diventa viola. Nel menu quattro carte a caso, una per colore.
- **Opzioni** dal menu e durante il duello: volumi, muto, vista 3D ed effetti grafici da spegnere sui dispositivi deboli.
- **Aggiornamenti**: il menu avvisa quando c'è una versione nuova su GitHub (`elgabroGit/treasure-rush-battle-sim`, pubblico). Su Windows si scarica e si installa da sola, su Android si apre il download dell'APK. Si pubblica con `deploy/pubblica-gioco.sh`.
- Online su `treasure.elgabroweb.it`: stanze aperte (con richiesta all'host), solo su invito, nascoste. 90 secondi per mossa, 2 minuti per rientrare, rivincita.
- **Browser**: `treasurerushgame.elgabroweb.it`, stesso gioco e stesso online.
- **Account** (dalla 1.4, obbligatori solo per l'online): nome utente, email, password; recupero via email, profilo con campi da mostrare o no, storico delle partite, mazzi da portare su altri dispositivi, esportazione ed eliminazione dei dati.
- Windows (`build/TreasureRush-Windows.zip`) e Android (`build/android/TreasureRush.apk`, versione 1.4), che giocano insieme.

## Decisioni dell'utente
- Il passo del segnalino aumenta di 1 ogni 10 turni.
- Oltre 10 Token si mostra "18 × gemma" invece delle singole gemme.
- Il Delfino chiede se riordinare le proprie carte, quelle avversarie o nessuna.
- Music Danger tolta. Gli effetti sonori sintetizzati restano.
- Una sola copia per ogni carta Bianca.
- Formicidae, Fisk e il Canguro scelgono le carte sul tavolo, come il Delfino.
- Rework delle carte e carte nuove si fanno dopo il simulatore. In futuro il gioco dovrebbe diventare una campagna.
- Le vecchie musiche di Yu-Gi-Oh! Forbidden Memories (`assets/audio/music/`) non si usano più: restano solo sul PC dell'utente, fuori da git e dalle build.
- Dopo un tema di battaglia non parte mai la sua variante. Musica di tensione sotto il 25% dei passi rimanenti.

## Cose in sospeso
Da verificare:
- **Pubblicazione della 1.4**: account, server, sito e Release vanno pubblicati insieme, in quest'ordine. Serve una casella email da cui spedire i codici.
- Gioco nel browser su un telefono vero e su Safari/iPhone (provato in Chrome sul PC, anche simulando un telefono).
- **Vista 3D su un telefono vero**: provata solo sul PC in modalità telefono. Guardare la fluidità.
- La scelta sul tavolo di Formicidae, Fisk e Canguro funziona online solo dopo aver aggiornato il server; fino ad allora compare il vecchio elenco. `PROTOCOL` non è cambiato.
- **Android su un telefono vero**: non risulta ancora provato. Guardare fluidità, leggibilità, audio. La schermata online nuova è stata provata solo in modalità telefono sul PC (`-- --touch`).
- **Su un telefono vero** anche: Opzioni, effetti spenti e aggiornamento dell'APK.
- "Chiedi di giocare" in un test non è partito una volta, mentre altre stanze si aprivano e chiudevano. Non si è ripetuto in 6 prove: causa sconosciuta.

Domande senza risposta dell'utente:
- 15 carte costano più dei 10 Token iniziali e quasi non si giocano: sono pensate per avere più Token?
- Serpente del Sogno: la carta dice "per questa partita", il gioco lo applica per un round. Qual è giusto?
- Djiin-Tech .EXE chiede "Esprimi un desiderio?" ma non ha effetto: cosa deve fare?
- Quali sono le liste ufficiali dei mazzi archetipo? Quelle in `data/decks.json` sono inventate.
- Dove carta stampata e dati non coincidono (tabella in `docs/REGOLE.md`), qual è il valore giusto?
- L'aumento del passo vale anche per l'effetto di Vyxion? Per ora sì.

Proposte non ancora decise:
- Guardare le partite in corso, senza rivelare le carte coperte.
- Effetto cosmico anche quando Olam'Akhel batte una carta.
- Passaggi "Annulla blocco" di Windows nel LEGGIMI.
- Potenziamenti dello Shop.
- Riportare nel regolamento dell'app le regole nate qui: aumento del passo e limiti di copie.

Prima di pubblicare davvero il gioco: controllare che il piano Suno con cui sono state create le canzoni permetta l'uso commerciale. Per evitare l'avviso di Windows la strada consigliata era il Microsoft Store; per giocare tra amici non serve firmare.

Osservazione dalle simulazioni: tra mazzi di un solo colore, chi ha il vantaggio vince l'88-100% delle partite.

## L'utente sta imparando il codice
Vuole capire la logica degli effetti. Metodo: un concetto per volta, un esempio, poi una domanda a cui risponde cercando nel codice. Dare la soluzione completa solo se la chiede.

Punto a cui siamo arrivati: spiegato il giro di **Judas** (`23_BLUE`: rivelazione → `fight` → `compare` → `value` → `Effects.value`, 5 + 10 per una Verde in campo + 10 di vantaggio = 25).

**Domanda aperta, a cui non ha ancora risposto:** turno 1, scontri da sinistra. La sua Verde nello slot 1 perde prima che tocchi a Judas nello slot 2. Judas vale ancora 25 o 15, e perché? Da cercare in `fight()`, `field()` e `_cleanup()` di `core/duel.gd`. Non anticipare la risposta.
