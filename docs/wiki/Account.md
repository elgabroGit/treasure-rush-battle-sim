# Account

File: [account/server.py](../../account/server.py) (servizio), [net/account.gd](../../net/account.gd) (client), [ui/account.gd](../../ui/account.gd) (schermata).

Usa solo la libreria standard di Python e un database SQLite. Non conosce le carte: si può riusare quasi com'è per un altro gioco.

```bash
python account/server.py --port 8788 --db account.db --mail-dir posta   # prova: le email diventano file
python account/test_server.py
```

## Come è fatto

Ogni richiesta è un POST con dentro del JSON. L'indirizzo decide la funzione: `/api/login` chiama `api_login`. Se qualcosa non va si solleva `Bad("testo")`, e quel testo arriva al giocatore.

| Gruppo | Richieste |
|---|---|
| Senza accesso | `register`, `login`, `forgot`, `reset` |
| Con Google | `ways`, `google_poll`, `google_register`, e le pagine `/api/google_go`, `/api/google`, `/api/google_yes` |
| Accesso | `me`, `logout`, `password`, `email`, `verify`, `resend` |
| Profilo | `update`, `avatar`, `profile` |
| Mazzi e partite | `decks`, `save_decks`, `matches` |
| Storia | `story_open`, `story_save`, `story_ping`, `story_close` |
| I tuoi dati | `export`, `delete` |
| Per giocare | `ticket` |
| Solo per il server di gioco | `/internal/ticket`, `/internal/match`, `/internal/live` |

## Il database

```mermaid
erDiagram
    users ||--o{ sessions : "ha aperti"
    users ||--o{ codes : "aspetta"
    users ||--o{ matches : "ha giocato"
    users ||--o| stories : "la sua Storia"
    users {
        text username
        text email
        text pw "impronta, vuota con il solo Google"
        text google "numero dell'account Google"
        int accepted "quando ha accettato i termini"
        text name
        text shown "campi visibili"
        text decks
        text avatar "numero di una carta"
        text awards "premi e date"
        text badge "premio accanto al nome"
        text news "premi da annunciare"
    }
    sessions {
        text hash "impronta della chiave"
        int seen
    }
    codes {
        text kind "verify o reset"
        text hash
        int expires
        int tries
    }
    stories {
        text data "il salvataggio"
        int rev "quante volte e' cambiato"
        text owner "impronta del permesso di scrivere"
        int seen
    }
    matches {
        int winner
        int turns
        text reason
    }
```

## Entra con Google

File: [account/gauth.py](../../account/gauth.py). Il gioco gira su Windows, Android e browser, ma Google vuole una pagina web. Perciò l'accesso si fa nel browser, e il gioco aspetta la risposta dal server.

```mermaid
sequenceDiagram
    participant G as Gioco
    participant B as Browser
    participant A as Account
    participant O as Google
    Note over G: inventa una chiave segreta
    G->>B: apre google_go con l'impronta della chiave
    B->>A: google_go
    A-->>B: vai da Google
    B->>O: scelgo il mio account
    O-->>B: torna ad /api/google con un codice
    B->>A: /api/google
    A->>O: il codice è valido? (con il segreto)
    O-->>A: email e numero dell'account
    A-->>B: "Sei tu?" e quattro cifre
    B->>A: Sì, entra
    G->>A: google_poll, con la chiave
    A-->>G: accesso, oppure "scegli il nome utente"
```

- **Le quattro cifre** compaiono nel gioco e nella pagina. Se qualcuno ti manda un suo collegamento per entrare al posto tuo, le cifre non sono quelle che vedi tu.
- A Google si chiedono solo `openid email`. La password di Google non passa mai da qui.
- Si riconosce l'account dal numero dato da Google (`sub`), non dall'email, che può cambiare.
- **Niente doppioni:** se l'email è già di un account del gioco, Google si collega a quello solo se l'email è confermata da entrambe le parti. Altrimenti un estraneo potrebbe iscriversi con la tua email e aspettarti dentro.
- Il segreto sta solo sulla VPS: lo chiede `sudo treasure-google`. Finché manca, `ways` risponde di no e il tasto non compare.
- Chi entra solo con Google non ha una password. Per cambiare email, aggiungere una password o eliminare l'account deve essere entrato da meno di 15 minuti.

Per creare un account, con o senza Google, bisogna dichiarare di avere almeno 14 anni o il permesso di un genitore e accettare i [termini](../../web/termini.html). Il server salva quando.

## Parole vietate

File: [account/words.py](../../account/words.py). Vale per tutto ciò che un giocatore può scrivere:

| Dove | Cosa succede |
|---|---|
| Nome utente, nome, descrizione, città, carta preferita, mazzi della Scalata | Il server rifiuta e dice quale campo correggere |
| Mazzi normali | Si sincronizzano da soli, quindi il nome viene coperto con asterischi (`veil_names`) e il gioco lo riprende al controllo dopo |
| Chat | Asterischi |
| Testi scritti prima che la parola fosse vietata | Agli altri arrivano coperti (`veil`): profilo, classifica, storico, duelli |

I mazzi di chi gioca senza account restano sul dispositivo e non li vede nessun altro: lì non c'è controllo.

| Voce | Cosa blocca |
|---|---|
| `culo` | Solo quella parola: "calcolo" e "ridicolo" passano |
| `troiett*` | Tutto ciò che comincia così |
| `*cazz*` | Anche dentro altre parole |

Le grafie simili si riconoscono da sole: accenti, numeri al posto delle lettere ("c4zzo"), lettere ripetute, punti in mezzo. Ogni voce diventa un'espressione regolare, scritta in modo da valere sia in Python sia in Godot: il server di gioco la chiede ogni 5 minuti (`/internal/words`) e non ha un elenco suo. L'elenco si cambia dal [pannello amministratore](Amministratore.md#parole-vietate).

## La Storia, un dispositivo alla volta

Il salvataggio è uno solo per giocatore. Per scriverlo serve un permesso (`lease`), che si riceve aprendo la Storia.

```mermaid
sequenceDiagram
    participant P as PC
    participant A as Account
    participant T as Telefono
    P->>A: story_open
    A-->>P: permesso 1 e salvataggio
    P->>A: story_save, a ogni mossa
    T->>A: story_open
    A-->>T: è già aperta su un PC
    Note over T: avviso: "Continua qui?"
    T->>A: story_open, con take
    A-->>T: permesso 2 e ultimo salvataggio
    P->>A: story_save, col permesso 1
    A-->>P: hai perso il posto
    Note over P: la Storia qui si interrompe
```

- Il permesso vecchio non vale più, quindi due dispositivi non possono mai scrivere insieme.
- Chi gioca dice "sono ancora qui" ogni 40 secondi (`story_ping`). Dopo 2 minuti di silenzio il posto è libero, senza avviso.
- Uscire dalla Storia libera subito il posto (`story_close`).

La Storia, dal lato del gioco, è in [net/story_sync.gd](../../net/story_sync.gd): vedi [Storia](Storia.md#dove-si-salva).

## Il biglietto

```mermaid
sequenceDiagram
    participant G as Gioco
    participant A as Account
    participant S as Server di gioco
    G->>A: ticket, con la mia chiave
    A-->>G: biglietto
    G->>S: create, join o knock, col biglietto
    S->>A: di chi è?
    A-->>S: numero e nome
    Note over A: il biglietto non vale più
    S->>A: a fine partita: chi ha vinto
```

Il server di gioco non vede mai la chiave d'accesso, e il gioco non può dichiarare da solo chi è o chi ha vinto.

## Sicurezza, in parole semplici

| Scelta | Perché |
|---|---|
| Della password resta solo un'impronta scrypt, con un sale diverso per ognuno | Anche rubando il database non si leggono le password. Scrypt è lento apposta: provarle tutte costa troppo |
| Anche chiavi d'accesso, biglietti e codici sono impronte | Chi legge il database non può entrare al posto di qualcuno |
| Stesso errore per "utente inesistente" e "password sbagliata", con lo stesso tempo di risposta | Non si scopre chi è iscritto |
| "Password dimenticata" risponde sempre allo stesso modo | Come sopra |
| Limiti ai tentativi, per indirizzo e per utente | Niente password provate a raffica |
| Codici da 6 cifre: 30 minuti, 5 tentativi, una volta sola | Sono corti, quindi devono durare poco |
| La nuova email vale solo dopo il codice | Un errore di battitura non fa perdere l'account |
| Recuperare la password chiude tutti gli accessi | Chi la conosceva resta fuori |

Il servizio distribuisce anche i valori della Storia scelti dal [pannello amministratore](Amministratore.md): `tuning` li legge chiunque, `admin_login`, `admin_save` e `admin_undo` chiedono la password scelta sulla VPS.

## Privacy

- `shown` elenca cosa mostrare agli altri. **L'email non è tra le scelte possibili.**
- `export` restituisce tutto ciò che si sa di te.
- `delete` elimina l'account. Le partite restano nello storico dell'avversario, contro un "Giocatore eliminato".
- I registri del servizio non contengono indirizzi IP né email.

## Nel gioco

`net/account.gd` ha una sola funzione importante: `await ask("nome", dati)`. Risponde sempre con un dizionario; se contiene `error`, è già il testo da mostrare. Se il server dice che l'accesso è scaduto, dimentica la chiave.

## Immagine e premi

L'immagine del profilo è l'illustrazione di una carta, anche di una Carta Vuoto: nel database c'è solo il suo numero, e il gioco la ritaglia tonda con `shaders/portrait.gdshader`. Così non servono file caricati dai giocatori.

### Il profilo si salva da solo

Dalla 3.2.5 non c'è un tasto: `_keep` di `ui/account.gd` salva poco dopo ogni modifica, cambiando pagina e uscendo. La richiesta la fa `keep_profile` di `net/account.gd`, che resta viva anche se la schermata si chiude. Se un testo non è accettato, la pagina lo dice e resta valido quello di prima.

### Il profilo in una finestra

Toccando l'immagine di un giocatore (elenco delle partite, richieste, classifica, Card Ban Phase, duello) si apre `ui/player_card.gd`. `PlayerCard.link(nodo, schermata, look, nome)` rende toccabile un nodo; `look.user`, il nome utente, arriva dal server insieme all'immagine.

I dati sono quelli di `api_profile`, che toglie i Token e ciò che il giocatore ha scelto di nascondere. Il proprio profilo fa la stessa richiesta, quindi si vede esattamente come lo vedono gli altri. Di un bot si mostrano solo rank e punti.

La carta preferita è un testo libero. Se coincide con il nome di una carta, la finestra mostra anche la carta.

### Le partite contate

Due righe, nel proprio profilo e in quello visto dagli altri: **Scalata** (`ladder_badge`, BOT compresi) e **Stanze online** (`stats`, solo partite libere tra persone). Un duello della Scalata tra due persone sta anche in `matches`, per lo storico: il server di gioco lo segna con `ladder` nelle regole, così non si conta due volte.

### I premi

I premi li decide il server, mai il gioco. Nomi, testi e disegni stanno invece in [core/prizes.gd](../../core/prizes.gd).

- **Storia:** a ogni salvataggio `award()` controlla le condizioni di `AWARDS`.
- **Scalata:** `ladder_prizes()` confronta i numeri del giocatore con `PRIZE` e `SETS` di `account/ladder.py`, a ogni modifica della sua riga.

`give()` scrive la data dei premi nuovi. Un premio vinto non si toglie. I nuovi restano anche nella colonna `news`, che accompagna ogni risposta del server finché il gioco non li ha annunciati (`news_seen`). L'annuncio è [ui/prize.gd](../../ui/prize.gd): `_announce()` di `ui/main.gd` aspetta che non ci siano duelli, bustine o altre finestre.

**Il premio accanto al nome** è uno solo. La scelta sta nella colonna `badge`: un premio vinto, `rank`, `none`, oppure vuota. Vuota vuol dire automatica: il premio finale, poi la stella più difficile, altrimenti il rank. `badge()` in `account/server.py` decide cosa si vede davvero, e `Awards.chosen` lo disegna. Dove il rank c'è già (classifica, duelli della Scalata) non si ripete.

`Awards.explain` aggiunge la spiegazione a un disegno: con il mouse è un suggerimento, con il dito compare tenendo premuto.

Il server di gioco riceve immagine, premi e premio scelto insieme al biglietto e li mette nell'elenco delle stanze (`looks`), nelle richieste e nel messaggio `start` (`look`). Le versioni vecchie del gioco li ignorano. Li disegna [ui/awards.gd](../../ui/awards.gd).

## I mazzi su tutti i dispositivi

File: [net/deck_sync.gd](../../net/deck_sync.gd). Il server conserva solo l'ultimo elenco dei mazzi; il confronto lo fa il gioco.

Con due elenchi diversi non si può sapere se un mazzo è nuovo da una parte o eliminato dall'altra. Per questo il dispositivo tiene anche una terza copia, `base`: com'erano i mazzi l'ultima volta che tutto coincideva.

| Rispetto a `base` | Risultato |
|---|---|
| Cambiato, aggiunto o eliminato da una parte sola | Vale quella parte |
| Modificato di qua, eliminato di là | Resta la modifica |
| Modificato in modo diverso da entrambe le parti | Si tengono tutti e due, il secondo con un numero nel nome |

Il controllo parte all'avvio, dopo l'accesso, a ogni mazzo salvato, tornando al menu o al gioco. Senza connessione i mazzi restano sul dispositivo e partono la volta dopo. Un mazzo con carte che questa versione non conosce non si vede, ma nell'account resta com'è.

I mazzi sul dispositivo sono di chi ha fatto l'ultimo accesso: se entra un altro account, i primi si mettono da parte e tornano con il loro proprietario.
