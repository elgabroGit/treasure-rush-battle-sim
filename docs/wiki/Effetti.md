# Gli effetti delle carte

File: [core/effects.gd](../../core/effects.gd). L'elenco di tutte le carte, con il punto in cui agiscono, è nel [Catalogo](Catalogo.md).

## Come funziona

Il motore non contiene mai il nome di una carta. In momenti precisi chiama una funzione di `effects.gd`, che cerca il codice della carta in un `match`. Se non c'è, non succede nulla.

Il codice è numero più colore: `"34_BLUE"`. Si usa `id_of(c)` e non `c.id`, perché una carta può averne copiata un'altra.

## I momenti

### Continui: rispondono e basta

Non cambiano il tavolo, non fanno domande, si possono chiamare quante volte si vuole.

| Funzione | Domanda |
|---|---|
| `cost(d, p, c)` | Quanto costa adesso per il giocatore p? |
| `colour(d, c)` | Di che colore è? |
| `value(d, c, vs, why)` | Quanto vale contro `vs`? |
| `supremacy(d, c, vs)` | Vince comunque? |
| `adjust_result(d, a, b, res, ...)` | L'esito va cambiato? |
| `can_hit(d, c)` | Può colpire uno slot vuoto? |
| `revenge(d, lose, win)` | Chi ha perso trascina con sé chi ha vinto? |

### Eventi: succedono una volta

Possono cambiare il tavolo e fare domande.

| Funzione | Quando |
|---|---|
| `on_pay(d, p, c)` | Subito dopo aver pagato e posato la carta |
| `prepare(d, c)` | Prima di tutti gli effetti di rivelazione. Serve alle copie |
| `on_reveal(d, p, c)` | Quando la carta si gira |
| `substitute(d, p, mine, foe)` | Prima di uno scontro: combatte un'altra al suo posto? |
| `after_fight(d, p, win, lose)` | Dopo uno scontro con un vincitore |
| `extra_attacks(d, c, slot)` | Dopo il proprio slot |

`ON_REVEAL` elenca le carte che agiscono alla rivelazione: serve a mostrare il lampo prima dell'effetto. `MOVERS` elenca quelle che spostano carte: agiscono per prime.

## Esempi, dal più semplice

### 1. Un bonus condizionato

```gdscript
"34_BLUE":
    if vs != null and vs.has_name("Drago"):
        v += 10
```

Dentro `value`. `vs` può mancare: il Valore si chiede anche senza un avversario.

### 2. Un aiuto alle vicine

```gdscript
"03_GREEN":
    if near:
        v += 3
```

Sembra uguale, ma sta nella **seconda parte** di `value`: qui `f` è la carta che aiuta e `c` quella di cui si calcola il Valore. La carta aiutata non sa di esserlo.

### 3. Un fatto che va ricordato

```gdscript
"03_BLUE":
    for x in d.field(q):
        if x != lose and x.has_name("Lupo"):
            x.bonus += 5
```

Dentro `after_fight`. La carta ha perso: dal tavolo, più tardi, non si potrebbe più dedurre. Perciò si scrive in `bonus`.

> **La domanda da farsi sempre:** guardando solo il tavolo di adesso, si può sapere se il bonus c'è? Se sì, è continuo e va in `value`. Se no, è un fatto e va salvato.

### 4. Una scelta

```gdscript
var k: int = await _ask(d, p, c, "Titolo", [
    {"label": "No", "score": 0.0},
    {"label": "Sì", "score": 1.5},
])
```

`label` è per le persone, `score` per l'IA. `_ask` controlla che la risposta sia valida e la racconta con l'evento `choice`. Se c'è una sola opzione non disturba nessuno.

## Provare, votare, annullare

Come si fa a dare un voto a uno scambio di carte? Facendolo:

```gdscript
_swap(d, pair[0], pair[1])
var score: float = d.forecast(p)
_swap(d, pair[0], pair[1])      # di nuovo: torna com'era
```

`forecast` stima il movimento del segnalino con il tavolo così com'è: circa 1 punto per scontro vinto, poco meno di un terzo contro una Vuoto, più una piccola aggiunta per il distacco.

Questo schema si ripete in tutto il file: scambi, riordini, evocazioni, trasformazioni in Vuoto.

## Funzioni di servizio

| Funzione | A cosa serve |
|---|---|
| `_ask` | Fare una domanda |
| `_number` | Scegliere un numero, per esempio quanti Token spendere |
| `_pick_card` | Scegliere una carta da una pila, in ordine di codice: così non si scopre l'ordine del mazzo |
| `_summon_from` | Scegliere una carta e lo slot in cui evocarla |
| `_swap_effect` | Scambiare due carte. Aggiunge `pairs`, così il tavolo le fa cliccare |
| `_orders`, `_dolphin` | Tutti gli ordini possibili di un lato |
| `_adjacent`, `_count_colours` | Vicine scoperte, carte di un colore in campo |
| `_note` | Aggiungere una riga alla spiegazione del Valore |
| `_label`, `_slot_number` | Scrivere "tua" o "avversaria", numerare gli slot da sinistra per chi legge |

## Limiti di questo sistema

- **Testo ed effetto sono separati.** Cambiare `cards.json` non cambia cosa fa la carta.
- **L'ordine è fisso.** Non si può reagire a un effetto mentre avviene.
- **`value` cresce.** Ogni bonus nuovo è un caso in più nella stessa funzione.
