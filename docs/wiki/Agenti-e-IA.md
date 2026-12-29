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

File: [core/ai_agent.gd](../../core/ai_agent.gd), circa 80 righe.

### Non bara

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

Il primo miglioramento utile sarebbe valutare insieme tutte le carte da posare nel turno.

## Avversari con carattere

I pesi della tabella sono la personalità dell'IA. Un `sacrifice` alto fa un avversario spericolato, un costo che pesa di più uno prudente. Per una campagna basta creare agenti con pesi e mazzi diversi, senza toccare il motore.
