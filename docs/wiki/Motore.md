# Il motore

File: [core/duel.gd](../../core/duel.gd) e [core/card.gd](../../core/card.gd).

Il motore è l'arbitro. Conosce l'ordine delle cose e le regole che valgono per tutti; le eccezioni delle singole carte stanno in [effects.gd](Effetti.md).

## Creare un duello

```gdscript
var d := Duel.new(mazzo0, mazzo1, {"goal": 5}, 42)   # mazzi, regole diverse, seme
d.agents = [agente0, agente1]
d.watcher = osservatore                              # facoltativo
var vincitore := await d.run()
```

### Le regole

| Chiave | Normale | Significato |
|---|---|---|
| `tokens` | 10 | Token iniziali |
| `foe_tokens` | -1 | Token del giocatore 1; -1 = uguali all'altro |
| `voids` | 5 | Carte Vuoto iniziali |
| `hand` | 6 | Carte in mano dopo la pesca |
| `goal` | 3 | Passi per vincere |
| `step` | 1 | Valore di un passo all'inizio |
| `escalate` | 10 | Ogni quanti turni il passo aumenta di 1; 0 = mai |
| `advantage` | `"costo"` | Vantaggio di colore: `"costo"` somma il costo stampato, `"doppio"` raddoppia il Valore |
| `open_slot_hits` | sì | Una carta senza avversario di fronte muove il segnalino |
| `max_turns` | 60 | Oltre, decide la posizione del segnalino |

## Lo stato

### `Duel`

| Campo | Significato |
|---|---|
| `sides` | I due lati del tavolo, di tipo `Board` |
| `agents`, `watcher` | Chi decide, chi ascolta |
| `marker` | Positivo verso la vittoria del giocatore 0 |
| `turn` | Numero del turno, da 1 |
| `winner` | -2 in corso, -1 patta, altrimenti 0 o 1 |
| `aborted` | Partita interrotta da fuori |
| `blocked`, `next_blocked` | Slot bloccati ora e nel prossimo turno, come `[lato, slot]` |
| `blue_supremacy` | In questo turno tutte le Blu hanno Supremazia (Commodoro Pomodoro) |
| `cancelled` | Slot in cui questo turno non si combatte (Snatcher). Arriva anche al client online |
| `rng` | L'unica fonte di casualità |

### `Board`

`deck`, `hand`, `discard`, `removed`, `voids`, `used_voids` e i tre `slots`. Poi i Token: `avail`, `spent`, `spent_this_turn`. `rested` ricorda se nel turno non si è speso nulla, `half_cost` se i costi sono dimezzati.

Una carta sta sempre in **un solo** posto. È la prima cosa che i [controlli](Controlli.md) verificano.

### `Card`

Una copia fisica. `data` è la riga di `cards.json`, uguale per tutte le copie; il resto è lo stato di *questa* copia:

| Campo | Significato |
|---|---|
| `owner` | A chi appartiene. Può combattere per l'altro, ma torna nei suoi scarti |
| `face_up`, `defeated`, `fought` | Scoperta, sconfitta, ha combattuto |
| `stay` | Sconfitta, ma resta nello slot |
| `exile`, `discard_end` | A fine turno esce dalla partita, o va comunque negli scarti |
| `as_void`, `void_value` | Trattata come Vuoto per questo round, e con quale Valore |
| `bonus`, `fixed_value` | Bonus guadagnati, Valore deciso quando è stata giocata |
| `copied_id`, `copied_value` | Effetto e Valore copiati |
| `under` | Carte tenute sotto di sé |

`voidlike()` risponde sì sia per le vere Carte Vuoto sia per quelle trasformate: quasi tutto il codice usa questa, non `is_void`.

## Il turno

```mermaid
flowchart TB
    A["_begin_turn<br/>entrano in vigore i Blocchi"] --> B["evento turn"]
    B --> C["_draw_phase, per ogni giocatore<br/>recupero Token, poi pesca"]
    C --> D["_placement_phase<br/>una carta a testa, a turno"]
    D --> E["_reveal_phase<br/>si girano, partono gli effetti"]
    E --> F["_combat_phase<br/>tre slot in ordine"]
    F --> G["_cleanup<br/>via le sconfitte"]
    G --> H{"over?"}
    H -- no --> A
    H -- sì --> I["evento end"]
```

### Pesca e Token

I Token spesi non tornano da soli: si recuperano **tutti insieme**, se sei rimasto a zero oppure se nel turno prima non hai speso nulla. È una scelta strategica, e l'IA la conosce.

Se il mazzo finisce, si rimescolano gli scarti.

### Posizionamento

I due giocatori si alternano finché entrambi hanno finito. Il costo si paga subito. La mossa passa sempre da `can_play()`: la carta è in mano? Lo slot è libero e non bloccato (oppure c'è una carta che questa può sostituire, `replaces()`: per ora solo Goblin Francone sopra Goblin Franchino)? I Token bastano? Una mossa non valida vale come "ho finito".

### Rivelazione

`trigger_reveals()` lavora in tre passate, per non dipendere da chi ha giocato prima:

1. `Effects.prepare`: chi copia un'altra carta decide chi è
2. `stage` 0: chi sposta le carte
3. `stage` 1: tutti gli altri

Prima di ogni effetto si ricontrolla che la carta sia ancora in campo e attiva. `summon()` mette una carta in campo e fa partire il suo effetto; `_summon_depth` ferma le evocazioni a catena oltre 10.

### Scontri

Da sinistra nei turni dispari, da destra nei pari. Per ogni slot (`_resolve_slot`):

| Situazione | Cosa succede |
|---|---|
| Due carte non ancora sconfitte | Eventuale sostituzione, poi `fight` |
| Una sola carta | Colpisce lo slot vuoto, se le regole e la carta lo permettono |
| Poi, in ogni caso | `extra_attacks`, per chi attacca più volte |

`fight(a, b)` chiama `compare`, segna le carte, muove il segnalino se la perdente non è una Vuoto, poi lascia spazio agli effetti con `after_fight`.

### Pulizia

Escono le carte sconfitte (se non hanno `stay`), quelle con `discard_end` e le Vuoto che hanno combattuto. `leave_field()` le porta nella pila giusta **del proprietario** e azzera il loro stato.

## Leggere il tavolo

Queste funzioni non cambiano nulla e si possono chiamare quando si vuole.

| Funzione | Risponde a |
|---|---|
| `where(c)`, `side_of(c)` | Dov'è questa carta? Da che lato? |
| `facing(c)`, `neighbour(c, dir)` | Chi ha di fronte? E a destra o a sinistra? |
| `field(p)` | Quali carte scoperte ci sono? |
| `active(c)` | Il suo effetto funziona? No se è coperta, Vuoto o annullata |
| `silenced(c)` | Vaelor, di fronte, annulla il suo effetto? |
| `hushed(c)` | Vakoou, da qualsiasi lato, annulla il suo effetto? Vale più di Vaelor |
| `colour(c)`, `cost_of(p, c)`, `value(c, contro)` | Colore, costo e Valore **adesso** |
| `price(p, c, slot)`, `cheapest(p, c)` | Costo in quello slot (sopra un'altra carta può cambiare) e il più basso tra i tre |
| `compare(a, b)` | Chi vincerebbe? 1, 0 o -1 |
| `forecast(p)` | Quanto è messo bene p con questo tavolo? |
| `legal_plays(p)` | Quali mosse può fare? |

### Destra e sinistra

Gli slot sono numerati da sinistra per il giocatore 0. Il giocatore 1 siede di fronte, quindi per lui destra e sinistra sono invertite. `neighbour()` ed `edge_slot()` ne tengono conto: gli effetti non devono pensarci.

### Il calcolo del Valore

```mermaid
flowchart LR
    A["Annullata?"] -- sì --> Z["Valore di chi la annulla"]
    A -- no --> B["Base<br/>stampato, fisso o copiato"]
    B --> C["+ bonus ottenuti"]
    C --> D["+ il suo effetto"]
    D --> E["+ aiuti delle vicine"]
    E --> F["mai sotto zero"]
    F --> G["+ vantaggio di colore<br/>contro quell'avversario"]
    Z --> G
```

Passando un elenco come terzo parametro si ottiene anche la spiegazione, pezzo per pezzo.

## Gli eventi

| Evento | Quando | Informazioni |
|---|---|---|
| `turn` | Inizio turno | `turn` |
| `recover` | Token recuperati | `p` |
| `draw` | Fine pesca | `p`, `voids` |
| `place`, `pass` | Carta posata, posizionamento finito | `p`, `slot` |
| `reveal` | Carte girate | |
| `effect` | Parte un effetto alla rivelazione | `p`, `card` |
| `choice` | Qualcuno ha scelto un'opzione | `p`, `card`, `label` |
| `summon` | Carta evocata | `p`, `slot`, `card` |
| `clash` | Scontro | `a`, `b`, `va`, `vb`, `result` |
| `open_hit` | Slot vuoto colpito | `card` |
| `revenge` | Vendetta | `card` |
| `marker` | Segnalino mosso | `p`, `steps` |
| `state` | Il tavolo è cambiato | |
| `cleanup` | Fine turno | |
| `end` | Fine partita | `winner` |

## Tre cose facili da sbagliare

1. **Dimenticare `over()` dopo un `await`.** Durante l'attesa la partita può essere finita o il giocatore essersene andato.
2. **Usare `sides[0]` pensando "io".** Il motore non sa chi sei: usa sempre `p` e `1 - p`.
3. **Usare una casualità diversa da `rng`.** La partita non sarebbe più ripetibile.
