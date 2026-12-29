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
| Accesso | `me`, `logout`, `password`, `email`, `verify`, `resend` |
| Profilo | `update`, `profile` |
| Mazzi e partite | `decks`, `save_decks`, `matches` |
| I tuoi dati | `export`, `delete` |
| Per giocare | `ticket` |
| Solo per il server di gioco | `/internal/ticket`, `/internal/match` |

## Il database

```mermaid
erDiagram
    users ||--o{ sessions : "ha aperti"
    users ||--o{ codes : "aspetta"
    users ||--o{ matches : "ha giocato"
    users {
        text username
        text email
        text pw "impronta"
        text name
        text shown "campi visibili"
        text decks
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
    matches {
        int winner
        int turns
        text reason
    }
```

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

## Privacy

- `shown` elenca cosa mostrare agli altri. **L'email non è tra le scelte possibili.**
- `export` restituisce tutto ciò che si sa di te.
- `delete` elimina l'account. Le partite restano nello storico dell'avversario, contro un "Giocatore eliminato".
- I registri del servizio non contengono indirizzi IP né email.

## Nel gioco

`net/account.gd` ha una sola funzione importante: `await ask("nome", dati)`. Risponde sempre con un dizionario; se contiene `error`, è già il testo da mostrare. Se il server dice che l'accesso è scaduto, dimentica la chiave.
