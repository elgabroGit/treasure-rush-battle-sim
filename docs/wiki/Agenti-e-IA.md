# Agenti e IA

## Che cos'è un agente

Qualsiasi oggetto con questi quattro metodi. Non serve ereditare da una classe: basta che i metodi ci siano.

| Metodo | Domanda | Risposta |
|---|---|---|
| `choose_voids(d, p, max_void, need)` | Devi pescare `need` carte: quante Vuoto, al massimo `max_void`? | Un numero |
| `choose_play(d, p)` | Cosa giochi? | `{"card": c, "slot": i}`, oppure `null` per finire |
| `choose(d, p, req)` | Quale opzione? `req` ha `title`, `card`, `options` | L'indice |
| `arrange(d, p, req)` | Quale ordine? `req` ha `card`, `side`, `orders` | L'indice |

Il motore usa `await`, quindi la risposta può arrivare subito o dopo un minuto.

```mermaid
flowchart LR
    D["Duel"] --> Q{"agents[p]"}
    Q --> H["duel_screen.gd<br/>aspetta un clic"]
    Q --> A["ai_agent.gd<br/>calcola"]
    Q --> P["server.gd · Player<br/>aspetta la rete"]
```

**Il motore controlla sempre le risposte.** Una mossa non valida vale come "ho finito", un indice fuori misura viene riportato nei limiti.

## L'IA

Ci sono quattro livelli, nell'ordine di `LEVELS` in [core/thinker.gd](../../core/thinker.gd). `Thinker.make(livello)` dà l'agente giusto.

| Livello | Come gioca | Contro la Normale vince |
|---|---|---|
| Facile | Mosse valide a caso | |
| Normale | Dà un voto a ogni mossa e prende il più alto | 50% |
| Spietata | Prova ogni mossa in anticipo, senza vedere le carte avversarie | circa 70% |
| Cheater | Come la Spietata, ma conosce la mano e le carte coperte dell'altro | circa 80% |

Le percentuali sono misurate con `tests/thinker_duel.gd` e i mazzi di base.

File: [core/ai_agent.gd](../../core/ai_agent.gd), circa 80 righe.

### La Normale non bara

L'agente riceve tutto il duello, quindi *potrebbe* guardare le carte coperte. Non lo fa: legge solo la propria mano, le carte scoperte e quali slot avversari sono occupati. È una disciplina, non un blocco: chi modifica questo file deve mantenerla.

### Scegliere una carta

Per ogni mossa possibile `_score` calcola un voto. Vince il più alto; se nessuno supera zero, l'IA passa.

1. Le proprie carte coperte vengono scoperte per un istante, per contare gli aiuti reciproci.
2. La carta da valutare va nello slot.
3. Si guarda il risultato, poi si rimette tutto a posto.

| Situazione | Voto |
|---|---|
| Vince contro una carta scoperta | 1,2 |
| Pareggia | 0,35 |
| Perde, ma lo slot vuoto sarebbe comunque colpito | 0,15 (`sacrifice`) |
| Perde, e lo slot vuoto non rischia nulla | -0,3 |
| Di fronte c'è una Vuoto scoperta | 0,2 |
| Di fronte non si sa | 0,15 + Valore diviso 12, al massimo 1 |
| È una Carta Vuoto | 0,12 se c'è un avversario davanti, altrimenti 0,05 |

Poi si toglie 0,02 per ogni Token speso, si aggiunge 0,25 se si arriva a **zero Token esatti** (li fa recuperare tutti) e un pizzico di caso, per non giocare sempre uguale.

### Rispondere agli effetti

Prende l'opzione con lo `score` più alto. Non sa di quale carta si tratti: il voto lo ha già preparato l'effetto. **Una carta nuova con una scelta è subito giocabile dall'IA.**

### Il livello facile

`AI.new(true)`: mosse valide ma casuali, e il 15% delle volte passa.

### I limiti

- Guarda una carta per volta: non cerca la combinazione migliore di tre.
- Non ragiona sul turno dopo, tranne che per il recupero dei Token.
- Non ricorda cosa ha giocato l'avversario.

## L'IA che ragiona

File: [core/thinker.gd](../../core/thinker.gd). Eredita dalla Normale e cambia solo `choose_play`. L'idea si chiama *ricerca Monte Carlo*: invece di calcolare quanto è buona una mossa, la si prova tante volte e si conta come va.

1. `d.copy()` fa un duello uguale ma separato, senza grafica.
2. **La Spietata si immagina le carte che non vede** (`_guess`): mescola mano, carte coperte e mazzo dell'altro e le ridistribuisce. Il Cheater salta questo passo. L'ordine dei mazzi non lo sa nessuno dei due.
3. Fa la mossa nella copia, poi l'IA normale gioca per entrambi fino alla fine del turno e per quello dopo.
4. Il risultato è un numero da 0 (persa) a 1 (vinta), secondo dove è finito il segnalino.
5. Ripete, provando più spesso le mosse promettenti (`_next`). Alla fine sceglie quella con la media più alta.

Ha circa un secondo per mossa (`budget`), meno con i duelli veloci. Ogni pochi millisecondi chiama `breath`, che lascia disegnare un fotogramma: così lo schermo non si blocca. Un dispositivo lento fa meno prove, quindi gioca un po' peggio.

**Non tocca i numeri a caso del duello** (`d.rng`): usa i suoi. Nella Storia le sue mosse vengono salvate come quelle del giocatore, perché ripensandoci potrebbe cambiare idea.

Nei duelli liberi il livello è scritto sul tavolo. Nella Storia no: lì si cambia, sfida per sfida, dal [pannello amministratore](Amministratore.md).

## Avversari con carattere

I pesi della tabella sono la personalità dell'IA. Un `sacrifice` alto fa un avversario spericolato, un costo che pesa di più uno prudente. Per una campagna basta creare agenti con pesi e mazzi diversi, senza toccare il motore.
