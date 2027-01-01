# Architettura

## I quattro strati

```mermaid
flowchart TB
    subgraph L4["Schermate · ui/"]
        MAIN["main.gd<br/>menu e navigazione"] --> DS["duel_screen.gd<br/>il tavolo"]
    end
    subgraph L3["Rete · net/"]
        CL["client.gd"] <-- "WebSocket" --> SV["server.gd"]
        PR["protocol.gd"]
    end
    subgraph L2["Regole · core/"]
        DU["duel.gd"] <--> EF["effects.gd"]
        AI["ai_agent.gd"]
        CH["checker.gd"]
    end
    subgraph L1["Dati · data/"]
        CJ["cards.json"]
        DJ["decks.json"]
    end
    DS --> DU
    DS <--> CL
    SV --> DU
    PR -.- CL
    PR -.- SV
    DU --> L1
    SV <-- "HTTP" --> AC["account/server.py"]
```

**La regola da non rompere:** le frecce vanno solo verso il basso. `core/` non carica mai nulla da `ui/` o `net/`. Grazie a questo lo stesso motore gira:

| Dove | Chi decide | Chi ascolta gli eventi |
|---|---|---|
| Partita contro il computer | Tavolo (la persona) + IA | Tavolo |
| Partita online, sul server | Due `Player` collegati alla rete | La stanza, che li inoltra |
| Test e simulazioni | Due IA | Nessuno, oppure i controlli |

Nel client di una partita online **il motore non gira**: c'è un `Duel` fermo, che copia lo stato mandato dal server.

## Cosa succede giocando una carta

### Contro il computer

```mermaid
sequenceDiagram
    actor U as Tu
    participant T as Tavolo (duel_screen)
    participant D as Motore (duel)
    participant E as Effetti
    D->>T: choose_play: cosa giochi?
    T->>U: slot illuminati
    U->>T: trascini una carta
    T-->>D: {card, slot}
    D->>D: can_play: controllo
    D->>E: on_pay: costi aggiuntivi?
    D->>T: evento "place"
    T->>U: animazione e suono
    T-->>D: ho finito, prosegui
```

### Online

```mermaid
sequenceDiagram
    actor U as Tu
    participant T as Tavolo
    participant C as Client
    participant S as Server (Player + motore)
    participant V as Avversario
    S->>C: domanda "play" + fotografia
    C->>T: aggiorna la copia e chiedi
    U->>T: trascini una carta
    T->>C: {numero della carta, slot}
    C->>S: risposta
    S->>S: can_play: controllo
    S->>C: evento "place" + fotografia
    S->>V: evento "place" + fotografia, senza il nome della carta
```

Il tavolo usa le **stesse funzioni** nei due casi. Cambia solo chi gli porta domande ed eventi.

## Le cartelle

| Cartella | Contenuto | Pagina |
|---|---|---|
| `core/` | Motore, effetti, IA, catalogo, controlli | [Motore](Motore.md) |
| `data/` | Carte, mazzi di base, indirizzi dei server, versione | [Carte e mazzi](Carte-e-mazzi.md) |
| `ui/` | Tutto ciò che si vede e si sente | [Tavolo](Tavolo.md), [Schermate](Schermate.md) |
| `shaders/` | Programmi grafici: sfondi, carte, 3D, esplosioni | [Shader](Shader.md) |
| `net/` | Client, server e protocollo comune | [Online](Online.md) |
| `account/` | Servizio degli account, in Python | [Account](Account.md) |
| `web/` | Pagina che ospita il gioco nel browser | [Browser](Browser.md) |
| `assets/` | Illustrazioni, caratteri, suoni, canzoni | [Audio](Audio.md) |
| `tests/` | Prove automatiche | [Test](Test.md) |
| `tools/` | Script che generano file del progetto | [Indice dei file](File.md) |
| `docs/` | Regole, decisioni, suoni e questa wiki | |

## Punti d'ingresso

| Programma | Parte da |
|---|---|
| Il gioco | `ui/main.tscn`, che contiene solo lo script [ui/main.gd](../../ui/main.gd) |
| Il server di gioco | `net/server.tscn`, con [net/server.gd](../../net/server.gd) |
| Il servizio account | [account/server.py](../../account/server.py) |
| I test | Ogni file in `tests/`, con `--script` |

Le schermate **si costruiscono da codice**: le due scene `.tscn` sono solo punti di partenza. Si perde l'anteprima nell'editor, ma ogni dettaglio si legge e si confronta come testo.

## Dove si salvano le cose

| Cosa | Dove |
|---|---|
| Mazzi del giocatore | `user://mazzi.json` |
| Progressi della Storia | `user://storia.json` |
| Volumi, effetti grafici, canzoni spente | `user://impostazioni.cfg` |
| Nome, vista 3D, regole del Duello Libero e della Modalità esperto | `user://online.cfg` |
| Chiave d'accesso all'account | `user://account.cfg` |
| Utenti, mazzi salvati e storico online | Database SQLite sul server |

`user://` è la cartella personale che Godot assegna al gioco: aggiornarlo non la tocca.
