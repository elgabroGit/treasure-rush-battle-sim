# Il tavolo

File: [ui/duel_screen.gd](../../ui/duel_screen.gd). È il file più lungo dell'interfaccia, perché fa due mestieri insieme:

- **agente**: raccoglie le tue decisioni
- **osservatore**: mostra ciò che accade

Un terzo pezzo gestisce le partite online.

## Com'è composta la schermata

```mermaid
flowchart TB
    S["duel_screen"] --> SKY["sky · sfondo"]
    S --> ST["stage · ciò che trema"]
    ST --> TB["table, track, slot, Token, piles"]
    ST --> CA["cards · carte in campo"]
    S --> FAN["fan · mano avversaria"]
    S --> HA["hand · la tua mano, in 3D"]
    S --> FX["fx · effetti"]
    S --> ZO["zoom · carta ingrandita"]
    S --> LO["log_box · registro"]
    S --> MO["modal · domande"]
```

Le misure sono sempre quelle di uno schermo 1920×1080: ci pensa Godot ad adattarle.

`FLAT` e `DEEP` sono due tabelle di posizioni, per la vista normale e per quella 3D. `lay` indica quella in uso.

## Come risponde alle domande

Ogni domanda finisce con `await answered`, un segnale. Chiunque può emetterlo: un pulsante, uno slot, il trascinamento, il tempo scaduto.

```mermaid
sequenceDiagram
    participant D as Motore
    participant T as Tavolo
    actor U as Tu
    D->>T: choose_play
    T->>T: placing = true, _refresh
    Note over T: await answered
    U->>T: rilasci la carta sullo slot 2
    T->>T: answered.emit({card, slot})
    T->>T: placing = false
    T-->>D: {card, slot}
```

| Funzione | Cosa mostra |
|---|---|
| `choose_voids` | Pulsanti con le combinazioni possibili |
| `choose_play` | Slot illuminati e "Fine posizionamento" |
| `choose` | Un riquadro con le opzioni; se la domanda ha `pairs`, lo scambio sul tavolo; se le opzioni sono slot, si cliccano sul tavolo (`_choose_slot`) e si chiamano sinistra, centro, destra |
| `arrange` | Le carte da riordinare direttamente sul tavolo |

### Scambi sul tavolo

`_choose_swap` fa vedere **subito** come verrebbe lo scambio, usando la stessa funzione del motore. Prima di rispondere però lo annulla: lo scambio vero lo fa l'effetto. Se lo facessero entrambi, le carte tornerebbero al posto di partenza.

### Trascinare e cliccare

### Clicca e conferma

Con l'opzione accesa (lo è all'inizio) una mossa vale solo dopo "Conferma". Tutto sta in tre variabili:

| Variabile | Significato |
|---|---|
| `selected` | La carta scelta |
| `pick` | Lo slot scelto, -1 se manca |
| `passing` | Ha premuto "Fine posizionamento" |

Si può partire dalla carta o dallo slot. Finché non si conferma il motore **non sa nulla**: `_undo()` svuota le tre variabili e basta, non c'è niente da riportare indietro. `_confirm()` manda la risposta. Anche le domande di `_modal` si confermano, se ricevono `sure`.

### Sul telefono

`FLAT_TOUCH` e `DEEP_TOUCH` sono le posizioni con le carte più grandi. Registro, menu e chat sono pannelli chiusi: `_slide` li fa entrare e uscire dal bordo, `fit()` li rimette a posto se lo schermo cambia misura. Il pulsante del registro mostra l'ultima cosa successa.

### Trascinamento

`_on_drag` e `_on_drop` valgono per giocare, riordinare e scambiare. Il clic resta sempre possibile: è più comodo sul telefono e per chi usa male il trascinamento.

## Come mostra gli eventi

`on_event` è un `match`: per ogni tipo scrive nel registro, suona, anima e aspetta. Il motore riparte solo alla fine.

| Evento | Funzione | Particolarità |
|---|---|---|
| `clash` | `_clash` | Rincorsa, impatto a metà strada, forza secondo la differenza di Valore |
| `open_hit` | `_open_hit` | Quattro livelli: fino a 10, 11-20, 21-98, 99 e oltre. Gli ultimi due vanno sempre a x1 (`resume` ricorda la velocità scelta) |
| `marker` | `_marker` | Muove la sfera e cambia l'umore dello sfondo |
| `end` | `_finish` | Scritta, raggi, musica, rivincita |

`_wait(t)` divide il tempo per la velocità scelta: il pulsante "Velocità" accelera tutto senza toccare le singole animazioni.

## `_refresh()`: una sola verità

Guarda lo stato del motore e sistema ogni carta. Le carte **restano gli stessi nodi** (il dizionario `views` collega carta e nodo) e si spostano da sole verso la nuova posizione.

1. Per ogni slot: aggiorna cornice e carta.
2. Per ogni carta in mano: aggiorna posizione.
3. Le viste rimaste senza carta escono (`_retire`), bruciando se erano state sconfitte.
4. Aggiorna pile e Token.

Se un'animazione viene saltata o interrotta, il `_refresh` dopo rimette tutto al posto giusto.

## La partita online

Con `net` valorizzato il motore non parte. `_net_loop` prende un messaggio per volta:

- applica la fotografia alla copia del duello (`mirror.apply`)
- se è un **evento**, chiama la stessa `on_event`
- se è una **domanda**, chiama lo stesso agente e manda la risposta

In più ci sono il conto alla rovescia (sotto il ritratto di chi sta scegliendo, `_show_time`), gli avvisi sulla linea e la chiusura della partita.

## Due errori già fatti, da non ripetere

- **Mai `free()` su un pulsante o una carta mentre gestisce un clic**: il gioco si chiude di colpo. Si usa `hide()` e poi `queue_free()`, che aspetta la fine del fotogramma.
- **Le funzioni scritte al volo (`func(): ...`) copiano le variabili locali.** Per modificarle da dentro serve un contenitore, per esempio un dizionario.
