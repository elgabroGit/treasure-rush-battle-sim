# Usarlo per un altro gioco

## Cosa si riusa

| Parte | Quanto | Cosa cambia |
|---|---|---|
| Schema motore, agenti, osservatore | Tutto | Le domande, se il tuo gioco ne ha altre |
| `checker.gd` | Quasi tutto | Le cose "sempre vere" |
| `account/server.py` | Quasi tutto | Testi delle email, dati della partita |
| `client.gd`, `lobby.gd`, stanze e rientro | Molto | Poco: non conoscono le regole |
| `View` e `Mirror` | L'idea | Cosa contiene la fotografia |
| `updater.gd`, `audio.gd`, `settings.gd` | Molto | Nomi e file |
| `card_view.gd`, `fx.gd`, `table3d.gd` | Molto | Aspetto e misure |
| `effects.gd` | La forma | Tutto il contenuto |
| Fasi in `duel.gd` | L'esempio | Le tue regole |
| `duel_screen.gd` | L'esempio | È legato a questo tavolo |

## I limiti di partenza

- **Due giocatori** e **tre slot** sono scritti nel codice in molti punti: `1 - p`, `[0, 1, 2]`, gli ordini possibili in `PERMS`. Cambiarli è un lavoro vero.
- **Nessuna reazione** durante il turno dell'altro. Per un gioco alla *Magic* serve una pila di effetti in attesa, e una quinta domanda agli agenti: "vuoi rispondere?".
- **Nessun salvataggio a metà partita.** Le coroutine non si possono salvare su disco. Si può però ripetere la partita da seme e scelte.

## Un ordine di lavoro

```mermaid
flowchart LR
    A["1. Motore<br/>senza effetti"] --> B["2. Due agenti<br/>a caso"]
    B --> C["3. Controlli<br/>e mille partite"]
    C --> D["4. Effetti<br/>pochi alla volta"]
    D --> E["5. IA vera"]
    E --> F["6. Schermata<br/>brutta ma completa"]
    F --> G["7. Animazioni"]
    G --> H["8. Online"]
```

1. **Prima il motore.** Con due agenti casuali hai già una partita che finisce, e non hai disegnato nulla.
2. **Subito i controlli.** Costano un'ora e ripagano per tutto il progetto.
3. **La grafica tardi.** Quando le regole cambiano, e cambieranno, avrai meno da rifare.
4. **L'online alla fine, ma pensato dall'inizio.** Se il motore non conosce lo schermo e le decisioni passano dagli agenti, metterlo su un server è un passo naturale.

## Le domande da farsi all'inizio

1. Quali **decisioni** prende un giocatore? Ogni tipo è un metodo degli agenti.
2. Cosa può vedere ciascuno? È la tua `View`.
3. In che **ordine** agiscono gli effetti contemporanei? Decidilo una volta e scrivilo.
4. Cosa deve essere **sempre** vero? Sono i tuoi controlli.

## Licenza e materiale

Il codice ha la [licenza MIT](../../LICENSE): puoi usarlo e modificarlo per il tuo gioco, anche a pagamento, lasciando il testo della licenza con il nome dell'autore.

Illustrazioni, canzoni, nomi e testi delle carte sono **esclusi**: vanno sostituiti con i tuoi. L'elenco preciso è in [LICENZA-MATERIALI.md](../../LICENZA-MATERIALI.md).
