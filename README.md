# Treasure Rush

Gioco di duelli a carte fatto con **Godot 4.8**: contro il computer e online, tra Windows, Android e browser.

| | |
|---|---|
| **Gioca nel browser** | https://treasurerushgame.elgabroweb.it |
| **Scarica per Windows o Android** | [ultima versione](https://github.com/elgabroGit/treasure-rush-battle-sim/releases/latest) |

C'è anche una **modalità Storia**: apri le bustine, componi il mazzo e supera 21 sfide. Con un account i progressi ti seguono su ogni dispositivo.

Contro il computer si gioca senza account. Per l'online ne serve uno gratuito, uguale su tutti i dispositivi.

Questo documento spiega **come è costruito**, perché possa servire da spunto per altri giochi di carte. Qui c'è la panoramica; ogni file, pattern e carta è descritto nel dettaglio nella [documentazione completa](docs/wiki/Home.md).

**Indice:** [Il gioco in breve](#il-gioco-in-breve) · [Le idee principali](#le-idee-principali) · [Architettura](#architettura) · [Il motore](#il-motore) · [Gli effetti](#gli-effetti-delle-carte) · [Gli agenti e l'IA](#gli-agenti-chi-decide) · [L'interfaccia](#linterfaccia) · [L'online](#lonline) · [Gli account](#gli-account) · [Browser](#versione-browser) · [Test](#test-e-controlli) · [Ricette](#ricette) · [Usarlo per un altro gioco](#usarlo-per-un-altro-gioco) · [Avviare il progetto](#avviare-il-progetto) · [Chi ha fatto cosa](#chi-ha-fatto-cosa)

---

## Il gioco in breve

Due giocatori, tre slot a testa, un segnalino al centro. Vince chi lo porta dalla propria parte.

1. **Pesca**: fino a 6 carte in mano, scegliendo quante sono Carte Vuoto (scudi gratuiti, ma limitati).
2. **Posizionamento**: a turno si mette una carta coperta in uno slot e se ne paga il costo in Token.
3. **Rivelazione**: le carte si girano e si attivano gli effetti.
4. **Scontro**: slot per slot, vince il Valore più alto e il segnalino si muove.
5. **Pulizia**: le carte sconfitte vanno nella pila giusta e ricomincia il turno.

I colori danno vantaggio: Blu su Rosso, Rosso su Verde, Verde su Blu, Bianco su tutti; il Viola resta fuori da questo giro e il Nero, finché è in campo, toglie i vantaggi a tutti. Le carte sono 129, più 8 Carte Vuoto. Le regole sono spiegate nel gioco ("Come si gioca"). Interpretazioni delle singole carte in [docs/REGOLE.md](docs/REGOLE.md).

---

## Le idee principali

Le scelte che reggono tutto il resto, e che si possono riusare in altri giochi di carte.

| Idea | In pratica | Cosa si guadagna |
|---|---|---|
| **Il motore non conosce la grafica** | `core/` non usa nodi, immagini o suoni | Gira senza finestra: test, simulazioni e server usano lo stesso codice del gioco |
| **Chi decide è un "agente"** | Umano, IA e giocatore online rispondono alle stesse quattro domande | Una modalità nuova è un agente nuovo; il motore non cambia |
| **Il motore racconta, la grafica ascolta** | Ogni fatto è un evento: `clash`, `marker`, `summon`... | Animazioni, registro, server e controlli usano gli stessi eventi |
| **Il motore aspetta** | Domande ed eventi usano `await` | Le regole si leggono dall'alto in basso, senza una macchina a stati |
| **I Valori non si salvano** | Si ricalcolano ogni volta dal tavolo | Un bonus sparisce da solo quando se ne va la carta che lo dava |
| **Provare e annullare** | L'IA fa la mossa sul tavolo vero, dà un voto e la disfa | L'IA capisce gli effetti continui senza regole scritte apposta |
| **Il server decide tutto** | Il client riceve solo ciò che può vedere | Le carte coperte non si possono spiare |
| **Il caso ha un numero** | Il motore usa un solo generatore, con un seme | Una partita con lo stesso seme e le stesse scelte si ripete identica |

---

## Architettura

```mermaid
flowchart TB
    subgraph dati["data/ · i dati"]
        J["cards.json<br/>decks.json"]
    end
    subgraph core["core/ · le regole, senza grafica"]
        DB["card_db.gd<br/>catalogo e mazzi"]
        D["duel.gd<br/>arbitro"]
        E["effects.gd<br/>effetti delle carte"]
        C["card.gd<br/>una carta in partita"]
        AI["ai_agent.gd<br/>IA"]
    end
    subgraph ui["ui/ · ciò che si vede"]
        DS["duel_screen.gd<br/>il tavolo"]
        V["card_view · fx · table3d · audio"]
        M["main.gd<br/>menu e schermate"]
    end
    subgraph net["net/ · l'online"]
        CL["client.gd"]
        P["protocol.gd<br/>View e Mirror"]
        S["server.gd"]
    end
    A["account/server.py<br/>utenti e storico"]

    J --> DB --> D
    D <--> E
    D --> C
    D -- "domande" --> AI
    D -- "domande ed eventi" --> DS
    DS --> V
    M --> DS
    DS <--> CL
    CL <-- "WebSocket" --> S
    P -.-> S
    P -.-> DS
    S -- "fa girare" --> D
    S <-- "HTTP interno" --> A
```

La regola da non rompere: **`core/` non importa mai nulla da `ui/` o `net/`**.

| Cartella | Contenuto |
|---|---|
| `core/` | Motore, effetti, IA, catalogo, controlli automatici |
| `data/` | Carte, mazzi di base, indirizzi dei server, numero di versione |
| `ui/` | Menu, tavolo, editor dei mazzi, opzioni, canzoni, account |
| `net/` | Client, server di gioco, protocollo comune |
| `account/` | Servizio degli account, in Python senza dipendenze |
| `web/` | Pagina che ospita il gioco nel browser |
| `shaders/` | Sfondi, carte, tavolo 3D, impatti. I file `_lite` sono le versioni leggere |
| `assets/` | Illustrazioni, caratteri, suoni ([docs/AUDIO.md](docs/AUDIO.md)) |
| `tests/` | Prove del motore, della rete e dell'interfaccia |
| `tools/` | Script che generano suoni, mazzi e immagini piccole |

---

## Il motore

### Lo stato

Tutto lo stato di un duello sta in tre oggetti:

```mermaid
classDiagram
    class Duel {
        rules : regole
        rng : caso, con un seme
        marker : posizione del segnalino
        turn, winner
        run() play_turn() fight()
    }
    class Board {
        deck, hand, discard, removed
        voids, used_voids
        slots : 3 posti
        avail, spent : Token
    }
    class Card {
        id, data, owner
        face_up, defeated, fought
        bonus, as_void, copied_id
        reset()
    }
    Duel "1" --> "2" Board : sides
    Board "1" --> "*" Card : pile e slot
```

- `Duel` ([core/duel.gd](core/duel.gd)) è l'arbitro: conosce l'ordine delle fasi e le regole generali.
- `Board` è il lato di un giocatore. Una carta sta sempre in **un solo** posto.
- `Card` ([core/card.gd](core/card.gd)) è **una copia fisica**, non un tipo di carta. I dati stampati (`data`) sono condivisi; lo stato in campo è suo e `reset()` lo azzera quando lascia il tavolo.

`marker` è positivo verso la vittoria del giocatore 0. `winner` vale -2 (in corso), -1 (patta), 0 o 1.

### Le regole sono dati

`DEFAULT_RULES` è un dizionario: Token, carte in mano, passi per vincere, tipo di vantaggio... Chi crea il duello passa solo le differenze. Duello Libero, stanze online e Modalità esperto cambiano le regole così, senza toccare il motore.

### Un turno

```mermaid
flowchart LR
    T["Inizio turno<br/>applica i Blocchi"] --> P["Pesca<br/>choose_voids"]
    P --> Q["Posizionamento<br/>choose_play, a turno"]
    Q --> R["Rivelazione<br/>effetti in ordine"]
    R --> S["Scontri<br/>slot per slot"]
    S --> C["Pulizia"]
    C --> T
    S -- "segnalino al traguardo" --> F["Fine"]
    R -- "effetto che fa vincere" --> F
```

- Chi inizia si alterna a ogni turno. Anche il verso degli scontri: da sinistra nei turni dispari, da destra nei pari.
- Dopo ogni `await` il motore controlla `over()`: un effetto può chiudere la partita in qualsiasi momento.
- La mossa ricevuta passa sempre da `can_play()`. **Il motore non si fida di nessun agente**, nemmeno dell'interfaccia.

### L'ordine degli effetti alla rivelazione

È il punto delicato di ogni gioco di carte. Qui è fisso:

1. **Copie** (`prepare`): chi copia un'altra carta decide subito chi è.
2. **Spostamenti** (`stage` 0): chi scambia o riordina le carte.
3. **Tutto il resto** (`stage` 1).

Prima di attivarsi, ogni effetto viene ricontrollato: la carta è ancora in campo? È ancora attiva? Una carta evocata da un effetto attiva a sua volta il proprio, fino a 10 livelli: è una protezione contro i cicli infiniti.

### Uno scontro

```mermaid
flowchart TB
    A["Due carte nello stesso slot"] --> B["substitute<br/>qualcun altro combatte al suo posto?"]
    B --> C["value di entrambe<br/>base + effetti + vantaggio di colore"]
    C --> D["supremacy<br/>una delle due vince comunque?"]
    D --> E["adjust_result<br/>carte che cambiano l'esito"]
    E --> F{"Esito"}
    F -- "pari" --> G["Entrambe sconfitte"]
    F -- "vince una" --> H["revenge<br/>la perdente trascina l'altra?"]
    H -- "no" --> I["Il segnalino si muove<br/>se la perdente non è una Vuoto"]
    H -- "sì" --> J["Sconfitte entrambe<br/>segnalino fermo"]
    I --> K["after_fight<br/>effetti di chi ha vinto e perso"]
    J --> K
```

`compare(a, b)` dice chi vince **senza cambiare nulla**. Per questo lo usano sia lo scontro vero sia l'IA quando ragiona.

### Perché i Valori non si salvano

`value(card, vs)` rilegge ogni volta il tavolo: valore stampato, bonus propri, effetto della carta, aiuti delle vicine, vantaggio contro *quell'avversario*. Se ogni bonus venisse scritto nella carta, bisognerebbe ricordarsi di toglierlo in ogni caso possibile: carta spostata, copiata, annullata, uscita.

Si salva soltanto ciò che **è successo** e non si può dedurre dal tavolo, come `bonus` (Token spesi quando è stata giocata).

Con un elenco come terzo parametro, `value` annota anche i pezzi del calcolo (`["Vantaggio di colore", 4]`): la modalità debug li mostra passando sulla carta.

---

## Gli effetti delle carte

Ogni carta ha una riga in `data/cards.json`:

```json
"01_BLUE": { "nome": "Cucciolo di Lupo Armato", "colore": "BLUE", "costo": 1, "valore": 2,
             "effetto": "Un carinissimo cucciolo di lupo...", "keywords": [], "rarita": "Comune" }
```

Il testo è per chi legge. Il comportamento sta in [core/effects.gd](core/effects.gd), cercato per codice: `"01_BLUE"` è la carta 1 Blu.

Il motore non sa cosa fa una carta: **interroga `effects.gd` in momenti precisi** (in inglese si chiamano *hook*).

| Momento | Domanda | Tipo |
|---|---|---|
| `cost` | Quanto costa adesso? | continuo |
| `colour` | Di che colore è adesso? | continuo |
| `value` | Quanto vale, contro questo avversario? | continuo |
| `supremacy` | Vince a prescindere dal Valore? | continuo |
| `adjust_result` | L'esito va cambiato? | continuo |
| `can_hit` | Può colpire uno slot vuoto? | continuo |
| `on_pay` | Cosa succede mentre la giochi? | evento |
| `prepare`, `on_reveal` | Cosa succede quando si gira? | evento |
| `substitute` | Un'altra carta combatte al suo posto? | evento |
| `revenge` | Porta con sé chi l'ha battuta? | continuo |
| `after_fight` | Cosa succede dopo lo scontro? | evento |
| `extra_attacks` | Attacca ancora? | evento |

- **Continui**: rispondono e basta, non cambiano il tavolo e non fanno domande. Si possono chiamare quante volte si vuole.
- **Eventi**: succedono una volta, possono cambiare il tavolo e fare domande (`await`).

Dentro ogni momento c'è un `match` sul codice della carta:

```gdscript
"34_BLUE":
    if vs != null and vs.has_name("Drago"):
        v += 10
```

**Pregi e limiti.** Tutti gli effetti sono in un file, si leggono come le regole e un effetto strano non richiede un sistema nuovo. In cambio il testo della carta e il suo effetto non sono collegati: vanno cambiati entrambi. Con molte centinaia di carte converrebbe un file per carta, o effetti descritti nei dati.

---

## Gli agenti: chi decide

Un agente è qualsiasi oggetto con questi quattro metodi:

| Metodo | Quando | Risposta |
|---|---|---|
| `choose_voids(d, p, max, need)` | Pesca | Quante Carte Vuoto |
| `choose_play(d, p)` | Posizionamento | `{card, slot}`, oppure `null` per finire |
| `choose(d, p, req)` | Un effetto chiede una scelta | Numero dell'opzione |
| `arrange(d, p, req)` | Riordinare le carte | Numero dell'ordine |

```mermaid
sequenceDiagram
    participant M as Motore (Duel)
    participant A as Agente
    participant W as Osservatore (watcher)
    M->>A: choose_play
    Note over A: l'IA calcola, l'umano clicca,<br/>il giocatore online risponde dalla rete
    A-->>M: carta e slot
    M->>M: can_play: è permesso?
    M->>W: evento "place"
    Note over W: animazione e suono
    W-->>M: finito, continua
```

Gli agenti sono tre: `ui/duel_screen.gd` (l'umano), `core/ai_agent.gd` (l'IA, con `core/thinker.gd` per i livelli più forti) e `Player` dentro `net/server.gd` (chi gioca online).

### L'IA

Usa solo ciò che vedrebbe un giocatore al tavolo: la propria mano, le carte scoperte e quali slot avversari sono occupati.

- **Per giocare una carta** la mette davvero nello slot, chiama `compare` o `value`, la toglie e assegna un voto. Conta anche il costo, e premia l'arrivare a zero Token esatti, perché li fa recuperare tutti.
- **Per le scelte degli effetti** non conosce le singole carte. È l'effetto che, preparando le opzioni, prova ognuna sul tavolo, la valuta con `forecast()` e la annulla. Ogni opzione porta così un `score`, e l'IA prende il più alto.

Il risultato: **chi aggiunge una carta con una scelta scrive anche il voto delle opzioni, e l'IA sa già usarla.** L'IA normale guarda una mossa per volta e non pianifica i turni successivi. Il livello facile sceglie a caso.

Due livelli più forti stanno in `core/thinker.gd`. Copiano il duello (`d.copy()`), provano ogni mossa decine di volte facendo giocare l'IA normale da entrambe le parti, e scelgono quella che finisce meglio. La **Spietata** si immagina a caso le carte che non vede; il **Cheater** le conosce, e lo dichiara.

---

## L'interfaccia

`ui/duel_screen.gd` è insieme **agente** (raccoglie i clic) e **osservatore** (riceve gli eventi in `on_event`).

- **Domande:** mostra pulsanti o slot illuminati, poi aspetta il segnale `answered`. Per il motore è una normale risposta.
- **Eventi:** un `match` sul tipo sceglie testo, suono, animazione e attesa. Il motore riparte quando `on_event` finisce, quindi regole e animazioni non si sovrappongono.
- **`_refresh()`** ridisegna tutto leggendo lo stato del motore. Le animazioni sono decorazione: se una salta, la schermata si riallinea comunque.
- **Scambi sul tavolo:** un effetto può aggiungere informazioni alla richiesta, come `pairs` (le coppie scambiabili). L'interfaccia le usa per far cliccare le carte; chi non le conosce mostra il solito elenco.

| File | Compito |
|---|---|
| `card_view.gd` | Una carta: fronte, retro, movimento, trascinamento |
| `fx.gd` | Scintille, raggi, onde d'urto, esplosioni |
| `flow.gd` | In che verso combattono gli slot in questo turno |
| `free_duel.gd` | Duello Libero: mazzi, regole e modalità salvate per giocare contro il computer |
| `story.gd` | Modalità Storia: scelta della campagna, bustine, scala di 21 sfide, finale, e la Storia Segreta. Le regole stanno in `core/story.gd`, testi e mazzi in `data/story.json` ([dettagli](docs/wiki/Storia.md)) |
| `table3d.gd` | Vista 3D: tavolo e carte sono disegnati in 2D su due superfici, poi uno shader li mette in prospettiva. I clic fanno il percorso inverso |
| `audio.gd`, `playlist.gd` | Suoni, dissolvenze, scelta delle canzoni in base al momento |
| `settings.gd` | Volumi ed effetti grafici. Spegnere un effetto sostituisce il codice dello shader con quello `_lite` |
| `style.gd` | Colori, caratteri e misure. `px(mouse, dito)` adatta le grandezze al telefono, `margin` è lo spazio in più degli schermi larghi |
| `chat.gd` | Chat della partita online. I messaggi passano dal server ma non vengono salvati |
| `updater.gd` | Cerca su GitHub una versione nuova; su Windows la installa |

---

## L'online

Il server fa girare **lo stesso `Duel`** del gioco. I client non calcolano nulla: mostrano e rispondono.

```mermaid
sequenceDiagram
    participant A as Giocatore A
    participant S as Server (Duel vero)
    participant B as Giocatore B
    A->>S: crea la stanza
    B->>S: entra, col codice o con una richiesta
    S->>A: inizio + fotografia vista da A
    S->>B: inizio + fotografia vista da B
    loop fino alla fine
        S->>A: domanda + fotografia
        A->>S: risposta
        S->>A: evento + fotografia
        S->>B: evento + fotografia
    end
```

### Ognuno vede solo il suo

In [net/protocol.gd](net/protocol.gd) ci sono due traduttori:

- **`View`** (sul server) trasforma il duello in una *fotografia* per un giocatore. Gira il tavolo, così ognuno è sempre in basso. Le carte coperte dell'avversario restano anonime e la sua mano è solo un numero.
- **`Mirror`** (nel client) tiene un `Duel` fermo e lo allinea alle fotografie. L'interfaccia lo legge come se fosse quello vero: per questo la schermata è la stessa contro l'IA e online.

Nascondere il nome di una carta non basta. Alcune informazioni passano per vie indirette, e qui sono chiuse:

| Cosa tradirebbe il segreto | Rimedio |
|---|---|
| Riconoscere una carta tornata in mano e rigiocata coperta | Il suo numero cambia quando esce dalla vista |
| Dedurre il costo dai Token rimasti | I Token avversari restano fermi fino alla rivelazione |
| Leggere l'ordine del mazzo da un elenco di scelta | Le carte sono messe in ordine di codice |

### Se cade la linea

Ogni messaggio di partita ha un numero. Il server conserva quelli non confermati e, se il giocatore rientra entro due minuti, li rimanda. Per ogni mossa ci sono 90 secondi; dopo tre mosse scadute di fila si perde.

Client e server confrontano la versione: numero di `PROTOCOL` più l'impronta di `cards.json`. Se differiscono, il gioco chiede di aggiornare. `PROTOCOL` va aumentato quando cambiano regole, effetti o messaggi già esistenti.

---

## Gli account

[account/server.py](account/server.py) usa solo la libreria standard di Python e SQLite. È separato dal server di gioco: se si ferma, le partite in corso continuano.

```mermaid
sequenceDiagram
    participant G as Gioco
    participant A as Account
    participant S as Server di gioco
    G->>A: nome e password
    A-->>G: chiave d'accesso
    G->>A: chiedo un biglietto
    A-->>G: biglietto, vale 60 secondi e una volta sola
    G->>S: voglio giocare + biglietto
    S->>A: di chi è?
    A-->>S: numero e nome del giocatore
    S->>A: a fine partita, il risultato
```

- **Password:** se ne conserva solo un'impronta (scrypt con sale), da cui non si può risalire. Anche chiavi d'accesso e codici email sono salvati come impronte.
- **Il biglietto** evita di dare al server di gioco la chiave d'accesso.
- **Nome e risultato** li stabilisce il server, mai il client.
- **Tentativi limitati** su accesso, registrazione e codici.
- **Google:** si entra anche con Google ([account/gauth.py](account/gauth.py)), chiedendo solo l'email.
- **Linguaggio:** le parole vietate ([account/words.py](account/words.py)) si rifiutano nei nomi e si coprono nella chat.
- **Dati:** ogni giocatore sceglie cosa mostrare, può scaricare tutto o eliminare l'account.

---

## La Scalata

La modalità classificata, con rank, Token da guadagnare e una raccolta di carte che cresce. I conti stanno tutti in `account/ladder.py`: il gioco chiede "apri una bustina" e riceve le carte, non le sceglie. Il server di gioco cerca un avversario dello stesso livello e, se non c'è, mette al suo posto un bot: un "agente" come gli altri, che risponde alle stesse quattro domande. Prima del duello c'è la Card Ban Phase: ognuno toglie una carta dalla partita e può ritoccare il mazzo.

Tutto il resto è nella [pagina della wiki](docs/wiki/Scalata.md).

## Versione browser

È lo stesso progetto esportato per il Web, con poche differenze:

- [web/index.html](web/index.html) mostra la pagina iniziale. Il clic su "Gioca" serve anche a sbloccare l'audio, che i browser bloccano finché non si tocca la pagina.
- Le canzoni non stanno nel pacchetto: le scarica e le suona il browser mentre servono (`ui/web_deck.gd`).
- Il telefono viene riconosciuto e usa gli stessi comandi della versione Android.

---

## Test e controlli

| Livello | Dove | Cosa verifica |
|---|---|---|
| Regole | `tests/run_tests.gd` | Fasi, effetti e casi particolari |
| Partite casuali | `run_tests.gd -- fuzz 0 500` | Centinaia di partite tra IA, senza errori |
| Controlli sul duello | `core/checker.gd` | Nessuna carta duplicata o persa, Token mai creati dal nulla, segnalino nei limiti |
| Bilanciamento | `tests/simulate.gd` | Chi vince tra mazzi diversi |
| IA che ragiona | `tests/brain_test.gd` | La copia del duello è fedele, la Spietata non vede le carte coperte |
| Rete | `tests/net_test.gd` | Partite intere, rientri, segreti rispettati |
| Interfaccia | `tests/*_ui.gd` | Clic e trascinamenti veri, con schermate |
| Account | `account/test_server.py`, `tests/account_ui.gd` | Accessi, codici, privacy, risultati |

`checker.gd` è la parte più facile da riusare: invece di prevedere ogni situazione, controlla **ciò che deve essere sempre vero** dopo ogni evento. Con le partite casuali trova errori a cui nessuno aveva pensato, e il numero della partita permette di rivederli.

---

## Ricette

**Una partita tra due IA, senza grafica**

```gdscript
extends SceneTree

const Duel := preload("res://core/duel.gd")
const DB := preload("res://core/card_db.gd")
const AI := preload("res://core/ai_agent.gd")

func _initialize() -> void:
    var deck: Array = DB.builtin_decks().values()[0]
    var d := Duel.new(deck, deck, {"goal": 5}, 42)   # mazzi, regole diverse, seme
    d.agents = [AI.new(), AI.new(true)]              # normale contro facile
    print("Vince: ", await d.run(), " al turno ", d.turn)
    quit()
```

**Aggiungere una carta**

1. Aggiungi la riga in `data/cards.json`, con un codice nuovo.
2. Metti l'illustrazione in `assets/cards/<codice>.webp` e lancia `python tools/make_small_cards.py`.
3. In `core/effects.gd` scrivi l'effetto nel momento giusto. Se agisce alla rivelazione aggiungi il codice a `ON_REVEAL`; se sposta carte, anche a `MOVERS`.
4. Se fa scegliere qualcosa, usa `_ask` e dai uno `score` a ogni opzione.
5. Aggiungi un caso in `tests/run_tests.gd` e lancia le partite casuali.
6. Aumenta `PROTOCOL` se hai toccato effetti già esistenti.

**Aggiungere un tipo di avversario:** scrivi un oggetto con i quattro metodi degli agenti e mettilo in `duel.agents`.

**Aggiungere un evento:** chiama `await emit("nome", {...})` nel motore e gestiscilo in `on_event`. Chi non lo conosce lo ignora. Se contiene carte, controlla in `View.event` che non riveli segreti.

---

## Usarlo per un altro gioco

| Parte | Quanto si riusa |
|---|---|
| Agenti, eventi, `await`, motore separato | Così com'è: è lo schema generale |
| `checker.gd` e partite casuali | Quasi tutto; cambiano le cose "sempre vere" |
| `View` / `Mirror`, rientro in partita, stanze | L'idea intera; cambia cosa contiene la fotografia |
| `account/server.py` | Quasi tutto: non conosce le carte |
| `effects.gd` | La forma sì, il contenuto no |
| Fasi del turno in `duel.gd` | Da riscrivere secondo le tue regole |
| `duel_screen.gd` | È legata a questo tavolo: utile come esempio |

**Limiti da conoscere prima di partire:** due giocatori e tre slot sono scritti nel codice in molti punti. Non c'è una pila di risposte come in *Magic*: gli effetti si risolvono in un ordine fisso e non si può reagire durante quelli dell'avversario.

**Un ordine di lavoro consigliato:** motore con due IA casuali → controlli e partite casuali → effetti → IA vera → grafica → online. La grafica arriva quando le regole già funzionano.

---

## Avviare il progetto

Apri la cartella con Godot 4.8 e premi F5. Nei comandi, `godot` è il percorso del tuo programma.

```bash
# Regole, poi 500 partite casuali
godot --headless --path . --script res://tests/run_tests.gd
godot --headless --path . --script res://tests/run_tests.gd -- fuzz 0 500

# Bilanciamento tra i mazzi
godot --headless --path . --script res://tests/simulate.gd -- 100

# Interfaccia (apre una finestra)
godot --path . --audio-driver Dummy --script res://tests/play_ui.gd

# Account
python account/test_server.py
python account/test_ladder.py
python account/test_people.py
python account/test_google.py
python account/test_words.py
```

**Online in locale**, senza account: un server e due finestre di gioco.

```bash
godot --headless --path . res://net/server.tscn
godot --path . -- --server=ws://127.0.0.1:8787
```

**Provare i comandi da telefono sul PC:** `godot --path . -- --touch`

## Altri documenti

- [docs/wiki](docs/wiki/Home.md): la documentazione completa, parte per parte
- [docs/REGOLE.md](docs/REGOLE.md): regole applicate e interpretazioni delle singole carte
- [docs/AUDIO.md](docs/AUDIO.md): elenco dei suoni e delle canzoni
- [docs/CONTESTO.md](docs/CONTESTO.md): decisioni prese e cose in sospeso

## Chi ha fatto cosa

Una parte del progetto è stata creata con l'intelligenza artificiale generativa.

| Parte | Autore |
|---|---|
| Progetto, nato da una caccia al tesoro dal vivo | elgabro |
| Regole, meccaniche, idee delle carte e degli effetti | elgabro |
| Nomi, testi e impaginazione delle carte, testi della Storia | elgabro |
| Illustrazioni delle carte | GPT (OpenAI) |
| Canzoni | Suno |
| Codice, shader, effetti sonori, documentazione | Claude (Anthropic), seguendo le idee e le prove di elgabro |

## Licenza

Il codice ha la [licenza MIT](LICENSE): si può riusare liberamente, anche in giochi a pagamento, lasciando il testo della licenza. Illustrazioni, canzoni, nomi e testi delle carte sono **esclusi**: vedi [LICENZA-MATERIALI.md](LICENZA-MATERIALI.md).
