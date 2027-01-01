# Server di gioco

File: [net/server.gd](../../net/server.gd). È il progetto Godot avviato senza finestra: usa lo stesso motore del gioco.

```bash
godot --headless --path . res://net/server.tscn -- --port=8787
```

| Opzione | Significato |
|---|---|
| `--port`, `--bind` | Dove ascoltare |
| `--accounts` | Indirizzo del servizio account. Senza, si gioca senza account |
| `--move`, `--slack`, `--grace` | Secondi per mossa, margine per le animazioni, tempo per rientrare |

## Gli oggetti

```mermaid
classDiagram
    class Conn {
        ws : collegamento
        player, knock
        watching
    }
    class Player {
        name, user, deck
        view, outbox, seq
        choose_play() ...
    }
    class Room {
        code, vis, rules
        duel
        start() on_event()
    }
    class Knock {
        n, name, deck
    }
    Conn --> Player : può cambiare
    Conn --> Knock
    Room "1" --> "1..2" Player
    Room --> Knock : richieste
```

- **`Conn`** è un collegamento. Vive finché vive la linea.
- **`Player`** è un giocatore in una stanza. **Sopravvive alla linea**: quando rientri, un `Conn` nuovo riprende il tuo `Player`. È anche il tuo *agente* nel motore.
- **`Room`** è una stanza, ed è anche l'*osservatore* del suo duello.
- **`Knock`** è una richiesta in attesa di risposta.

## Una partita, vista da qui

1. `Room.start()` mescola chi comincia, crea il duello e manda `start`.
2. Il motore chiede a un `Player`; `_ask` spedisce la domanda e aspetta `answered`.
3. La risposta arriva in `_handle`, che controlla se è quella attesa, e il motore riparte.
4. Ogni evento passa da `Room.on_event`, che lo traduce per ciascun giocatore.
5. Alla fine `_report` manda il risultato agli account.

Le partite procedono tutte insieme in un solo filo di esecuzione: ognuna è una coroutine ferma ad aspettare qualcuno.

## Il giro continuo: `_process`

Trenta volte al secondo accetta nuovi collegamenti, legge i messaggi, controlla le scadenze, chiude le stanze abbandonate (30 minuti) e, una volta al secondo, manda l'elenco delle stanze se è cambiato.

## Da quando si conta

Il motore corre avanti: fa la domanda mentre sul telefono si vedono ancora gli attacchi. Per questo il gioco manda `seen` quando la domanda compare davvero, e da lì il server conta il tempo esatto (`Player.started`), con 3 secondi per la linea. Le animazioni perdonate sono al massimo 30 secondi a turno, così un gioco modificato non guadagna tempo. Chi non manda `seen`, come le versioni prima della 3.2.7, ha il margine largo di prima.

Il server decide anche se il gioco è fermo: un browser blocca le schede nascoste. Tornando visibile, il gioco manda `clock` e riceve i tempi di adesso (`time` per il proprio, `clock` per l'avversario). Sullo schermo l'orologio usa il tempo vero, non quello dei fotogrammi.

## Le stanze

| Visibilità | Nell'elenco | Come si entra |
|---|---|---|
| `open` | Sì | Chiedendo: l'host accetta o rifiuta. Oppure col codice |
| `invite` | Sì | Solo col codice |
| `hidden` | No | Solo col codice |

I codici sono una parola e un numero, come `LUPO-42`: facili da dettare. L'elenco non li contiene mai.

## Il tempo

Chi crea una stanza sceglie il tempo di un turno: la regola `pace`, con i valori di `PACES` in `net/protocol.gd`. `normale` è il limite dell'amministratore, `libero` nessun limite (un giorno per mossa, `ENDLESS_MS`), gli altri vanno da 2 minuti a 30 secondi. I tempi che seguono sono quelli normali.

90 secondi per mossa, più 30 di margine per le animazioni. Scaduto il tempo vale "nessuna risposta"; alla terza volta di fila si perde. C'è anche un [limite per il turno intero](Scalata.md#il-tempo-di-un-turno), di solito 5 minuti, con un valore per la Scalata e uno per le stanze libere.

## Cosa non lascia passare

| Rischio | Difesa |
|---|---|
| Mazzi o regole inventati | `deck_error` e `clean_rules`: solo valori previsti |
| Mosse impossibili | Le controlla il motore |
| Nome di un altro | Lo dice il servizio account, non il client |
| Troppi messaggi, collegamenti, stanze | Limiti fissi, e chi esagera viene scollegato |
| Codici provati a caso | Dopo 10 errori il collegamento si chiude |

## Un dettaglio sulla memoria

Stanza, duello e giocatori si indicano a vicenda. In Godot gli oggetti in cerchio non si liberano da soli: `_close` scioglie i legami uno per uno. In un server che resta acceso per settimane, dimenticarlo si paga.
