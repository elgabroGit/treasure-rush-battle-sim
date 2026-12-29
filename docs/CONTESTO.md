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
- Tre musiche di battaglia a rotazione, più menu ed editor. Gli effetti sonori sono sintetizzati (`tools/make_audio.py`) e all'utente piacciono così.
- Online su `treasure.elgabroweb.it`: stanze aperte (con richiesta all'host), solo su invito, nascoste. 90 secondi per mossa, 2 minuti per rientrare, rivincita.
- Windows (`build/TreasureRush-Windows.zip`) e Android (`build/android/TreasureRush.apk`, versione 1.1), che giocano insieme.

## Decisioni dell'utente
- Il passo del segnalino aumenta di 1 ogni 10 turni.
- Oltre 10 Token si mostra "18 × gemma" invece delle singole gemme.
- Il Delfino chiede se riordinare le proprie carte, quelle avversarie o nessuna.
- Music Danger tolta. Gli effetti sonori sintetizzati restano.
- Una sola copia per ogni carta Bianca.
- Le musiche in `assets/audio/music/` sono di Yu-Gi-Oh! Forbidden Memories: restano solo in locale, fuori da git, e l'utente vuole rifarle. Gli altri suoni vanno bene.

## Cose in sospeso
Da verificare:
- **Android su un telefono vero**: non risulta ancora provato. Guardare fluidità, leggibilità, audio. La schermata online nuova è stata provata solo in modalità telefono sul PC (`-- --touch`).
- "Chiedi di giocare" in un test non è partito una volta, mentre altre stanze si aprivano e chiudevano. Non si è ripetuto in 6 prove: causa sconosciuta.

Domande senza risposta dell'utente:
- Quali sono le liste ufficiali dei mazzi archetipo? Quelle in `data/decks.json` sono inventate.
- Dove carta stampata e dati non coincidono (tabella in `docs/REGOLE.md`), qual è il valore giusto?
- L'aumento del passo vale anche per l'effetto di Vyxion? Per ora sì.

Proposte non ancora decise:
- Guardare le partite in corso, senza rivelare le carte coperte.
- Formicidae, Fisk e il Canguro: scegliere lo scambio sul tavolo, come il Delfino, invece che da un elenco.
- Effetto cosmico anche quando Olam'Akhel batte una carta.
- Passaggi "Annulla blocco" di Windows nel LEGGIMI.
- Potenziamenti dello Shop.
- Riportare nel regolamento dell'app le regole nate qui: aumento del passo e limiti di copie.

Prima di pubblicare davvero il gioco: le musiche vengono da YouTube (`assets/audio/music/sources.tsv`) e serve averne i diritti. Per evitare l'avviso di Windows la strada consigliata era il Microsoft Store; per giocare tra amici non serve firmare.

Osservazione dalle simulazioni: tra mazzi di un solo colore, chi ha il vantaggio vince l'88-100% delle partite.

## L'utente sta imparando il codice
Vuole capire la logica degli effetti. Metodo: un concetto per volta, un esempio, poi una domanda a cui risponde cercando nel codice. Dare la soluzione completa solo se la chiede.

Punto a cui siamo arrivati: spiegato il giro di **Judas** (`23_BLUE`: rivelazione → `fight` → `compare` → `value` → `Effects.value`, 5 + 10 per una Verde in campo + 10 di vantaggio = 25).

**Domanda aperta, a cui non ha ancora risposto:** turno 1, scontri da sinistra. La sua Verde nello slot 1 perde prima che tocchi a Judas nello slot 2. Judas vale ancora 25 o 15, e perché? Da cercare in `fight()`, `field()` e `_cleanup()` di `core/duel.gd`. Non anticipare la risposta.
