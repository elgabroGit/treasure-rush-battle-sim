# Panoramica dell'online

File: [net/protocol.gd](../../net/protocol.gd) (ciò che server e client condividono), [net/client.gd](../../net/client.gd), [net/lobby.gd](../../net/lobby.gd). Il server ha una [pagina sua](Server.md).

## I programmi in gioco

```mermaid
flowchart LR
    G1["Gioco<br/>Windows, Android, browser"] -- "WebSocket cifrato" --> N["nginx"]
    G1 -- "HTTPS /api" --> N
    N --> S["Server di gioco<br/>net/server.gd"]
    N --> A["Account<br/>account/server.py"]
    S -- "/internal, con chiave" --> A
    A --> DB[("SQLite")]
```

Server di gioco e account sono separati: se uno si ferma, l'altro continua. nginx sta davanti, gestisce la cifratura e lascia passare solo gli indirizzi pubblici.

## I messaggi

Ogni messaggio è un dizionario, con il tipo in `t`. Si usa il formato binario di Godot, con una funzione di lettura che **non crea mai oggetti**: un pacchetto malevolo può contenere solo dati.

### La chat

`ui/chat.gd` la mostra, `say()` di `net/client.gd` manda, il server ripulisce e inoltra. Regole:
- Al massimo 200 caratteri, e 8 messaggi ogni 10 secondi. Il server controlla da solo: un client modificato non può superarli.
- Passa dalla stessa coda degli eventi (`post`), quindi chi perde la linea riceve i messaggi quando rientra.
- Nessuno salva i messaggi. Ognuno può silenziare l'avversario.
- Le [parole vietate](Account.md#parole-vietate) diventano asterischi sul server, prima di partire: nessuno dei due giochi deve saperle.
- Il testo si scrive con `add_text`, mai come formattazione: altrimenti un giocatore potrebbe inserire immagini o collegamenti.
- Le versioni vecchie ignorano `chat`, perciò `PROTOCOL` non è cambiato. Ogni gioco dice al server se ha la chat, così l'altro viene avvisato se non può essere letto.

### Dal gioco al server

| `t` | Significato |
|---|---|
| `list` | Mandami l'elenco delle stanze e tienimelo aggiornato |
| `create` | Crea una stanza: regole, visibilità, mazzo, biglietto |
| `join` | Entro con questo codice |
| `knock` | Chiedo di entrare in una stanza aperta |
| `admit` | Accetto o rifiuto una richiesta |
| `answer` | Risposta a una domanda della partita |
| `rematch` | Voglio la rivincita |
| `chat` | Un messaggio per l'avversario |
| `resume` | Mi era caduta la linea: rientro |
| `leave` | Esco |
| `ladder` | Cerco un avversario per la [Scalata](Scalata.md) |
| `ban`, `deck` | Scalata: la carta che banno, il mazzo ritoccato |

### Dal server al gioco

| `t` | Significato |
|---|---|
| `rooms` | L'elenco delle stanze |
| `room` | Sei in una stanza: codice e chiave per rientrare |
| `waiting`, `knock`, `unknock` | Richiesta inviata, ricevuta, ritirata |
| `start` | Comincia: regole, avversario, prima fotografia |
| `chat` | Un messaggio dell'avversario |
| `ask` | Domanda: tipo, informazioni, fotografia |
| `ev` | Evento, con fotografia |
| `seeking` | Scalata: sto cercando un avversario. `bots` dice se può arrivarne uno finto |
| `ban`, `bans` | Scalata: scegli il ban; ecco i ban e il mazzo da ritoccare |
| `clock` | Quanto tempo resta all'avversario: `secs` per la mossa, `left` per il turno, -1 quando non sta scegliendo |
| `time` | Il proprio tempo esatto, dopo `seen` (domanda comparsa) o `clock` (il gioco era fermo) |
| `peer` | L'avversario ha perso o ripreso la linea |
| `resumed`, `gone`, `error` | Rientrato, partita chiusa, rifiuto |

## Ognuno vede solo il suo

### `View`, sul server

Ce n'è una per giocatore. Fa tre cose:

1. **Gira il tavolo.** Per te sei sempre il giocatore 0, in basso. Lati, slot, segnalino e vincitore vengono invertiti per l'altro.
2. **Nasconde.** Una carta coperta dell'avversario diventa solo "una carta". La sua mano e i mazzi sono numeri.
3. **Dà un numero alle carte visibili** (`alias`), per poterne parlare.

### Le fughe di informazioni

Togliere il nome non basta. Ecco i casi che abbiamo chiuso:

| Cosa si sarebbe potuto capire | Come | Rimedio |
|---|---|---|
| Quale carta è stata rigiocata | Il numero di una carta tornata in mano era sempre lo stesso | Il numero si perde quando la carta esce dalla vista |
| Il costo di una carta coperta | I Token calavano appena posata | Restano fermi (`frozen`) fino alla rivelazione |
| L'ordine del mazzo | L'elenco di scelta seguiva la pila | Le carte sono in ordine di codice |
| Le scelte segrete | L'evento `choice` riportava il testo | `View.event` lo toglie se la carta è coperta |

> Per ogni messaggio nuovo la domanda è: **cosa potrebbe dedurne un avversario che legge tutto?**

### `Mirror`, nel client

Tiene un `Duel` che non gira e lo allinea alla fotografia. Il tavolo lo legge come se fosse vero, e può chiamarci sopra `value` o `can_play`. Le carte che conosce già restano **lo stesso oggetto**: così sullo schermo si spostano, invece di sparire e ricomparire.

## Se cade la linea

```mermaid
sequenceDiagram
    participant C as Client
    participant S as Server
    S->>C: messaggio 41
    S-xC: messaggio 42 (perso)
    Note over C: linea caduta, riprova ogni 2 secondi
    C->>S: resume, ho ricevuto fino a 41
    S->>C: resumed
    S->>C: messaggio 42
    C->>S: ripeto l'ultima risposta, se non era arrivata
```

- I messaggi di partita sono numerati (`seq`). Il server tiene quelli non confermati.
- Il client scarta quelli già visti, il server ignora le risposte a domande vecchie: ripetere non fa danni.
- Per rientrare ci sono 2 minuti. L'orologio della mossa si ferma nel frattempo, quello del turno della Scalata no.

## Le versioni

`P.version()` unisce il numero `PROTOCOL` e l'impronta di `cards.json`. Se client e server non coincidono, il collegamento è rifiutato con l'invito ad aggiornare. Meglio un messaggio chiaro che una partita con regole diverse.

`PROTOCOL` aumenta quando cambiano regole, effetti o messaggi esistenti. Non serve per messaggi nuovi che le versioni vecchie possono ignorare.

## `lobby.gd`

Un collegamento separato, solo per l'elenco. Chi guarda non occupa il posto di chi gioca, e se si interrompe riprova da solo ogni 3 secondi.
